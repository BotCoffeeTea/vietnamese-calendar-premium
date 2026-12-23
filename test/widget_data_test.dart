import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:vietnamese_calendar_premium/app/app.dart';
import 'package:vietnamese_calendar_premium/core/database/app_database.dart';
import 'package:vietnamese_calendar_premium/core/providers.dart';
import 'package:vietnamese_calendar_premium/core/theme/app_theme.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/lich_phap_catalog.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/lich_phap_engine.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/solar_date.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/vietnam_calendar_engine.dart';
import 'package:vietnamese_calendar_premium/features/calendar/presentation/day_detail_screen.dart';
import 'package:vietnamese_calendar_premium/features/events/domain/event_models.dart';
import 'package:vietnamese_calendar_premium/features/widget/data/widget_bridge.dart';
import 'package:vietnamese_calendar_premium/features/widget/data/widget_config_store.dart';
import 'package:vietnamese_calendar_premium/features/widget/data/widget_update_manager.dart';
import 'package:vietnamese_calendar_premium/features/widget/domain/widget_data_provider.dart';
import 'package:vietnamese_calendar_premium/features/widget/domain/widget_deep_link.dart';
import 'package:vietnamese_calendar_premium/features/widget/domain/widget_models.dart';
import 'package:vietnamese_calendar_premium/features/widget/presentation/widget_preview.dart';
import 'package:vietnamese_calendar_premium/features/widget/presentation/widget_preview_studio_screen.dart';

AppEvent _event({
  required String id,
  required String title,
  required SolarDate date,
  EventKind kind = EventKind.birthday,
  EventCategory category = EventCategory.birthday,
  bool repeatYearly = false,
}) {
  return AppEvent(
    id: id,
    title: title,
    kind: kind,
    calendarType: CalendarType.solar,
    solarDate: date,
    repeatYearly: repeatYearly,
    category: category,
    createdAt: DateTime(2024, 1, 1),
    updatedAt: DateTime(2024, 1, 1),
    source: EventSource.personal,
  );
}

class _FakeWidgetBridge implements WidgetBridge {
  Map<String, WidgetConfig>? profiles;
  WidgetPayload? payload;
  int updateRequests = 0;
  final Map<String, WidgetConfig> instanceConfigs = <String, WidgetConfig>{};
  List<WidgetInstanceInfo> instances = const <WidgetInstanceInfo>[];

  @override
  Future<void> writeProfiles(Map<String, WidgetConfig> profiles) async {
    this.profiles = profiles;
  }

  @override
  Future<void> writePayload(WidgetPayload payload) async {
    this.payload = payload;
  }

  @override
  Future<void> requestUpdate() async {
    updateRequests++;
  }

  @override
  Future<void> saveInstanceConfig(
    String instanceId,
    WidgetConfig config,
  ) async {
    instanceConfigs[instanceId] = config;
  }

  @override
  Future<List<WidgetInstanceInfo>> getInstances() async {
    return instances;
  }

