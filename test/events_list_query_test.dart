import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vietnamese_calendar_premium/core/providers.dart';
import 'package:vietnamese_calendar_premium/core/widgets/surface_card.dart';
import 'package:vietnamese_calendar_premium/features/calendar/data/calendar_event_filter_store.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/calendar_event_filter.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/solar_date.dart';
import 'package:vietnamese_calendar_premium/features/events/data/events_query_store.dart';
import 'package:vietnamese_calendar_premium/features/events/domain/event_list_query.dart';
import 'package:vietnamese_calendar_premium/features/events/domain/event_list_sort.dart';
import 'package:vietnamese_calendar_premium/features/events/domain/event_models.dart';
import 'package:vietnamese_calendar_premium/features/events/domain/event_occurrence.dart';
import 'package:vietnamese_calendar_premium/features/events/presentation/events_screen.dart';
import 'package:vietnamese_calendar_premium/features/firebase_sync/data/settings_record_store.dart';
import 'package:vietnamese_calendar_premium/features/settings/data/settings_store.dart';
import 'package:vietnamese_calendar_premium/features/settings/domain/app_settings.dart';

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
  DateTime? createdAt,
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
    createdAt: createdAt ?? DateTime(2024),
    updatedAt: createdAt ?? DateTime(2024),
    source: source,
  );
}

