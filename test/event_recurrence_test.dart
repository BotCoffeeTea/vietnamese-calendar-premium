import 'package:flutter_test/flutter_test.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/lunar_date.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/solar_date.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/vietnam_calendar_engine.dart';
import 'package:vietnamese_calendar_premium/features/events/domain/event_models.dart';
import 'package:vietnamese_calendar_premium/features/events/domain/event_recurrence.dart';

AppEvent buildEvent({
  required CalendarType calendarType,
  SolarDate? solarDate,
  int? lunarDay,
  int? lunarMonth,
  int? lunarYear,
  bool lunarLeap = false,
  bool repeatYearly = false,
  LeapPolicy leapPolicy = LeapPolicy.regular,
}) {
  return AppEvent(
    id: 'event-test',
    title: 'Sự kiện kiểm thử',
    kind: EventKind.other,
    calendarType: calendarType,
    solarDate: solarDate,
    lunarDay: lunarDay,
    lunarMonth: lunarMonth,
    lunarYear: lunarYear,
    lunarLeap: lunarLeap,
    repeatYearly: repeatYearly,
    leapPolicy: leapPolicy,
    category: EventCategory.other,
    createdAt: DateTime(2024),
    updatedAt: DateTime(2024),
    source: EventSource.calendar,
  );
}

void main() {
  group('EventRecurrence', () {
    test('sự kiện dương 29/2 chỉ lặp trong năm nhuận', () {
      final event = buildEvent(
        calendarType: CalendarType.solar,
        solarDate: SolarDate(year: 2024, month: 2, day: 29),
        repeatYearly: true,
      );
      final occurrences = EventRecurrence.occurrencesBetween(
        event,
        SolarDate(year: 2023, month: 1, day: 1),
        SolarDate(year: 2025, month: 12, day: 31),
      );
      expect(occurrences, <SolarDate>[
        SolarDate(year: 2024, month: 2, day: 29),
      ]);
    });

    test('sự kiện âm lặp hằng năm theo tháng thường', () {
      final event = buildEvent(
        calendarType: CalendarType.lunar,
        lunarDay: 15,
        lunarMonth: 8,
        lunarYear: 2023,
        repeatYearly: true,
      );
      final expected = VietnamCalendarEngine.lunarToSolar(
        const LunarDate(day: 15, month: 8, year: 2023),
      );
      final occurrences = EventRecurrence.occurrencesBetween(
        event,
        SolarDate(year: 2023, month: 1, day: 1),
        SolarDate(year: 2023, month: 12, day: 31),
      );
      expect(occurrences, <SolarDate>[expected]);
    });

    test('năm có tháng nhuận: chính sách Cả hai tạo hai lần', () {
      final event = buildEvent(
        calendarType: CalendarType.lunar,
        lunarDay: 15,
        lunarMonth: 4,
        lunarYear: 2020,
        repeatYearly: true,
        leapPolicy: LeapPolicy.both,
      );
      final regular = VietnamCalendarEngine.lunarToSolar(
        const LunarDate(day: 15, month: 4, year: 2020),
      );
      final leap = VietnamCalendarEngine.lunarToSolar(
        const LunarDate(day: 15, month: 4, year: 2020, isLeap: true),
      );
      final occurrences = EventRecurrence.occurrencesBetween(
        event,
        SolarDate(year: 2020, month: 1, day: 1),
        SolarDate(year: 2020, month: 12, day: 31),
      );
      expect(occurrences, <SolarDate>[regular, leap]);
    });

    test('năm có tháng nhuận: chính sách tháng thường bỏ tháng nhuận', () {
      final event = buildEvent(
        calendarType: CalendarType.lunar,
        lunarDay: 15,
        lunarMonth: 4,
        lunarYear: 2020,
        repeatYearly: true,
        leapPolicy: LeapPolicy.regular,
      );
      final regular = VietnamCalendarEngine.lunarToSolar(
        const LunarDate(day: 15, month: 4, year: 2020),
      );
      final leap = VietnamCalendarEngine.lunarToSolar(
        const LunarDate(day: 15, month: 4, year: 2020, isLeap: true),
      );
      final occurrences = EventRecurrence.occurrencesBetween(
        event,
        SolarDate(year: 2020, month: 1, day: 1),
        SolarDate(year: 2020, month: 12, day: 31),
      );
      expect(occurrences, <SolarDate>[regular]);
      expect(occurrences.contains(leap), isFalse);
    });

    test('năm có tháng nhuận: chính sách chỉ tháng nhuận', () {
      final event = buildEvent(
        calendarType: CalendarType.lunar,
        lunarDay: 15,
        lunarMonth: 4,
        lunarYear: 2020,
        repeatYearly: true,
        leapPolicy: LeapPolicy.leapOnly,
      );
      final regular = VietnamCalendarEngine.lunarToSolar(
        const LunarDate(day: 15, month: 4, year: 2020),
      );
      final leap = VietnamCalendarEngine.lunarToSolar(
        const LunarDate(day: 15, month: 4, year: 2020, isLeap: true),
      );
      final occurrences = EventRecurrence.occurrencesBetween(
        event,
        SolarDate(year: 2020, month: 1, day: 1),
        SolarDate(year: 2020, month: 12, day: 31),
      );
      expect(occurrences, <SolarDate>[leap]);
      expect(occurrences.contains(regular), isFalse);
    });

    test('sự kiện âm một lần vào tháng nhuận', () {
      final event = buildEvent(
        calendarType: CalendarType.lunar,
        lunarDay: 1,
        lunarMonth: 4,
        lunarYear: 2020,
        lunarLeap: true,
        repeatYearly: false,
      );
      final expected = VietnamCalendarEngine.lunarToSolar(
        const LunarDate(day: 1, month: 4, year: 2020, isLeap: true),
      );
      final occurrences = EventRecurrence.occurrencesBetween(
        event,
        SolarDate(year: 2020, month: 1, day: 1),
        SolarDate(year: 2020, month: 12, day: 31),
      );
      expect(occurrences, <SolarDate>[expected]);
    });

    test('năm nhuận 2023 tháng 2: cả hai tạo hai lần', () {
      final event = buildEvent(
        calendarType: CalendarType.lunar,
        lunarDay: 1,
        lunarMonth: 2,
        lunarYear: 2023,
        repeatYearly: true,
        leapPolicy: LeapPolicy.both,
      );
      final regular = VietnamCalendarEngine.lunarToSolar(
        const LunarDate(day: 1, month: 2, year: 2023),
      );
      final leap = VietnamCalendarEngine.lunarToSolar(
        const LunarDate(day: 1, month: 2, year: 2023, isLeap: true),
      );
      final occurrences = EventRecurrence.occurrencesBetween(
        event,
        SolarDate(year: 2023, month: 1, day: 1),
        SolarDate(year: 2023, month: 12, day: 31),
      );
      expect(occurrences, <SolarDate>[regular, leap]);
    });

    test('lần xuất hiện kế tiếp', () {
      final event = buildEvent(
        calendarType: CalendarType.lunar,
        lunarDay: 15,
        lunarMonth: 8,
        lunarYear: 2023,
        repeatYearly: true,
      );
      final next = EventRecurrence.nextOccurrence(
        event,
        SolarDate(year: 2022, month: 1, day: 1),
      );
      expect(
        next,
        VietnamCalendarEngine.lunarToSolar(
          const LunarDate(day: 15, month: 8, year: 2022),
        ),
      );
    });
  });
}