  @override
  Future<Map<String, WidgetConfig>> getInstanceConfigs() async {
    return Map<String, WidgetConfig>.from(instanceConfigs);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(sqfliteFfiInit);

  group('WidgetDataProvider', () {
    late LichPhapCatalog catalog;
    setUpAll(() async {
      catalog = await LichPhapCatalog.load();
    });
    final fixedNow = DateTime(2025, 3, 10, 9, 30);
    final today = const SolarDate(year: 2025, month: 3, day: 10);

    test('lấy ngày dương/âm, Can Chi, lịch truyền thống hiện có', () {
      final provider = WidgetDataProvider(catalog: catalog);
      final payload = provider.build(events: const <AppEvent>[], now: fixedNow);
      final lunar = VietnamCalendarEngine.solarToLunar(today);
      final almanac = VietnamCalendarEngine.almanacFor(today);

      expect(payload.date, '2025-03-10');
      expect(payload.solarDay, 10);
      expect(payload.solarMonth, 3);
      expect(payload.solarYear, 2025);
      expect(payload.weekday, today.weekday);
      expect(payload.weekdayLabel, isNotEmpty);
      expect(payload.lunarDay, lunar.day);
      expect(payload.lunarMonth, lunar.month);
      expect(payload.lunarYear, lunar.year);
      expect(payload.lunarLeap, lunar.isLeap);
      expect(payload.lunarShortLabel, contains('${lunar.day}/${lunar.month}'));
      expect(payload.dayCanChi, almanac.dayCanChi.name);
      expect(payload.monthCanChiLabel, almanac.monthCanChiLabel);
      expect(payload.yearCanChi, almanac.yearCanChi.name);
      expect(payload.taiThanDirection, almanac.taiThan.direction);
      expect(payload.hyThanDirection, almanac.hyThan.direction);
      expect(payload.auspiciousHours, isNotEmpty);
      expect(payload.trucName, isNotEmpty);
      expect(payload.trucGood, almanac.truc.isGood);
      final info = LichPhapDayInfo.compute(solar: today, catalog: catalog);
      expect(payload.thanNgayName, info.thanNgay?.name ?? '');
      expect(payload.isHoangDao, info.isHoangDao);
      expect(payload.thanNgayName, isNotEmpty);
      expect(payload.events, isEmpty);
      expect(payload.eventTotalCount, 0);
      expect(payload.isSample, isFalse);
      expect(payload.months.map((month) => month.offset), <int>[-1, 0, 1]);
    });

    test('lịch tháng có ngày âm từng ô, đánh dấu hôm nay và sự kiện', () {
      final provider = WidgetDataProvider(catalog: catalog);
      final events = <AppEvent>[
        _event(
          id: 'today',
          title: 'Sinh nhật Minh',
          date: today,
        ),
        _event(
          id: 'future',
          title: 'Giỗ cụ nội',
          date: today.addDays(2),
          kind: EventKind.deathAnniversary,
          category: EventCategory.memorial,
        ),
      ];
      final payload = provider.build(events: events, now: fixedNow);
      final month = payload.months.firstWhere((item) => item.offset == 0);
      expect(month.year, 2025);
      expect(month.month, 3);
      expect(month.firstWeekday, 6);
      expect(month.days, hasLength(31));
      final todayCell = month.days.firstWhere((day) => day.solarDay == 10);
      expect(todayCell.isToday, isTrue);
      expect(todayCell.hasEvent, isTrue);
      expect(todayCell.eventCount, 1);
      expect(todayCell.lunarDay, 11);
      final futureCell = month.days.firstWhere((day) => day.solarDay == 12);
      expect(futureCell.hasEvent, isTrue);
      expect(futureCell.eventCount, 1);
      expect(payload.eventTotalCount, 2);
      expect(payload.events.map((event) => event.title), <String>[
        'Sinh nhật Minh',
        'Giỗ cụ nội',
      ]);
      expect(payload.events.first.isToday, isTrue);
      expect(payload.events.first.daysRemaining, 0);
    });

    test('ngày lễ lấy từ VietnamHolidays và nhiều sự kiện có thứ tự', () {
      final provider = WidgetDataProvider(catalog: catalog);
      final newYear = DateTime(2025, 1, 1, 10);
      final events = <AppEvent>[
        _event(
          id: 'b',
          title: 'Sự kiện B',
          date: const SolarDate(year: 2025, month: 1, day: 4),
        ),
        _event(
          id: 'a',
          title: 'Sự kiện A',
          date: const SolarDate(year: 2025, month: 1, day: 2),
        ),
      ];
      final payload = provider.build(events: events, now: newYear);
      expect(payload.holidays, isNotEmpty);
      expect(payload.holidays.first.name, 'Tết Dương lịch');
      expect(payload.holidays.first.isToday, isTrue);
      expect(payload.events.map((event) => event.title), <String>[
        'Sự kiện A',
        'Sự kiện B',
      ]);
      expect(payload.eventTotalCount, 2);
    });

    test('dữ liệu mẫu được đánh dấu rõ và không dùng trong payload thật', () {
      final provider = WidgetDataProvider(catalog: catalog);
      final real = provider.build(events: const <AppEvent>[], now: fixedNow);
      final sample = provider.buildSample();
      expect(real.isSample, isFalse);
      expect(sample.isSample, isTrue);
      expect(sample.events, isNotEmpty);
      expect(sample.date, '2025-01-29');

      final withoutCatalog = WidgetDataProvider().build(
        events: const <AppEvent>[],
        now: fixedNow,
      );
      expect(withoutCatalog.thanNgayName, isEmpty);
      expect(withoutCatalog.isHoangDao, isFalse);
    });
  });

  group('WidgetConfigStore và WidgetUpdateManager', () {
    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{});
    });

