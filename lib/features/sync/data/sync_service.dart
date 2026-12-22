import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart' as crypto;
import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';
import '../../settings/data/backup_service.dart';

class SyncException implements Exception {
  const SyncException(this.message);

  final String message;

  @override
  String toString() => message;
}

class SyncConflictException extends SyncException {
  const SyncConflictException({
    required this.serverVersion,
    required String message,
  }) : super(message);

  final int serverVersion;
}

class SyncStatus {
  const SyncStatus({
    required this.serverUrl,
    required this.registered,
    required this.deviceId,
    required this.vaultId,
    required this.lastVersion,
    required this.lastSyncAt,
  });

  final String? serverUrl;
  final bool registered;
  final String? deviceId;
  final String? vaultId;
  final int lastVersion;
  final DateTime? lastSyncAt;
}

class SyncLinkCode {
  const SyncLinkCode({
    required this.code,
    required this.linkId,
    required this.expiresAt,
  });

  final String code;
  final String linkId;
  final DateTime expiresAt;
}

abstract class SecureKeyValueStore {
  Future<String?> read({required String key});

  Future<void> write({required String key, required String value});

  Future<void> delete({required String key});
}

class FlutterSecureKeyValueStore implements SecureKeyValueStore {
  FlutterSecureKeyValueStore();

  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  @override
  Future<String?> read({required String key}) => _storage.read(key: key);

  @override
  Future<void> write({required String key, required String value}) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete({required String key}) => _storage.delete(key: key);
}

class InMemoryKeyValueStore implements SecureKeyValueStore {
  final Map<String, String> _values = <String, String>{};

  @override
  Future<String?> read({required String key}) async => _values[key];

  @override
  Future<void> write({required String key, required String value}) async {
    _values[key] = value;
  }

  @override
  Future<void> delete({required String key}) async {
    _values.remove(key);
  }
}

class SyncService {
  SyncService(
    this._database,
    this._backup, {
    SecureKeyValueStore? storage,
    http.Client? client,
  })  : _storage = storage ?? FlutterSecureKeyValueStore(),
        _client = client ?? http.Client();

  static const String _serverUrlKey = 'sync_server_url';
  static const String _tokenKey = 'sync_token';
  static const String _deviceIdKey = 'sync_device_id';
  static const String _vaultIdKey = 'sync_vault_id';
  static const String _vaultKeyKey = 'sync_vault_key';
  static const String _identitySeedKey = 'sync_identity_seed';
  static const String _exchangeSeedKey = 'sync_exchange_seed';
  static const String _lastVersionKey = 'sync_last_version';
  static const String _lastSyncAtKey = 'sync_last_sync_at';

  static const String _base32Alphabet = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';

  final AppDatabase _database;
  final BackupService _backup;
  final SecureKeyValueStore _storage;
  final http.Client _client;
  final Random _random = Random.secure();

  Future<void> setServerUrl(String url) async {
    var normalized = url.trim();
    while (normalized.endsWith('/')) {
      normalized = normalized.substring(0, normalized.length - 1);
    }
    final uri = Uri.tryParse(normalized);
    if (uri == null ||
        !(normalized.startsWith('https://') ||
            normalized.startsWith('http://localhost'))) {
      throw const SyncException(
        'Địa chỉ máy chủ phải bắt đầu bằng https://.',
      );
    }
    await _storage.write(key: _serverUrlKey, value: normalized);
  }

  Future<String?> serverUrl() => _storage.read(key: _serverUrlKey);

  Future<SyncStatus> status() async {
    final url = await serverUrl();
    final token = await _storage.read(key: _tokenKey);
    final deviceId = await _storage.read(key: _deviceIdKey);
    final vaultId = await _storage.read(key: _vaultIdKey);
    final lastVersion =
        int.tryParse(await _storage.read(key: _lastVersionKey) ?? '') ?? 0;
    final lastSyncRaw = await _storage.read(key: _lastSyncAtKey);
    return SyncStatus(
      serverUrl: url,
      registered: token != null && token.isNotEmpty,
      deviceId: deviceId,
      vaultId: vaultId,
      lastVersion: lastVersion,
      lastSyncAt: lastSyncRaw == null ? null : DateTime.tryParse(lastSyncRaw),
    );
  }

