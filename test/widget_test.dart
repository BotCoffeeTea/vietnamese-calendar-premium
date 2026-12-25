import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vietnamese_calendar_premium/app/app.dart';
import 'package:vietnamese_calendar_premium/app/app_navigation_bar.dart';
import 'package:vietnamese_calendar_premium/core/database/app_database.dart';
import 'package:vietnamese_calendar_premium/core/providers.dart';
import 'package:vietnamese_calendar_premium/core/theme/app_theme.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/lich_phap_catalog.dart';
import 'package:vietnamese_calendar_premium/features/events/data/event_repository.dart';
import 'package:vietnamese_calendar_premium/features/events/data/reminder_scheduler.dart';
import 'package:vietnamese_calendar_premium/features/events/domain/event_models.dart';
import 'package:vietnamese_calendar_premium/features/events/domain/event_occurrence.dart';
import 'package:vietnamese_calendar_premium/features/prayer_library/domain/prayer_article.dart';
import 'package:vietnamese_calendar_premium/features/widget/data/widget_bridge.dart';
import 'package:vietnamese_calendar_premium/features/widget/data/widget_config_store.dart';
import 'package:vietnamese_calendar_premium/features/widget/data/widget_update_manager.dart';

class _EmptyEventRepository extends EventRepository {
  _EmptyEventRepository() : super(AppDatabase.instance);

  @override
  Future<List<AppEvent>> getAll({bool includeDeleted = false}) async =>
      const <AppEvent>[];
}

class _NoopReminderScheduler extends ReminderScheduler {
  _NoopReminderScheduler()
      : super(AppDatabase.instance, EventRepository(AppDatabase.instance));

  @override
  Future<void> syncAll({
    required bool enabled,
    bool notifyChange = true,
  }) async {}
}

class _NoopWidgetUpdateManager extends WidgetUpdateManager {
  _NoopWidgetUpdateManager()
      : super(
          bridge: const MethodChannelWidgetBridge(),
          configStore: WidgetConfigStore(),
        );

  @override
  Future<void> refresh({
    required List<AppEvent> events,
    LichPhapCatalog? catalog,
    bool requestUpdate = true,
  }) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'theme_mode': 'light',
      'font_scale': 1.0,
      'weather_enabled': false,
      'notifications_enabled': false,
    });
  });

  testWidgets('ứng dụng mở màn hình mới và có đủ 5 mục điều hướng', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          eventRepositoryProvider.overrideWithValue(_EmptyEventRepository()),
          eventsProvider.overrideWith((ref) async => const <AppEvent>[]),
          upcomingEventsProvider.overrideWith(
            (ref) async => const <EventOccurrence>[],
          ),
          occurrencesOnDateProvider.overrideWith(
            (ref, date) async => const <EventOccurrence>[],
          ),
          prayerFavoritesProvider.overrideWith((ref) async => const <String>{}),
          prayerRecentProvider.overrideWith((ref) async => const <String>[]),
          personalPrayerArticlesProvider.overrideWith(
            (ref) async => const <PrayerArticle>[],
          ),
          weatherProvider.overrideWith((ref) async => null),
          reminderSchedulerProvider.overrideWithValue(_NoopReminderScheduler()),
          widgetUpdateManagerProvider.overrideWithValue(
            _NoopWidgetUpdateManager(),
          ),
        ],
        child: const LichVietApp(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Lịch Việt Nam'), findsOneWidget);
    expect(find.text('Hôm nay'), findsWidgets);
    expect(find.text('Lịch'), findsOneWidget);
    expect(find.text('Sự kiện'), findsWidgets);
    expect(find.text('Văn khấn'), findsWidgets);
    expect(find.text('Cài đặt'), findsWidgets);

    // Hủy cây widget để không còn provider nào phát sinh truy vấn sau test.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('thanh điều hướng có đủ 5 mục và phát lựa chọn tab', (
    tester,
  ) async {
    var selectedIndex = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          bottomNavigationBar: AppNavigationBar(
            selectedIndex: selectedIndex,
            onDestinationSelected: (value) => selectedIndex = value,
          ),
        ),
      ),
    );

    expect(find.text('Hôm nay'), findsOneWidget);
    expect(find.text('Lịch'), findsOneWidget);
    expect(find.text('Sự kiện'), findsOneWidget);
    expect(find.text('Văn khấn'), findsOneWidget);
    expect(find.text('Cài đặt'), findsOneWidget);

    await tester.tap(find.text('Lịch'));
    expect(selectedIndex, 1);
  });
}
