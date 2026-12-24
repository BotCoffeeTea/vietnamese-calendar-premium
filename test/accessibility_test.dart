import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:vietnamese_calendar_premium/core/database/app_database.dart';
import 'package:vietnamese_calendar_premium/core/providers.dart';
import 'package:vietnamese_calendar_premium/core/theme/app_theme.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/lich_phap_catalog.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/solar_date.dart';
import 'package:vietnamese_calendar_premium/features/calendar/presentation/calendar_screen.dart';
import 'package:vietnamese_calendar_premium/features/calendar/presentation/lunar_year_screen.dart';
import 'package:vietnamese_calendar_premium/features/calendar/presentation/today_overview_screen.dart';
import 'package:vietnamese_calendar_premium/features/calendar/presentation/year_view.dart';
import 'package:vietnamese_calendar_premium/features/events/domain/event_models.dart';
import 'package:vietnamese_calendar_premium/features/events/domain/event_occurrence.dart';
import 'package:vietnamese_calendar_premium/features/events/presentation/events_screen.dart';
import 'package:vietnamese_calendar_premium/features/events/presentation/events_year_screen.dart';
import 'package:vietnamese_calendar_premium/features/notes/domain/note_item.dart';
import 'package:vietnamese_calendar_premium/features/prayer_library/data/prayer_library.dart';
import 'package:vietnamese_calendar_premium/features/prayer_library/data/prayer_repository.dart';
import 'package:vietnamese_calendar_premium/features/prayer_library/domain/prayer_article.dart';
import 'package:vietnamese_calendar_premium/features/prayer_library/presentation/prayer_detail_screen.dart';
import 'package:vietnamese_calendar_premium/features/prayer_library/presentation/prayer_list_screen.dart';
import 'package:vietnamese_calendar_premium/features/settings/presentation/settings_screen.dart';
import 'package:vietnamese_calendar_premium/features/utilities/presentation/good_days_screen.dart';
import 'package:vietnamese_calendar_premium/features/utilities/presentation/utilities_screen.dart';
import 'package:vietnamese_calendar_premium/features/weather/domain/weather_models.dart';

const Size _narrowSize = Size(320, 3200);

Future<void> _pumpScaled(
  WidgetTester tester,
  Widget home, {
  List<Override> overrides = const <Override>[],
  ThemeMode themeMode = ThemeMode.light,
  Size size = _narrowSize,
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: themeMode,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: const TextScaler.linear(2.0),
          ),
          child: child!,
        ),
        home: home,
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(const Duration(milliseconds: 300));
  expect(tester.takeException(), isNull);
}

void _expectIconButtonsLabelled(WidgetTester tester) {
  for (final button in tester.widgetList<IconButton>(find.byType(IconButton))) {
    expect(
      button.tooltip?.trim(),
      isNotEmpty,
      reason: 'Nút biểu tượng cần tooltip/nhãn trợ năng',
    );
  }
}

bool _hasSemanticLabel(WidgetTester tester, String needle) {
  return find
      .byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            (widget.properties.label ?? '').contains(needle),
      )
      .evaluate()
      .isNotEmpty;
}

AppEvent _event(String id, String title) {
  final today = SolarDate.fromDateTime(DateTime.now());
  return AppEvent(
    id: id,
    title: title,
    kind: EventKind.birthday,
    calendarType: CalendarType.solar,
    solarDate: today,
    category: EventCategory.birthday,
    createdAt: DateTime(2024, 1, 1),
    updatedAt: DateTime(2024, 1, 1),
    source: EventSource.personal,
  );
}

double _contrast(Color first, Color second) {
  final a = first.computeLuminance();
  final b = second.computeLuminance();
  final lighter = a > b ? a : b;
  final darker = a > b ? b : a;
  return (lighter + 0.05) / (darker + 0.05);
}

class _NoopPrayerRepository extends PrayerRepository {
  _NoopPrayerRepository() : super(AppDatabase.instance);