  Future<void> register() async {
    final url = await _requireServerUrl();
    await _ensureIdentity();
    final identity = await _loadIdentity();
    final response = await _post(
      url,
      '/sync/register',
      body: <String, Object?>{
        'deviceId': identity.deviceId,
        'name': 'Thiết bị ${identity.deviceId.substring(0, 6)}',
        'identityPublicKey': base64.encode(identity.identityPublicKey.bytes),
        'exchangePublicKey': base64.encode(identity.exchangePublicKey.bytes),
      },
      token: null,
      authenticated: false,
    );
    final token = response['token'];
    if (token is! String || token.isEmpty) {
      throw const SyncException('Máy chủ không trả về khóa xác thực thiết bị.');
    }
    await _storage.write(key: _tokenKey, value: token);
  }

  Future<void> ensureRegistered() async {
    final token = await _storage.read(key: _tokenKey);
    if (token != null && token.isNotEmpty) return;
    await register();
  }

  Future<void> push({bool force = false}) async {
    await ensureRegistered();
    final url = await _requireServerUrl();
    final token = await _requireToken();
    final identity = await _loadIdentity();
    final payload = await _backup.buildPayload();
    final plain = utf8.encode(jsonEncode(payload));
    final vaultKey = SecretKey(base64.decode(identity.vaultKeyBase64));
    final secretBox = await AesGcm.with256bits().encrypt(
      plain,
      secretKey: vaultKey,
    );

    var baseVersion =
        int.tryParse(await _storage.read(key: _lastVersionKey) ?? '') ?? 0;

    for (var attempt = 0; attempt < 2; attempt++) {
      final nonceText = base64.encode(secretBox.nonce);
      final cipherText = base64.encode(secretBox.cipherText);
      final macText = base64.encode(secretBox.mac.bytes);
      final signature = await Ed25519().sign(
        utf8.encode(
          '${identity.vaultId}|$baseVersion|$nonceText|$cipherText|$macText',
        ),
        keyPair: identity.identityKeyPair,
      );

      try {
        final response = await _post(
          url,
          '/sync/push',
          token: token,
          body: <String, Object?>{
            'vaultId': identity.vaultId,
            'baseVersion': baseVersion,
            'nonce': nonceText,
            'ciphertext': cipherText,
            'mac': macText,
            'signature': base64.encode(signature.bytes),
          },
        );
        final version = (response['version'] as num?)?.toInt() ?? baseVersion + 1;
        await _storage.write(key: _lastVersionKey, value: '$version');
        await _storage.write(
          key: _lastSyncAtKey,
          value: DateTime.now().toIso8601String(),
        );
        return;
      } on SyncConflictException catch (error) {
        await _recordConflict(
          entityType: 'vault',
          entityId: identity.vaultId,
          localJson: jsonEncode(<String, Object?>{
            'baseVersion': baseVersion,
            'serverVersion': error.serverVersion,
          }),
          resolution: 'pending',
        );
        if (!force || attempt > 0) rethrow;
        baseVersion = error.serverVersion;
      }
    }
  }

