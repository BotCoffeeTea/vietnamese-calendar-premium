import 'dart:math' as math;

import '../../calendar/domain/lunar_date.dart';
import '../../calendar/domain/solar_date.dart';
import '../../calendar/domain/vietnam_calendar_engine.dart';
import 'event_models.dart';

class EventRecurrence {
  EventRecurrence._();

  static List<SolarDate> occurrencesBetween(
    AppEvent event,
    SolarDate start,
    SolarDate end, {
    int limit = 1000,
  }) {
    if (end.compareTo(start) < 0) return const <SolarDate>[];
    if (event.calendarType == CalendarType.solar) {
      return _solarOccurrences(event, start, end, limit: limit);
    }
    return _lunarOccurrences(event, start, end, limit: limit);
  }

  static SolarDate? nextOccurrence(AppEvent event, SolarDate from) {
    if (from.year > VietnamCalendarEngine.maxYear) return null;
    final end = SolarDate(
      year: VietnamCalendarEngine.maxYear,
      month: 12,
      day: 31,
    );
    final list = occurrencesBetween(event, from, end, limit: 5000);
    return list.isEmpty ? null : list.first;
  }

  static List<SolarDate> _solarOccurrences(
    AppEvent event,
    SolarDate start,
    SolarDate end, {
    required int limit,
  }) {
    final base = event.solarDate;
    if (base == null) return const <SolarDate>[];
    final results = <SolarDate>[];

    if (!event.repeatYearly) {
      if (base.compareTo(start) >= 0 && base.compareTo(end) <= 0) {
        results.add(base);
      }
      return results;
    }

    for (var year = start.year; year <= end.year; year++) {
      if (year < VietnamCalendarEngine.minYear ||
          year > VietnamCalendarEngine.maxYear) {
        continue;
      }
      if (!SolarDate.isValidDate(year, base.month, base.day)) {
        // Ví dụ 29/2 chỉ xuất hiện trong năm nhuận dương lịch.
        continue;
      }
      final occurrence = SolarDate(
        year: year,
        month: base.month,
        day: base.day,
      );
      if (occurrence.compareTo(start) >= 0 && occurrence.compareTo(end) <= 0) {
        results.add(occurrence);
        if (results.length >= limit) break;
      }
    }
    results.sort();
    return results;
  }

  static List<SolarDate> _lunarOccurrences(
    AppEvent event,
    SolarDate start,
    SolarDate end, {
    required int limit,
  }) {
    final day = event.lunarDay;
    final month = event.lunarMonth;
    if (day == null || month == null) return const <SolarDate>[];

    final results = <SolarDate>[];
    final startLunarYear = VietnamCalendarEngine.solarToLunar(start).year;
    final endLunarYear = VietnamCalendarEngine.solarToLunar(end).year;

    if (!event.repeatYearly) {
      final lunarYear = event.lunarYear;
      if (lunarYear == null) return const <SolarDate>[];
      final occurrence = _convertLunar(
        day: day,
        month: month,
        year: lunarYear,
        isLeap: event.lunarLeap,
      );
      if (occurrence != null &&
          occurrence.compareTo(start) >= 0 &&
          occurrence.compareTo(end) <= 0) {
        results.add(occurrence);
      }
      return results;
    }

    final firstYear = math.max(1799, startLunarYear - 1);
    final lastYear = math.min(2200, endLunarYear + 1);

    for (var lunarYear = firstYear; lunarYear <= lastYear; lunarYear++) {
      final hasLeapMonth =
          VietnamCalendarEngine.isLeapMonth(lunarYear, month);

      switch (event.leapPolicy) {
        case LeapPolicy.regular:
          _addLunarOccurrence(
            results: results,
            day: day,
            month: month,
            lunarYear: lunarYear,
            isLeap: false,
            start: start,
            end: end,
          );
          break;
        case LeapPolicy.leapOnly:
          if (hasLeapMonth) {
            _addLunarOccurrence(
              results: results,
              day: day,
              month: month,
              lunarYear: lunarYear,
              isLeap: true,
              start: start,
              end: end,
            );
          }
          break;
        case LeapPolicy.both:
          _addLunarOccurrence(
            results: results,
            day: day,
            month: month,
            lunarYear: lunarYear,
            isLeap: false,
            start: start,
            end: end,
          );
          if (hasLeapMonth) {
            _addLunarOccurrence(
              results: results,
              day: day,
              month: month,
              lunarYear: lunarYear,
              isLeap: true,
              start: start,
              end: end,
            );
          }
          break;
      }
      if (results.length >= limit) break;
    }

    results.sort();
    return results;
  }

  static void _addLunarOccurrence({
    required List<SolarDate> results,
    required int day,
    required int month,
    required int lunarYear,
    required bool isLeap,
    required SolarDate start,
    required SolarDate end,
  }) {
    final occurrence = _convertLunar(
      day: day,
      month: month,
      year: lunarYear,
      isLeap: isLeap,
    );
    if (occurrence == null) return;
    if (occurrence.compareTo(start) < 0) return;
    if (occurrence.compareTo(end) > 0) return;
    if (!results.contains(occurrence)) results.add(occurrence);
  }

  static SolarDate? _convertLunar({
    required int day,
    required int month,
    required int year,
    required bool isLeap,
  }) {
    try {
      return VietnamCalendarEngine.lunarToSolar(
        LunarDate(day: day, month: month, year: year, isLeap: isLeap),
      );
    } on ArgumentError {
      // Ngày 30 không tồn tại trong tháng chỉ có 29 ngày, hoặc tháng nhuận
      // không tồn tại trong năm đó.
      return null;
    } on RangeError {
      return null;
    }
  }
}
