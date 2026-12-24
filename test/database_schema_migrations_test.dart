import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:vietnamese_calendar_premium/core/database/app_database.dart';

Future<void> _createBaseSchema(
  Database db, {
  required bool vaultScopedSync,
}) async {
  await db.execute('''
    CREATE TABLE schema_migrations (
      version INTEGER PRIMARY KEY,
      applied_at INTEGER NOT NULL
    )
  ''');
  await db.execute('''
    CREATE TABLE calendar_metadata (
      key TEXT PRIMARY KEY,
      value TEXT NOT NULL,
      updated_at INTEGER NOT NULL
    )
  ''');
  await db.execute('''
    CREATE TABLE calendar_events (
      id TEXT PRIMARY KEY,
      title TEXT NOT NULL,
      description TEXT NOT NULL DEFAULT '',
      kind TEXT NOT NULL,
      calendar_type TEXT NOT NULL,
      solar_date TEXT,
      lunar_day INTEGER,
      lunar_month INTEGER,
      lunar_year INTEGER,
      lunar_leap INTEGER NOT NULL DEFAULT 0,
      repeat_yearly INTEGER NOT NULL DEFAULT 0,
      leap_policy TEXT NOT NULL DEFAULT 'regular',
      category TEXT NOT NULL DEFAULT 'other',
      reminder_minutes_before INTEGER NOT NULL DEFAULT 0,
      time_minutes INTEGER NOT NULL DEFAULT 480,
      created_at INTEGER NOT NULL,
      updated_at INTEGER NOT NULL,
      deleted_at INTEGER
    )
  ''');
  await db.execute('''
    CREATE TABLE personal_events (
      id TEXT PRIMARY KEY,
      title TEXT NOT NULL,
      description TEXT NOT NULL DEFAULT '',
      kind TEXT NOT NULL,
      calendar_type TEXT NOT NULL,
      solar_date TEXT,
      lunar_day INTEGER,
      lunar_month INTEGER,
      lunar_year INTEGER,
      lunar_leap INTEGER NOT NULL DEFAULT 0,
      repeat_yearly INTEGER NOT NULL DEFAULT 0,
      leap_policy TEXT NOT NULL DEFAULT 'regular',
      category TEXT NOT NULL DEFAULT 'other',
      reminder_minutes_before INTEGER NOT NULL DEFAULT 0,
      time_minutes INTEGER NOT NULL DEFAULT 480,
      created_at INTEGER NOT NULL,
      updated_at INTEGER NOT NULL,
      deleted_at INTEGER
    )
  ''');
  await db.execute('''
    CREATE TABLE reminders (
      id TEXT PRIMARY KEY,
      event_id TEXT NOT NULL,
      event_source TEXT NOT NULL,
      minutes_before INTEGER NOT NULL DEFAULT 0,
      scheduled_at INTEGER,
      notification_id INTEGER,
      is_enabled INTEGER NOT NULL DEFAULT 1,
      created_at INTEGER NOT NULL
    )
  ''');
  await db.execute('''
    CREATE TABLE notes (
      id TEXT PRIMARY KEY,
      title TEXT NOT NULL,
      content TEXT NOT NULL DEFAULT '',
      event_id TEXT,
      created_at INTEGER NOT NULL,
      updated_at INTEGER NOT NULL,
      deleted_at INTEGER
    )
  ''');
  await db.execute('''
    CREATE TABLE prayer_articles (
      id TEXT PRIMARY KEY,
      title TEXT NOT NULL,
      category TEXT NOT NULL,
      source TEXT,
      license TEXT,
      version INTEGER NOT NULL DEFAULT 1,
      updated_at INTEGER NOT NULL
    )
  ''');
  await db.execute('''
    CREATE TABLE prayer_favorites (
      article_id TEXT PRIMARY KEY,
      created_at INTEGER NOT NULL
    )
  ''');
  await db.execute('''
    CREATE TABLE prayer_history (
      article_id TEXT PRIMARY KEY,
      last_read_at INTEGER NOT NULL,
      read_count INTEGER NOT NULL DEFAULT 1
    )
  ''');
  await db.execute('''
    CREATE TABLE weather_cache (
      location_key TEXT PRIMARY KEY,
      latitude REAL NOT NULL,
      longitude REAL NOT NULL,
      payload TEXT NOT NULL,
      fetched_at INTEGER NOT NULL,
      expires_at INTEGER NOT NULL
    )
  ''');
  await db.execute('''
    CREATE TABLE sync_devices (
      device_id TEXT PRIMARY KEY,
      name TEXT NOT NULL,
      public_key TEXT,
      created_at INTEGER NOT NULL,
      last_seen_at INTEGER,
      revoked_at INTEGER
    )
  ''');
  await db.execute('''
    CREATE TABLE sync_metadata (
      key TEXT PRIMARY KEY,
      value TEXT NOT NULL,
      updated_at INTEGER NOT NULL
    )
  ''');
  if (vaultScopedSync) {
    await db.execute('''
      CREATE TABLE conflict_records (
        id TEXT PRIMARY KEY,
        vault_id TEXT NOT NULL DEFAULT '',
        entity_type TEXT NOT NULL,
        entity_id TEXT NOT NULL,
        local_json TEXT,
        remote_json TEXT,
        resolution TEXT,
        created_at INTEGER NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_conflict_records_vault '
      'ON conflict_records(vault_id, entity_type, created_at)',
    );
  } else {
    await db.execute('''
      CREATE TABLE conflict_records (
        id TEXT PRIMARY KEY,
        entity_type TEXT NOT NULL,
        entity_id TEXT NOT NULL,
        local_json TEXT,
        remote_json TEXT,
        resolution TEXT,
        created_at INTEGER NOT NULL
      )
    ''');
  }
  await db.execute('''
    CREATE TABLE app_settings (
      key TEXT PRIMARY KEY,
      value TEXT NOT NULL,
      updated_at INTEGER NOT NULL
    )
  ''');
  await db.execute(
    'CREATE INDEX idx_calendar_events_updated ON calendar_events(updated_at)',
  );
  await db.execute(
    'CREATE INDEX idx_calendar_events_deleted ON calendar_events(deleted_at)',
  );
  await db.execute(
    'CREATE INDEX idx_personal_events_updated ON personal_events(updated_at)',
  );
  await db.execute(
    'CREATE INDEX idx_personal_events_deleted ON personal_events(deleted_at)',
  );
  await db.execute('CREATE INDEX idx_reminders_event ON reminders(event_id)');
  await db.execute('CREATE INDEX idx_notes_event ON notes(event_id)');
  await db.execute('CREATE INDEX idx_notes_deleted ON notes(deleted_at)');
}

Future<void> _createOldFirebaseTables(Database db) async {
  await db.execute('''
    CREATE TABLE firebase_sync_records (
      record_id TEXT PRIMARY KEY,
      record_type TEXT NOT NULL,
      entity_id TEXT NOT NULL,
      revision INTEGER NOT NULL,
      device_id TEXT NOT NULL,
      schema_version INTEGER NOT NULL,
      crypto_version TEXT NOT NULL,
      deleted_at INTEGER,
      updated_at INTEGER NOT NULL,
      base_json TEXT NOT NULL
    )
  ''');
  await db.execute('''
    CREATE TABLE firebase_sync_history (
      id TEXT PRIMARY KEY,
      record_id TEXT NOT NULL,
      record_type TEXT NOT NULL,
      entity_id TEXT NOT NULL,
      revision INTEGER NOT NULL,
      device_id TEXT NOT NULL,
      source TEXT NOT NULL,
      fields_json TEXT NOT NULL,
      saved_at INTEGER NOT NULL
    )
  ''');
  await db.execute(
    'CREATE INDEX idx_firebase_sync_history_record '
    'ON firebase_sync_history(record_id, saved_at)',
  );
}

Future<void> _createVaultScopedFirebaseTables(Database db) async {
  await db.execute('''
    CREATE TABLE firebase_sync_records (
      vault_id TEXT NOT NULL DEFAULT '',
      record_id TEXT NOT NULL,
      record_type TEXT NOT NULL,
      entity_id TEXT NOT NULL,
      revision INTEGER NOT NULL,
      device_id TEXT NOT NULL,
      schema_version INTEGER NOT NULL,
      crypto_version TEXT NOT NULL,
      deleted_at INTEGER,
      updated_at INTEGER NOT NULL,
      base_json TEXT NOT NULL,
      PRIMARY KEY (vault_id, record_id)
    )
  ''');
  await db.execute('''
    CREATE TABLE firebase_sync_history (
      id TEXT PRIMARY KEY,
      vault_id TEXT NOT NULL DEFAULT '',
      record_id TEXT NOT NULL,
      record_type TEXT NOT NULL,
      entity_id TEXT NOT NULL,
      revision INTEGER NOT NULL,
      device_id TEXT NOT NULL,
      source TEXT NOT NULL,
      fields_json TEXT NOT NULL,
      saved_at INTEGER NOT NULL
    )
  ''');
  await db.execute(
    'CREATE INDEX idx_firebase_sync_history_record '
    'ON firebase_sync_history(record_id, saved_at)',
  );
  await db.execute(
    'CREATE INDEX idx_firebase_sync_history_vault '
    'ON firebase_sync_history(vault_id, record_id, saved_at)',
  );
}

Future<void> _createPersonalPrayerTable(Database db) async {
  await db.execute('''
    CREATE TABLE prayer_personal_articles (
      id TEXT PRIMARY KEY,
      based_on_id TEXT,
      title TEXT NOT NULL,
      category TEXT NOT NULL,
      occasion TEXT NOT NULL DEFAULT '',
      tradition TEXT NOT NULL DEFAULT '',
      intro TEXT NOT NULL DEFAULT '',
      offering_guide TEXT NOT NULL DEFAULT '',
      prayer_text TEXT NOT NULL,
      explanation TEXT NOT NULL DEFAULT '',
      source_refs_json TEXT NOT NULL DEFAULT '[]',
      editorial_status TEXT NOT NULL,
      license_status TEXT NOT NULL,
      version TEXT NOT NULL DEFAULT '1.0',
      created_at INTEGER NOT NULL,
      updated_at INTEGER NOT NULL,
      deleted_at INTEGER
    )
  ''');
  await db.execute(
    'CREATE INDEX idx_prayer_personal_updated '
    'ON prayer_personal_articles(updated_at)',
  );
}

Future<void> _recordMigration(Database db, int version) async {
  await db.insert(
    'schema_migrations',
    <String, Object?>{
      'version': version,
      'applied_at': 1000,
    },
  );
}

Future<void> _createLegacySchema(Database db, int version) async {
  await _createBaseSchema(db, vaultScopedSync: version >= 4);
  if (version >= 2 && version < 4) {
    await _createOldFirebaseTables(db);
  }
  if (version >= 4) {
    await _createVaultScopedFirebaseTables(db);
  }
  if (version >= 3) {
    await _createPersonalPrayerTable(db);
  }
  await _recordMigration(db, version);
}

Future<Database> _openLegacyDatabase(String path, int version) {
  return databaseFactoryFfi.openDatabase(
    path,
    options: OpenDatabaseOptions(
      version: version,
      onCreate: (db, _) => _createLegacySchema(db, version),
    ),
  );
}

Future<bool> _hasTable(Database db, String name) async {
  final rows = await db.query(
    'sqlite_master',
    columns: <String>['name'],
    where: "type = 'table' AND name = ?",
    whereArgs: <Object?>[name],
  );
  return rows.isNotEmpty;
}

Future<bool> _hasIndex(Database db, String name) async {
  final rows = await db.query(
    'sqlite_master',
    columns: <String>['name'],
    where: "type = 'index' AND name = ?",
    whereArgs: <Object?>[name],
  );
  return rows.isNotEmpty;
}

Future<Set<String>> _columns(Database db, String table) async {
  final rows = await db.rawQuery('PRAGMA table_info($table)');
  return rows.map((row) => row['name']! as String).toSet();
}

Map<String, Object?> _legacyEventRow(String id, String title) {
  return <String, Object?>{
    'id': id,
    'title': title,
    'description': 'Mô tả cũ',
    'kind': 'deathAnniversary',
    'calendar_type': 'lunar',
    'solar_date': null,
    'lunar_day': 10,
    'lunar_month': 3,
    'lunar_year': 2024,
    'lunar_leap': 0,
    'repeat_yearly': 1,
    'leap_policy': 'regular',
    'category': 'memorial',
    'reminder_minutes_before': 0,
    'time_minutes': 480,
    'created_at': 1000,
    'updated_at': 2000,
    'deleted_at': null,
  };
}

Map<String, Object?> _legacyNoteRow(String id, String title) {
  return <String, Object?>{
    'id': id,
    'title': title,
    'content': 'Nội dung cũ',
    'event_id': null,
    'created_at': 1000,
    'updated_at': 2000,
    'deleted_at': null,
  };
}

Map<String, Object?> _legacySyncRecordRow(String recordId) {
  return <String, Object?>{
    'record_id': recordId,
    'record_type': 'event',
    'entity_id': 'event-1',
    'revision': 2,
    'device_id': 'device-1',
    'schema_version': 1,
    'crypto_version': 'aes-256-gcm-v1',
    'deleted_at': null,
    'updated_at': 2000,
    'base_json': '{}',
  };
}

Map<String, Object?> _legacySyncHistoryRow(String id) {
  return <String, Object?>{
    'id': id,
    'record_id': 'event_1',
    'record_type': 'event',
    'entity_id': 'event-1',
    'revision': 1,
    'device_id': 'device-1',
    'source': 'local',
    'fields_json': '{}',
    'saved_at': 1500,
  };
}

Map<String, Object?> _legacyConflictRow(String id) {
  return <String, Object?>{
    'id': id,
    'entity_type': 'firebase_record',
    'entity_id': 'event_1',
    'local_json': '{}',
    'remote_json': '{}',
    'resolution': 'merged_local',
    'created_at': 1200,
  };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(sqfliteFfiInit);

  late Directory directory;

  setUp(() {
    directory = Directory.systemTemp.createTempSync('lichviet_migration_');
  });

  tearDown(() {
    try {
      directory.deleteSync(recursive: true);
    } catch (_) {
      // Không quan trọng trong test.
    }
  });

  test('nâng cấp v1 lên v5 giữ dữ liệu người dùng và tạo bảng mới', () async {
    final path = p.join(directory.path, 'legacy_v1.db');
    final legacy = await _openLegacyDatabase(path, 1);
    await legacy.insert(
      'calendar_events',
      _legacyEventRow('event-cu', 'Giỗ cũ'),
    );
    await legacy.insert('notes', _legacyNoteRow('note-cu', 'Ghi chú cũ'));
    await legacy.insert('conflict_records', _legacyConflictRow('conflict-1'));
    await legacy.insert('app_settings', <String, Object?>{
      'key': 'theme_mode',
      'value': 'dark',
      'updated_at': 1000,
    });
    await legacy.insert('sync_metadata', <String, Object?>{
      'key': 'checkpoint',
      'value': '{}',
      'updated_at': 1000,
    });
    await legacy.close();

    final appDb = AppDatabase(
      databasePath: path,
      databaseFactoryOverride: databaseFactoryFfi,
    );
    final db = await appDb.database;

    final versions = (await db.query(
      'schema_migrations',
      orderBy: 'version',
    ))
        .map((row) => row['version'])
        .toList();
    expect(versions, <Object?>[1, 2, 3, 4, 5]);

    final events = await db.query('calendar_events');
    expect(events.single['title'], 'Giỗ cũ');
    final notes = await db.query('notes');
    expect(notes.single['title'], 'Ghi chú cũ');
    expect(notes.single['pinned'], 0);
    expect(notes.single['label'], isNull);
    final conflicts = await db.query('conflict_records');
    expect(conflicts.single['id'], 'conflict-1');
    expect(conflicts.single['vault_id'], '');
    final settings = await db.query('app_settings');
    expect(settings.single['value'], 'dark');
    final metadata = await db.query('sync_metadata');
    expect(metadata.single['value'], '{}');

    expect(await _hasTable(db, 'firebase_sync_records'), isTrue);
    expect(await _hasTable(db, 'firebase_sync_history'), isTrue);
    expect(await _hasTable(db, 'prayer_personal_articles'), isTrue);
    expect(
      await _columns(db, 'firebase_sync_records'),
      contains('vault_id'),
    );
    expect(await _columns(db, 'firebase_sync_history'), contains('vault_id'));
    expect(await _columns(db, 'conflict_records'), contains('vault_id'));
    expect(
      await _columns(db, 'notes'),
      containsAll(<String>['pinned', 'label']),
    );
    expect(await _hasIndex(db, 'idx_conflict_records_vault'), isTrue);
    expect(await _hasIndex(db, 'idx_firebase_sync_history_vault'), isTrue);

    await appDb.close();
  });

  test(
    'nâng cấp v2 lên v5 giữ bản ghi sync cũ với vault_id rỗng',
    () async {
      final path = p.join(directory.path, 'legacy_v2.db');
      final legacy = await _openLegacyDatabase(path, 2);
      await legacy.insert('notes', _legacyNoteRow('note-v2', 'Ghi chú v2'));
      await legacy.insert(
        'firebase_sync_records',
        _legacySyncRecordRow('event_1'),
      );
      await legacy.insert(
        'firebase_sync_history',
        _legacySyncHistoryRow('hist_1'),
      );
      await legacy.insert(
        'conflict_records',
        _legacyConflictRow('conflict-v2'),
      );
      await legacy.close();

      final appDb = AppDatabase(
        databasePath: path,
        databaseFactoryOverride: databaseFactoryFfi,
      );
      final db = await appDb.database;

      final versions = (await db.query(
        'schema_migrations',
        orderBy: 'version',
      ))
          .map((row) => row['version'])
          .toList();
      expect(versions, <Object?>[2, 3, 4, 5]);

      final records = await db.query('firebase_sync_records');
      expect(records.single['record_id'], 'event_1');
      expect(records.single['vault_id'], '');
      final history = await db.query('firebase_sync_history');
      expect(history.single['id'], 'hist_1');
      expect(history.single['vault_id'], '');
      final conflicts = await db.query('conflict_records');
      expect(conflicts.single['id'], 'conflict-v2');
      expect(conflicts.single['vault_id'], '');
      final notes = await db.query('notes');
      expect(notes.single['title'], 'Ghi chú v2');
      expect(notes.single['pinned'], 0);
      expect(notes.single['label'], isNull);
      expect(await _hasTable(db, 'prayer_personal_articles'), isTrue);

      await db.insert('firebase_sync_records', <String, Object?>{
        'vault_id': 'vault-2',
        'record_id': 'event_1',
        'record_type': 'event',
        'entity_id': 'event-1',
        'revision': 1,
        'device_id': 'device-2',
        'schema_version': 1,
        'crypto_version': 'aes-256-gcm-v1',
        'deleted_at': null,
        'updated_at': 2100,
        'base_json': '{}',
      });
      final both = await db.query(
        'firebase_sync_records',
        where: 'record_id = ?',
        whereArgs: <Object?>['event_1'],
      );
      expect(both.length, 2);

      await appDb.close();
    },
  );

  test(
    'nâng cấp v3 lên v5 giữ bài văn khấn riêng và ghi chú cũ',
    () async {
      final path = p.join(directory.path, 'legacy_v3.db');
      final legacy = await _openLegacyDatabase(path, 3);
      await legacy.insert('prayer_personal_articles', <String, Object?>{
        'id': 'prayer-cu',
        'based_on_id': null,
        'title': 'Bài riêng cũ',
        'category': 'Gia tiên',
        'occasion': 'Ngày thường',
        'tradition': 'Việt Nam',
        'intro': '',
        'offering_guide': '',
        'prayer_text': 'Nam mô A Di Đà Phật',
        'explanation': '',
        'source_refs_json': '[]',
        'editorial_status': 'own',
        'license_status': 'ownContent',
        'version': '1.0',
        'created_at': 1000,
        'updated_at': 2000,
        'deleted_at': 500,
      });
      await legacy.insert('notes', _legacyNoteRow('note-v3', 'Ghi chú v3'));
      await legacy.insert(
        'conflict_records',
        _legacyConflictRow('conflict-v3'),
      );
      await legacy.insert(
        'firebase_sync_records',
        _legacySyncRecordRow('event_1'),
      );
      await legacy.close();

      final appDb = AppDatabase(
        databasePath: path,
        databaseFactoryOverride: databaseFactoryFfi,
      );
      final db = await appDb.database;

      final versions = (await db.query(
        'schema_migrations',
        orderBy: 'version',
      ))
          .map((row) => row['version'])
          .toList();
      expect(versions, <Object?>[3, 4, 5]);

      final prayers = await db.query('prayer_personal_articles');
      expect(prayers.length, 1);
      expect(prayers.single['title'], 'Bài riêng cũ');
      expect(prayers.single['prayer_text'], 'Nam mô A Di Đà Phật');
      expect(prayers.single['deleted_at'], 500);

      final notes = await db.query('notes');
      expect(notes.single['title'], 'Ghi chú v3');
      expect(notes.single['pinned'], 0);
      expect(notes.single['label'], isNull);

      final conflicts = await db.query('conflict_records');
      expect(conflicts.single['id'], 'conflict-v3');
      expect(conflicts.single['vault_id'], '');
      final records = await db.query('firebase_sync_records');
      expect(records.single['record_id'], 'event_1');
      expect(records.single['vault_id'], '');
      expect(await _columns(db, 'firebase_sync_records'), contains('vault_id'));
      expect(
        await _columns(db, 'firebase_sync_history'),
        contains('vault_id'),
      );
      expect(await _columns(db, 'conflict_records'), contains('vault_id'));

      await appDb.close();
    },
  );

  test(
    'nâng cấp v4 lên v5 giữ dữ liệu theo vault và thêm ghim/nhãn',
    () async {
      final path = p.join(directory.path, 'legacy_v4.db');
      final legacy = await _openLegacyDatabase(path, 4);
      await legacy.insert('notes', _legacyNoteRow('note-v4', 'Ghi chú v4'));
      await legacy.insert('firebase_sync_records', <String, Object?>{
        'vault_id': 'vault-old',
        'record_id': 'event_1',
        'record_type': 'event',
        'entity_id': 'event-1',
        'revision': 3,
        'device_id': 'device-1',
        'schema_version': 1,
        'crypto_version': 'aes-256-gcm-v1',
        'deleted_at': null,
        'updated_at': 3000,
        'base_json': '{}',
      });
      await legacy.insert('firebase_sync_history', <String, Object?>{
        'id': 'hist-v4',
        'vault_id': 'vault-old',
        'record_id': 'event_1',
        'record_type': 'event',
        'entity_id': 'event-1',
        'revision': 2,
        'device_id': 'device-1',
        'source': 'local',
        'fields_json': '{}',
        'saved_at': 2500,
      });
      await legacy.insert('conflict_records', <String, Object?>{
        'id': 'conflict-v4',
        'vault_id': 'vault-old',
        'entity_type': 'firebase_record',
        'entity_id': 'event_1',
        'local_json': '{}',
        'remote_json': '{}',
        'resolution': 'merged_local',
        'created_at': 2600,
      });
      await legacy.close();

      final appDb = AppDatabase(
        databasePath: path,
        databaseFactoryOverride: databaseFactoryFfi,
      );
      final db = await appDb.database;

      final versions = (await db.query(
        'schema_migrations',
        orderBy: 'version',
      ))
          .map((row) => row['version'])
          .toList();
      expect(versions, <Object?>[4, 5]);

      final notes = await db.query('notes');
      expect(notes.single['title'], 'Ghi chú v4');
      expect(notes.single['pinned'], 0);
      expect(notes.single['label'], isNull);
      final records = await db.query('firebase_sync_records');
      expect(records.single['vault_id'], 'vault-old');
      expect(records.single['revision'], 3);
      final history = await db.query('firebase_sync_history');
      expect(history.single['vault_id'], 'vault-old');
      final conflicts = await db.query('conflict_records');
      expect(conflicts.single['vault_id'], 'vault-old');

      await appDb.close();
    },
  );

  test('migration v5 chạy lại không làm mất trạng thái ghim/nhãn', () async {
    final appDb = AppDatabase(
      databasePath: ':memory:',
      databaseFactoryOverride: databaseFactoryFfi,
    );
    final db = await appDb.database;
    await db.insert('notes', <String, Object?>{
      'id': 'note-moi',
      'title': 'Ghi chú mới',
      'content': 'Nội dung',
      'event_id': null,
      'pinned': 1,
      'label': 'important',
      'created_at': 1000,
      'updated_at': 2000,
      'deleted_at': null,
    });

    await AppDatabase.migrateTo(db, 5);
    await AppDatabase.migrateTo(db, 5);

    final notes = await db.query('notes');
    expect(notes.single['title'], 'Ghi chú mới');
    expect(notes.single['pinned'], 1);
    expect(notes.single['label'], 'important');
    final migrations = await db.query(
      'schema_migrations',
      where: 'version = ?',
      whereArgs: <Object?>[5],
    );
    expect(migrations.length, 1);

    await appDb.close();
  });
}
