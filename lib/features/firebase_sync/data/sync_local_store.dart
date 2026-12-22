import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';
import '../domain/firebase_sync_models.dart';
import '../domain/firebase_sync_remote.dart';

/// Đọc/ghi dữ liệu ứng dụng và trạng thái đồng bộ Firebase trong SQLite.
class FirebaseSyncLocalStore {
  FirebaseSyncLocalStore(this._database, this._settings);

  static const String _conflictEntityType = 'firebase_record';
  static const String activityMetaKey = 'firebase_sync_activity_log';
  static const String rejectionsMetaKey = 'firebase_sync_rejections';
  static const String syncCheckpointMetaPrefix = 'firebase_sync_checkpoint_';
  static const int historyLimitPerRecord = 20;
  static const int activityLimit = 20;
  static const int rejectionLimit = 20;

  final AppDatabase _database;
  final SyncSettingsStore _settings;
  int _sequence = 0;

  String _nextId(String prefix) {
    _sequence += 1;
    return '${prefix}_${DateTime.now().microsecondsSinceEpoch}_$_sequence';
  }

  /// Dựng bản ghi plaintext hiện tại của toàn bộ dữ liệu cá nhân.
  Future<Map<String, SyncPlainRecord>> readLocalRecords() async {
    final db = await _database.database;
    final records = <String, SyncPlainRecord>{};

    for (final table in const <String>['calendar_events', 'personal_events']) {
      final rows = await db.query(table);
      final source = table == 'personal_events' ? 'personal' : 'calendar';
      for (final row in rows) {
        final id = row['id']! as String;
        final recordId = SyncRecordTypes.recordIdFor(SyncRecordTypes.event, id);
        records[recordId] = SyncPlainRecord(
          recordId: recordId,
          recordType: SyncRecordTypes.event,
          entityId: id,
          fields: <String, Object?>{...row, 'source': source},
        );
      }
    }

    final reminders = await db.query('reminders');
    for (final row in reminders) {
      final eventId = row['event_id']! as String;
      final recordId = SyncRecordTypes.recordIdFor(
        SyncRecordTypes.reminder,
        eventId,
      );
      records[recordId] = SyncPlainRecord(
        recordId: recordId,
        recordType: SyncRecordTypes.reminder,
        entityId: eventId,
        fields: <String, Object?>{...row, 'deleted_at': null},
      );
    }

    final notes = await db.query('notes');
    for (final row in notes) {
      final id = row['id']! as String;
      final recordId = SyncRecordTypes.recordIdFor(SyncRecordTypes.note, id);
      records[recordId] = SyncPlainRecord(
        recordId: recordId,
        recordType: SyncRecordTypes.note,
        entityId: id,
        fields: Map<String, Object?>.from(row),
      );
    }

    final favorites = await db.query('prayer_favorites');
    for (final row in favorites) {
      final articleId = row['article_id']! as String;
      final recordId = SyncRecordTypes.recordIdFor(
        SyncRecordTypes.favorite,
        articleId,
      );
      records[recordId] = SyncPlainRecord(
        recordId: recordId,
        recordType: SyncRecordTypes.favorite,
        entityId: articleId,
        fields: <String, Object?>{
          'article_id': articleId,
          'created_at': row['created_at'],
          'deleted_at': null,
        },
      );
    }

    final history = await db.query('prayer_history');
    for (final row in history) {
      final articleId = row['article_id']! as String;
      final recordId = SyncRecordTypes.recordIdFor(
        SyncRecordTypes.history,
        articleId,
      );
      records[recordId] = SyncPlainRecord(
        recordId: recordId,
        recordType: SyncRecordTypes.history,
        entityId: articleId,
        fields: <String, Object?>{
          'article_id': articleId,
          'last_read_at': row['last_read_at'],
          'read_count': row['read_count'],
          'deleted_at': null,
        },
      );
    }

    final personalPrayers = await db.query('prayer_personal_articles');
    for (final row in personalPrayers) {
      final id = row['id']! as String;
      final recordId = SyncRecordTypes.recordIdFor(
        SyncRecordTypes.prayer,
        id,
      );
      records[recordId] = SyncPlainRecord(
        recordId: recordId,
        recordType: SyncRecordTypes.prayer,
        entityId: id,
        fields: Map<String, Object?>.from(row),
      );
    }

    records[SyncRecordTypes.settingsRecordId] = SyncPlainRecord(
      recordId: SyncRecordTypes.settingsRecordId,
      recordType: SyncRecordTypes.settings,
      entityId: SyncRecordTypes.settingsEntityId,
      fields: await _settings.readSettings(),
    );

    return records;
  }

