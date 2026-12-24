import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:vietnamese_calendar_premium/core/database/app_database.dart';
import 'package:vietnamese_calendar_premium/core/providers.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/lunar_date.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/solar_date.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/vietnam_calendar_engine.dart';
import 'package:vietnamese_calendar_premium/features/events/data/event_repository.dart';
import 'package:vietnamese_calendar_premium/features/events/data/reminder_scheduler.dart';
import 'package:vietnamese_calendar_premium/features/events/data/reminder_timezone_store.dart';
import 'package:vietnamese_calendar_premium/features/events/domain/event_models.dart';
import 'package:vietnamese_calendar_premium/features/events/domain/reminder_timezone.dart';
import 'package:vietnamese_calendar_premium/features/events/presentation/event_editor_screen.dart';
import 'package:vietnamese_calendar_premium/features/firebase_sync/data/settings_record_store.dart';
import 'package:vietnamese_calendar_premium/features/settings/data/settings_store.dart';
import 'package:vietnamese_calendar_premium/features/settings/domain/app_settings.dart';
import 'package:vietnamese_calendar_premium/features/settings/presentation/settings_screen.dart';

AppEvent buildEvent({
  required String id,
  required String title,
  required EventKind kind,
  required CalendarType calendarType,
  required EventCategory category,
  required EventSource source,
  SolarDate? solarDate,
  int? lunarDay,
  int? lunarMonth,
  int? lunarYear,
  bool repeatYearly = false,
  int reminderMinutesBefore = 0,
  int timeMinutes = 480,
  DateTime? deletedAt,
}) {
  return AppEvent(
    id: id,
    title: title,
    kind: kind,
    calendarType: calendarType,
    solarDate: solarDate,
    lunarDay: lunarDay,
    lunarMonth: lunarMonth,
    lunarYear: lunarYear,
    repeatYearly: repeatYearly,
    category: category,
    reminderMinutesBefore: reminderMinutesBefore,
    timeMinutes: timeMinutes,
    createdAt: DateTime(2024),
    updatedAt: DateTime(2024),
    deletedAt: deletedAt,
    source: source,
  );
}

class _RecordingGateway extends ReminderNotificationGateway {
  final List<({int id, String title, String body, DateTime scheduledAt})>
  scheduled = <({int id, String title, String body, DateTime scheduledAt})>[];
  int cancelCount = 0;

  @override
  Future<void> init() async {}

  @override
  Future<void> cancelAll() async {
    cancelCount += 1;
  }

  @override
  Future<void> scheduleEvent({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledAt,
  }) async {
    scheduled.add((id: id, title: title, body: body, scheduledAt: scheduledAt));
  }
}

class _FakeScheduler extends ReminderScheduler {
  _FakeScheduler()
    : super(
        AppDatabase(databasePath: ':memory:'),
        EventRepository(AppDatabase(databasePath: ':memory:')),
      );

  int syncCount = 0;
  bool? lastEnabled;