    test('lưu cấu hình riêng cho từng kích thước, không ghi đè nhau', () async {
      final store = WidgetConfigStore();
      final initial = await store.loadAll();
      expect(initial, hasLength(4));
      final small = initial[WidgetConfig.profileIdForSize(WidgetSize.small)]!;
      final large = initial[WidgetConfig.profileIdForSize(WidgetSize.large)]!;
      expect(small.showEvents, isFalse);
      expect(large.showMonthCalendar, isTrue);
      expect(large.showPhongThuy, isTrue);

      await store.saveProfile(
        small.copyWith(
          colorTheme: WidgetColorTheme.champagne,
          themeMode: WidgetThemeMode.dark,
          use24Hour: false,
          eventLimit: 4,
        ),
      );
      await store.saveProfile(
        large.copyWith(
          showEvents: false,
          eventLimit: 7,
          hideEventTitles: true,
        ),
      );

      final reloaded = await store.loadAll();
      final reloadedSmall =
          reloaded[WidgetConfig.profileIdForSize(WidgetSize.small)]!;
      final reloadedLarge =
          reloaded[WidgetConfig.profileIdForSize(WidgetSize.large)]!;
      expect(reloadedSmall.colorTheme, WidgetColorTheme.champagne);
      expect(reloadedSmall.themeMode, WidgetThemeMode.dark);
      expect(reloadedSmall.use24Hour, isFalse);
      expect(reloadedSmall.eventLimit, 4);
      expect(reloadedLarge.showEvents, isFalse);
      expect(reloadedLarge.eventLimit, 7);
      expect(reloadedLarge.hideEventTitles, isTrue);
      expect(reloadedSmall.showClock, isTrue);
      expect(reloadedLarge.colorTheme, WidgetColorTheme.jade);
    });

    test('lưu cỡ chữ riêng cho từng hồ sơ, mặc định là Vừa', () async {
      final store = WidgetConfigStore();
      final initial = await store.loadAll();
      expect(
        initial.values.every(
          (config) => config.textSize == WidgetTextSize.medium,
        ),
        isTrue,
      );
      final smallId = WidgetConfig.profileIdForSize(WidgetSize.small);
      final mediumId = WidgetConfig.profileIdForSize(WidgetSize.medium);
      final largeId = WidgetConfig.profileIdForSize(WidgetSize.large);
      await store.saveProfile(
        initial[smallId]!.copyWith(textSize: WidgetTextSize.large),
      );
      await store.saveProfile(
        initial[largeId]!.copyWith(textSize: WidgetTextSize.small),
      );

      final reloaded = await store.loadAll();
      expect(reloaded[smallId]!.textSize, WidgetTextSize.large);
      expect(reloaded[mediumId]!.textSize, WidgetTextSize.medium);
      expect(reloaded[largeId]!.textSize, WidgetTextSize.small);
      final roundTrip = WidgetConfig.fromJson(reloaded[smallId]!.toJson());
      expect(roundTrip.textSize, WidgetTextSize.large);
      expect(
        WidgetConfig.fromJson(<String, Object?>{'size': '2x2'}).textSize,
        WidgetTextSize.medium,
      );
    });

