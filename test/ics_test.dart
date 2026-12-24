import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:vietnamese_calendar_premium/core/database/app_database.dart';
import 'package:vietnamese_calendar_premium/core/providers.dart';
import 'package:vietnamese_calendar_premium/core/theme/app_theme.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/solar_date.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/vietnam_calendar_engine.dart';
import 'package:vietnamese_calendar_premium/features/events/data/event_repository.dart';
import 'package:vietnamese_calendar_premium/features/events/data/ics_service.dart';
import 'package:vietnamese_calendar_premium/features/events/domain/event_models.dart';
import 'package:vietnamese_calendar_premium/features/settings/presentation/backup_screen.dart';

class _EmptyEventRepository extends EventRepository {
  _EmptyEventRepository() : super(AppDatabase.instance);

  @override
  Future<List<AppEvent>> getAll({bool includeDeleted = false}) async =>
      const <AppEvent>[];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(sqfliteFfiInit);

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'theme_mode': 'light',
      'font_scale': 1.0,
      'weather_enabled': false,
      'notifications_enabled': false,
    });
  });

  Future<({AppDatabase db, EventRepository events, IcsService ics})>
  setup() async {
    final db = AppDatabase(
      databasePath: ':memory:',
      databaseFactoryOverride: databaseFactoryFfi,
    );
    final events = EventRepository(db);
    return (db: db, events: events, ics: IcsService(events));
  }

  AppEvent event({
    required String id,
    required String title,
    SolarDate? solarDate,
    EventKind kind = EventKind.other,
    EventCategory category = EventCategory.other,
    bool repeatYearly = false,
    int reminderMinutesBefore = 0,
    int timeMinutes = 480,
    String description = '',
    EventSource source = EventSource.personal,
  }) {
    final now = DateTime(2024, 1, 1, 10);
    return AppEvent(
      id: id,
      title: title,
      description: description,
      kind: kind,
      calendarType: CalendarType.solar,
      solarDate: solarDate,
      repeatYearly: repeatYearly,
      category: category,
      reminderMinutesBefore: reminderMinutesBefore,
      timeMinutes: timeMinutes,
      createdAt: now,
      updatedAt: now,
      source: source,
    );
  }

  test('xuất .ics có UID, DTSTART/DTEND, RRULE năm nhuận và VALARM', () async {
    final env = await setup();
    addTearDown(env.db.close);
    await env.events.save(
      event(
        id: 'evt-1',
        title: 'Sinh nhật, mẹ',
        description: 'Dòng 1\nDòng 2',
        solarDate: SolarDate(year: 2024, month: 2, day: 29),
        kind: EventKind.birthday,
        category: EventCategory.birthday,
        repeatYearly: true,
        reminderMinutesBefore: 15,
        timeMinutes: 8 * 60,
      ),
    );

    final ics = await env.ics.exportIcs();
    expect(ics, contains('BEGIN:VCALENDAR'));
    expect(ics, contains('END:VCALENDAR'));
    expect(ics, contains('BEGIN:VEVENT'));
    expect(ics, contains('UID:evt-1'));
    expect(ics, contains('DTSTART:20240229T080000'));
    expect(ics, contains('DTEND:20240229T090000'));
    expect(ics, contains('RRULE:FREQ=YEARLY;BYMONTH=2;BYMONTHDAY=29'));
    expect(ics, contains('BEGIN:VALARM'));
    expect(ics, contains('TRIGGER:-PT15M'));
    expect(ics, contains('SUMMARY:Sinh nhật\\, mẹ'));
    expect(ics, contains('DESCRIPTION:Dòng 1\\nDòng 2'));
  });

  test('nhập .ics tạo sự kiện mới với ngày giờ, lặp năm và nhắc', () async {
    final env = await setup();
    addTearDown(env.db.close);
    const raw =
        'BEGIN:VCALENDAR\r\n'
        'VERSION:2.0\r\n'
        'BEGIN:VEVENT\r\n'
        'UID:imported-1\r\n'
        'DTSTART:20250315T093000\r\n'
        'DTEND:20250315T103000\r\n'
        'SUMMARY:Giỗ bà nội\r\n'
        'DESCRIPTION:Ghi chú gia đình\r\n'
        'RRULE:FREQ=YEARLY\r\n'
        'BEGIN:VALARM\r\n'
        'ACTION:DISPLAY\r\n'
        'TRIGGER:-PT60M\r\n'
        'END:VALARM\r\n'
        'END:VEVENT\r\n'
        'END:VCALENDAR\r\n';

    final result = await env.ics.importIcs(raw);
    expect(result.added, 1);
    expect(result.skipped, 0);
    expect(result.errors, 0);
    final events = await env.events.getAll();
    expect(events, hasLength(1));
    final imported = events.first;
    expect(imported.id, 'imported-1');
    expect(imported.title, 'Giỗ bà nội');
    expect(imported.description, 'Ghi chú gia đình');
    expect(imported.solarDate, SolarDate(year: 2025, month: 3, day: 15));
    expect(imported.timeMinutes, 9 * 60 + 30);
    expect(imported.repeatYearly, isTrue);
    expect(imported.reminderMinutesBefore, 60);
    expect(imported.calendarType, CalendarType.solar);
  });

  test(
    'xuất rồi nhập lại giữ sự kiện âm lịch, nhuận và chính sách lặp',
    () async {
      final source = await setup();
      addTearDown(source.db.close);
      final now = DateTime(2024, 1, 1, 10);
      final lunarEvent = AppEvent(
        id: 'lunar-1',
        title: 'Giỗ cụ nội',
        kind: EventKind.deathAnniversary,
        calendarType: CalendarType.lunar,
        lunarDay: 15,
        lunarMonth: 1,
        lunarYear: 2024,
        repeatYearly: true,
        leapPolicy: LeapPolicy.both,
        category: EventCategory.memorial,
        reminderMinutesBefore: 1440,
        timeMinutes: 6 * 60,
        createdAt: now,
        updatedAt: now,
        source: EventSource.personal,
      );
      await source.events.save(lunarEvent);
      final ics = await source.ics.exportIcs();
      expect(ics, contains('X-LICHVIET-CALENDAR-TYPE:lunar'));
      expect(ics, contains('X-LICHVIET-LUNAR-DAY:15'));
      expect(ics, contains('X-LICHVIET-LEAP-POLICY:both'));
      expect(ics, contains('RRULE:FREQ=YEARLY'));
      await source.db.close();

      final target = await setup();
      addTearDown(target.db.close);
      expect(await target.events.getAll(), isEmpty);
      final result = await target.ics.importIcs(ics);
      expect(result.added, 1);
      expect(result.skipped, 0);
      expect(result.errors, 0);
      final restored = (await target.events.getAll()).single;
      expect(restored.id, 'lunar-1');
      expect(restored.calendarType, CalendarType.lunar);
      expect(restored.lunarDay, 15);
      expect(restored.lunarMonth, 1);
      expect(restored.lunarYear, 2024);
      expect(restored.leapPolicy, LeapPolicy.both);
      expect(restored.repeatYearly, isTrue);
      expect(restored.reminderMinutesBefore, 1440);
      expect(
        restored.solarDate,
        VietnamCalendarEngine.lunarToSolar(lunarEvent.lunarDate!),
      );
    },
  );

  test(
    'nhập bỏ qua trùng theo UID hoặc tiêu đề + ngày và không ghi đè',
    () async {
      final env = await setup();
      addTearDown(env.db.close);
      final existing = event(
        id: 'existing-1',
        title: 'Tiệc gia đình',
        solarDate: SolarDate(year: 2024, month: 6, day: 10),
      );
      await env.events.save(existing);

      const raw =
          'BEGIN:VCALENDAR\r\n'
          'BEGIN:VEVENT\r\n'
          'UID:existing-1\r\n'
          'DTSTART:20240611T080000\r\n'
          'SUMMARY:Tên khác\r\n'
          'END:VEVENT\r\n'
          'BEGIN:VEVENT\r\n'
          'UID:other-1\r\n'
          'DTSTART:20240610T080000\r\n'
          'SUMMARY:Tiệc gia đình\r\n'
          'END:VEVENT\r\n'
          'BEGIN:VEVENT\r\n'
          'UID:new-1\r\n'
          'DTSTART:20240611T080000\r\n'
          'SUMMARY:Tiệc gia đình\r\n'
          'END:VEVENT\r\n'
          'BEGIN:VEVENT\r\n'
          'UID:new-2\r\n'
          'DTSTART:20240611T080000\r\n'
          'SUMMARY:Tiệc gia đình\r\n'
          'END:VEVENT\r\n'
          'END:VCALENDAR\r\n';

      final result = await env.ics.importIcs(raw);
      expect(result.added, 1);
      expect(result.skipped, 3);
      expect(result.errors, 0);
      final events = await env.events.getAll();
      expect(events, hasLength(2));
      final kept = events.firstWhere((item) => item.id == 'existing-1');
      expect(kept.title, 'Tiệc gia đình');
      expect(kept.solarDate, SolarDate(year: 2024, month: 6, day: 10));
      expect(events.any((item) => item.id == 'new-1'), isTrue);
    },
  );

  test('báo lỗi .ics và giữ nguyên dữ liệu hiện có', () async {
    final env = await setup();
    addTearDown(env.db.close);
    await env.events.save(
      event(
        id: 'existing-2',
        title: 'Sự kiện cũ',
        solarDate: SolarDate(year: 2024, month: 3, day: 1),
      ),
    );
    await expectLater(env.ics.importIcs(''), throwsA(isA<IcsException>()));
    await expectLater(
      env.ics.importIcs('BEGIN:VEVENT\nEND:VEVENT'),
      throwsA(isA<IcsException>()),
    );

    const raw =
        'BEGIN:VCALENDAR\r\n'
        'BEGIN:VEVENT\r\n'
        'UID:bad-1\r\n'
        'SUMMARY:Thiếu ngày\r\n'
        'END:VEVENT\r\n'
        'BEGIN:VEVENT\r\n'
        'UID:good-1\r\n'
        'DTSTART:20240402T080000\r\n'
        'SUMMARY:Hợp lệ\r\n'
        'END:VEVENT\r\n'
        'END:VCALENDAR\r\n';
    final result = await env.ics.importIcs(raw);
    expect(result.added, 1);
    expect(result.skipped, 0);
    expect(result.errors, 1);
    final events = await env.events.getAll();
    expect(events, hasLength(2));
    expect(events.any((item) => item.id == 'existing-2'), isTrue);
    expect(events.any((item) => item.id == 'good-1'), isTrue);
  });

  testWidgets('nút xuất và nhập .ics trên màn hình Sao lưu hoạt động', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(400, 3000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          eventRepositoryProvider.overrideWithValue(_EmptyEventRepository()),
        ],
        child: MaterialApp(theme: AppTheme.light(), home: const BackupScreen()),
      ),
    );
    await tester.pump();

    expect(find.text('Xuất lịch .ics'), findsOneWidget);
    expect(find.text('Nhập lịch .ics'), findsOneWidget);

    await tester.ensureVisible(find.text('Xuất lịch .ics'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Xuất lịch .ics'));
    for (
      var attempt = 0;
      attempt < 20 && find.text('Lịch .ics đã xuất').evaluate().isEmpty;
      attempt++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }
    expect(find.text('Lịch .ics đã xuất'), findsOneWidget);
    await tester.tap(find.text('Đóng'));
    await tester.pump(const Duration(milliseconds: 300));

    await tester.ensureVisible(find.text('Nhập lịch .ics'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Nhập lịch .ics'));
    await tester.pump();
    expect(find.text('Vui lòng dán nội dung .ics.'), findsOneWidget);
  });
}