  /// Ghi bản ghi đã hợp nhất vào bảng dữ liệu ứng dụng.
  Future<void> applyFields(
    SyncPlainRecord record,
    Map<String, Object?> fields,
  ) async {
    final db = await _database.database;
    switch (record.recordType) {
      case SyncRecordTypes.event:
        final source = fields['source'] == 'personal' ? 'personal' : 'calendar';
        final target =
            source == 'personal' ? 'personal_events' : 'calendar_events';
        final other =
            source == 'personal' ? 'calendar_events' : 'personal_events';
        final row = Map<String, Object?>.from(fields)..remove('source');
        await db.transaction((txn) async {
          await txn.insert(
            target,
            row,
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
          await txn.delete(
            other,
            where: 'id = ?',
            whereArgs: <Object?>[record.entityId],
          );
        });
        break;
      case SyncRecordTypes.reminder:
        if (fields['deleted_at'] != null) {
          await db.delete(
            'reminders',
            where: 'event_id = ?',
            whereArgs: <Object?>[record.entityId],
          );
        } else {
          final eventId = (fields['event_id'] as String?) ?? record.entityId;
          await db.insert(
              'reminders',
              <String, Object?>{
                'id': (fields['id'] as String?) ?? 'reminder_$eventId',
                'event_id': eventId,
                'event_source':
                    (fields['event_source'] as String?) ?? 'calendar',
                'minutes_before': fields['minutes_before'] ?? 0,
                'scheduled_at': fields['scheduled_at'],
                'notification_id': fields['notification_id'],
                'is_enabled': fields['is_enabled'] ?? 1,
                'created_at': fields['created_at'] ?? 0,
              },
              conflictAlgorithm: ConflictAlgorithm.replace);
        }
        break;
      case SyncRecordTypes.note:
        await db.insert(
          'notes',
          Map<String, Object?>.from(fields),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        break;
      case SyncRecordTypes.favorite:
        if (fields['deleted_at'] != null) {
          await db.delete(
            'prayer_favorites',
            where: 'article_id = ?',
            whereArgs: <Object?>[record.entityId],
          );
        } else {
          await db.insert(
              'prayer_favorites',
              <String, Object?>{
                'article_id': record.entityId,
                'created_at': fields['created_at'] ?? 0,
              },
              conflictAlgorithm: ConflictAlgorithm.replace);
        }
        break;
      case SyncRecordTypes.history:
        if (fields['deleted_at'] != null) {
          await db.delete(
            'prayer_history',
            where: 'article_id = ?',
            whereArgs: <Object?>[record.entityId],
          );
        } else {
          await db.insert(
              'prayer_history',
              <String, Object?>{
                'article_id': record.entityId,
                'last_read_at': fields['last_read_at'] ?? 0,
                'read_count': fields['read_count'] ?? 1,
              },
              conflictAlgorithm: ConflictAlgorithm.replace);
        }
        break;
      case SyncRecordTypes.prayer:
        await db.insert(
          'prayer_personal_articles',
          _prayerPersonalRow(record.entityId, fields),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        break;
      case SyncRecordTypes.settings:
        await _settings.writeSettings(fields);
        break;
      default:
        break;
    }
  }

  /// Chuyển bản ghi đã hợp nhất thành dòng `prayer_personal_articles`.
  ///
  /// Giữ `deleted_at` để xóa mềm vẫn lan tombstone; thiếu trường bắt buộc thì
  /// dùng giá trị an toàn để không làm hỏng bảng local.
  Map<String, Object?> _prayerPersonalRow(
    String articleId,
    Map<String, Object?> fields,
  ) {
    final updatedAtRaw = fields['updated_at'];
    final updatedAt = updatedAtRaw is num ? updatedAtRaw.toInt() : 0;
    final createdAtRaw = fields['created_at'];
    final createdAt = createdAtRaw is num ? createdAtRaw.toInt() : updatedAt;
    final deletedAtRaw = fields['deleted_at'];
    return <String, Object?>{
      'id': articleId,
      'based_on_id': _optionalString(fields['based_on_id']),
      'title': _stringField(fields['title']),
      'category': _stringField(fields['category']),
      'occasion': _stringField(fields['occasion']),
      'tradition': _stringField(fields['tradition']),
      'intro': _stringField(fields['intro']),
      'offering_guide': _stringField(fields['offering_guide']),
      'prayer_text': _stringField(fields['prayer_text']),
      'explanation': _stringField(fields['explanation']),
      'source_refs_json': fields['source_refs_json'] is String
          ? fields['source_refs_json']
          : '[]',
      'editorial_status': _stringField(fields['editorial_status']),
      'license_status': _stringField(fields['license_status']),
      'version': _stringField(fields['version'], fallback: '1.0'),
      'created_at': createdAt,
      'updated_at': updatedAt,
      'deleted_at': deletedAtRaw is num ? deletedAtRaw.toInt() : null,
    };
  }

  String _stringField(Object? value, {String fallback = ''}) =>
      value is String ? value : fallback;

  String? _optionalString(Object? value) => value is String ? value : null;

  Future<Map<String, FirebaseSyncRow>> readSyncRows(String vaultId) async {
    final db = await _database.database;
    final rows = await db.query(
      'firebase_sync_records',
      where: 'vault_id = ?',
      whereArgs: <Object?>[vaultId],
    );
    final result = <String, FirebaseSyncRow>{};
    for (final row in rows) {
      final parsed = FirebaseSyncRow.fromDbMap(row);
      result[parsed.recordId] = parsed;
    }
    return result;
  }

  Future<void> writeSyncRow(String vaultId, FirebaseSyncRow row) async {
    final db = await _database.database;
    final values = <String, Object?>{...row.toDbMap(), 'vault_id': vaultId};
    await db.insert(
      'firebase_sync_records',
      values,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteSyncRow(String vaultId, String recordId) async {
    final db = await _database.database;
    await db.delete(
      'firebase_sync_records',
      where: 'vault_id = ? AND record_id = ?',
      whereArgs: <Object?>[vaultId, recordId],
    );
  }

  Future<void> clearSyncRows() async {
    final db = await _database.database;
    await db.delete('firebase_sync_records');
  }

  /// Gán bản ghi đồng bộ cũ (chưa có `vault_id`) vào vault hiện tại.
  Future<void> adoptLegacyVaultScope(String vaultId) async {
    if (vaultId.isEmpty) return;
    final db = await _database.database;
    await db.update(
      'firebase_sync_records',
      <String, Object?>{'vault_id': vaultId},
      where: "vault_id = ''",
    );
    await db.update(
      'firebase_sync_history',
      <String, Object?>{'vault_id': vaultId},
      where: "vault_id = ''",
    );
    await db.update(
      'conflict_records',
      <String, Object?>{'vault_id': vaultId},
      where: "vault_id = '' AND entity_type = ?",
      whereArgs: <Object?>[_conflictEntityType],
    );
  }

  Future<void> deleteVaultLocalData(String vaultId) async {
    final db = await _database.database;
    await db.delete(
      'firebase_sync_records',
      where: 'vault_id = ?',
      whereArgs: <Object?>[vaultId],
    );
    await db.delete(
      'firebase_sync_history',
      where: 'vault_id = ?',
      whereArgs: <Object?>[vaultId],
    );
    await db.delete(
      'conflict_records',
      where: 'vault_id = ? AND entity_type = ?',
      whereArgs: <Object?>[vaultId, _conflictEntityType],
    );
    await db.delete(
      'sync_metadata',
      where: 'key = ?',
      whereArgs: <Object?>['$syncCheckpointMetaPrefix$vaultId'],
    );
  }

  Future<void> deleteSyncCheckpoint(String vaultId) => deleteMeta(
        '$syncCheckpointMetaPrefix$vaultId',
      );

  Future<void> clearSyncCheckpoints() async {
    final db = await _database.database;
    await db.delete(
      'sync_metadata',
      where: 'key LIKE ?',
      whereArgs: <Object?>['$syncCheckpointMetaPrefix%'],
    );
  }

  /// Xóa dữ liệu đồng bộ cục bộ khi xóa tài khoản (giữ dữ liệu ứng dụng).
  Future<void> clearLocalSyncData() async {
    final db = await _database.database;
    await db.delete('firebase_sync_records');
    await db.delete('firebase_sync_history');
    await db.delete(
      'conflict_records',
      where: 'entity_type = ?',
      whereArgs: <Object?>[_conflictEntityType],
    );
    await deleteMeta(activityMetaKey);
    await deleteMeta(rejectionsMetaKey);
    await clearSyncCheckpoints();
  }

  Future<SyncHistoryEntry> addHistory({
    required String vaultId,
    required String recordId,
    required String recordType,
    required String entityId,
    required int revision,
    required String deviceId,
    required String source,
    required Map<String, Object?> fields,
    required int savedAt,
  }) async {
    final db = await _database.database;
    final entry = SyncHistoryEntry(
      id: _nextId('hist'),
      recordId: recordId,
      recordType: recordType,
      entityId: entityId,
      revision: revision,
      deviceId: deviceId,
      source: source,
      fields: fields,
      savedAt: savedAt,
    );
    final values = <String, Object?>{
      ...entry.toDbMap(),
      'vault_id': vaultId,
    };
    await db.insert(
      'firebase_sync_history',
      values,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    await _pruneHistory(db, vaultId, recordId);
    return entry;
  }

  Future<void> _pruneHistory(
    Database db,
    String vaultId,
    String recordId,
  ) async {
    final rows = await db.query(
      'firebase_sync_history',
      columns: <String>['id'],
      where: 'vault_id = ? AND record_id = ?',
      whereArgs: <Object?>[vaultId, recordId],
      orderBy: 'saved_at DESC, id DESC',
      limit: 200,
    );
    if (rows.length <= historyLimitPerRecord) return;
    final stale = rows
        .skip(historyLimitPerRecord)
        .map((row) => row['id'] as String)
        .toList(growable: false);
    for (final id in stale) {
      await db.delete(
        'firebase_sync_history',
        where: 'id = ?',
        whereArgs: <Object?>[id],
      );
    }
  }

  Future<List<SyncHistoryEntry>> historyFor(
    String vaultId,
    String recordId,
  ) async {
    final db = await _database.database;
    final rows = await db.query(
      'firebase_sync_history',
      where: 'vault_id = ? AND record_id = ?',
      whereArgs: <Object?>[vaultId, recordId],
      orderBy: 'saved_at DESC, id DESC',
      limit: historyLimitPerRecord,
    );
    return rows.map(SyncHistoryEntry.fromDbMap).toList(growable: false);
  }

  Future<List<SyncHistoryEntry>> recentHistory(
    String vaultId, {
    int limit = 40,
  }) async {
    final db = await _database.database;
    final rows = await db.query(
      'firebase_sync_history',
      where: 'vault_id = ?',
      whereArgs: <Object?>[vaultId],
      orderBy: 'saved_at DESC, id DESC',
      limit: limit,
    );
    return rows.map(SyncHistoryEntry.fromDbMap).toList(growable: false);
  }

  Future<SyncHistoryEntry?> historyEntry(String id) async {
    final db = await _database.database;
    final rows = await db.query(
      'firebase_sync_history',
      where: 'id = ?',
      whereArgs: <Object?>[id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return SyncHistoryEntry.fromDbMap(rows.first);
  }

  Future<void> recordConflict({
    required String vaultId,
    required String recordId,
    required Map<String, Object?> localFields,
    required int localRevision,
    required Map<String, Object?> remoteFields,
    required int remoteRevision,
    required String remoteDeviceId,
    required List<String> conflictingFields,
    required String resolution,
    required int createdAt,
  }) async {
    final db = await _database.database;
    await db.insert(
        'conflict_records',
        <String, Object?>{
          'id': _nextId('firebase_conflict'),
          'vault_id': vaultId,
          'entity_type': _conflictEntityType,
          'entity_id': recordId,
          'local_json': jsonEncode(<String, Object?>{
            'fields': localFields,
            'revision': localRevision,
            'conflictingFields': conflictingFields,
          }),
          'remote_json': jsonEncode(<String, Object?>{
            'fields': remoteFields,
            'revision': remoteRevision,
            'deviceId': remoteDeviceId,
          }),
          'resolution': resolution,
          'created_at': createdAt,
        },
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<SyncConflictEntry>> conflicts(
    String vaultId, {
    int limit = 40,
  }) async {
    final db = await _database.database;
    final rows = await db.query(
      'conflict_records',
      where: 'vault_id = ? AND entity_type = ?',
      whereArgs: <Object?>[vaultId, _conflictEntityType],
      orderBy: 'created_at DESC, id DESC',
      limit: limit,
    );
    final entries = <SyncConflictEntry>[];
    for (final row in rows) {
      final entry = _parseConflict(row);
      if (entry != null) entries.add(entry);
    }
    return entries;
  }

  Future<int> countConflicts(String vaultId) async {
    final db = await _database.database;
    final rows = await db.rawQuery(
      'SELECT COUNT(*) AS total FROM conflict_records '
      'WHERE vault_id = ? AND entity_type = ?',
      <Object?>[vaultId, _conflictEntityType],
    );
    final total = rows.isEmpty ? null : rows.first['total'];
    return total is num ? total.toInt() : 0;
  }

  SyncConflictEntry? _parseConflict(Map<String, Object?> row) {
    final localRaw = _decodeJsonObject(row['local_json']);
    final remoteRaw = _decodeJsonObject(row['remote_json']);
    if (localRaw == null || remoteRaw == null) return null;
    final localFields = localRaw['fields'];
    final remoteFields = remoteRaw['fields'];
    if (localFields is! Map<Object?, Object?> ||
        remoteFields is! Map<Object?, Object?>) {
      return null;
    }
    return SyncConflictEntry(
      id: row['id']! as String,
      recordId: (row['entity_id'] ?? '') as String,
      localFields: localFields.map(
        (key, value) => MapEntry(key.toString(), value),
      ),
      localRevision: ((localRaw['revision'] as num?) ?? 0).toInt(),
      remoteFields: remoteFields.map(
        (key, value) => MapEntry(key.toString(), value),
      ),
      remoteRevision: ((remoteRaw['revision'] as num?) ?? 0).toInt(),
      remoteDeviceId: (remoteRaw['deviceId'] ?? '') as String,
      conflictingFields: (localRaw['conflictingFields'] is List
          ? (localRaw['conflictingFields']! as List)
              .map((value) => value.toString())
              .toList(growable: false)
          : const <String>[]),
      resolution: (row['resolution'] ?? '') as String,
      createdAt: ((row['created_at'] as num?) ?? 0).toInt(),
    );
  }

  Map<String, Object?>? _decodeJsonObject(Object? raw) {
    if (raw is! String || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<Object?, Object?>) {
        return decoded.map((key, value) => MapEntry(key.toString(), value));
      }
    } catch (_) {
      // Bỏ qua bản ghi xung đột hỏng.
    }
    return null;
  }

  Future<List<SyncActivityEntry>> recentActivity({
    int limit = activityLimit,
  }) async {
    final raw = await readMeta(activityMetaKey);
    if (raw == null || raw.isEmpty) return const <SyncActivityEntry>[];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const <SyncActivityEntry>[];
      final entries = <SyncActivityEntry>[];
      for (final item in decoded) {
        final entry = SyncActivityEntry.fromJson(item);
        if (entry != null) entries.add(entry);
      }
      entries.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      return entries.take(limit).toList(growable: false);
    } catch (_) {
      return const <SyncActivityEntry>[];
    }
  }

  Future<void> addActivity(
    SyncActivityEntry entry, {
    int limit = activityLimit,
  }) async {
    final existing = await recentActivity(limit: limit);
    final next = <SyncActivityEntry>[entry, ...existing];
    if (next.length > limit) next.removeRange(limit, next.length);
    await writeMeta(
      activityMetaKey,
      jsonEncode(next.map((item) => item.toJson()).toList(growable: false)),
    );
  }

  Future<List<SyncRejectedRecord>> recentRejections({
    int limit = rejectionLimit,
  }) async {
    final raw = await readMeta(rejectionsMetaKey);
    if (raw == null || raw.isEmpty) return const <SyncRejectedRecord>[];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const <SyncRejectedRecord>[];
      final entries = <SyncRejectedRecord>[];
      for (final item in decoded) {
        final entry = SyncRejectedRecord.fromJson(item);
        if (entry != null) entries.add(entry);
      }
      entries.sort((a, b) => b.detectedAt.compareTo(a.detectedAt));
      return entries.take(limit).toList(growable: false);
    } catch (_) {
      return const <SyncRejectedRecord>[];
    }
  }

  Future<void> addRejection(
    SyncRejectedRecord entry, {
    int limit = rejectionLimit,
  }) async {
    final existing = await recentRejections(limit: limit);
    bool sameIssue(SyncRejectedRecord other) {
      return other.recordId == entry.recordId &&
          other.reason == entry.reason &&
          other.remoteRevision == entry.remoteRevision &&
          other.remoteUpdatedAt == entry.remoteUpdatedAt &&
          other.remoteDeletedAt == entry.remoteDeletedAt &&
          other.knownRevision == entry.knownRevision &&
          other.knownUpdatedAt == entry.knownUpdatedAt &&
          other.knownDeletedAt == entry.knownDeletedAt;
    }

    final next = <SyncRejectedRecord>[
      entry,
      ...existing.where((item) => !sameIssue(item)),
    ];
    if (next.length > limit) next.removeRange(limit, next.length);
    await writeMeta(
      rejectionsMetaKey,
      jsonEncode(next.map((item) => item.toJson()).toList(growable: false)),
    );
  }

  Future<String?> readMeta(String key) async {
    final db = await _database.database;
    final rows = await db.query(
      'sync_metadata',
      columns: <String>['value'],
      where: 'key = ?',
      whereArgs: <Object?>[key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['value'] as String?;
  }

  Future<void> writeMeta(String key, String value) async {
    final db = await _database.database;
    await db.insert(
        'sync_metadata',
        <String, Object?>{
          'key': key,
          'value': value,
          'updated_at': DateTime.now().millisecondsSinceEpoch,
        },
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteMeta(String key) async {
    final db = await _database.database;
    await db.delete(
      'sync_metadata',
      where: 'key = ?',
      whereArgs: <Object?>[key],
    );
  }
}
