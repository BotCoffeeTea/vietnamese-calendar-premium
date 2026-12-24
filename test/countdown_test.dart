import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vietnamese_calendar_premium/core/providers.dart';
import 'package:vietnamese_calendar_premium/core/theme/app_theme.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/solar_date.dart';
import 'package:vietnamese_calendar_premium/features/calendar/presentation/today_overview_screen.dart';
import 'package:vietnamese_calendar_premium/features/events/domain/event_countdown.dart';
import 'package:vietnamese_calendar_premium/features/events/domain/event_models.dart';
import 'package:vietnamese_calendar_premium/features/events/domain/event_occurrence.dart';
import 'package:vietnamese_calendar_premium/features/events/presentation/event_countdown_card.dart';
import 'package:vietnamese_calendar_premium/features/events/presentation/events_screen.dart';
import 'package:vietnamese_calendar_premium/features/notes/domain/note_item.dart';
import 'package:vietnamese_calendar_premium/features/prayer_library/domain/prayer_article.dart';

AppEvent _event({
  required String id,
  required String title,
  required SolarDate solarDate,
  EventKind kind = EventKind.birthday,
  EventCategory category = EventCategory.birthday,
  bool repeatYearly = false,
}) {
  return AppEvent(
    id: id,
    title: title,
    kind: kind,
    calendarType: CalendarType.solar,
    solarDate: solarDate,
    repeatYearly: repeatYearly,
    category: category,
    createdAt: DateTime(2024, 1, 1),
    updatedAt: DateTime(2024, 1, 1),
    source: EventSource.personal,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('upcomingEventCountdowns', () {
    final today = SolarDate(year: 2025, month: 3, day: 10);

    test('gồm hôm nay, sắp theo ngày gần nhất và bỏ qua sự kiện đã qua', () {
      final past = _event(
        id: 'past',
        title: 'Đã qua',
        solarDate: today.addDays(-2),
      );
      final todayEvent = _event(
        id: 'today',
        title: 'Lễ hôm nay',
        solarDate: today,
      );
      final birthday = _event(
        id: 'birthday',
        title: 'Sinh nhật Minh',
        solarDate: const SolarDate(year: 2000, month: 3, day: 12),
        repeatYearly: true,
      );
      final future = _event(
        id: 'future',
        title: 'Giỗ cụ nội',
        kind: EventKind.deathAnniversary,
        category: EventCategory.memorial,
        solarDate: today.addDays(5),
      );
      final deleted = _event(
        id: 'deleted',
        title: 'Đã xóa',
        solarDate: today.addDays(1),
      ).copyWith(deletedAt: DateTime(2025, 1, 1));

      final countdowns = upcomingEventCountdowns(<AppEvent>[
        future,
        past,
        deleted,
        birthday,
        todayEvent,
      ], today);

      expect(countdowns.map((item) => item.event.id).toList(), <String>[
        'today',
        'birthday',
        'future',
      ]);
      expect(countdowns[0].date, today);
      expect(countdowns[0].daysRemaining, 0);
      expect(
        countdowns[1].date,
        const SolarDate(year: 2025, month: 3, day: 12),
      );
      expect(countdowns[1].daysRemaining, 2);
      expect(countdowns[2].daysRemaining, 5);
    });

    test('cùng ngày sắp theo tiêu đề rồi mã và hỗ trợ giới hạn', () {
      final b = _event(id: 'b', title: 'B', solarDate: today);
      final a2 = _event(id: 'a2', title: 'A', solarDate: today);
      final a1 = _event(id: 'a1', title: 'A', solarDate: today);

      final sorted = upcomingEventCountdowns(<AppEvent>[b, a2, a1], today);
      expect(sorted.map((item) => item.event.id).toList(), <String>[
        'a1',
        'a2',
        'b',
      ]);
      final limited = upcomingEventCountdowns(
        <AppEvent>[b, a2, a1],
        today,
        limit: 2,
      );
      expect(limited.map((item) => item.event.id).toList(), <String>[
        'a1',
        'a2',
      ]);
    });

    test('sự kiện âm lịch lặp năm cũng được tính ngày còn lại', () {
      final lunar = AppEvent(
        id: 'lunar',
        title: 'Giỗ âm',
        kind: EventKind.deathAnniversary,
        calendarType: CalendarType.lunar,
        lunarDay: 15,
        lunarMonth: 7,
        lunarYear: 2020,
        repeatYearly: true,
        category: EventCategory.memorial,
        createdAt: DateTime(2020, 1, 1),
        updatedAt: DateTime(2020, 1, 1),
        source: EventSource.personal,
      );
      final countdowns = upcomingEventCountdowns(<AppEvent>[lunar], today);
      expect(countdowns, hasLength(1));
      expect(countdowns.single.date.compareTo(today), greaterThanOrEqualTo(0));
      expect(
        countdowns.single.daysRemaining,
        countdowns.single.date.differenceInDays(today),
      );
    });

    test('nhãn số ngày còn lại và ngày hôm nay', () {
      expect(countdownDaysLabel(0), 'Hôm nay');
      expect(countdownDaysLabel(1), 'Còn 1 ngày');
      expect(countdownDaysLabel(12), 'Còn 12 ngày');
    });
  });

  group('EventCountdownCard', () {
    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'theme_mode': 'light',
        'font_scale': 1.0,
        'weather_enabled': false,
        'notifications_enabled': false,
      });
    });

    Future<void> pumpCard(
      WidgetTester tester, {
      required List<AppEvent> events,
      required SolarDate today,
      ThemeData? theme,
    }) async {
      await tester.binding.setSurfaceSize(const Size(900, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            eventsProvider.overrideWith((ref) async => events),
          ],
          child: MaterialApp(
            theme: theme ?? AppTheme.light(),
            home: Scaffold(
              body: SingleChildScrollView(
                child: EventCountdownCard(today: today),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }

    testWidgets('hiển thị tên, ngày tới, số ngày còn lại và bỏ qua đã qua', (
      tester,
    ) async {
      final today = SolarDate.fromDateTime(DateTime.now());
      final todayEvent = _event(
        id: 'today',
        title: 'Sinh nhật Minh',
        solarDate: today,
      );
      final future = _event(
        id: 'future',
        title: 'Giỗ cụ nội',
        kind: EventKind.deathAnniversary,
        category: EventCategory.memorial,
        solarDate: today.addDays(4),
      );
      final past = _event(
        id: 'past',
        title: 'Đã qua',
        solarDate: today.addDays(-3),
      );
      await pumpCard(
        tester,
        events: <AppEvent>[future, past, todayEvent],
        today: today,
      );

      expect(find.text('Đếm ngược ngày quan trọng'), findsOneWidget);
      expect(find.text('Sinh nhật Minh'), findsOneWidget);
      expect(find.text('Giỗ cụ nội'), findsOneWidget);
      expect(find.text('Đã qua'), findsNothing);
      expect(find.text('Hôm nay'), findsOneWidget);
      expect(find.text('Còn 4 ngày'), findsOneWidget);
      expect(find.text('Sinh nhật • ${today.display}'), findsOneWidget);
      expect(
        find.text('Ngày giỗ • ${today.addDays(4).display}'),
        findsOneWidget,
      );
      expect(
        tester.getTopLeft(find.text('Sinh nhật Minh')).dy <
            tester.getTopLeft(find.text('Giỗ cụ nội')).dy,
        isTrue,
      );
    });

    testWidgets('trạng thái rỗng khi không có sự kiện sắp tới', (tester) async {
      final today = SolarDate.fromDateTime(DateTime.now());
      final past = _event(
        id: 'past',
        title: 'Đã qua',
        solarDate: today.addDays(-1),
      );
      await pumpCard(tester, events: <AppEvent>[past], today: today);

      expect(
        find.text('Chưa có ngày quan trọng sắp tới để đếm ngược.'),
        findsOneWidget,
      );
      expect(find.text('Đã qua'), findsNothing);
    });

    testWidgets('hiển thị ở chế độ tối', (tester) async {
      final today = SolarDate.fromDateTime(DateTime.now());
      final upcoming = _event(
        id: 'upcoming',
        title: 'Sinh nhật Minh',
        solarDate: today,
      );
      await pumpCard(
        tester,
        events: <AppEvent>[upcoming],
        today: today,
        theme: AppTheme.dark(),
      );

      expect(find.text('Sinh nhật Minh'), findsOneWidget);
      expect(find.text('Hôm nay'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('thẻ đếm ngược có trong Tổng quan hôm nay và tab Sự kiện', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(900, 2400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final today = SolarDate.fromDateTime(DateTime.now());
      final upcoming = _event(
        id: 'upcoming',
        title: 'Sinh nhật Minh',
        solarDate: today.addDays(3),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            eventsProvider.overrideWith((ref) async => <AppEvent>[upcoming]),
            upcomingEventsProvider.overrideWith(
              (ref) async => <EventOccurrence>[
                EventOccurrence(event: upcoming, date: today.addDays(3)),
              ],
            ),
            notesProvider.overrideWith((ref) async => const <NoteItem>[]),
            prayerLibraryProvider.overrideWith(
              (ref) async => const <PrayerArticle>[],
            ),
            weatherProvider.overrideWith((ref) async => null),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const TodayOverviewScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Đếm ngược ngày quan trọng'), findsOneWidget);
      expect(find.text('Sinh nhật Minh'), findsWidgets);
      expect(find.text('Còn 3 ngày'), findsWidgets);

      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey<String>('events-tab-scope'),
          overrides: <Override>[
            eventsProvider.overrideWith((ref) async => <AppEvent>[upcoming]),
            upcomingEventsProvider.overrideWith(
              (ref) async => <EventOccurrence>[
                EventOccurrence(event: upcoming, date: today.addDays(3)),
              ],
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const EventsScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Đếm ngược ngày quan trọng'), findsOneWidget);
      expect(find.text('Sinh nhật Minh'), findsWidgets);
      expect(find.text('Còn 3 ngày'), findsOneWidget);
    });
  });
}
