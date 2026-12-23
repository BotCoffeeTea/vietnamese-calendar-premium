import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:vietnamese_calendar_premium/core/database/app_database.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/solar_date.dart';
import 'package:vietnamese_calendar_premium/features/events/data/event_repository.dart';
import 'package:vietnamese_calendar_premium/features/events/domain/event_models.dart';
import 'package:vietnamese_calendar_premium/features/notes/data/notes_repository.dart';
import 'package:vietnamese_calendar_premium/features/notes/domain/note_item.dart';
import 'package:vietnamese_calendar_premium/features/settings/data/backup_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(sqfliteFfiInit);

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'theme_mode': 'light',
      'font_scale': 1.0,
      'weather_enabled': false,
    });
  });

  Future<({AppDatabase db, EventRepository events, BackupService backup})>
      setup() async {
    final db = AppDatabase(
      databasePath: ':memory:',
      databaseFactoryOverride: databaseFactoryFfi,
    );
    final events = EventRepository(db);
    final notes = NotesRepository(db);
    final backup = BackupService(db, events, notes);
    return (db: db, events: events, backup: backup);
  }

  test('xuất JSON, kiểm tra toàn vẹn và khôi phục', () async {
    final env = await setup();
    final now = DateTime.now();
    final event = AppEvent(
      id: 'backup-event',
      title: 'Sinh nhật mẹ',
      kind: EventKind.birthday,
      calendarType: CalendarType.solar,
      solarDate: SolarDate(year: 2024, month: 5, day: 12),
      repeatYearly: true,
      category: EventCategory.birthday,
      createdAt: now,
      updatedAt: now,
      source: EventSource.personal,
    );
    await env.events.save(event);

    final raw = await env.backup.exportPlainJson();
    final parsed = await env.backup.parseBackup(raw);
    expect(parsed.formatVersion, BackupService.formatVersion);
    expect(parsed.payload['events'], isA<List>());

    await env.backup.restorePayload(parsed.payload);
    final restored = await env.events.getAll();
    expect(restored.length, 1);
    expect(restored.first.title, 'Sinh nhật mẹ');
    expect(restored.first.source, EventSource.personal);

    final decoded = jsonDecode(raw) as Map<String, Object?>;
    final payload = Map<String, Object?>.from(decoded['payload']! as Map);
    (payload['events']! as List).clear();
    decoded['payload'] = payload;
    final tampered = jsonEncode(decoded);
    await expectLater(
      env.backup.parseBackup(tampered),
      throwsA(isA<BackupException>()),
    );

    await env.db.close();
  });

  test('từ chối định dạng sao lưu mới hơn', () async {
    final env = await setup();
    final raw = await env.backup.exportPlainJson();
    final decoded = jsonDecode(raw) as Map<String, Object?>;
    decoded['formatVersion'] = BackupService.formatVersion + 1;
    await expectLater(
      env.backup.parseBackup(jsonEncode(decoded)),
      throwsA(isA<BackupException>()),
    );
    await env.db.close();
  });

  test('sao lưu mã hóa và giải mã bằng mật khẩu', () async {
    final env = await setup();
    final raw = await env.backup.exportEncryptedJson(passphrase: 'matkhau123');
    expect(raw.contains('lichviet-premium-encrypted-backup'), isTrue);

    await expectLater(
      env.backup.parseBackup(raw),
      throwsA(isA<BackupException>()),
    );
    await expectLater(
      env.backup.parseBackup(raw, passphrase: 'saikhac123'),
      throwsA(isA<BackupException>()),
    );

    final parsed = await env.backup.parseBackup(raw, passphrase: 'matkhau123');
    expect(parsed.payload['events'], isA<List>());
    expect(parsed.payload['notes'], isA<List>());
    await env.db.close();
  });

  test('khôi phục sao lưu mã hóa trên DB trống như thiết bị mới', () async {
    final source = await setup();
    final now = DateTime.now();
    final event = AppEvent(
      id: 'restore-empty-db-event',
      title: 'Giỗ ông nội',
      kind: EventKind.deathAnniversary,
      calendarType: CalendarType.lunar,
      lunarDay: 15,
      lunarMonth: 1,
      lunarYear: 2024,
      repeatYearly: true,
      category: EventCategory.memorial,
      createdAt: now,
      updatedAt: now,
      source: EventSource.personal,
    );
    await source.events.save(event);
    final sourceNotes = NotesRepository(source.db);
    await sourceNotes.save(
      NoteItem(
        id: 'restore-empty-db-note',
        title: 'Ghi chú trước khi đổi máy',
        content: 'Nội dung cần khôi phục',
        createdAt: now,
        updatedAt: now,
      ),
    );

    final raw = await source.backup.exportEncryptedJson(
      passphrase: 'matkhau123',
    );
    await source.db.close();

    final fresh = await setup();
    final freshNotes = NotesRepository(fresh.db);
    expect(await fresh.events.getAll(), isEmpty);
    expect(await freshNotes.getAll(), isEmpty);

    final parsed = await fresh.backup.parseBackup(
      raw,
      passphrase: 'matkhau123',
    );
    expect(parsed.encrypted, isFalse);
    await fresh.backup.restorePayload(parsed.payload);

    final restoredEvents = await fresh.events.getAll();
    expect(restoredEvents, hasLength(1));
    expect(restoredEvents.first.id, 'restore-empty-db-event');
    expect(restoredEvents.first.title, 'Giỗ ông nội');
    expect(restoredEvents.first.source, EventSource.personal);
    final restoredNotes = await freshNotes.getAll();
    expect(restoredNotes, hasLength(1));
    expect(restoredNotes.first.title, 'Ghi chú trước khi đổi máy');
    expect(restoredNotes.first.content, 'Nội dung cần khôi phục');
    await fresh.db.close();
  });
}
