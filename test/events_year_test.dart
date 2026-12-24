import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vietnamese_calendar_premium/core/providers.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/lunar_date.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/solar_date.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/vietnam_calendar_engine.dart';
import 'package:vietnamese_calendar_premium/features/events/domain/event_models.dart';
import 'package:vietnamese_calendar_premium/features/events/domain/event_occurrence.dart';
import 'package:vietnamese_calendar_premium/features/events/domain/event_recurrence.dart';
import 'package:vietnamese_calendar_premium/features/events/domain/event_year_overview.dart';
import 'package:vietnamese_calendar_premium/features/events/presentation/event_editor_screen.dart';
import 'package:vietnamese_calendar_premium/features/events/presentation/events_screen.dart';
import 'package:vietnamese_calendar_premium/features/events/presentation/events_year_screen.dart';
import 'package:vietnamese_calendar_premium/features/utilities/presentation/utilities_screen.dart';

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
    createdAt: DateTime(2024),
    updatedAt: DateTime(2024),
    source: source,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final birthday = buildEvent(
    id: 'birthday',
    title: 'Sinh nhật Minh',
    kind: EventKind.birthday,
    calendarType: CalendarType.solar,
    category: EventCategory.birthday,
    source: EventSource.personal,
    solarDate: SolarDate(year: 2024, month: 3, day: 2),
    repeatYearly: true,
  );
  final gio = buildEvent(
    id: 'gio',
    title: 'Giỗ cụ nội',
    kind: EventKind.deathAnniversary,
    calendarType: CalendarType.lunar,
    category: EventCategory.memorial,
    source: EventSource.personal,
    lunarDay: 15,
    lunarMonth: 7,
    lunarYear: 2024,
    repeatYearly: true,
  );
  final oneOff2025 = buildEvent(
    id: 'oneOff2025',
    title: 'Kỷ niệm ngày cưới',
    kind: EventKind.anniversary,
    calendarType: CalendarType.solar,
    category: EventCategory.work,
    source: EventSource.calendar,
    solarDate: SolarDate(year: 2025, month: 12, day: 20),
  );
  final oneOff2026 = buildEvent(
    id: 'oneOff2026',
    title: 'Họp lớp',
    kind: EventKind.other,
    calendarType: CalendarType.solar,
    category: EventCategory.other,
    source: EventSource.calendar,
    solarDate: SolarDate(year: 2026, month: 6, day: 10),
  );
  final allEvents = <AppEvent>[oneOff2026, gio, birthday, oneOff2025];

  group('EventYearOverview', () {
    test('tính lần xuất hiện trong năm bằng EventRecurrence', () {
      final occurrences = EventYearOverview.occurrencesFor(allEvents, 2025);

      final expectedBirthday = SolarDate(year: 2025, month: 3, day: 2);
      final expectedGio = VietnamCalendarEngine.lunarToSolar(
        const LunarDate(day: 15, month: 7, year: 2025),
      );
      expect(occurrences.length, 3);
      expect(occurrences[0].event.id, 'birthday');
      expect(occurrences[0].date, expectedBirthday);
      expect(occurrences[1].event.id, 'gio');
      expect(occurrences[1].date, expectedGio);
      expect(occurrences[2].event.id, 'oneOff2025');
      expect(occurrences[2].date, oneOff2025.solarDate);

      final start = SolarDate(year: 2025, month: 1, day: 1);
      final end = SolarDate(year: 2025, month: 12, day: 31);
      for (final event in allEvents) {
        final direct = EventRecurrence.occurrencesBetween(event, start, end);
        final actual =
            occurrences
                .where((item) => item.event.id == event.id)
                .map((item) => item.date)
                .toList();
        expect(actual, direct, reason: event.id);
        for (final date in actual) {
          expect(date.year, 2025);
        }
      }
    });

    test('nhóm theo tháng dương, sắp theo ngày và bỏ tháng trống', () {
      final occurrences = EventYearOverview.occurrencesFor(allEvents, 2025);
      final groups = EventYearOverview.monthsFor(allEvents, 2025);

      final expectedMonths =
          <int>{for (final item in occurrences) item.date.month}.toList()
            ..sort();
      expect(groups.map((group) => group.month).toList(), expectedMonths);

      final flattened = <String>[];
      for (final group in groups) {
        expect(group.name, 'Tháng ${group.month}');
        expect(group.occurrences, isNotEmpty);
        for (var index = 0; index < group.occurrences.length; index++) {
          final item = group.occurrences[index];
          expect(item.date.month, group.month);
          expect(item.date.year, 2025);
          if (index > 0) {
            final previous = group.occurrences[index - 1].date;
            expect(previous.compareTo(item.date), lessThanOrEqualTo(0));
          }
          flattened.add('${item.event.id}@${item.date.iso}');
        }
      }
      expect(
        flattened,
        occurrences.map((item) => '${item.event.id}@${item.date.iso}').toList(),
      );
      for (var index = 1; index < groups.length; index++) {
        expect(
          groups[index - 1].month < groups[index].month,
          isTrue,
          reason: groups[index].name,
        );
      }
    });

    test('cùng ngày sắp theo tiêu đề', () {
      final a = buildEvent(
        id: 'a',
        title: 'A sinh nhật',
        kind: EventKind.birthday,
        calendarType: CalendarType.solar,
        category: EventCategory.birthday,
        source: EventSource.personal,
        solarDate: SolarDate(year: 2024, month: 5, day: 5),
        repeatYearly: true,
      );
      final b = a.copyWith(id: 'b', title: 'B sinh nhật');
      final occurrences = EventYearOverview.occurrencesFor(<AppEvent>[
        b,
        a,
      ], 2025);
      expect(occurrences.map((item) => item.event.title).toList(), <String>[
        'A sinh nhật',
        'B sinh nhật',
      ]);
    });

    test('năm không có sự kiện trả về rỗng', () {
      expect(
        EventYearOverview.occurrencesFor(<AppEvent>[oneOff2026], 2025),
        isEmpty,
      );
      expect(
        EventYearOverview.monthsFor(<AppEvent>[oneOff2026], 2025),
        isEmpty,
      );
      expect(
        EventYearOverview.occurrencesFor(<AppEvent>[oneOff2025], 2026),
        isEmpty,
      );
    });

    test('ngoài phạm vi 1800–2199 báo lỗi', () {
      expect(
        () => EventYearOverview.occurrencesFor(<AppEvent>[], 1799),
        throwsRangeError,
      );
      expect(
        () => EventYearOverview.monthsFor(<AppEvent>[], 2200),
        throwsRangeError,
      );
    });
  });

  group('Màn hình Sự kiện trong năm', () {
    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'theme_mode': 'light',
        'font_scale': 1.0,
        'weather_enabled': false,
        'notifications_enabled': false,
      });
    });

    Future<void> pumpScreen(
      WidgetTester tester, {
      required List<AppEvent> events,
      int? initialYear,
    }) async {
      await tester.binding.setSurfaceSize(const Size(900, 4000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            eventsProvider.overrideWith((ref) async => events),
          ],
          child: MaterialApp(
            home: EventsYearScreen(
              key: ValueKey<int>(initialYear ?? -1),
              initialYear: initialYear,
            ),
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('hiển thị tổng số, nhóm tháng và dòng sự kiện', (tester) async {
      await pumpScreen(tester, events: allEvents, initialYear: 2025);

      expect(find.text('Sự kiện trong năm'), findsOneWidget);
      expect(find.text('Năm 2025'), findsOneWidget);
      expect(find.text('Sự kiện theo dương lịch'), findsOneWidget);
      expect(find.text('Tổng: 3 sự kiện trong năm 2025'), findsOneWidget);
      expect(find.text('Không có sự kiện trong năm 2025'), findsNothing);

      final occurrences = EventYearOverview.occurrencesFor(allEvents, 2025);
      final groups = EventYearOverview.monthsFor(allEvents, 2025);
      for (final group in groups) {
        expect(find.text(group.name), findsOneWidget);
      }
      for (final occurrence in occurrences) {
        final event = occurrence.event;
        final date = occurrence.date;
        expect(find.text(event.title), findsOneWidget, reason: event.title);
        expect(
          find.text(
            '${VietnamCalendarEngine.weekdayLabel(date.weekday)}, '
            '${date.display}',
          ),
          findsOneWidget,
          reason: event.title,
        );
        expect(
          find.text('Âm lịch: ${occurrence.lunarDate.display}'),
          findsOneWidget,
          reason: event.title,
        );
      }
      expect(find.text('Sinh nhật • Sinh nhật'), findsOneWidget);
      expect(find.text('Ngày giỗ • Giỗ, tưởng niệm'), findsOneWidget);
      expect(find.text('Kỷ niệm • Công việc'), findsOneWidget);
      expect(find.text('Họp lớp'), findsNothing);
    });

    testWidgets('chuyển năm trước/sau và giới hạn 1800–2199', (tester) async {
      await pumpScreen(tester, events: <AppEvent>[birthday], initialYear: 2025);
      expect(find.text('Năm 2025'), findsOneWidget);
      expect(find.text('Sinh nhật Minh'), findsOneWidget);

      await tester.tap(find.byTooltip('Năm sau'));
      await tester.pump();
      expect(find.text('Năm 2026'), findsOneWidget);
      expect(find.text('Tổng: 1 sự kiện trong năm 2026'), findsOneWidget);
      expect(find.text('Sinh nhật Minh'), findsOneWidget);

      await tester.tap(find.byTooltip('Năm trước'));
      await tester.pump();
      expect(find.text('Năm 2025'), findsOneWidget);

      await pumpScreen(tester, events: <AppEvent>[birthday], initialYear: 1800);
      expect(find.text('Năm 1800'), findsOneWidget);
      await tester.tap(find.byTooltip('Năm trước'));
      await tester.pump();
      expect(find.text('Năm 1800'), findsOneWidget);
      expect(find.text('Sinh nhật Minh'), findsOneWidget);

      await pumpScreen(tester, events: <AppEvent>[birthday], initialYear: 2199);
      expect(find.text('Năm 2199'), findsOneWidget);
      await tester.tap(find.byTooltip('Năm sau'));
      await tester.pump();
      expect(find.text('Năm 2199'), findsOneWidget);
      expect(find.text('Sinh nhật Minh'), findsOneWidget);
    });

    testWidgets('trạng thái rỗng khi năm không có sự kiện', (tester) async {
      await pumpScreen(
        tester,
        events: <AppEvent>[oneOff2026],
        initialYear: 2025,
      );

      expect(find.text('Không có sự kiện trong năm 2025'), findsOneWidget);
      expect(find.text('Tổng: 0 sự kiện trong năm 2025'), findsNothing);
      expect(find.text('Họp lớp'), findsNothing);
      expect(find.text('Tháng 6'), findsNothing);
    });

    testWidgets('chạm vào dòng mở EventEditorScreen để sửa', (tester) async {
      await pumpScreen(tester, events: <AppEvent>[birthday], initialYear: 2025);

      await tester.tap(find.text('Sinh nhật Minh'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(EventEditorScreen), findsOneWidget);
      final editor = tester.widget<EventEditorScreen>(
        find.byType(EventEditorScreen),
      );
      expect(editor.event?.id, 'birthday');
      expect(editor.initialDate, SolarDate(year: 2025, month: 3, day: 2));
    });

    testWidgets('mở được từ tab Tiện ích', (tester) async {
      await tester.binding.setSurfaceSize(const Size(900, 3000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            eventsProvider.overrideWith((ref) async => <AppEvent>[birthday]),
          ],
          child: const MaterialApp(home: UtilitiesScreen()),
        ),
      );
      await tester.pump();

      expect(find.text('Sự kiện trong năm'), findsOneWidget);
      await tester.tap(find.text('Sự kiện trong năm'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(EventsYearScreen), findsOneWidget);
      expect(find.text('Sinh nhật Minh'), findsOneWidget);
    });

    testWidgets('mở được từ thanh ứng dụng của tab Sự kiện', (tester) async {
      await tester.binding.setSurfaceSize(const Size(900, 2000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            eventsProvider.overrideWith((ref) async => <AppEvent>[birthday]),
            upcomingEventsProvider.overrideWith(
              (ref) async => const <EventOccurrence>[],
            ),
          ],
          child: const MaterialApp(home: EventsScreen()),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      await tester.tap(find.byTooltip('Sự kiện trong năm'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(EventsYearScreen), findsOneWidget);
      expect(find.text('Sinh nhật Minh'), findsOneWidget);
    });
  });
}