  Future<bool> pull({bool apply = true}) async {
    await ensureRegistered();
    final url = await _requireServerUrl();
    final token = await _requireToken();
    final identity = await _loadIdentity();
    final response = await _post(
      url,
      '/sync/pull',
      token: token,
      body: <String, Object?>{'vaultId': identity.vaultId},
    );
    final exists = response['exists'] == true;
    if (!exists) return false;
    final version = (response['version'] as num?)?.toInt() ?? 0;
    final nonce = base64.decode(response['nonce']! as String);
    final ciphertext = base64.decode(response['ciphertext']! as String);
    final mac = base64.decode(response['mac']! as String);
    final vaultKey = SecretKey(base64.decode(identity.vaultKeyBase64));
    final clear = await AesGcm.with256bits().decrypt(
      SecretBox(ciphertext, nonce: nonce, mac: Mac(mac)),
      secretKey: vaultKey,
    );
    final decoded = jsonDecode(utf8.decode(clear));
    if (decoded is! Map<Object?, Object?>) {
      throw const SyncException('Dữ liệu đồng bộ không hợp lệ.');
    }
    final payload = decoded.map(
      (key, value) => MapEntry(key.toString(), value),
    );
    if (apply) {
      await _backup.restorePayload(payload);
    }
    await _storage.write(key: _lastVersionKey, value: '$version');
    await _storage.write(
      key: _lastSyncAtKey,
      value: DateTime.now().toIso8601String(),
    );
    return true;
  }

  /// Tương thích Cloudflare cũ: tải và giải mã ảnh chụp vault hiện có mà
  /// không ghi đè dữ liệu trên máy. Trả null nếu máy chủ chưa có vault.
  Future<Map<String, Object?>?> fetchLegacyPayload() async {
    final url = await _requireServerUrl();
    final token = await _requireToken();
    final identity = await _loadIdentity();
    final response = await _post(
      url,
      '/sync/pull',
      token: token,
      body: <String, Object?>{'vaultId': identity.vaultId},
    );
    if (response['exists'] != true) return null;
    final nonce = base64.decode(response['nonce']! as String);
    final ciphertext = base64.decode(response['ciphertext']! as String);
    final mac = base64.decode(response['mac']! as String);
    final vaultKey = SecretKey(base64.decode(identity.vaultKeyBase64));
    final clear = await AesGcm.with256bits().decrypt(
      SecretBox(ciphertext, nonce: nonce, mac: Mac(mac)),
      secretKey: vaultKey,
    );
    final decoded = jsonDecode(utf8.decode(clear));
    if (decoded is! Map<Object?, Object?>) {
      throw const SyncException('Dữ liệu đồng bộ không hợp lệ.');
    }
    return decoded.map((key, value) => MapEntry(key.toString(), value));
  }

  Future<SyncLinkCode> createLinkCode() async {
    await ensureRegistered();
    final current = await status();
    if (current.lastVersion == 0) {
      // Máy chủ chỉ cho tạo mã liên kết khi vault đã có trên máy chủ và thiết
      // bị này là thành viên. Lần đẩy đầu tiên tạo vault và quyền 'owner'.
      try {
        await push();
      } on SyncConflictException {
        throw const SyncException(
          'Máy chủ đã có phiên bản mới hơn. Hãy tải bản mới về hoặc ghi đè '
          'trước khi tạo mã liên kết.',
        );
      }
    }
    final url = await _requireServerUrl();
    final token = await _requireToken();
    final identity = await _loadIdentity();
    final response = await _post(
      url,
      '/sync/device/link',
      token: token,
      body: <String, Object?>{
        'action': 'create',
        'vaultId': identity.vaultId,
        'exchangePublicKey': base64.encode(identity.exchangePublicKey.bytes),
        'identityPublicKey': base64.encode(identity.identityPublicKey.bytes),
      },
    );
    return SyncLinkCode(
      code: response['code']! as String,
      linkId: response['linkId']! as String,
      expiresAt: DateTime.fromMillisecondsSinceEpoch(
        (response['expiresAt'] as num).toInt(),
      ),
    );
  }

