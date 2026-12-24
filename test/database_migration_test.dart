import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:vietnamese_calendar_premium/core/database/app_database.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/lunar_date.dart';
import 'package:vietnamese_calendar_premium/features/events/data/event_repository.dart';
import 'package:vietnamese_calendar_premium/features/events/domain/event_models.dart';
import 'package:vietnamese_calendar_premium/features/notes/data/notes_repository.dart';
import 'package:vietnamese_calendar_premium/features/notes/domain/note_item.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  group('AppDatabase', () {
    test('dùng chung một kết nối khi nhiều tác vụ mở đồng thời', () async {
      final appDb = AppDatabase(
        databasePath: ':memory:',
        databaseFactoryOverride: databaseFactoryFfi,
      );

      final databases = await Future.wait(
        List<Future<Database>>.generate(8, (_) => appDb.database),
      );

      expect(databases, hasLength(8));
      expect(
        databases.every((database) => identical(database, databases.first)),
        isTrue,
      );
      expect(await databases.first.query('schema_migrations'), hasLength(1));

      await appDb.close();
    });

    test('các lệnh close đồng thời chờ đóng xong và có thể mở lại', () async {
      final appDb = AppDatabase(
        databasePath: ':memory:',
        databaseFactoryOverride: databaseFactoryFfi,
      );

      final first = await appDb.database;
      await Future.wait(<Future<void>>[appDb.close(), appDb.close()]);

      final reopened = await appDb.database;
      expect(identical(reopened, first), isFalse);
      expect(await reopened.query('schema_migrations'), hasLength(1));

      await appDb.close();
    });

    test('tạo đủ bảng schema và ghi phiên bản migration', () async {
      final appDb = AppDatabase(
        databasePath: ':memory:',
        databaseFactoryOverride: databaseFactoryFfi,
      );
      final db = await appDb.database;
      final tables = await db.query(
        'sqlite_master',
        columns: <String>['name'],
        where: "type = 'table'",
      );
      final names = tables.map((row) => row['name']! as String).toSet();

      expect(
        names,
        containsAll(<String>[
          'schema_migrations',
          'calendar_metadata',
          'calendar_events',
          'personal_events',
          'reminders',
          'notes',
          'prayer_articles',
          'prayer_favorites',
          'prayer_history',
          'prayer_personal_articles',
          'weather_cache',
          'sync_devices',
          'sync_metadata',
          'conflict_records',
          'app_settings',
        ]),
      );
      final migrations = await db.query('schema_migrations');
      expect(migrations.length, 1);
      expect(migrations.first['version'], AppDatabase.schemaVersion);
      for (final table in const <String>[
        'firebase_sync_records',
        'firebase_sync_history',
        'conflict_records',
      ]) {
        final columns = await db.rawQuery('PRAGMA table_info($table)');
        expect(columns.map((row) => row['name']), contains('vault_id'));
      }
      await appDb.close();
    });

    test(
      'nâng cấp schema v3 lên v4 thêm vault_id và giữ dữ liệu sync cũ',
      () async {
        final appDb = AppDatabase(
          databasePath: ':memory:',
          databaseFactoryOverride: databaseFactoryFfi,
        );
        final db = await appDb.database;
        await db.execute('DROP TABLE firebase_sync_records');
        await db.execute('DROP TABLE firebase_sync_history');
        await db.execute('DROP TABLE conflict_records');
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
        await db.insert('firebase_sync_records', <String, Object?>{
          'record_id': 'event_1',
          'record_type': 'event',
          'entity_id': '1',
          'revision': 2,
          'device_id': 'device-1',
          'schema_version': 1,
          'crypto_version': 'aes-256-gcm-v1',
          'deleted_at': null,
          'updated_at': 1000,
          'base_json': '{}',
        });
        await db.insert('firebase_sync_history', <String, Object?>{
          'id': 'hist_1',
          'record_id': 'event_1',
          'record_type': 'event',
          'entity_id': '1',
          'revision': 1,
          'device_id': 'device-1',
          'source': 'local',
          'fields_json': '{}',
          'saved_at': 900,
        });
        await db.insert('conflict_records', <String, Object?>{
          'id': 'conflict_1',
          'entity_type': 'firebase_record',
          'entity_id': 'event_1',
          'local_json': '{}',
          'remote_json': '{}',
          'resolution': 'merged_local',
          'created_at': 950,
        });

        await AppDatabase.upgradeFirebaseSyncTablesForVaults(db);

        final records = await db.query('firebase_sync_records');
        expect(records.length, 1);
        expect(records.single['vault_id'], '');
        expect(records.single['record_id'], 'event_1');
        expect(records.single['revision'], 2);
        final history = await db.query('firebase_sync_history');
        expect(history.single['vault_id'], '');
        final conflicts = await db.query('conflict_records');
        expect(conflicts.single['vault_id'], '');
        await db.insert('firebase_sync_records', <String, Object?>{
          'vault_id': 'vault-2',
          'record_id': 'event_1',
          'record_type': 'event',
          'entity_id': '1',
          'revision': 1,
          'device_id': 'device-2',
          'schema_version': 1,
          'crypto_version': 'aes-256-gcm-v1',
          'deleted_at': null,
          'updated_at': 1100,
          'base_json': '{}',
        });
        final both = await db.query('firebase_sync_records');
        expect(both.length, 2);
        await appDb.close();
      },
    );

    test('lưu, đọc và xóa mềm sự kiện cá nhân', () async {
      final appDb = AppDatabase(
        databasePath: ':memory:',
        databaseFactoryOverride: databaseFactoryFfi,
      );
      final repository = EventRepository(appDb);
      final now = DateTime.now();
      final event = AppEvent(
        id: 'event-1',
        title: 'Giỗ bà nội',
        description: 'Gia đình sum họp',
        kind: EventKind.deathAnniversary,
        calendarType: CalendarType.lunar,
        lunarDay: 10,
        lunarMonth: 3,
        lunarYear: 2024,
        repeatYearly: true,
        category: EventCategory.memorial,
        reminderMinutesBefore: 1440,
        timeMinutes: 480,
        createdAt: now,
        updatedAt: now,
        source: EventSource.personal,
      );

      await repository.save(event);
      final active = await repository.getAll();
      expect(active.length, 1);
      expect(active.first.source, EventSource.personal);
      expect(active.first.title, 'Giỗ bà nội');
      expect(
        active.first.lunarDate,
        const LunarDate(day: 10, month: 3, year: 2024),
      );

      await repository.softDelete(event);
      expect((await repository.getAll()).isEmpty, isTrue);
      expect((await repository.getAll(includeDeleted: true)).length, 1);
      await appDb.close();
    });

    test('lưu và xóa mềm ghi chú', () async {
      final appDb = AppDatabase(
        databasePath: ':memory:',
        databaseFactoryOverride: databaseFactoryFfi,
      );
      final repository = NotesRepository(appDb);
      final now = DateTime.now();
      final note = NoteItem(
        id: 'note-1',
        title: 'Việc cần làm',
        content: 'Chuẩn bị lễ cúng rằm',
        createdAt: now,
        updatedAt: now,
      );
      await repository.save(note);
      final notes = await repository.getAll();
      expect(notes.length, 1);
      expect(notes.first.title, 'Việc cần làm');
      await repository.softDelete(note);
      expect((await repository.getAll()).isEmpty, isTrue);
      expect((await repository.getAll(includeDeleted: true)).length, 1);
      await appDb.close();
    });
  });
}
