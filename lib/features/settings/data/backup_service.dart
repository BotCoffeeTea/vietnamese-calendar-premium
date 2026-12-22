import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart' as crypto;
import 'package:cryptography/cryptography.dart';
import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';
import '../../events/data/event_repository.dart';
import '../../notes/data/notes_repository.dart';
import '../../settings/data/settings_store.dart';
import '../../settings/domain/app_settings.dart';

class BackupException implements Exception {
  const BackupException(this.message);

  final String message;

  @override
  String toString() => message;
}

class BackupParseResult {
  const BackupParseResult({
    required this.payload,
    required this.formatVersion,
    required this.appVersion,
    required this.exportedAt,
    required this.encrypted,
  });

  final Map<String, Object?> payload;
  final int formatVersion;
  final String appVersion;
  final DateTime? exportedAt;
  final bool encrypted;
}

class BackupService {
  BackupService(
    this._database,
    this._events,
    this._notes,
  );

  static const String plainFormat = 'lichviet-premium-backup';
  static const String encryptedFormat = 'lichviet-premium-encrypted-backup';
  static const int formatVersion = 1;
  static const int _pbkdf2Iterations = 120000;
  static const int _saltLength = 16;

  final AppDatabase _database;
  final EventRepository _events;
  final NotesRepository _notes;
  final SettingsStore _settingsStore = SettingsStore();
  final Random _random = Random.secure();

  Future<Map<String, Object?>> buildPayload() async {
    final db = await _database.database;
    final events = await _events.getAll(includeDeleted: true);
    final notes = await _notes.getAll(includeDeleted: true);
    final settings = await _settingsStore.load();

    final favorites = await db.query('prayer_favorites');
    final history = await db.query('prayer_history');
    final personalPrayers = await db.query('prayer_personal_articles');

    return <String, Object?>{
      'events': events
          .map(
            (event) => <String, Object?>{
              ...event.toMap(),
              'source': event.source.name,
            },
          )
          .toList(growable: false),
      'notes': notes.map((note) => note.toMap()).toList(growable: false),
      'prayerFavorites': favorites
          .map(
            (row) => <String, Object?>{
              'article_id': row['article_id'],
              'created_at': row['created_at'],
            },
          )
          .toList(growable: false),
      'prayerHistory': history
          .map(
            (row) => <String, Object?>{
              'article_id': row['article_id'],
              'last_read_at': row['last_read_at'],
              'read_count': row['read_count'],
            },
          )
          .toList(growable: false),
      'prayerPersonalArticles': personalPrayers
          .map((row) => Map<String, Object?>.from(row))
          .toList(growable: false),
      'settings': settings.toJson(),
    };
  }

  Future<String> exportPlainJson({bool pretty = true}) async {
    final payload = await buildPayload();
    final backup = <String, Object?>{
      'format': plainFormat,
      'formatVersion': formatVersion,
      'appVersion': '1.0.0',
      'exportedAt': DateTime.now().toIso8601String(),
      'payload': payload,
      'integrity': <String, Object?>{
        'algorithm': 'SHA-256',
        'value': _checksum(payload),
      },
    };
    return pretty
        ? const JsonEncoder.withIndent('  ').convert(backup)
        : jsonEncode(backup);
  }

  Future<String> exportEncryptedJson({required String passphrase}) async {
    if (passphrase.trim().length < 8) {
      throw const BackupException(
        'Mật khẩu sao lưu cần ít nhất 8 ký tự.',
      );
    }
    final plain = await exportPlainJson(pretty: false);
    final salt = List<int>.generate(
      _saltLength,
      (_) => _random.nextInt(256),
    );
    final pbkdf2 = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: _pbkdf2Iterations,
      bits: 256,
    );
    final key = await pbkdf2.deriveKeyFromPassword(
      password: passphrase,
      nonce: salt,
    );
    final algorithm = AesGcm.with256bits();
    final secretBox = await algorithm.encrypt(
      utf8.encode(plain),
      secretKey: key,
    );