  @override
  Future<void> syncAll({
    required bool enabled,
    bool notifyChange = true,
  }) async {
    syncCount += 1;
    lastEnabled = enabled;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(sqfliteFfiInit);

  group('ReminderTimezoneMode', () {
    test('giờ Việt Nam luôn là UTC+7', () {
      final instant = reminderInstantUtc(
        date: SolarDate(year: 2024, month: 2, day: 10),
        timeMinutes: 480,
        minutesBefore: 4320,
        mode: ReminderTimezoneMode.vietnam,
      );
      expect(instant.isUtc, isTrue);
      expect(instant, DateTime.utc(2024, 2, 7, 1, 0));
      expect(
        reminderInstantUtc(
          date: SolarDate(year: 2024, month: 2, day: 10),
          timeMinutes: 480,
          minutesBefore: 7200,
          mode: ReminderTimezoneMode.vietnam,
        ),
        DateTime.utc(2024, 2, 5, 1, 0),
      );
      expect(ReminderTimezoneMode.vietnam.utcLabel(), 'UTC+7');
      expect(ReminderTimezoneMode.vietnam.fullLabel(), 'Giờ Việt Nam (UTC+7)');
      expect(ReminderTimezoneMode.vietnam.label, 'Giờ Việt Nam');
      expect(ReminderTimezoneMode.vietnam.description, contains('UTC+7'));
    });

    test('giờ thiết bị dùng múi giờ hiện tại của thiết bị', () {
      final local = DateTime(2024, 2, 10, 8, 0);
      final expected = local.subtract(const Duration(days: 3)).toUtc();
      final instant = reminderInstantUtc(
        date: SolarDate(year: 2024, month: 2, day: 10),
        timeMinutes: 480,
        minutesBefore: 4320,
        mode: ReminderTimezoneMode.device,
      );
      expect(instant.isUtc, isTrue);
      expect(instant, expected);
      final now = DateTime(2024, 1, 1, 12);
      expect(
        ReminderTimezoneMode.device.fullLabel(now: now),
        'Giờ thiết bị (${formatUtcOffset(now.timeZoneOffset)})',
      );
      expect(ReminderTimezoneMode.device.label, 'Giờ thiết bị');
      expect(
        ReminderTimezoneMode.device.description,
        contains('múi giờ hiện tại của thiết bị'),
      );
    });

    test('nhãn độ lệch UTC, giờ nhắc và đọc tên chế độ', () {
      expect(
        formatUtcOffset(const Duration(hours: 5, minutes: 30)),
        'UTC+05:30',
      );
      expect(formatUtcOffset(const Duration(hours: -4)), 'UTC-04:00');
      expect(formatUtcOffset(Duration.zero), 'UTC+00:00');
      expect(formatReminderClock(480), '08:00');
      expect(formatReminderClock(0), '00:00');
      expect(formatReminderClock(1439), '23:59');
      expect(formatReminderClock(1920), '08:00');
      expect(formatReminderClock(-30), '23:30');
      expect(
        ReminderTimezoneMode.fromName('device'),
        ReminderTimezoneMode.device,
      );
      expect(
        ReminderTimezoneMode.fromName('vietnam'),
        ReminderTimezoneMode.vietnam,
      );
      expect(ReminderTimezoneMode.fromName(null), ReminderTimezoneMode.vietnam);
      expect(
        ReminderTimezoneMode.fromName('không tồn tại'),
        ReminderTimezoneMode.vietnam,
      );
    });

    test('ngày hôm nay theo chế độ múi giờ', () {
      expect(
        reminderToday(
          now: DateTime.utc(2024, 2, 9, 18, 30),
          mode: ReminderTimezoneMode.vietnam,
        ),
        const SolarDate(year: 2024, month: 2, day: 10),
      );
      expect(
        reminderToday(
          now: DateTime.utc(2024, 2, 9, 18, 30),
          mode: ReminderTimezoneMode.device,
        ),
        const SolarDate(year: 2024, month: 2, day: 9),
      );
    });

    test('lập nhắc trước nhiều ngày cho giỗ và sinh nhật', () {
      final gio = buildEvent(
        id: 'gio',
        title: 'Giỗ cụ nội',
        kind: EventKind.deathAnniversary,
        calendarType: CalendarType.lunar,
        category: EventCategory.memorial,
        source: EventSource.personal,
        lunarDay: 15,
        lunarMonth: 1,
        lunarYear: 2024,
        repeatYearly: true,
        reminderMinutesBefore: 7200,
      );
      final birthday = buildEvent(
        id: 'birthday',
        title: 'Sinh nhật Minh',
        kind: EventKind.birthday,
        calendarType: CalendarType.solar,
        category: EventCategory.birthday,
        source: EventSource.personal,
        solarDate: SolarDate(year: 2024, month: 2, day: 10),
        repeatYearly: true,
        reminderMinutesBefore: 4320,
      );
      final now = DateTime.utc(2024, 2, 1, 0, 0);
      final plans = buildReminderPlans(
        events: <AppEvent>[gio, birthday],
        now: now,
        mode: ReminderTimezoneMode.vietnam,
      );
      expect(plans, hasLength(2));
      final birthdayPlan = plans.firstWhere(
        (plan) => plan.event.id == 'birthday',
      );
      expect(birthdayPlan.date, const SolarDate(year: 2024, month: 2, day: 10));
      expect(birthdayPlan.reminderAtUtc, DateTime.utc(2024, 2, 7, 1, 0));
      final gioPlan = plans.firstWhere((plan) => plan.event.id == 'gio');
      expect(gioPlan.date, const SolarDate(year: 2024, month: 2, day: 24));
      expect(gioPlan.reminderAtUtc, DateTime.utc(2024, 2, 19, 1, 0));
      expect(
        VietnamCalendarEngine.solarToLunar(gioPlan.date),
        const LunarDate(day: 15, month: 1, year: 2024),
      );
      expect(gioPlan.event.lunarDay, 15);
      expect(gioPlan.event.lunarMonth, 1);
      expect(gioPlan.event.lunarYear, 2024);
      expect(
        plans.first.reminderAtUtc.isBefore(plans.last.reminderAtUtc),
        isTrue,
      );
    });

    test('giữ nguyên lịch âm đã tính khi đổi chế độ múi giờ', () {
      final gio = buildEvent(
        id: 'gio',
        title: 'Giỗ cụ nội',
        kind: EventKind.deathAnniversary,
        calendarType: CalendarType.lunar,
        category: EventCategory.memorial,
        source: EventSource.personal,
        lunarDay: 15,
        lunarMonth: 1,
        lunarYear: 2024,
        repeatYearly: true,
        reminderMinutesBefore: 7200,
      );
      final now = DateTime.utc(2024, 2, 1, 0, 0);
      final vietnamPlan =
          buildReminderPlans(
            events: <AppEvent>[gio],
            now: now,
            mode: ReminderTimezoneMode.vietnam,
          ).single;
      final devicePlan =
          buildReminderPlans(
            events: <AppEvent>[gio],
            now: now,
            mode: ReminderTimezoneMode.device,
          ).single;
      expect(devicePlan.date, vietnamPlan.date);
      expect(
        VietnamCalendarEngine.solarToLunar(devicePlan.date),
        VietnamCalendarEngine.solarToLunar(vietnamPlan.date),
      );
      expect(
        devicePlan.reminderAtUtc,
        DateTime(
          vietnamPlan.date.year,
          vietnamPlan.date.month,
          vietnamPlan.date.day,
          8,
        ).subtract(const Duration(days: 5)).toUtc(),
      );
      expect(vietnamPlan.reminderAtUtc, DateTime.utc(2024, 2, 19, 1, 0));
    });

    test('nhắc của lần xuất hiện kế tiếp đã qua thì chuyển sang năm sau', () {
      final birthday = buildEvent(
        id: 'birthday',
        title: 'Sinh nhật Minh',
        kind: EventKind.birthday,
        calendarType: CalendarType.solar,
        category: EventCategory.birthday,
        source: EventSource.personal,
        solarDate: SolarDate(year: 2024, month: 2, day: 10),
        repeatYearly: true,
        reminderMinutesBefore: 4320,
      );
      final plans = buildReminderPlans(
        events: <AppEvent>[birthday],
        now: DateTime.utc(2024, 2, 10, 2, 0),
        mode: ReminderTimezoneMode.vietnam,
      );
      expect(plans, hasLength(1));
      expect(plans.single.date, const SolarDate(year: 2025, month: 2, day: 10));
      expect(plans.single.reminderAtUtc, DateTime.utc(2025, 2, 7, 1, 0));
    });

    test('sự kiện không lặp, đã xóa hoặc nhắc đã qua thì không lập', () {
      final single = buildEvent(
        id: 'single',
        title: 'Kỷ niệm một lần',
        kind: EventKind.anniversary,
        calendarType: CalendarType.solar,
        category: EventCategory.other,
        source: EventSource.calendar,
        solarDate: SolarDate(year: 2024, month: 2, day: 10),
        reminderMinutesBefore: 4320,
      );
      final deleted = buildEvent(
        id: 'deleted',
        title: 'Đã xóa',
        kind: EventKind.birthday,
        calendarType: CalendarType.solar,
        category: EventCategory.birthday,
        source: EventSource.personal,
        solarDate: SolarDate(year: 2024, month: 2, day: 10),
        reminderMinutesBefore: 0,
        deletedAt: DateTime(2024, 1, 2),
      );
      expect(
        buildReminderPlans(
          events: <AppEvent>[single],
          now: DateTime.utc(2024, 2, 8, 0, 0),
          mode: ReminderTimezoneMode.vietnam,
        ),
        isEmpty,
      );
      expect(
        buildReminderPlans(
          events: <AppEvent>[single],
          now: DateTime.utc(2024, 2, 6, 0, 0),
          mode: ReminderTimezoneMode.vietnam,
        ),
        hasLength(1),
      );
      expect(
        buildReminderPlans(
          events: <AppEvent>[deleted],
          now: DateTime.utc(2024, 1, 1, 0, 0),
          mode: ReminderTimezoneMode.vietnam,
        ),
        isEmpty,
      );
    });
  });

  group('ReminderTimezoneStore', () {
    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'theme_mode': 'light',
        'font_scale': 1.0,
        'weather_enabled': false,
      });
    });

    test('mặc định giữ giờ Việt Nam', () async {
      expect(
        await ReminderTimezoneStore().load(),
        ReminderTimezoneMode.vietnam,
      );
    });

    test('lưu và đọc lại chế độ múi giờ', () async {
      final store = ReminderTimezoneStore();
      await store.save(ReminderTimezoneMode.device);
      expect(await store.load(), ReminderTimezoneMode.device);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(ReminderTimezoneStore.prefsKey), 'device');
      await store.save(ReminderTimezoneMode.vietnam);
      expect(await store.load(), ReminderTimezoneMode.vietnam);
    });

    test('giá trị lạ thì quay về giờ Việt Nam', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        ReminderTimezoneStore.prefsKey: 'không tồn tại',
      });
      expect(
        await ReminderTimezoneStore().load(),
        ReminderTimezoneMode.vietnam,
      );
    });

    test('không nằm trong cài đặt đồng bộ E2EE', () async {
      await ReminderTimezoneStore().save(ReminderTimezoneMode.device);
      final settings = await SettingsStore().load();
      expect(settings.themeMode, ThemeMode.light);
      final json = settings.toJson();
      expect(
        json.keys.where((key) => key.toLowerCase().contains('reminder')),
        isEmpty,
      );
      expect(json.values, isNot(contains('device')));
      final synced = await SharedPreferencesSettingsStore().readSettings();
      expect(
        synced.keys.where((key) => key.toLowerCase().contains('reminder')),
        isEmpty,
      );
      expect(synced.values, isNot(contains('device')));
      expect(await ReminderTimezoneStore().load(), ReminderTimezoneMode.device);

      await SettingsStore().save(AppSettings.defaults.copyWith(fontScale: 1.2));
      expect(await ReminderTimezoneStore().load(), ReminderTimezoneMode.device);
    });
  });

  group('ReminderScheduler theo múi giờ', () {
    late AppDatabase appDb;
    late EventRepository repository;

    setUp(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'theme_mode': 'light',
        'font_scale': 1.0,
        'weather_enabled': false,
      });
      appDb = AppDatabase(
        databasePath: ':memory:',
        databaseFactoryOverride: databaseFactoryFfi,
      );
      repository = EventRepository(appDb);
    });

    tearDown(() async {
      await appDb.close();
    });

    test(
      'giữ giờ Việt Nam khi đặt nhắc giỗ/sinh nhật trước nhiều ngày',
      () async {
        await repository.save(
          buildEvent(
            id: 'gio',
            title: 'Giỗ cụ nội',
            kind: EventKind.deathAnniversary,
            calendarType: CalendarType.lunar,
            category: EventCategory.memorial,
            source: EventSource.personal,
            lunarDay: 15,
            lunarMonth: 1,
            lunarYear: 2024,
            repeatYearly: true,
            reminderMinutesBefore: 7200,
          ),
        );
        await repository.save(
          buildEvent(
            id: 'birthday',
            title: 'Sinh nhật Minh',
            kind: EventKind.birthday,
            calendarType: CalendarType.solar,
            category: EventCategory.birthday,
            source: EventSource.personal,
            solarDate: SolarDate(year: 2024, month: 2, day: 10),
            repeatYearly: true,
            reminderMinutesBefore: 4320,
          ),
        );
        final db = await appDb.database;
        final eventsBefore = await db.query('personal_events');

        final gateway = _RecordingGateway();
        final scheduler = ReminderScheduler(
          appDb,
          repository,
          notifications: gateway,
          clock: () => DateTime.utc(2024, 2, 1, 0, 0),
        );
        await scheduler.syncAll(enabled: true);

        expect(gateway.cancelCount, 1);
        expect(gateway.scheduled, hasLength(2));
        expect(gateway.scheduled.first.title, 'Sinh nhật Minh');
        expect(
          gateway.scheduled.first.scheduledAt,
          DateTime.utc(2024, 2, 7, 1, 0),
        );
        expect(
          gateway.scheduled.first.body,
          contains('08:00 Giờ Việt Nam (UTC+7)'),
        );
        expect(gateway.scheduled.first.body, contains('10/02/2024'));
        expect(gateway.scheduled.last.title, 'Giỗ cụ nội');
        expect(
          gateway.scheduled.last.scheduledAt,
          DateTime.utc(2024, 2, 19, 1, 0),
        );
        expect(
          gateway.scheduled.last.body,
          contains('08:00 Giờ Việt Nam (UTC+7)'),
        );

        final rows = await db.query('reminders');
        expect(rows, hasLength(2));
        expect(rows.first.keys.toSet(), <String>{
          'id',
          'event_id',
          'event_source',
          'minutes_before',
          'scheduled_at',
          'notification_id',
          'is_enabled',
          'created_at',
        });
        final birthdayRow = rows.firstWhere(
          (row) => row['event_id'] == 'birthday',
        );
        expect(
          birthdayRow['scheduled_at'],
          DateTime.utc(2024, 2, 7, 1, 0).millisecondsSinceEpoch,
        );
        expect(birthdayRow['minutes_before'], 4320);
        expect(birthdayRow['event_source'], 'personal');
        expect(birthdayRow['is_enabled'], 1);
        final gioRow = rows.firstWhere((row) => row['event_id'] == 'gio');
        expect(gioRow['minutes_before'], 7200);
        expect(
          gioRow['scheduled_at'],
          DateTime.utc(2024, 2, 19, 1, 0).millisecondsSinceEpoch,
        );

        final eventsAfter = await db.query('personal_events');
        expect(eventsAfter, eventsBefore);
        expect(
          eventsAfter.firstWhere((row) => row['id'] == 'gio')['lunar_day'],
          15,
        );
      },
    );

    test('theo giờ thiết bị khi du lịch', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'theme_mode': 'light',
        'font_scale': 1.0,
        'weather_enabled': false,
        ReminderTimezoneStore.prefsKey: 'device',
      });
      await repository.save(
        buildEvent(
          id: 'birthday',
          title: 'Sinh nhật Minh',
          kind: EventKind.birthday,
          calendarType: CalendarType.solar,
          category: EventCategory.birthday,
          source: EventSource.personal,
          solarDate: SolarDate(year: 2024, month: 2, day: 10),
          repeatYearly: true,
          reminderMinutesBefore: 4320,
        ),
      );
      final now = DateTime(2024, 2, 1, 12);
      final gateway = _RecordingGateway();
      final scheduler = ReminderScheduler(
        appDb,
        repository,
        notifications: gateway,
        clock: () => now,
      );
      await scheduler.syncAll(enabled: true);

      final expected =
          DateTime(
            2024,
            2,
            10,
            8,
          ).subtract(const Duration(minutes: 4320)).toUtc();
      expect(gateway.scheduled, hasLength(1));
      expect(gateway.scheduled.single.scheduledAt, expected);
      expect(
        gateway.scheduled.single.body,
        contains(ReminderTimezoneMode.device.fullLabel(now: now)),
      );
      final db = await appDb.database;
      final rows = await db.query('reminders');
      expect(rows, hasLength(1));
      expect(rows.single['scheduled_at'], expected.millisecondsSinceEpoch);
    });

    test('nhắc đã qua của giỗ lặp năm được dời sang năm sau', () async {
      await repository.save(
        buildEvent(
          id: 'gio',
          title: 'Giỗ cụ nội',
          kind: EventKind.deathAnniversary,
          calendarType: CalendarType.lunar,
          category: EventCategory.memorial,
          source: EventSource.personal,
          lunarDay: 15,
          lunarMonth: 1,
          lunarYear: 2024,
          repeatYearly: true,
          reminderMinutesBefore: 7200,
        ),
      );
      final gateway = _RecordingGateway();
      final scheduler = ReminderScheduler(
        appDb,
        repository,
        notifications: gateway,
        clock: () => DateTime.utc(2024, 2, 20, 0, 0),
      );
      await scheduler.syncAll(enabled: true);
      expect(gateway.scheduled, hasLength(1));
      expect(gateway.scheduled.single.title, 'Giỗ cụ nội');
      expect(
        gateway.scheduled.single.scheduledAt,
        DateTime.utc(2025, 2, 7, 1, 0),
      );
    });

    test('tắt thông báo thì xóa nhắc và không lập lịch', () async {
      await repository.save(
        buildEvent(
          id: 'birthday',
          title: 'Sinh nhật Minh',
          kind: EventKind.birthday,
          calendarType: CalendarType.solar,
          category: EventCategory.birthday,
          source: EventSource.personal,
          solarDate: SolarDate(year: 2024, month: 2, day: 10),
        ),
      );
      final gateway = _RecordingGateway();
      final scheduler = ReminderScheduler(
        appDb,
        repository,
        notifications: gateway,
        clock: () => DateTime.utc(2024, 2, 1, 0, 0),
      );
      await scheduler.syncAll(enabled: false);
      final db = await appDb.database;
      expect(gateway.cancelCount, 1);
      expect(gateway.scheduled, isEmpty);
      expect(await db.query('reminders'), isEmpty);
    });
  });

  group('Giao diện múi giờ nhắc', () {
    testWidgets('Cài đặt hiển thị, đổi múi giờ và lập lại nhắc', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(900, 3000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      SharedPreferences.setMockInitialValues(<String, Object>{
        'theme_mode': 'light',
        'font_scale': 1.0,
        'weather_enabled': false,
        'notifications_enabled': false,
        ReminderTimezoneStore.prefsKey: 'vietnam',
      });
      final scheduler = _FakeScheduler();
      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            reminderSchedulerProvider.overrideWithValue(scheduler),
          ],
          child: const MaterialApp(home: SettingsScreen()),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Múi giờ nhắc lịch'), findsOneWidget);
      expect(
        find.text('Múi giờ đang dùng: Giờ Việt Nam (UTC+7)'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Giữ giờ nhắc theo múi giờ Việt Nam (UTC+7)'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Ngày âm lịch đã tính, dữ liệu sự kiện và đồng bộ'),
        findsOneWidget,
      );
      final segmented = tester.widget<SegmentedButton<ReminderTimezoneMode>>(
        find.byType(SegmentedButton<ReminderTimezoneMode>),
      );
      expect(segmented.selected, <ReminderTimezoneMode>{
        ReminderTimezoneMode.vietnam,
      });

      await tester.tap(find.text('Giờ thiết bị'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(scheduler.syncCount, 1);
      expect(scheduler.lastEnabled, isFalse);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(ReminderTimezoneStore.prefsKey), 'device');
      final deviceLabel = ReminderTimezoneMode.device.fullLabel();
      expect(find.text('Múi giờ đang dùng: $deviceLabel'), findsOneWidget);
      expect(
        find.textContaining('Giữ giờ nhắc theo múi giờ hiện tại của thiết bị'),
        findsOneWidget,
      );
      final segmentedAfter = tester
          .widget<SegmentedButton<ReminderTimezoneMode>>(
            find.byType(SegmentedButton<ReminderTimezoneMode>),
          );
      expect(segmentedAfter.selected, <ReminderTimezoneMode>{
        ReminderTimezoneMode.device,
      });
    });

    testWidgets(
      'Chi tiết nhắc hiển thị múi giờ và có tùy chọn trước 3–5 ngày',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(900, 2600));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        SharedPreferences.setMockInitialValues(<String, Object>{
          'theme_mode': 'light',
          'font_scale': 1.0,
          'weather_enabled': false,
          'notifications_enabled': false,
          ReminderTimezoneStore.prefsKey: 'device',
        });
        final event = buildEvent(
          id: 'gio',
          title: 'Giỗ cụ nội',
          kind: EventKind.deathAnniversary,
          calendarType: CalendarType.lunar,
          category: EventCategory.memorial,
          source: EventSource.personal,
          lunarDay: 15,
          lunarMonth: 1,
          lunarYear: 2024,
          repeatYearly: true,
          reminderMinutesBefore: 4320,
        );
        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(home: EventEditorScreen(event: event)),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        final label = ReminderTimezoneMode.device.fullLabel();
        expect(find.text('Trước 3 ngày • 08:00 $label'), findsOneWidget);
        expect(find.text('08:00 • $label'), findsOneWidget);
        expect(find.textContaining('Múi giờ nhắc: $label.'), findsOneWidget);
        expect(
          find.textContaining(
            'Ngày âm lịch đã tính và dữ liệu đồng bộ giữ nguyên',
          ),
          findsOneWidget,
        );
        expect(
          find.textContaining('Cài đặt → Thông báo & nhắc lịch'),
          findsOneWidget,
        );

        await tester.tap(find.text('Nhắc trước'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('Trước 3 ngày'), findsOneWidget);
        expect(find.text('Trước 5 ngày'), findsOneWidget);
        expect(
          find.textContaining(
            'Với ngày giỗ, sinh nhật có thể chọn trước 3–5 ngày',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets('Chi tiết nhắc mặc định theo giờ Việt Nam', (tester) async {
      await tester.binding.setSurfaceSize(const Size(900, 2600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      SharedPreferences.setMockInitialValues(<String, Object>{
        'theme_mode': 'light',
        'font_scale': 1.0,
        'weather_enabled': false,
        'notifications_enabled': false,
      });
      final event = buildEvent(
        id: 'birthday',
        title: 'Sinh nhật Minh',
        kind: EventKind.birthday,
        calendarType: CalendarType.solar,
        category: EventCategory.birthday,
        source: EventSource.personal,
        solarDate: SolarDate(year: 2024, month: 2, day: 10),
        repeatYearly: true,
        reminderMinutesBefore: 7200,
      );
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(home: EventEditorScreen(event: event)),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(
        find.text('Trước 5 ngày • 08:00 Giờ Việt Nam (UTC+7)'),
        findsOneWidget,
      );
      expect(find.text('08:00 • Giờ Việt Nam (UTC+7)'), findsOneWidget);
      expect(
        find.textContaining('Múi giờ nhắc: Giờ Việt Nam (UTC+7).'),
        findsOneWidget,
      );
      expect(
        find.textContaining(
          'Ngày âm lịch đã tính và dữ liệu đồng bộ giữ nguyên',
        ),
        findsOneWidget,
      );
    });
  });
}