  Future<void> completeLink(SyncLinkCode link) async {
    await ensureRegistered();
    final url = await _requireServerUrl();
    final token = await _requireToken();
    final identity = await _loadIdentity();
    final statusResponse = await _post(
      url,
      '/sync/device/link',
      token: token,
      body: <String, Object?>{'action': 'status', 'linkId': link.linkId},
    );
    final joinerKeyText = statusResponse['joinerExchangePublicKey'] as String?;
    if (joinerKeyText == null || joinerKeyText.isEmpty) {
      throw const SyncException(
        'Thiết bị mới chưa nhập mã liên kết. Hãy nhập mã trên thiết bị mới '
        'rồi bấm hoàn tất lại.',
      );
    }
    final shared = await X25519().sharedSecretKey(
      keyPair: identity.exchangeKeyPair,
      remotePublicKey: SimplePublicKey(
        base64.decode(joinerKeyText),
        type: KeyPairType.x25519,
      ),
    );
    final wrappingKey = await _deriveWrappingKey(shared, link.linkId);
    final vaultKeyBytes = base64.decode(identity.vaultKeyBase64);
    final secretBox = await AesGcm.with256bits().encrypt(
      vaultKeyBytes,
      secretKey: SecretKey(wrappingKey),
    );
    final nonceText = base64.encode(secretBox.nonce);
    final cipherText = base64.encode(secretBox.cipherText);
    final macText = base64.encode(secretBox.mac.bytes);
    final signature = await Ed25519().sign(
      utf8.encode('${link.linkId}|$nonceText|$cipherText|$macText'),
      keyPair: identity.identityKeyPair,
    );
    await _post(
      url,
      '/sync/device/link',
      token: token,
      body: <String, Object?>{
        'action': 'complete',
        'linkId': link.linkId,
        'encryptedVaultKey': cipherText,
        'nonce': nonceText,
        'mac': macText,
        'signature': base64.encode(signature.bytes),
      },
    );
  }

  Future<void> joinLink(String code) async {
    await ensureRegistered();
    final url = await _requireServerUrl();
    final token = await _requireToken();
    final identity = await _loadIdentity();
    final normalizedCode = code.replaceAll(RegExp(r'[^0-9]'), '');
    if (normalizedCode.length != 6) {
      throw const SyncException('Mã liên kết gồm 6 chữ số.');
    }
    final joinResponse = await _post(
      url,
      '/sync/device/link',
      token: token,
      body: <String, Object?>{
        'action': 'join',
        'code': normalizedCode,
        'exchangePublicKey': base64.encode(identity.exchangePublicKey.bytes),
        'identityPublicKey': base64.encode(identity.identityPublicKey.bytes),
      },
    );
    final linkId = joinResponse['linkId']! as String;
    final vaultId = joinResponse['vaultId']! as String;
    final ownerKeyText =
        joinResponse['ownerExchangePublicKey']! as String;
    final shared = await X25519().sharedSecretKey(
      keyPair: identity.exchangeKeyPair,
      remotePublicKey: SimplePublicKey(
        base64.decode(ownerKeyText),
        type: KeyPairType.x25519,
      ),
    );
    final wrappingKey = await _deriveWrappingKey(shared, linkId);

    for (var attempt = 0; attempt < 90; attempt++) {
      final statusResponse = await _post(
        url,
        '/sync/device/link',
        token: token,
        body: <String, Object?>{'action': 'status', 'linkId': linkId},
      );
      if (statusResponse['status'] == 'complete') {
        final ciphertext = base64.decode(
          statusResponse['encryptedVaultKey']! as String,
        );
        final nonce = base64.decode(statusResponse['nonce']! as String);
        final mac = base64.decode(statusResponse['mac']! as String);
        final clear = await AesGcm.with256bits().decrypt(
          SecretBox(ciphertext, nonce: nonce, mac: Mac(mac)),
          secretKey: SecretKey(wrappingKey),
        );
        await _storage.write(key: _vaultIdKey, value: vaultId);
        await _storage.write(key: _vaultKeyKey, value: base64.encode(clear));
        await _storage.write(key: _lastVersionKey, value: '0');
        return;
      }
      await Future<void>.delayed(const Duration(seconds: 2));
    }
    throw const SyncException(
      'Thiết bị cũ chưa hoàn tất liên kết. Hãy bấm hoàn tất trên thiết bị cũ '
      'rồi thử lại.',
    );
  }