    test('update manager ghi payload, hồ sơ và yêu cầu native làm mới',
        () async {
      final store = WidgetConfigStore();
      final bridge = _FakeWidgetBridge();
      final manager = WidgetUpdateManager(
        bridge: bridge,
        configStore: store,
        clock: () => DateTime(2025, 3, 10, 9, 30),
      );
      final events = <AppEvent>[
        _event(
          id: 'today',
          title: 'Sinh nhật Minh',
          date: const SolarDate(year: 2025, month: 3, day: 10),
        ),
      ];
      await manager.refresh(
        events: events,
        catalog: await LichPhapCatalog.load(),
      );
      expect(bridge.updateRequests, 1);
      expect(bridge.payload?.events.single.title, 'Sinh nhật Minh');
      expect(bridge.profiles, hasLength(4));
      expect(bridge.payload?.date, '2025-03-10');

      final config = WidgetConfig.defaultsFor(WidgetSize.medium).copyWith(
        profileId: 'instance:42',
        hideEventTitles: true,
      );
      await manager.saveConfig(config, instanceId: '42');
      expect(bridge.instanceConfigs['42']?.hideEventTitles, isTrue);
      final saved = await store.loadAll();
      expect(
        saved['instance:42']?.hideEventTitles,
        isTrue,
      );
    });
  });

  group('WidgetDeepLink', () {
    test('phân tích ngày, sự kiện, tháng, preview và đường dẫn nội bộ', () {
      final day = WidgetDeepLink.parse('lichviet://widget/day/2025-03-10');
      expect(day?.kind, WidgetDeepLinkKind.day);
      expect(day?.date, const SolarDate(year: 2025, month: 3, day: 10));

      final events = WidgetDeepLink.parse('lichviet://widget/events');
      expect(events?.kind, WidgetDeepLinkKind.events);

      final month = WidgetDeepLink.parse('lichviet://widget/month/2025-03');
      expect(month?.kind, WidgetDeepLinkKind.month);
      expect(month?.date, const SolarDate(year: 2025, month: 3, day: 1));

      final preview = WidgetDeepLink.parse('/widget/preview');
      expect(preview?.kind, WidgetDeepLinkKind.preview);

      expect(
          WidgetDeepLink.parse('https://example.com/day/2025-03-10'), isNull);
      expect(WidgetDeepLink.parse('lichviet://widget/day/2025-02-30'), isNull);
      expect(WidgetDeepLink.parse('lichviet://widget/day/1799-01-01'), isNull);
    });
  });

  group('Preview Studio và deep link', () {
    late LichPhapCatalog catalog;

    setUpAll(() async {
      catalog = await LichPhapCatalog.load();
    });

    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'theme_mode': 'light',
        'font_scale': 1.0,
        'weather_enabled': false,
        'notifications_enabled': false,
      });
    });

    Future<void> pumpStudio(
      WidgetTester tester, {
      required _FakeWidgetBridge bridge,
      required List<AppEvent> events,
    }) async {
      await tester.binding.setSurfaceSize(const Size(900, 2600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            widgetBridgeProvider.overrideWithValue(bridge),
            eventsProvider.overrideWith((ref) async => events),
            lichPhapCatalogProvider.overrideWith((ref) async => catalog),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const WidgetPreviewStudioScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }

    test('WidgetInstanceInfo đọc profileId theo từng instance', () {
      final info = WidgetInstanceInfo.fromJson(<String, Object?>{
        'id': 'ios:LichVietWidget:0',
        'size': '2x2',
        'profileId': 'size:2x2',
      });
      expect(info.id, 'ios:LichVietWidget:0');
      expect(info.size, WidgetSize.medium);
      expect(info.profileId, 'size:2x2');

      final noProfile = WidgetInstanceInfo.fromJson(<String, Object?>{
        'id': 'android:42',
        'size': '4x4',
      });
      expect(noProfile.profileId, isNull);
    });

    testWidgets('hiển thị bốn kích thước, đổi tùy chọn và lưu cấu hình', (
      tester,
    ) async {
      final today = SolarDate.fromDateTime(DateTime.now());
      final bridge = _FakeWidgetBridge();
      final events = <AppEvent>[
        _event(
          id: 'today-event',
          title: 'Sinh nhật Minh',
          date: today,
        ),
      ];
      await pumpStudio(tester, bridge: bridge, events: events);

      expect(find.text('Preview Studio'), findsOneWidget);
      expect(find.textContaining('Widget 1×1'), findsOneWidget);
      expect(find.text('Sự kiện'), findsOneWidget);
      expect(find.text('Sinh nhật Minh'), findsNothing);

      await tester.tap(find.text('2×2'));
      await tester.pump();
      expect(find.textContaining('Widget 2×2'), findsOneWidget);
      expect(find.textContaining('Sinh nhật Minh'), findsWidgets);

      await tester.tap(find.text('Vàng champagne'));
      await tester.pump();
      expect(
        find.textContaining('Widget 2×2 • Vàng champagne'),
        findsOneWidget,
      );
      await tester.tap(find.text('Tối'));
      await tester.pump();
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('24h'));
      await tester.pump();
      await tester.tap(find.text('12h'));
      await tester.pump();
      expect(find.text('12h'), findsOneWidget);

      final hideTile = find.widgetWithText(
        SwitchListTile,
        'Ẩn tên sự kiện',
      );
      await tester.scrollUntilVisible(
        hideTile,
        400,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(hideTile);
      await tester.pump();

      final saveButton = find.text('Lưu cấu hình');
      await tester.scrollUntilVisible(
        saveButton,
        400,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(saveButton);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Đã lưu cấu hình widget.'), findsOneWidget);
      expect(bridge.profiles, hasLength(4));
      final stored = await SharedPreferences.getInstance();
      expect(stored.getString(WidgetConfigStore.prefsKey), isNotNull);
    });

    testWidgets('dữ liệu mẫu được ghi rõ trong Preview Studio', (tester) async {
      final bridge = _FakeWidgetBridge();
      await pumpStudio(tester, bridge: bridge, events: const <AppEvent>[]);
      await tester.tap(find.text('2×2'));
      await tester.pump();
      final sampleSwitch = find.widgetWithText(
        SwitchListTile,
        'Dùng dữ liệu mẫu',
      );
      await tester.scrollUntilVisible(
        sampleSwitch,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(sampleSwitch);
      await tester.pump();
      expect(find.text('Dữ liệu mẫu'), findsWidgets);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 600));
      await tester.pump();
      expect(find.textContaining('Giỗ cụ nội'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('4×4 hiển thị Thần ngày và Hoàng đạo khi bật phong thủy', (
      tester,
    ) async {
      final today = SolarDate.fromDateTime(DateTime.now());
      final info = LichPhapDayInfo.compute(solar: today, catalog: catalog);
      expect(info.thanNgay, isNotNull);
      final status = info.isHoangDao ? 'hoàng đạo' : 'hắc đạo';
      final expected = 'Thần ngày: ${info.thanNgay!.name} • Ngày $status';
      final bridge = _FakeWidgetBridge();
      await pumpStudio(tester, bridge: bridge, events: const <AppEvent>[]);
      await tester.tap(find.text('4×4'));
      await tester.pump();

      expect(find.text(expected), findsOneWidget);
      expect(tester.takeException(), isNull);

      final payload = WidgetDataProvider(catalog: catalog).build(
        events: const <AppEvent>[],
        now: DateTime.now(),
      );
      final offConfig = WidgetConfig.defaultsFor(WidgetSize.large).copyWith(
        showPhongThuy: false,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(
            body: SizedBox(
              width: 360,
              height: 360,
              child: WidgetPreview(
                config: offConfig,
                payload: payload,
                now: DateTime.now(),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.textContaining('Thần ngày:'), findsNothing);
      expect(find.textContaining('Trực:'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('chọn cỡ chữ Lớn cho 4×4 không tràn và áp dụng tỉ lệ', (
      tester,
    ) async {
      final bridge = _FakeWidgetBridge();
      await pumpStudio(tester, bridge: bridge, events: const <AppEvent>[]);
      await tester.tap(find.text('4×4'));
      await tester.pump();

      final largeSegment = find.text('Lớn');
      await tester.scrollUntilVisible(
        largeSegment,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(largeSegment);
      await tester.pump();
      expect(tester.takeException(), isNull);

      await tester.drag(find.byType(Scrollable).first, const Offset(0, 2000));
      await tester.pump();
      expect(find.textContaining('Cỡ chữ Lớn'), findsOneWidget);
      final preview = find.byType(WidgetPreview);
      expect(preview, findsOneWidget);
      final mediaQuery = find.descendant(
        of: preview,
        matching: find.byType(MediaQuery),
      );
      expect(mediaQuery, findsOneWidget);
      expect(
        tester.widget<MediaQuery>(mediaQuery).data.textScaler.scale(10),
        closeTo(11.5, 0.001),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('Preview Studio hiển thị và sửa hồ sơ theo instance', (
      tester,
    ) async {
      final instance = const WidgetInstanceInfo(
        id: 'ios:LichVietWidget:0',
        size: WidgetSize.medium,
        profileId: 'instance:ios:LichVietWidget:0',
      );
      final baseConfig = WidgetConfig.defaultsFor(WidgetSize.medium);
      final instanceConfig = baseConfig.copyWith(
        profileId: instance.profileId,
        colorTheme: WidgetColorTheme.champagne,
      );
      final bridge = _FakeWidgetBridge()
        ..instances = <WidgetInstanceInfo>[instance];
      bridge.instanceConfigs[instance.id] = instanceConfig;
      await pumpStudio(tester, bridge: bridge, events: const <AppEvent>[]);

      final chip = find.text('2×2 • ios:LichVietWidget:0');
      await tester.scrollUntilVisible(
        chip,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(chip);
      await tester.pump();
      expect(
        find.textContaining('Widget 2×2 • Vàng champagne'),
        findsOneWidget,
      );

      final darkOption = find.text('Tối');
      await tester.scrollUntilVisible(
        darkOption,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(darkOption);
      await tester.pump();

      final saveButton = find.text('Lưu cấu hình');
      await tester.scrollUntilVisible(
        saveButton,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(saveButton);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        bridge.instanceConfigs[instance.id]?.themeMode,
        WidgetThemeMode.dark,
      );
      final stored = await SharedPreferences.getInstance();
      expect(
        stored.getString(WidgetConfigStore.prefsKey),
        contains('instance:ios:LichVietWidget:0'),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('Preview Studio dùng profileId của widget đã chọn', (
      tester,
    ) async {
      final store = WidgetConfigStore();
      final mediumId = WidgetConfig.profileIdForSize(WidgetSize.medium);
      await store.saveProfile(
        WidgetConfig.defaultsFor(WidgetSize.medium).copyWith(
          colorTheme: WidgetColorTheme.ivory,
        ),
      );
      final bridge = _FakeWidgetBridge()
        ..instances = const <WidgetInstanceInfo>[
          WidgetInstanceInfo(
            id: 'ios:LichVietWidget:1',
            size: WidgetSize.medium,
            profileId: 'size:2x2',
          ),
        ];
      await pumpStudio(tester, bridge: bridge, events: const <AppEvent>[]);

      final chip = find.text('2×2 • ios:LichVietWidget:1');
      await tester.scrollUntilVisible(
        chip,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(chip);
      await tester.pump();
      expect(
        find.textContaining('Widget 2×2 • Trắng ngà'),
        findsOneWidget,
      );
      final reloaded = await store.loadAll();
      expect(reloaded[mediumId]?.colorTheme, WidgetColorTheme.ivory);
      expect(tester.takeException(), isNull);
    });

    testWidgets('deep link từ widget mở màn hình chi tiết ngày', (
      tester,
    ) async {
      final appDb = AppDatabase(
        databasePath: ':memory:',
        databaseFactoryOverride: databaseFactoryFfi,
      );
      addTearDown(appDb.close);
      await tester.binding.setSurfaceSize(const Size(900, 2000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            appDatabaseProvider.overrideWithValue(appDb),
            widgetBridgeProvider.overrideWithValue(_FakeWidgetBridge()),
          ],
          child: const LichVietApp(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      await tester.binding.handlePushRoute('/widget/day/2025-03-10');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(DayDetailScreen), findsOneWidget);
      expect(find.textContaining('10/03/2025'), findsWidgets);
    });
  });
}