  @override
  Future<void> recordRead(String articleId) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    sqfliteFfiInit();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('flutter_tts'), (
      call,
    ) async {
      return 1;
    });
  });

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'theme_mode': 'light',
      'font_scale': 1.0,
      'weather_enabled': false,
      'notifications_enabled': false,
    });
  });

  testWidgets('Lịch không tràn với chữ 2.0 trên màn hình 320dp',
      (tester) async {
    final events = <AppEvent>[
      _event('a', 'Sinh nhật Minh'),
      _event('b', 'Kỷ niệm ngày cưới'),
    ];
    final today = SolarDate.fromDateTime(DateTime.now());
    await _pumpScaled(
      tester,
      const CalendarScreen(),
      overrides: <Override>[
        eventsProvider.overrideWith((ref) async => events),
        upcomingEventsProvider.overrideWith(
          (ref) async => <EventOccurrence>[
            EventOccurrence(event: events.first, date: today),
          ],
        ),
        occurrencesOnDateProvider.overrideWith(
          (ref, date) async => const <EventOccurrence>[],
        ),
        weatherProvider.overrideWith((ref) async => null),
      ],
    );
    expect(find.text('Lịch Việt Nam'), findsOneWidget);
    expect(find.byTooltip('Tổng quan hôm nay'), findsOneWidget);
    expect(find.byTooltip('Về hôm nay'), findsOneWidget);
    expect(find.byTooltip('Tháng trước'), findsOneWidget);
    expect(find.byTooltip('Tháng sau'), findsOneWidget);
    _expectIconButtonsLabelled(tester);
    expect(_hasSemanticLabel(tester, 'Xem chi tiết ngày'), isTrue);
  });

  testWidgets('Sự kiện không tràn với chữ 2.0 trên màn hình 320dp', (
    tester,
  ) async {
    final events = <AppEvent>[
      _event('a', 'Sinh nhật Minh'),
      _event('b', 'Kỷ niệm ngày cưới'),
    ];
    final today = SolarDate.fromDateTime(DateTime.now());
    await _pumpScaled(
      tester,
      const EventsScreen(),
      overrides: <Override>[
        eventsProvider.overrideWith((ref) async => events),
        upcomingEventsProvider.overrideWith(
          (ref) async => <EventOccurrence>[
            EventOccurrence(event: events.first, date: today),
            EventOccurrence(event: events[1], date: today.addDays(2)),
          ],
        ),
      ],
    );
    expect(find.text('Sự kiện'), findsOneWidget);
    expect(find.byTooltip('Sự kiện trong năm'), findsOneWidget);
    expect(find.byTooltip('Thêm sự kiện'), findsOneWidget);
    _expectIconButtonsLabelled(tester);
    expect(_hasSemanticLabel(tester, 'sửa sự kiện'), isTrue);
  });

  testWidgets('Văn khấn không tràn với chữ 2.0 trên màn hình 320dp', (
    tester,
  ) async {
    final articles = (await PrayerLibrary.load()).take(3).toList();
    await _pumpScaled(
      tester,
      const PrayerListScreen(),
      overrides: <Override>[
        prayerLibraryProvider.overrideWith((ref) async => articles),
        personalPrayerArticlesProvider.overrideWith(
          (ref) async => const <PrayerArticle>[],
        ),
        prayerFavoritesProvider.overrideWith((ref) async => const <String>{}),
        prayerRecentProvider.overrideWith((ref) async => const <String>[]),
      ],
    );
    expect(find.text('Văn khấn'), findsOneWidget);
    expect(find.byTooltip('Yêu thích'), findsWidgets);
    _expectIconButtonsLabelled(tester);
    expect(_hasSemanticLabel(tester, 'mở chi tiết bài văn khấn'), isTrue);
  });

  testWidgets('Tiện ích không tràn với chữ 2.0 trên màn hình 320dp', (
    tester,
  ) async {
    await _pumpScaled(tester, const UtilitiesScreen());
    expect(find.text('Tiện ích'), findsOneWidget);
    expect(_hasSemanticLabel(tester, 'Tìm ngày tốt theo việc'), isTrue);
    _expectIconButtonsLabelled(tester);
  });

  testWidgets('Cài đặt không tràn với chữ 2.0 trên màn hình 320dp', (
    tester,
  ) async {
    await _pumpScaled(tester, const SettingsScreen());
    expect(find.text('Cài đặt'), findsOneWidget);
    expect(find.text('Chế độ màu'), findsOneWidget);
    _expectIconButtonsLabelled(tester);
  });

  testWidgets('Tổng quan hôm nay không tràn với chữ 2.0 trên màn hình 320dp', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'theme_mode': 'light',
      'font_scale': 1.0,
      'weather_enabled': true,
      'notifications_enabled': false,
    });
    final weather = WeatherData(
      locationName: 'Hà Nội',
      latitude: 21.0278,
      longitude: 105.8342,
      fetchedAt: DateTime(2024, 2, 10, 8),
      current: const CurrentWeather(
        temperatureC: 25,
        feelsLikeC: 26,
        humidityPercent: 60,
        windSpeedKmh: 8,
        weatherCode: 0,
      ),
      daily: const <DailyForecast>[],
    );
    await _pumpScaled(
      tester,
      const TodayOverviewScreen(),
      overrides: <Override>[
        eventsProvider.overrideWith((ref) async => const <AppEvent>[]),
        upcomingEventsProvider.overrideWith(
          (ref) async => const <EventOccurrence>[],
        ),
        notesProvider.overrideWith((ref) async => const <NoteItem>[]),
        prayerLibraryProvider.overrideWith(
          (ref) async => const <PrayerArticle>[],
        ),
        weatherProvider.overrideWith((ref) async => weather),
      ],
    );
    expect(find.text('Tổng quan hôm nay'), findsOneWidget);
    expect(find.byTooltip('Làm mới'), findsOneWidget);
    _expectIconButtonsLabelled(tester);
    expect(_hasSemanticLabel(tester, 'mở chi tiết thời tiết'), isTrue);
  });

  testWidgets('Lịch âm năm không tràn với chữ 2.0 trên màn hình 320dp', (
    tester,
  ) async {
    await _pumpScaled(
      tester,
      const LunarYearScreen(initialLunarYear: 2025),
      size: const Size(320, 1400),
    );
    expect(find.text('Lịch âm năm'), findsOneWidget);
    expect(find.byTooltip('Năm âm trước'), findsOneWidget);
    expect(find.byTooltip('Năm âm sau'), findsOneWidget);
    _expectIconButtonsLabelled(tester);
    expect(_hasSemanticLabel(tester, 'Tháng Giêng'), isTrue);
  });

  testWidgets('Tìm ngày tốt theo việc không tràn với chữ 2.0', (tester) async {
    final catalog = await LichPhapCatalog.load();
    await _pumpScaled(
      tester,
      const GoodDaysScreen(),
      overrides: <Override>[
        lichPhapCatalogProvider.overrideWith((ref) async => catalog),
      ],
      size: const Size(320, 4000),
    );
    expect(find.text('Tìm ngày tốt theo việc'), findsOneWidget);
    expect(find.text('30 ngày'), findsOneWidget);
    _expectIconButtonsLabelled(tester);
    expect(_hasSemanticLabel(tester, 'xem chi tiết ngày'), isTrue);
  });

  testWidgets('Năm trước/năm sau trong lịch năm có nhãn và không tràn', (
    tester,
  ) async {
    await _pumpScaled(
      tester,
      const Scaffold(body: SingleChildScrollView(child: YearView())),
      size: const Size(320, 5000),
    );
    expect(find.byTooltip('Năm trước'), findsOneWidget);
    expect(find.byTooltip('Năm sau'), findsOneWidget);
    _expectIconButtonsLabelled(tester);
    expect(_hasSemanticLabel(tester, 'Tháng 1/'), isTrue);
  });

  testWidgets('Năm trước/năm sau trong sự kiện năm có nhãn và không tràn', (
    tester,
  ) async {
    await _pumpScaled(
      tester,
      const EventsYearScreen(),
      overrides: <Override>[
        eventsProvider.overrideWith((ref) async => const <AppEvent>[]),
      ],
      size: const Size(320, 1200),
    );
    expect(find.byTooltip('Năm trước'), findsOneWidget);
    expect(find.byTooltip('Năm sau'), findsOneWidget);
    _expectIconButtonsLabelled(tester);
  });

  testWidgets(
    'Màn hình chi tiết văn khấn có nhãn sao chép/yêu thích và không tràn',
    (tester) async {
      final article = (await PrayerLibrary.load()).first;
      await _pumpScaled(
        tester,
        PrayerDetailScreen(article: article),
        overrides: <Override>[
          prayerRepositoryProvider.overrideWith(
            (ref) => _NoopPrayerRepository(),
          ),
          prayerFavoritesProvider.overrideWith((ref) async => <String>{}),
          personalPrayerArticlesProvider.overrideWith(
            (ref) async => <PrayerArticle>[],
          ),
        ],
        size: const Size(320, 2600),
      );

      // This screen-level test validates accessible labels and layout only.
      // Repository persistence is covered by repository tests; use a no-op
      // repository here so asynchronous SQLite work cannot stall widget tests.
      final copyButton = find.text('Sao chép');
      // ListView lazily builds content below the initial viewport. Scroll in
      // bounded increments so the finder can discover the copy action without
      // an unbounded scrollUntilVisible loop.
      await tester.scrollUntilVisible(
        copyButton,
        400,
        scrollable: find.byType(Scrollable).first,
        maxScrolls: 30,
      );
      expect(copyButton, findsOneWidget);
      expect(find.byTooltip('Yêu thích'), findsOneWidget);
      _expectIconButtonsLabelled(tester);
    },
  );

  test('độ tương phản sáng/tối đạt mức đọc được', () {
    for (final theme in <ThemeData>[AppTheme.light(), AppTheme.dark()]) {
      final scheme = theme.colorScheme;
      final pairs = <(String, Color, Color)>[
        ('primary/onPrimary', scheme.primary, scheme.onPrimary),
        (
          'primaryContainer/onPrimaryContainer',
          scheme.primaryContainer,
          scheme.onPrimaryContainer,
        ),
        ('secondary/onSecondary', scheme.secondary, scheme.onSecondary),
        (
          'secondaryContainer/onSecondaryContainer',
          scheme.secondaryContainer,
          scheme.onSecondaryContainer,
        ),
        ('surface/onSurface', scheme.surface, scheme.onSurface),
        ('error/onError', scheme.error, scheme.onError),
      ];
      for (final (name, background, foreground) in pairs) {
        expect(
          _contrast(background, foreground),
          greaterThanOrEqualTo(4.5),
          reason: '${theme.brightness.name} $name',
        );
      }
    }
  });
}