  Future<String> createRecoveryKey() async {
    await ensureRegistered();
    final url = await _requireServerUrl();
    final token = await _requireToken();
    final identity = await _loadIdentity();
    final code = _formatRecoveryCode(_generateRecoveryCode());
    final normalized = _normalizeRecoveryCode(code);
    final recoveryId = crypto.sha256
        .convert(utf8.encode(normalized))
        .toString();
    final recoveryKey = await _deriveRecoveryKey(normalized);
    final secretBox = await AesGcm.with256bits().encrypt(
      base64.decode(identity.vaultKeyBase64),
      secretKey: SecretKey(recoveryKey),
    );
    await _post(
      url,
      '/sync/recovery',
      token: token,
      body: <String, Object?>{
        'action': 'store',
        'recoveryId': recoveryId,
        'vaultId': identity.vaultId,
        'nonce': base64.encode(secretBox.nonce),
        'ciphertext': base64.encode(secretBox.cipherText),
        'mac': base64.encode(secretBox.mac.bytes),
      },
    );
    return code;
  }

  Future<void> recover(String recoveryCode) async {
    await ensureRegistered();
    final url = await _requireServerUrl();
    final token = await _requireToken();
    final normalized = _normalizeRecoveryCode(recoveryCode);
    if (normalized.length != 32) {
      throw const SyncException('Khóa khôi phục không hợp lệ.');
    }
    final recoveryId = crypto.sha256
        .convert(utf8.encode(normalized))
        .toString();
    final recoveryKey = await _deriveRecoveryKey(normalized);
    final response = await _post(
      url,
      '/sync/recovery',
      token: token,
      body: <String, Object?>{
        'action': 'fetch',
        'recoveryId': recoveryId,
      },
    );
    final ciphertext = base64.decode(response['ciphertext']! as String);
    final nonce = base64.decode(response['nonce']! as String);
    final mac = base64.decode(response['mac']! as String);
    final clear = await AesGcm.with256bits().decrypt(
      SecretBox(ciphertext, nonce: nonce, mac: Mac(mac)),
      secretKey: SecretKey(recoveryKey),
    );
    await _storage.write(
      key: _vaultIdKey,
      value: response['vaultId']! as String,
    );
    await _storage.write(key: _vaultKeyKey, value: base64.encode(clear));
    await _storage.write(key: _lastVersionKey, value: '0');
  }

  Future<void> revokeThisDevice() async {
    final token = await _storage.read(key: _tokenKey);
    if (token == null || token.isEmpty) return;
    final url = await _requireServerUrl();
    final identity = await _loadIdentity();
    await _post(
      url,
      '/sync/revoke',
      token: token,
      body: <String, Object?>{'deviceId': identity.deviceId},
    );
    await _storage.delete(key: _tokenKey);
  }

