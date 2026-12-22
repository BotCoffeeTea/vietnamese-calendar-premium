import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:vietnamese_calendar_premium/core/database/app_database.dart';
import 'package:vietnamese_calendar_premium/core/providers.dart';
import 'package:vietnamese_calendar_premium/features/calendar/data/calendar_event_filter_store.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/calendar_event_filter.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/solar_date.dart';
import 'package:vietnamese_calendar_premium/features/calendar/presentation/calendar_screen.dart';
import 'package:vietnamese_calendar_premium/features/events/domain/event_models.dart';
import 'package:vietnamese_calendar_premium/features/events/domain/event_occurrence.dart';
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
  setUpAll(sqfliteFfiInit);

  group('CalendarEventFilter', () {
    final birthday = buildEvent(
      id: 'birthday',
      title: 'Sinh nhật Minh',
      kind: EventKind.birthday,
      calendarType: CalendarType.solar,
      category: EventCategory.birthday,
      source: EventSource.personal,
      solarDate: SolarDate(year: 2024, month: 2, day: 10),
    );
    final anniversary = buildEvent(
      id: 'anniversary',
      title: 'Kỷ niệm ngày cưới',
      kind: EventKind.anniversary,
      calendarType: CalendarType.solar,
      category: EventCategory.work,
      source: EventSource.calendar,
      solarDate: SolarDate(year: 2024, month: 2, day: 15),
    );
    final lunarMemorial = buildEvent(
      id: 'lunar-memorial',
      title: 'Giỗ cụ nội',
      kind: EventKind.deathAnniversary,
      calendarType: CalendarType.lunar,
      category: EventCategory.memorial,
      source: EventSource.personal,
      lunarDay: 15,
      lunarMonth: 1,
      lunarYear: 2024,
      repeatYearly: true,
    );
    final lunarTask = buildEvent(
      id: 'lunar-task',
      title: 'Nhắc việc rằm',
      kind: EventKind.lunarEvent,
      calendarType: CalendarType.lunar,
      category: EventCategory.family,
      source: EventSource.calendar,
      lunarDay: 15,
      lunarMonth: 1,
      lunarYear: 2024,
      repeatYearly: true,
    );

    test('mọi loại sự kiện khớp đúng một loại trong bộ lọc', () {
      for (final kind in EventKind.values) {
        final event = buildEvent(
          id: 'kind-${kind.name}',
          title: kind.label,
          kind: kind,
          calendarType: CalendarType.solar,
          category: EventCategory.other,
          source: kind.isPersonal ? EventSource.personal : EventSource.calendar,
          solarDate: SolarDate(year: 2024, month: 2, day: 10),
        );
        final matched = CalendarEventTypeFilter.values
            .where((type) => type.matches(event))
            .toList(growable: false);
        expect(matched, hasLength(1), reason: 'loại ${kind.name}');
      }
      expect(
        CalendarEventTypeFilter.values.map((type) => type.label),
        <String>['Giỗ', 'Sinh nhật', 'Kỷ niệm', 'Việc cần làm'],
      );
      expect(
        CalendarEventTypeFilter.task.matches(
          buildEvent(
            id: 'other',
            title: 'Việc cần làm',
            kind: EventKind.other,
            calendarType: CalendarType.solar,
            category: EventCategory.work,
            source: EventSource.calendar,
            solarDate: SolarDate(year: 2024, month: 2, day: 10),
          ),
        ),
        isTrue,
      );
      expect(CalendarEventTypeFilter.task.matches(lunarTask), isTrue);
    });

    test('mọi sự kiện khớp đúng một nguồn trong bộ lọc', () {
      for (final calendarType in CalendarType.values) {
        for (final source in EventSource.values) {
          final event = buildEvent(
            id: 'source-${source.name}-${calendarType.name}',
            title: 'Sự kiện',
            kind: EventKind.other,
            calendarType: calendarType,
            category: EventCategory.other,
            source: source,
            solarDate: SolarDate(year: 2024, month: 2, day: 10),
          );
          final matched = CalendarEventSourceFilter.values
              .where((filter) => filter.matches(event))
              .toList(growable: false);
          expect(
            matched,
            hasLength(1),
            reason: 'nguồn ${source.name}/${calendarType.name}',
          );
        }
      }
      expect(
        CalendarEventSourceFilter.values.map((value) => value.label),
        <String>['Lịch âm', 'Lịch dương', 'Cá nhân'],
      );
      expect(
        CalendarEventSourceFilter.lunar.matches(
          buildEvent(
            id: 'lunar',
            title: 'Sự kiện âm',
            kind: EventKind.lunarEvent,
            calendarType: CalendarType.lunar,
            category: EventCategory.other,
            source: EventSource.calendar,
            lunarDay: 1,
            lunarMonth: 1,
            lunarYear: 2024,
          ),
        ),
        isTrue,
      );
      expect(
        CalendarEventSourceFilter.personal.matches(lunarMemorial),
        isTrue,
      );
    });

    test('lọc kết hợp theo loại, nguồn và nhóm', () {
      final events = <AppEvent>[
        birthday,
        anniversary,
        lunarMemorial,
        lunarTask,
      ];
      expect(const CalendarEventFilter().isActive, isFalse);
      expect(const CalendarEventFilter().apply(events), events);

      const byType = CalendarEventFilter(
        types: <CalendarEventTypeFilter>{
          CalendarEventTypeFilter.birthday,
          CalendarEventTypeFilter.anniversary,
        },
      );
      expect(byType.isActive, isTrue);
      expect(byType.apply(events), <AppEvent>[birthday, anniversary]);

      const bySource = CalendarEventFilter(
        sources: <CalendarEventSourceFilter>{
          CalendarEventSourceFilter.personal,
        },
      );
      expect(bySource.apply(events), <AppEvent>[birthday, lunarMemorial]);

      const combined = CalendarEventFilter(
        types: <CalendarEventTypeFilter>{CalendarEventTypeFilter.birthday},
        sources: <CalendarEventSourceFilter>{
          CalendarEventSourceFilter.personal,
        },
        categories: <EventCategory>{EventCategory.birthday},
      );
      expect(combined.apply(events), <AppEvent>[birthday]);

      const byCategory = CalendarEventFilter(
        categories: <EventCategory>{EventCategory.memorial},
      );
      expect(byCategory.apply(events), <AppEvent>[lunarMemorial]);

      const noMatch = CalendarEventFilter(
        types: <CalendarEventTypeFilter>{CalendarEventTypeFilter.task},
        sources: <CalendarEventSourceFilter>{
          CalendarEventSourceFilter.lunar,
        },
        categories: <EventCategory>{EventCategory.work},
      );
      expect(noMatch.apply(events), isEmpty);
    });

    test('bật/tắt lựa chọn lọc và xóa lọc', () {
      var filter = const CalendarEventFilter();
      filter = filter.toggleType(CalendarEventTypeFilter.anniversary);
      expect(filter.types, <CalendarEventTypeFilter>{
        CalendarEventTypeFilter.anniversary,
      });
      expect(filter.isActive, isTrue);
      filter = filter.toggleSource(CalendarEventSourceFilter.solar);
      filter = filter.toggleCategory(EventCategory.work);
      expect(filter.isActive, isTrue);

      filter = filter.toggleType(CalendarEventTypeFilter.anniversary);
      expect(filter.types, isEmpty);
      expect(filter.sources, <CalendarEventSourceFilter>{
        CalendarEventSourceFilter.solar,
      });
      expect(filter.categories, <EventCategory>{EventCategory.work});
      expect(filter.isActive, isTrue);

      expect(CalendarEventFilter.none.isActive, isFalse);
      filter = filter.toggleSource(CalendarEventSourceFilter.solar);
      expect(filter.isActive, isTrue);
      filter = filter.toggleCategory(EventCategory.work);
      expect(filter.isActive, isFalse);
      expect(filter, CalendarEventFilter.none);
    });

    test('lưu và đọc JSON lựa chọn lọc, bỏ qua giá trị lạ', () {
      const filter = CalendarEventFilter(
        types: <CalendarEventTypeFilter>{
          CalendarEventTypeFilter.deathAnniversary,
          CalendarEventTypeFilter.task,
        },
        sources: <CalendarEventSourceFilter>{
          CalendarEventSourceFilter.personal,
        },
        categories: <EventCategory>{
          EventCategory.memorial,
          EventCategory.family,
        },
      );
      final json = filter.toJson();
      expect(json['types'], <String>['deathAnniversary', 'task']);
      expect(json['sources'], <String>['personal']);
      expect(json['categories'], <String>['memorial', 'family']);
      expect(CalendarEventFilter.fromJson(json), filter);

      expect(
        CalendarEventFilter.fromJson(<String, Object?>{
          'types': <Object?>['birthday', 'không tồn tại', 42],
          'sources': 'sai kiểu',
        }),
        const CalendarEventFilter(
          types: <CalendarEventTypeFilter>{CalendarEventTypeFilter.birthday},
        ),
      );
      expect(
        CalendarEventFilter.fromJson(const <String, Object?>{}),
        CalendarEventFilter.none,
      );
      expect(
        const CalendarEventFilter().hashCode,
        CalendarEventFilter.none.hashCode,
      );
    });

    test('đếm số lần xuất hiện khớp bộ lọc trong khoảng ngày', () {
      final events = <AppEvent>[
        birthday,
        anniversary,
        lunarMemorial,
        lunarTask,
      ];
      final start = SolarDate(year: 2024, month: 2, day: 1);
      final end = SolarDate(year: 2024, month: 2, day: 29);

      expect(
        countFilteredOccurrences(
          events: events,
          filter: CalendarEventFilter.none,
          start: start,
          end: end,
        ),
        greaterThanOrEqualTo(2),
      );
      expect(
        countFilteredOccurrences(
          events: events,
          filter: const CalendarEventFilter(
            types: <CalendarEventTypeFilter>{CalendarEventTypeFilter.birthday},
          ),
          start: start,
          end: end,
        ),
        1,
      );
      expect(
        countFilteredOccurrences(
          events: events,
          filter: const CalendarEventFilter(
            sources: <CalendarEventSourceFilter>{
              CalendarEventSourceFilter.solar,
            },
          ),
          start: start,
          end: end,
        ),
        1,
      );
      expect(
        countFilteredOccurrences(
          events: events,
          filter: const CalendarEventFilter(
            categories: <EventCategory>{EventCategory.work},
          ),
          start: start,
          end: end,
        ),
        1,
      );
      expect(
        countFilteredOccurrences(
          events: events,
          filter: const CalendarEventFilter(
            types: <CalendarEventTypeFilter>{CalendarEventTypeFilter.task},
          ),
          start: start,
          end: end,
        ),
        1,
      );
      expect(
        countFilteredOccurrences(
          events: events,
          filter: CalendarEventFilter.none,
          start: SolarDate(year: 2024, month: 3, day: 1),
          end: SolarDate(year: 2024, month: 3, day: 31),
        ),
        0,
      );
      expect(
        countFilteredOccurrences(
          events: events,
          filter: CalendarEventFilter.none,
          start: end,
          end: start,
        ),
        0,
      );
    });

    test('lọc danh sách lần xuất hiện theo bộ lọc', () {
      final items = <EventOccurrence>[
        EventOccurrence(
          event: birthday,
          date: SolarDate(year: 2024, month: 2, day: 10),
        ),
        EventOccurrence(
          event: anniversary,
          date: SolarDate(year: 2024, month: 2, day: 15),
        ),
      ];
      const filter = CalendarEventFilter(
        sources: <CalendarEventSourceFilter>{
          CalendarEventSourceFilter.personal,
        },
      );
      final filtered = filter.filterOccurrences(items);
      expect(filtered, hasLength(1));
      expect(filtered.first.event.id, 'birthday');
    });
  });

  group('CalendarEventFilterStore', () {
    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'theme_mode': 'light',
        'font_scale': 1.0,
        'weather_enabled': false,
      });
    });

    test('chưa lưu thì không lọc', () async {
      final store = CalendarEventFilterStore();
      expect(await store.load(), CalendarEventFilter.none);
    });

    test('lưu rồi đọc lại lựa chọn lọc', () async {
      final store = CalendarEventFilterStore();
      const filter = CalendarEventFilter(
        types: <CalendarEventTypeFilter>{
          CalendarEventTypeFilter.anniversary,
          CalendarEventTypeFilter.task,
        },
        sources: <CalendarEventSourceFilter>{
          CalendarEventSourceFilter.lunar,
          CalendarEventSourceFilter.personal,
        },
        categories: <EventCategory>{EventCategory.work},
      );
      await store.save(filter);
      expect(await store.load(), filter);

      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(CalendarEventFilterStore.prefsKey);
      expect(raw, isNotNull);
      expect(raw, contains('anniversary'));

      await store.save(CalendarEventFilter.none);
      expect(await store.load(), CalendarEventFilter.none);
      expect(prefs.getString(CalendarEventFilterStore.prefsKey), isNull);
    });

    test('dữ liệu lọc hỏng thì quay về không lọc', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        CalendarEventFilterStore.prefsKey: '{không phải JSON',
      });
      expect(
        await CalendarEventFilterStore().load(),
        CalendarEventFilter.none,
      );

      SharedPreferences.setMockInitialValues(<String, Object>{
        CalendarEventFilterStore.prefsKey: '["sai kiểu"]',
      });
      expect(
        await CalendarEventFilterStore().load(),
        CalendarEventFilter.none,
      );
    });

    test('lựa chọn lọc không nằm trong cài đặt đồng bộ E2EE', () async {
      final store = CalendarEventFilterStore();
      const filter = CalendarEventFilter(
        types: <CalendarEventTypeFilter>{CalendarEventTypeFilter.birthday},
        sources: <CalendarEventSourceFilter>{
          CalendarEventSourceFilter.personal,
        },
      );
      await store.save(filter);

      final settings = await SettingsStore().load();
      expect(settings.themeMode, ThemeMode.light);
      expect(settings.toJson().containsKey('types'), isFalse);
      expect(settings.toJson().containsKey('calendarEventFilter'), isFalse);
      expect(settings.toJson().containsKey('sources'), isFalse);
      expect(await CalendarEventFilterStore().load(), filter);

      await SettingsStore().save(
        AppSettings.defaults.copyWith(weatherEnabled: false, fontScale: 1.2),
      );
      expect(await CalendarEventFilterStore().load(), filter);
      final settingsAfter = await SharedPreferences.getInstance();
      expect(
        settingsAfter.getString(CalendarEventFilterStore.prefsKey),
        isNotNull,
      );
    });
  });

  group('Bộ lọc sự kiện trong tab Lịch', () {
    testWidgets(
      'lọc theo loại, hiển thị số lượng, xóa lọc và lưu lựa chọn trên thiết bị',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(900, 2800));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        SharedPreferences.setMockInitialValues(<String, Object>{
          'theme_mode': 'light',
          'font_scale': 1.0,
          'weather_enabled': false,
          'notifications_enabled': false,
        });
        final today = SolarDate.fromDateTime(DateTime.now());
        final birthday = buildEvent(
          id: 'birthday',
          title: 'Sinh nhật Minh',
          kind: EventKind.birthday,
          calendarType: CalendarType.solar,
          category: EventCategory.birthday,
          source: EventSource.personal,
          solarDate: today,
        );
        final anniversary = buildEvent(
          id: 'anniversary',
          title: 'Kỷ niệm ngày cưới',
          kind: EventKind.anniversary,
          calendarType: CalendarType.solar,
          category: EventCategory.work,
          source: EventSource.calendar,
          solarDate: today,
        );
        final appDb = AppDatabase(
          databasePath: ':memory:',
          databaseFactoryOverride: databaseFactoryFfi,
        );
        await tester.pumpWidget(
          ProviderScope(
            overrides: <Override>[
              appDatabaseProvider.overrideWithValue(appDb),
              eventsProvider.overrideWith(
                (ref) async => <AppEvent>[birthday, anniversary],
              ),
              upcomingEventsProvider.overrideWith(
                (ref) async => <EventOccurrence>[
                  EventOccurrence(event: birthday, date: today),
                  EventOccurrence(event: anniversary, date: today),
                ],
              ),
              occurrencesOnDateProvider.overrideWith(
                (ref, date) async => date == today
                    ? <EventOccurrence>[
                        EventOccurrence(event: birthday, date: today),
                        EventOccurrence(event: anniversary, date: today),
                      ]
                    : const <EventOccurrence>[],
              ),
              weatherProvider.overrideWith((ref) async => null),
            ],
            child: const MaterialApp(home: CalendarScreen()),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('Bộ lọc sự kiện'), findsOneWidget);
        expect(find.text('Tổng: 2 sự kiện'), findsOneWidget);
        expect(find.text('Xóa lọc'), findsNothing);
        expect(find.text('Sinh nhật Minh'), findsOneWidget);
        expect(find.text('Kỷ niệm ngày cưới'), findsOneWidget);

        await tester.tap(find.widgetWithText(FilterChip, 'Kỷ niệm'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.text('Đang lọc: 1 sự kiện'), findsOneWidget);
        expect(find.text('Xóa lọc'), findsOneWidget);
        expect(find.text('Sinh nhật Minh'), findsNothing);
        expect(find.text('Kỷ niệm ngày cưới'), findsOneWidget);
        final prefs = await SharedPreferences.getInstance();
        expect(
          prefs.getString(CalendarEventFilterStore.prefsKey),
          contains('anniversary'),
        );

        await tester.tap(find.byTooltip('Tháng sau'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.textContaining('Đang lọc:'), findsOneWidget);
        expect(find.text('Xóa lọc'), findsOneWidget);
        final chip = tester.widget<FilterChip>(
          find.widgetWithText(FilterChip, 'Kỷ niệm'),
        );
        expect(chip.selected, isTrue);

        await tester.tap(find.text('Xóa lọc'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.textContaining('Tổng:'), findsOneWidget);
        expect(find.text('Xóa lọc'), findsNothing);
        expect(prefs.getString(CalendarEventFilterStore.prefsKey), isNull);
        await appDb.close();
      },
    );

    testWidgets(
      'lọc theo nguồn và nhóm, đọc lại lựa chọn đã lưu và trạng thái rỗng',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(900, 2800));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        SharedPreferences.setMockInitialValues(<String, Object>{
          'theme_mode': 'light',
          'font_scale': 1.0,
          'weather_enabled': false,
          'notifications_enabled': false,
          CalendarEventFilterStore.prefsKey:
              '{"types":[],"sources":["personal"],"categories":[]}',
        });
        final today = SolarDate.fromDateTime(DateTime.now());
        final birthday = buildEvent(
          id: 'birthday',
          title: 'Sinh nhật Minh',
          kind: EventKind.birthday,
          calendarType: CalendarType.solar,
          category: EventCategory.birthday,
          source: EventSource.personal,
          solarDate: today,
        );
        final anniversary = buildEvent(
          id: 'anniversary',
          title: 'Kỷ niệm ngày cưới',
          kind: EventKind.anniversary,
          calendarType: CalendarType.solar,
          category: EventCategory.work,
          source: EventSource.calendar,
          solarDate: today,
        );
        final appDb = AppDatabase(
          databasePath: ':memory:',
          databaseFactoryOverride: databaseFactoryFfi,
        );
        await tester.pumpWidget(
          ProviderScope(
            overrides: <Override>[
              appDatabaseProvider.overrideWithValue(appDb),
              eventsProvider.overrideWith(
                (ref) async => <AppEvent>[birthday, anniversary],
              ),
              upcomingEventsProvider.overrideWith(
                (ref) async => <EventOccurrence>[
                  EventOccurrence(event: birthday, date: today),
                  EventOccurrence(event: anniversary, date: today),
                ],
              ),
              occurrencesOnDateProvider.overrideWith(
                (ref, date) async => date == today
                    ? <EventOccurrence>[
                        EventOccurrence(event: birthday, date: today),
                        EventOccurrence(event: anniversary, date: today),
                      ]
                    : const <EventOccurrence>[],
              ),
              weatherProvider.overrideWith((ref) async => null),
            ],
            child: const MaterialApp(home: CalendarScreen()),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // Lựa chọn đã lưu trên thiết bị được áp dụng ngay khi mở tab Lịch.
        expect(find.text('Đang lọc: 1 sự kiện'), findsOneWidget);
        expect(find.text('Xóa lọc'), findsOneWidget);
        expect(find.text('Sinh nhật Minh'), findsOneWidget);
        expect(find.text('Kỷ niệm ngày cưới'), findsNothing);
        final personalChip = tester.widget<FilterChip>(
          find.widgetWithText(FilterChip, 'Cá nhân'),
        );
        expect(personalChip.selected, isTrue);

        // Chọn thêm nhóm “Công việc”: sự kiện cá nhân không thuộc nhóm này.
        await tester.tap(find.widgetWithText(FilterChip, 'Công việc'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.text('Đang lọc: 0 sự kiện'), findsOneWidget);
        expect(find.text('Sinh nhật Minh'), findsNothing);
        expect(find.text('Kỷ niệm ngày cưới'), findsNothing);
        expect(
          find.text('Không có sự kiện sắp tới khớp bộ lọc.'),
          findsOneWidget,
        );

        await tester.tap(find.text('Xóa lọc'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.text('Tổng: 2 sự kiện'), findsOneWidget);
        expect(find.text('Xóa lọc'), findsNothing);
        expect(find.text('Sinh nhật Minh'), findsOneWidget);
        expect(find.text('Kỷ niệm ngày cưới'), findsOneWidget);
        await appDb.close();
      },
    );
  });
}
