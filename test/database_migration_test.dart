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
      await appDb.close();
    });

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