  Future<Map<String, Object?>> _post(
    String baseUrl,
    String path, {
    required Map<String, Object?> body,
    required String? token,
    bool authenticated = true,
  }) async {
    final uri = Uri.parse('$baseUrl$path');
    final headers = <String, String>{
      'content-type': 'application/json',
      if (authenticated && token != null) 'authorization': 'Bearer $token',
    };
    final response = await _client
        .post(uri, headers: headers, body: jsonEncode(body))
        .timeout(const Duration(seconds: 20));
    Map<String, Object?> decoded;
    try {
      final raw = jsonDecode(utf8.decode(response.bodyBytes));
      if (raw is Map<Object?, Object?>) {
        decoded = raw.map((key, value) => MapEntry(key.toString(), value));
      } else {
        decoded = <String, Object?>{};
      }
    } catch (_) {
      decoded = <String, Object?>{};
    }

    final ok = decoded['ok'] == true;
    if (response.statusCode == 409) {
      final error = decoded['error'];
      final errorMap = error is Map<Object?, Object?>
          ? error.map((key, value) => MapEntry(key.toString(), value))
          : <String, Object?>{};
      throw SyncConflictException(
        serverVersion: (errorMap['currentVersion'] as num?)?.toInt() ?? 0,
        message: (errorMap['message'] ?? 'Dữ liệu trên máy chủ đã thay đổi.')
            as String,
      );
    }
    if (response.statusCode >= 400 || !ok) {
      final error = decoded['error'];
      final errorMap = error is Map<Object?, Object?>
          ? error.map((key, value) => MapEntry(key.toString(), value))
          : <String, Object?>{};
      throw SyncException(
        (errorMap['message'] ?? 'Máy chủ trả về lỗi ${response.statusCode}.')
            as String,
      );
    }
    return decoded;
  }