    final envelope = <String, Object?>{
      'format': encryptedFormat,
      'formatVersion': formatVersion,
      'kdf': 'PBKDF2-HMAC-SHA256',
      'iterations': _pbkdf2Iterations,
      'salt': base64.encode(salt),
      'cipher': 'AES-256-GCM',
      'nonce': base64.encode(secretBox.nonce),
      'ciphertext': base64.encode(secretBox.cipherText),
      'mac': base64.encode(secretBox.mac.bytes),
    };
    return const JsonEncoder.withIndent('  ').convert(envelope);
  }

  Future<BackupParseResult> parseBackup(
    String raw, {
    String? passphrase,
  }) async {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      throw const BackupException('Nội dung sao lưu đang trống.');
    }

    Object? decoded;
    try {
      decoded = jsonDecode(trimmed);
    } catch (_) {
      throw const BackupException('JSON sao lưu không hợp lệ.');
    }
    if (decoded is! Map<Object?, Object?>) {
      throw const BackupException('Sao lưu phải là một đối tượng JSON.');
    }
    final map = decoded.map(
      (key, value) => MapEntry(key.toString(), value),
    );

    final format = map['format'];
    if (format == encryptedFormat) {
      if (passphrase == null || passphrase.isEmpty) {
        throw const BackupException(
          'Bản sao lưu được mã hóa. Vui lòng nhập mật khẩu.',
        );
      }
      final inner = await _decryptEnvelope(map, passphrase);
      return parseBackup(inner);
    }

    if (format != plainFormat) {
      throw BackupException('Định dạng sao lưu không được hỗ trợ: $format');
    }

    final version = (map['formatVersion'] as num?)?.toInt() ?? 0;
    if (version < 1) {
      throw const BackupException('Phiên bản định dạng sao lưu không hợp lệ.');
    }
    if (version > formatVersion) {
      throw BackupException(
        'Sao lưu được tạo bởi phiên bản mới hơn (định dạng $version). '
        'Hãy cập nhật ứng dụng trước khi khôi phục.',
      );
    }

    final payloadRaw = map['payload'];
    if (payloadRaw is! Map<Object?, Object?>) {
      throw const BackupException('Thiếu dữ liệu payload trong sao lưu.');
    }
    final payload = payloadRaw.map(
      (key, value) => MapEntry(key.toString(), value),
    );

    final integrityRaw = map['integrity'];
    if (integrityRaw is! Map<Object?, Object?>) {
      throw const BackupException('Thiếu thông tin kiểm tra toàn vẹn.');
    }
    final integrity = integrityRaw.map(
      (key, value) => MapEntry(key.toString(), value),
    );
    final algorithm = integrity['algorithm'];
    final expected = integrity['value'];
    if (algorithm != 'SHA-256' || expected is! String) {
      throw const BackupException('Thuật toán kiểm tra toàn vẹn không hỗ trợ.');
    }
    final actual = _checksum(payload);
    if (actual != expected) {
      throw const BackupException(
        'Kiểm tra toàn vẹn thất bại. Tệp sao lưu có thể đã bị sửa hoặc hỏng.',
      );
    }

    return BackupParseResult(
      payload: payload,
      formatVersion: version,
      appVersion: (map['appVersion'] ?? '') as String,
      exportedAt: DateTime.tryParse((map['exportedAt'] ?? '') as String),
      encrypted: false,
    );
  }

  Future<String> _decryptEnvelope(
    Map<String, Object?> envelope,
    String passphrase,
  ) async {
    if (envelope['kdf'] != 'PBKDF2-HMAC-SHA256' ||
        envelope['cipher'] != 'AES-256-GCM') {
      throw const BackupException(
        'Thuật toán mã hóa của bản sao lưu không được hỗ trợ.',
      );
    }
    final iterations = (envelope['iterations'] as num?)?.toInt();
    if (iterations == null || iterations < 10000 || iterations > 2000000) {
      throw const BackupException('Số vòng dẫn xuất khóa không hợp lệ.');
    }
    try {
      final salt = base64.decode(envelope['salt']! as String);
      final nonce = base64.decode(envelope['nonce']! as String);
      final cipherText = base64.decode(envelope['ciphertext']! as String);
      final mac = base64.decode(envelope['mac']! as String);

      final pbkdf2 = Pbkdf2(
        macAlgorithm: Hmac.sha256(),
        iterations: iterations,
        bits: 256,
      );
      final key = await pbkdf2.deriveKeyFromPassword(
        password: passphrase,
        nonce: salt,
      );
      final algorithm = AesGcm.with256bits();
      final clear = await algorithm.decrypt(
        SecretBox(
          cipherText,
          nonce: nonce,
          mac: Mac(mac),
        ),
        secretKey: key,
      );
      return utf8.decode(clear);
    } catch (_) {
      throw const BackupException(
        'Không giải mã được bản sao lưu. Sai mật khẩu hoặc dữ liệu bị hỏng.',
      );
    }
  }

  Future<void> restorePayload(Map<String, Object?> payload) async {
    final db = await _database.database;
    final eventsRaw = payload['events'];
    final notesRaw = payload['notes'];
    final favoritesRaw = payload['prayerFavorites'];
    final historyRaw = payload['prayerHistory'];
    final personalPrayersRaw = payload['prayerPersonalArticles'];
    final settingsRaw = payload['settings'];

    await db.transaction((txn) async {
      await txn.delete('calendar_events');
      await txn.delete('personal_events');
      await txn.delete('reminders');
      await txn.delete('notes');
      await txn.delete('prayer_favorites');
      await txn.delete('prayer_history');

      if (eventsRaw is List<Object?>) {
        for (final item in eventsRaw.whereType<Map<Object?, Object?>>()) {
          final map = item.map(
            (key, value) => MapEntry(key.toString(), value),
          );
          final source = map['source'] as String? ?? 'calendar';
          final table =
              source == 'personal' ? 'personal_events' : 'calendar_events';
          final eventMap = Map<String, Object?>.from(map)..remove('source');
          await txn.insert(
            table,
            eventMap,
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }

      if (notesRaw is List<Object?>) {
        for (final item in notesRaw.whereType<Map<Object?, Object?>>()) {
          final map = item.map(
            (key, value) => MapEntry(key.toString(), value),
          );
          await txn.insert(
            'notes',
            map,
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }

      if (favoritesRaw is List<Object?>) {
        for (final item in favoritesRaw.whereType<Map<Object?, Object?>>()) {
          final map = item.map(
            (key, value) => MapEntry(key.toString(), value),
          );
          await txn.insert(
            'prayer_favorites',
            map,
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }

      if (historyRaw is List<Object?>) {
        for (final item in historyRaw.whereType<Map<Object?, Object?>>()) {
          final map = item.map(
            (key, value) => MapEntry(key.toString(), value),
          );
          await txn.insert(
            'prayer_history',
            map,
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }

      // Chỉ thay thế bài riêng khi bản sao lưu có khóa này; bản sao lưu cũ
      // không chứa bài riêng sẽ giữ nguyên bài riêng đang có trên thiết bị.
      if (personalPrayersRaw is List<Object?>) {
        await txn.delete('prayer_personal_articles');
        for (final item
            in personalPrayersRaw.whereType<Map<Object?, Object?>>()) {
          final map = item.map(
            (key, value) => MapEntry(key.toString(), value),
          );
          await txn.insert(
            'prayer_personal_articles',
            map,
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }
    });

    if (settingsRaw is Map<Object?, Object?>) {
      final settingsMap = settingsRaw.map(
        (key, value) => MapEntry(key.toString(), value),
      );
      await _settingsStore.save(AppSettings.fromJson(settingsMap));
    }
  }

  String _checksum(Map<String, Object?> payload) {
    final canonical = _canonicalJson(payload);
    return crypto.sha256.convert(utf8.encode(canonical)).toString();
  }

  String _canonicalJson(Object? value) {
    if (value is Map) {
      final keys = value.keys.map((key) => key.toString()).toList()..sort();
      final entries = keys.map((key) {
        return '${jsonEncode(key)}:${_canonicalJson(value[key])}';
      });
      return '{${entries.join(',')}}';
    }
    if (value is List) {
      return '[${value.map(_canonicalJson).join(',')}]';
    }
    return jsonEncode(value);
  }
}
