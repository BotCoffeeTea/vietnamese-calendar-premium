import '../../calendar/domain/solar_date.dart';
import 'event_list_sort.dart';
import 'event_models.dart';
import 'event_occurrence.dart';
import 'event_recurrence.dart';

/// Một tháng dương trong năm: các lần xuất hiện sự kiện đã sắp theo ngày.
class EventYearMonthGroup {
  const EventYearMonthGroup({required this.month, required this.occurrences});

  final int month;
  final List<EventOccurrence> occurrences;

  String get name => 'Tháng $month';
}

/// Dữ liệu màn hình “Sự kiện trong năm” cho một năm dương 1800–2199.
///
/// Chỉ đọc sự kiện hiện có và tính lần xuất hiện bằng [EventRecurrence]:
/// không đổi lịch âm, không sửa dữ liệu hay đồng bộ.
class EventYearOverview {
  EventYearOverview._();

  static const int minYear = 1800;
  static const int maxYear = 2199;

  /// Mọi lần xuất hiện trong năm dương [year], sắp theo ngày rồi tiêu đề.
  static List<EventOccurrence> occurrencesFor(
    List<AppEvent> events,
    int year,
  ) {
    _checkYear(year);
    final start = SolarDate(year: year, month: 1, day: 1);
    final end = SolarDate(year: year, month: 12, day: 31);
    final occurrences = <EventOccurrence>[];
    for (final event in events) {
      if (event.isDeleted) continue;
      final dates = EventRecurrence.occurrencesBetween(event, start, end);
      for (final date in dates) {
        occurrences.add(EventOccurrence(event: event, date: date));
      }
    }
    occurrences.sort((a, b) {
      final byDate = a.date.compareTo(b.date);
      if (byDate != 0) return byDate;
      return compareEventTitles(a.event.title, b.event.title);
    });
    return occurrences;
  }

  /// Các tháng có sự kiện trong năm dương [year], tăng dần theo tháng.
  static List<EventYearMonthGroup> monthsFor(
    List<AppEvent> events,
    int year,
  ) {
    final occurrences = occurrencesFor(events, year);
    final byMonth = <int, List<EventOccurrence>>{};
    for (final occurrence in occurrences) {
      final month = occurrence.date.month;
      byMonth.putIfAbsent(month, () => <EventOccurrence>[]).add(occurrence);
    }
    final groups = <EventYearMonthGroup>[];
    for (var month = 1; month <= 12; month++) {
      final items = byMonth[month];
      if (items == null) continue;
      groups.add(
        EventYearMonthGroup(
          month: month,
          occurrences: List<EventOccurrence>.unmodifiable(items),
        ),
      );
    }
    return groups;
  }

  static void _checkYear(int year) {
    if (year < minYear || year > maxYear) {
      throw RangeError(
        'Năm dương nằm ngoài phạm vi $minYear–$maxYear: $year',
      );
    }
  }
}