  Future<void> _recordConflict({
    required String entityType,
    required String entityId,
    required String localJson,
    required String resolution,
  }) async {
    final db = await _database.database;
    await db.insert(
      'conflict_records',
      <String, Object?>{
        'id': 'conflict_${DateTime.now().microsecondsSinceEpoch}',
        'entity_type': entityType,
        'entity_id': entityId,
        'local_json': localJson,
        'remote_json': null,
        'resolution': resolution,
        'created_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<String> _requireServerUrl() async {
    final url = await serverUrl();
    if (url == null || url.isEmpty) {
      throw const SyncException(
        'Chưa cấu hình máy chủ đồng bộ. Hãy nhập địa chỉ Worker HTTPS.',
      );
    }
    return url;
  }

  Future<String> _requireToken() async {
    final token = await _storage.read(key: _tokenKey);
    if (token == null || token.isEmpty) {
      throw const SyncException('Thiết bị chưa được đăng ký đồng bộ.');
    }
    return token;
  }

  Future<void> _ensureIdentity() async {
    final deviceId = await _storage.read(key: _deviceIdKey);
    var identitySeed = await _storage.read(key: _identitySeedKey);
    var exchangeSeed = await _storage.read(key: _exchangeSeedKey);
    var vaultId = await _storage.read(key: _vaultIdKey);
    var vaultKey = await _storage.read(key: _vaultKeyKey);

    if (identitySeed == null) {
      final keyPair = await Ed25519().newKeyPair();
      final seed = await keyPair.extractPrivateKeyBytes();
      identitySeed = base64.encode(seed);
      await _storage.write(key: _identitySeedKey, value: identitySeed);
    }
    if (exchangeSeed == null) {
      final keyPair = await X25519().newKeyPair();
      final seed = await keyPair.extractPrivateKeyBytes();
      exchangeSeed = base64.encode(seed);
      await _storage.write(key: _exchangeSeedKey, value: exchangeSeed);
    }
    if (vaultKey == null) {
      vaultKey = base64.encode(_randomBytes(32));
      await _storage.write(key: _vaultKeyKey, value: vaultKey);
    }
    if (vaultId == null) {
      vaultId = _randomHex(16);
      await _storage.write(key: _vaultIdKey, value: vaultId);
    }
    if (deviceId == null) {
      final identity = await _ed25519FromSeed(base64.decode(identitySeed));
      final publicKey = await identity.extractPublicKey();
      final id = crypto.sha256
          .convert(publicKey.bytes)
          .toString()
          .substring(0, 32);
      await _storage.write(key: _deviceIdKey, value: id);
    }
  }

  Future<_Identity> _loadIdentity() async {
    await _ensureIdentity();
    final deviceId = (await _storage.read(key: _deviceIdKey))!;
    final identitySeed = base64.decode(
      (await _storage.read(key: _identitySeedKey))!,
    );
    final exchangeSeed = base64.decode(
      (await _storage.read(key: _exchangeSeedKey))!,
    );
    final identityKeyPair = await _ed25519FromSeed(identitySeed);
    final exchangeKeyPair = await _x25519FromSeed(exchangeSeed);
    final identityPublicKey = await identityKeyPair.extractPublicKey();
    final exchangePublicKey = await exchangeKeyPair.extractPublicKey();
    return _Identity(
      deviceId: deviceId,
      identityKeyPair: identityKeyPair,
      exchangeKeyPair: exchangeKeyPair,
      identityPublicKey: identityPublicKey,
      exchangePublicKey: exchangePublicKey,
      vaultId: (await _storage.read(key: _vaultIdKey))!,
      vaultKeyBase64: (await _storage.read(key: _vaultKeyKey))!,
    );
  }

  Future<SimpleKeyPair> _ed25519FromSeed(List<int> seed) {
    return Ed25519().newKeyPairFromSeed(seed);
  }

  Future<SimpleKeyPair> _x25519FromSeed(List<int> seed) {
    return X25519().newKeyPairFromSeed(seed);
  }

  Future<List<int>> _deriveWrappingKey(
    SecretKey shared,
    String linkId,
  ) async {
    final bytes = await shared.extractBytes();
    final hkdf = Hkdf(hmac: Hmac.sha256(), outputLength: 32);
    final key = await hkdf.deriveKey(
      secretKey: SecretKey(bytes),
      info: utf8.encode('lichviet-link-v1|$linkId'),
    );
    return await key.extractBytes();
  }

  Future<List<int>> _deriveRecoveryKey(String normalizedCode) async {
    final hkdf = Hkdf(hmac: Hmac.sha256(), outputLength: 32);
    final key = await hkdf.deriveKey(
      secretKey: SecretKey(utf8.encode(normalizedCode)),
      info: utf8.encode('lichviet-recovery-v1'),
    );
    return await key.extractBytes();
  }

  List<int> _randomBytes(int length) {
    return List<int>.generate(length, (_) => _random.nextInt(256));
  }

  String _randomHex(int byteLength) {
    return _randomBytes(byteLength)
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join();
  }

  String _generateRecoveryCode() {
    final bytes = _randomBytes(20);
    final buffer = StringBuffer();
    var bits = 0;
    var value = 0;
    for (final byte in bytes) {
      value = (value << 8) | byte;
      bits += 8;
      while (bits >= 5) {
        bits -= 5;
        buffer.write(_base32Alphabet[(value >> bits) & 31]);
      }
    }
    if (bits > 0) {
      buffer.write(_base32Alphabet[(value << (5 - bits)) & 31]);
    }
    return buffer.toString();
  }

  String _formatRecoveryCode(String code) {
    final groups = <String>[];
    for (var index = 0; index < code.length; index += 4) {
      groups.add(
        code.substring(
          index,
          index + 4 > code.length ? code.length : index + 4,
        ),
      );
    }
    return groups.join('-');
  }

  String _normalizeRecoveryCode(String code) {
    return code
        .toUpperCase()
        .replaceAll(RegExp(r'[^0-9A-Z]'), '')
        .replaceAll('O', '0')
        .replaceAll('I', '1')
        .replaceAll('L', '1');
  }
}

class _Identity {
  const _Identity({
    required this.deviceId,
    required this.identityKeyPair,
    required this.exchangeKeyPair,
    required this.identityPublicKey,
    required this.exchangePublicKey,
    required this.vaultId,
    required this.vaultKeyBase64,
  });

  final String deviceId;
  final SimpleKeyPair identityKeyPair;
  final SimpleKeyPair exchangeKeyPair;
  final SimplePublicKey identityPublicKey;
  final SimplePublicKey exchangePublicKey;
  final String vaultId;
  final String vaultKeyBase64;
}
