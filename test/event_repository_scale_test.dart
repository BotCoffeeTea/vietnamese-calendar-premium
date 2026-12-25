import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:vietnamese_calendar_premium/core/database/app_database.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/solar_date.dart';
import 'package:vietnamese_calendar_premium/features/events/data/event_repository.dart';
import 'package:vietnamese_calendar_premium/features/events/domain/event_models.dart';

AppEvent _lunarEvent({
  required String id,
  required String title,
  required EventSource source,
  required DateTime updatedAt,
}) {
  return AppEvent(
    id: id,
    title: title,
    kind: EventKind.deathAnniversary,
    calendarType: CalendarType.lunar,
    lunarDay: 10,
    lunarMonth: 3,
    lunarYear: 2024,
    repeatYearly: false,
    category: EventCategory.memorial,
    createdAt: updatedAt,
    updatedAt: updatedAt,
    source: source,
  );
}

AppEvent _solarEvent({
  required String id,
  required String title,
  required SolarDate date,
  required DateTime updatedAt,
  bool repeatYearly = false,
}) {
  return AppEvent(
    id: id,
    title: title,
    kind: EventKind.solarEvent,
    calendarType: CalendarType.solar,
    solarDate: date,
    repeatYearly: repeatYearly,
    category: EventCategory.holiday,
    createdAt: updatedAt,
    updatedAt: updatedAt,
    source: EventSource.calendar,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(sqfliteFfiInit);

  test('đọc hàng trăm sự kiện hai bảng đúng thứ tự, lọc và đếm', () async {
    final appDb = AppDatabase(
      databasePath: ':memory:',
      databaseFactoryOverride: databaseFactoryFfi,
    );
    addTearDown(appDb.close);
    final repository = EventRepository(appDb);
    final base = DateTime(2024, 1, 1);
    final targetDate = SolarDate(year: 2024, month: 6, day: 10);
    final targetIds = <String>[
      'calendar-solar-0',
      'calendar-solar-1',
      'calendar-solar-2',
      'calendar-solar-3',
      'calendar-solar-4',
    ];

    final events = <AppEvent>[];
    for (var index = 0; index < 200; index++) {
      events.add(
        _lunarEvent(
          id: 'personal-$index',
          title: 'Giỗ $index',
          source: EventSource.personal,
          updatedAt: base.add(Duration(minutes: index)),
        ),
      );
    }
    for (var index = 0; index < targetIds.length; index++) {
      events.add(
        _solarEvent(
          id: targetIds[index],
          title: 'Lễ $index',
          date: targetDate,
          updatedAt: base.add(Duration(minutes: 300 + index)),
        ),
      );
    }
    for (var index = targetIds.length; index < 125; index++) {
      events.add(
        _solarEvent(
          id: 'calendar-solar-$index',
          title: 'Lễ lặp $index',
          date: SolarDate(year: 2024, month: 5, day: 2 + (index % 20)),
          repeatYearly: true,
          updatedAt: base.add(Duration(minutes: 300 + index)),
        ),
      );
    }
    for (var index = 125; index < 200; index++) {
      events.add(
        _lunarEvent(
          id: 'calendar-$index',
          title: 'Lễ âm $index',
          source: EventSource.calendar,
          updatedAt: base.add(Duration(minutes: 300 + index)),
        ),
      );
    }
    await repository.saveAll(events);
    await repository.softDelete(events.first);

    final stopwatch = Stopwatch()..start();
    final active = await repository.getAll();
    stopwatch.stop();
    expect(active.length, 399);
    expect(active.any((event) => event.id == 'personal-0'), isFalse);
    expect(active.first.id, 'calendar-199');
    for (var index = 1; index < active.length; index++) {
      expect(
        active[index - 1].updatedAt.compareTo(active[index].updatedAt) >= 0,
        isTrue,
      );
    }
    expect(stopwatch.elapsed, lessThan(const Duration(seconds: 10)));

    final all = await repository.getAll(includeDeleted: true);
    expect(all.length, 400);
    expect(all.any((event) => event.id == 'personal-0'), isTrue);
    expect(await repository.countActive(), 399);

    final occurrences = await repository.occurrencesOn(targetDate);
    expect(
      occurrences.map((occurrence) => occurrence.event.id),
      containsAll(targetIds),
    );
    expect(
      occurrences.every((occurrence) => occurrence.date == targetDate),
      isTrue,
    );

    final upcoming = await repository.upcoming(
      from: SolarDate(year: 2024, month: 5, day: 1),
      days: 365,
      limit: 100,
    );
    expect(upcoming.length, 100);
    for (var index = 1; index < upcoming.length; index++) {
      expect(
        upcoming[index - 1].date.compareTo(upcoming[index].date) <= 0,
        isTrue,
      );
    }

    await repository.softDelete(events[1]);
    expect(await repository.countActive(), 398);
  });
}