Finder _listTitle(String title) {
  final rowCard = find.byWidgetPredicate(
    (widget) =>
        widget is SurfaceCard &&
        (widget.semanticLabel?.contains('sửa sự kiện') ?? false),
  );
  return find.descendant(of: rowCard, matching: find.text(title));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('EventListSort', () {
    final today = SolarDate(year: 2024, month: 2, day: 10);
    final birthday = buildEvent(
      id: 'birthday',
      title: 'Sinh nhật Minh',
      kind: EventKind.birthday,
      calendarType: CalendarType.solar,
      category: EventCategory.birthday,
      source: EventSource.personal,
      solarDate: SolarDate(year: 2024, month: 2, day: 12),
      createdAt: DateTime(2024, 1, 10),
    );
    final anniversary = buildEvent(
      id: 'anniversary',
      title: 'Kỷ niệm ngày cưới',
      kind: EventKind.anniversary,
      calendarType: CalendarType.solar,
      category: EventCategory.work,
      source: EventSource.calendar,
      solarDate: SolarDate(year: 2024, month: 2, day: 14),
      createdAt: DateTime(2024, 3, 10),
    );
    final gio = buildEvent(
      id: 'gio',
      title: 'Giỗ cụ nội',
      kind: EventKind.deathAnniversary,
      calendarType: CalendarType.solar,
      category: EventCategory.memorial,
      source: EventSource.personal,
      solarDate: SolarDate(year: 2024, month: 2, day: 16),
      createdAt: DateTime(2024, 2, 10),
    );
    final past = buildEvent(
      id: 'past',
      title: 'Đã qua',
      kind: EventKind.other,
      calendarType: CalendarType.solar,
      category: EventCategory.other,
      source: EventSource.calendar,
      solarDate: SolarDate(year: 2023, month: 1, day: 1),
      createdAt: DateTime(2023, 1, 1),
    );

    test('nhãn sắp xếp và đọc tên', () {
      expect(EventListSort.values.map((sort) => sort.label), <String>[
        'Gần nhất',
        'Ngày tạo',
        'Tiêu đề',
      ]);
      expect(EventListSort.fromName('title'), EventListSort.title);
      expect(EventListSort.fromName('createdAt'), EventListSort.createdAt);
      expect(EventListSort.fromName(null), EventListSort.nextOccurrence);
      expect(
        EventListSort.fromName('không tồn tại'),
        EventListSort.nextOccurrence,
      );
    });

    test('sắp xếp lần xuất hiện theo ngày, ngày tạo và tiêu đề', () {
      final items = <EventOccurrence>[
        EventOccurrence(
          event: gio,
          date: SolarDate(year: 2024, month: 2, day: 16),
        ),
        EventOccurrence(
          event: birthday,
          date: SolarDate(year: 2024, month: 2, day: 12),
        ),
        EventOccurrence(
          event: anniversary,
          date: SolarDate(year: 2024, month: 2, day: 14),
        ),
      ];
      expect(
        sortEventOccurrences(
          items,
          EventListSort.nextOccurrence,
        ).map((item) => item.event.id),
        <String>['birthday', 'anniversary', 'gio'],
      );
      expect(
        sortEventOccurrences(
          items,
          EventListSort.createdAt,
        ).map((item) => item.event.id),
        <String>['anniversary', 'gio', 'birthday'],
      );
      expect(
        sortEventOccurrences(
          items,
          EventListSort.title,
        ).map((item) => item.event.id),
        <String>['gio', 'anniversary', 'birthday'],
      );
    });

    test('so sánh tiêu đề tiếng Việt bỏ dấu, không phân biệt hoa thường', () {
      expect(compareEventTitles('Đã qua', 'Giỗ cụ nội'), lessThan(0));
      expect(compareEventTitles('gia đình', 'Giỗ cụ nội'), lessThan(0));
      expect(compareEventTitles('ánh', 'Bình'), lessThan(0));
      expect(compareEventTitles('sinh nhật', 'Sinh nhật'), greaterThan(0));
      expect(compareEventTitles('Giỗ cụ nội', 'Giỗ cụ nội'), 0);
    });

    test('sắp xếp sự kiện trong tab Tất cả', () {
      final events = <AppEvent>[birthday, anniversary, gio, past];
      expect(
        sortAppEvents(
          events,
          EventListSort.nextOccurrence,
          today: today,
        ).map((event) => event.id),
        <String>['birthday', 'anniversary', 'gio', 'past'],
      );
      expect(
        sortAppEvents(
          events,
          EventListSort.createdAt,
          today: today,
        ).map((event) => event.id),
        <String>['anniversary', 'gio', 'birthday', 'past'],
      );
      expect(
        sortAppEvents(
          events,
          EventListSort.title,
          today: today,
        ).map((event) => event.id),
        <String>['past', 'gio', 'anniversary', 'birthday'],
      );
    });

    test('sự kiện cùng ngày xếp theo tiêu đề và không đổi danh sách gốc', () {
      final sameDayA = birthday.copyWith(
        title: 'B sinh nhật',
        solarDate: SolarDate(year: 2024, month: 2, day: 12),
      );
      final sameDayB = anniversary.copyWith(
        title: 'A kỷ niệm',
        solarDate: SolarDate(year: 2024, month: 2, day: 12),
      );
      final events = <AppEvent>[sameDayA, sameDayB];
      final sorted = sortAppEvents(
        events,
        EventListSort.nextOccurrence,
        today: today,
      );
      expect(sorted.map((event) => event.title), <String>[
        'A kỷ niệm',
        'B sinh nhật',
      ]);
      expect(events.first.title, 'B sinh nhật');
    });
  });

  group('EventListQuery', () {
    test('mặc định, bật/tắt bộ lọc, đổi sắp xếp và xóa lọc', () {
      const query = EventListQuery.defaults;
      expect(query.hasActiveFilter, isFalse);
      expect(query.isDefault, isTrue);
      expect(query.sort, EventListSort.nextOccurrence);

      var next = query
          .toggleType(CalendarEventTypeFilter.anniversary)
          .toggleSource(CalendarEventSourceFilter.lunar)
          .toggleCategory(EventCategory.work)
          .withSort(EventListSort.title);
      expect(next.hasActiveFilter, isTrue);
      expect(next.isDefault, isFalse);
      expect(next.filter.types, <CalendarEventTypeFilter>{
        CalendarEventTypeFilter.anniversary,
      });
      expect(next.filter.sources, <CalendarEventSourceFilter>{
        CalendarEventSourceFilter.lunar,
      });
      expect(next.filter.categories, <EventCategory>{EventCategory.work});
      expect(next.sort, EventListSort.title);

      next = next.clearFilter();
      expect(next.hasActiveFilter, isFalse);
      expect(next.filter, CalendarEventFilter.none);
      expect(next.sort, EventListSort.title);
      expect(next.isDefault, isFalse);

      next = next.withSort(EventListSort.nextOccurrence);
      expect(next.isDefault, isTrue);
    });

    test('lưu và đọc JSON, bỏ qua giá trị lạ', () {
      const query = EventListQuery(
        filter: CalendarEventFilter(
          types: <CalendarEventTypeFilter>{CalendarEventTypeFilter.task},
          sources: <CalendarEventSourceFilter>{
            CalendarEventSourceFilter.personal,
          },
          categories: <EventCategory>{EventCategory.family},
        ),
        sort: EventListSort.createdAt,
      );
      final json = query.toJson();
      expect(json['sort'], 'createdAt');
      expect(EventListQuery.fromJson(json), query);
      expect(
        EventListQuery.fromJson(<String, Object?>{
          'filter': <Object?>['sai'],
          'sort': 42,
        }),
        EventListQuery.defaults,
      );
      expect(
        EventListQuery.fromJson(const <String, Object?>{}),
        EventListQuery.defaults,
      );
      expect(query.hashCode, EventListQuery.fromJson(json).hashCode);
    });
  });

  group('EventsQueryStore', () {
    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'theme_mode': 'light',
        'font_scale': 1.0,
        'weather_enabled': false,
      });
    });

    test('mặc định và lưu/đọc lựa chọn lọc + sắp xếp', () async {
      final store = EventsQueryStore();
      expect(await store.load(), EventListQuery.defaults);

      const query = EventListQuery(
        filter: CalendarEventFilter(
          types: <CalendarEventTypeFilter>{CalendarEventTypeFilter.birthday},
          categories: <EventCategory>{EventCategory.birthday},
        ),
        sort: EventListSort.title,
      );
      await store.save(query);
      expect(await store.load(), query);
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(EventsQueryStore.prefsKey);
      expect(raw, isNotNull);
      expect(raw, contains('birthday'));
      expect(raw, contains('title'));

      await store.save(EventListQuery.defaults);
      expect(await store.load(), EventListQuery.defaults);
      expect(prefs.getString(EventsQueryStore.prefsKey), isNull);
    });

    test(
      'chỉ đổi sắp xếp vẫn được lưu, dữ liệu hỏng quay về mặc định',
      () async {
        final store = EventsQueryStore();
        const sortedOnly = EventListQuery(sort: EventListSort.createdAt);
        await store.save(sortedOnly);
        expect(await store.load(), sortedOnly);

        SharedPreferences.setMockInitialValues(<String, Object>{
          EventsQueryStore.prefsKey: '{không phải JSON',
        });
        expect(await store.load(), EventListQuery.defaults);

        SharedPreferences.setMockInitialValues(<String, Object>{
          EventsQueryStore.prefsKey: '["sai kiểu"]',
        });
        expect(await store.load(), EventListQuery.defaults);
      },
    );

    test('khóa riêng, không nằm trong AppSettings hay đồng bộ E2EE', () async {
      const query = EventListQuery(
        filter: CalendarEventFilter(
          types: <CalendarEventTypeFilter>{CalendarEventTypeFilter.anniversary},
        ),
        sort: EventListSort.title,
      );
      await EventsQueryStore().save(query);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(CalendarEventFilterStore.prefsKey), isNull);
      final settings = await SettingsStore().load();
      expect(settings.themeMode, ThemeMode.light);
      final json = settings.toJson();
      expect(
        json.keys.where((key) => key.toLowerCase().contains('query')),
        isEmpty,
      );
      expect(
        json.keys.where((key) => key.toLowerCase().contains('sort')),
        isEmpty,
      );
      expect(json.values, isNot(contains('title')));
      final synced = await SharedPreferencesSettingsStore().readSettings();
      expect(
        synced.keys.where((key) => key.toLowerCase().contains('query')),
        isEmpty,
      );
      expect(synced.values, isNot(contains('title')));
      expect(await EventsQueryStore().load(), query);

      await SettingsStore().save(AppSettings.defaults.copyWith(fontScale: 1.2));
      expect(await EventsQueryStore().load(), query);
    });
  });

  group('Tab Sự kiện lọc và sắp xếp', () {
    final today = SolarDate.fromDateTime(DateTime.now());
    final birthday = buildEvent(
      id: 'birthday',
      title: 'Sinh nhật Minh',
      kind: EventKind.birthday,
      calendarType: CalendarType.solar,
      category: EventCategory.birthday,
      source: EventSource.personal,
      solarDate: today.addDays(2),
      createdAt: DateTime(2024, 1, 10),
    );
    final anniversary = buildEvent(
      id: 'anniversary',
      title: 'Kỷ niệm ngày cưới',
      kind: EventKind.anniversary,
      calendarType: CalendarType.solar,
      category: EventCategory.work,
      source: EventSource.calendar,
      solarDate: today.addDays(4),
      createdAt: DateTime(2024, 3, 10),
    );
    final gio = buildEvent(
      id: 'gio',
      title: 'Giỗ cụ nội',
      kind: EventKind.deathAnniversary,
      calendarType: CalendarType.solar,
      category: EventCategory.memorial,
      source: EventSource.personal,
      solarDate: today.addDays(6),
      createdAt: DateTime(2024, 2, 10),
    );

    Future<void> pumpScreen(WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(900, 2000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            upcomingEventsProvider.overrideWith(
              (ref) async => <EventOccurrence>[
                EventOccurrence(event: gio, date: today.addDays(6)),
                EventOccurrence(event: birthday, date: today.addDays(2)),
                EventOccurrence(event: anniversary, date: today.addDays(4)),
              ],
            ),
            eventsProvider.overrideWith(
              (ref) async => <AppEvent>[gio, birthday, anniversary],
            ),
          ],
          child: const MaterialApp(home: EventsScreen()),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }

    testWidgets('lọc theo loại, xóa lọc và giữ lựa chọn khi đổi tab', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await pumpScreen(tester);

      expect(find.text('Bộ lọc & sắp xếp'), findsOneWidget);
      expect(find.text('Tổng: 3 sự kiện'), findsOneWidget);
      expect(find.text('Xóa lọc'), findsNothing);
      expect(_listTitle('Sinh nhật Minh'), findsOneWidget);
      expect(_listTitle('Kỷ niệm ngày cưới'), findsOneWidget);
      expect(_listTitle('Giỗ cụ nội'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilterChip, 'Kỷ niệm'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('Đang lọc: 1 sự kiện'), findsOneWidget);
      expect(find.text('Xóa lọc'), findsOneWidget);
      expect(_listTitle('Kỷ niệm ngày cưới'), findsOneWidget);
      expect(_listTitle('Sinh nhật Minh'), findsNothing);
      expect(_listTitle('Giỗ cụ nội'), findsNothing);
      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getString(EventsQueryStore.prefsKey),
        contains('anniversary'),
      );

      await tester.tap(find.text('Tất cả'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      final chip = tester.widget<FilterChip>(
        find.widgetWithText(FilterChip, 'Kỷ niệm'),
      );
      expect(chip.selected, isTrue);
      expect(find.text('Xóa lọc'), findsOneWidget);
      expect(find.text('Đang lọc: 1 sự kiện'), findsOneWidget);
      expect(_listTitle('Kỷ niệm ngày cưới'), findsOneWidget);
      expect(_listTitle('Sinh nhật Minh'), findsNothing);

      await tester.tap(find.text('Xóa lọc'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('Tổng: 3 sự kiện'), findsOneWidget);
      expect(find.text('Xóa lọc'), findsNothing);
      expect(_listTitle('Sinh nhật Minh'), findsOneWidget);
      expect(_listTitle('Giỗ cụ nội'), findsOneWidget);
      expect(prefs.getString(EventsQueryStore.prefsKey), isNull);
    });

    testWidgets('sắp xếp theo tiêu đề, ngày tạo và giữ khi đổi tab', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await pumpScreen(tester);

      // Mặc định: lần xuất hiện gần nhất (thứ tự override đã bị xáo trộn).
      expect(
        tester.getTopLeft(_listTitle('Sinh nhật Minh')).dy,
        lessThan(tester.getTopLeft(_listTitle('Kỷ niệm ngày cưới')).dy),
      );
      expect(
        tester.getTopLeft(_listTitle('Kỷ niệm ngày cưới')).dy,
        lessThan(tester.getTopLeft(_listTitle('Giỗ cụ nội')).dy),
      );

      await tester.tap(find.text('Tiêu đề'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(
        tester.getTopLeft(_listTitle('Giỗ cụ nội')).dy,
        lessThan(tester.getTopLeft(_listTitle('Kỷ niệm ngày cưới')).dy),
      );
      expect(
        tester.getTopLeft(_listTitle('Kỷ niệm ngày cưới')).dy,
        lessThan(tester.getTopLeft(_listTitle('Sinh nhật Minh')).dy),
      );
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(EventsQueryStore.prefsKey), contains('title'));

      await tester.tap(find.text('Tất cả'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      final sortButton = tester.widget<SegmentedButton<EventListSort>>(
        find.byType(SegmentedButton<EventListSort>),
      );
      expect(sortButton.selected, <EventListSort>{EventListSort.title});
      expect(
        tester.getTopLeft(_listTitle('Giỗ cụ nội')).dy,
        lessThan(tester.getTopLeft(_listTitle('Sinh nhật Minh')).dy),
      );

      await tester.tap(find.text('Ngày tạo'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(
        tester.getTopLeft(_listTitle('Kỷ niệm ngày cưới')).dy,
        lessThan(tester.getTopLeft(_listTitle('Giỗ cụ nội')).dy),
      );
      expect(
        tester.getTopLeft(_listTitle('Giỗ cụ nội')).dy,
        lessThan(tester.getTopLeft(_listTitle('Sinh nhật Minh')).dy),
      );
      expect(prefs.getString(EventsQueryStore.prefsKey), contains('createdAt'));
    });

    testWidgets('đọc lại lựa chọn đã lưu và trạng thái rỗng khi lọc hết', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        EventsQueryStore.prefsKey:
            '{"filter":{"types":["task"],"sources":[],"categories":[]},'
                '"sort":"title"}',
      });
      await pumpScreen(tester);

      expect(find.text('Đang lọc: 0 sự kiện'), findsOneWidget);
      expect(find.text('Xóa lọc'), findsOneWidget);
      expect(find.text('Không có sự kiện khớp bộ lọc'), findsOneWidget);
      final sortButton = tester.widget<SegmentedButton<EventListSort>>(
        find.byType(SegmentedButton<EventListSort>),
      );
      expect(sortButton.selected, <EventListSort>{EventListSort.title});

      await tester.tap(find.text('Xóa lọc'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('Tổng: 3 sự kiện'), findsOneWidget);
      expect(find.text('Xóa lọc'), findsNothing);
      expect(_listTitle('Sinh nhật Minh'), findsOneWidget);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(EventsQueryStore.prefsKey), contains('title'));
      final sortAfter = tester.widget<SegmentedButton<EventListSort>>(
        find.byType(SegmentedButton<EventListSort>),
      );
      expect(sortAfter.selected, <EventListSort>{EventListSort.title});
    });
  });
}
