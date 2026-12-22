import '../../calendar/domain/solar_date.dart';
import 'event_models.dart';
import 'event_occurrence.dart';
import 'event_recurrence.dart';

/// Cách sắp xếp danh sách sự kiện trong tab Sự kiện.
enum EventListSort {
  nextOccurrence('Gần nhất'),
  createdAt('Ngày tạo'),
  title('Tiêu đề');

  const EventListSort(this.label);

  final String label;

  static EventListSort fromName(String? name) {
    for (final sort in values) {
      if (sort.name == name) return sort;
    }
    return nextOccurrence;
  }
}

/// So sánh tiêu đề không phân biệt hoa thường.
int compareEventTitles(String a, String b) {
  final byLower = a.toLowerCase().compareTo(b.toLowerCase());
  if (byLower != 0) return byLower;
  return a.compareTo(b);
}

/// Sắp xếp danh sách lần xuất hiện (tab “Sắp tới”).
List<EventOccurrence> sortEventOccurrences(
  List<EventOccurrence> items,
  EventListSort sort,
) {
  final sorted = List<EventOccurrence>.of(items);
  switch (sort) {
    case EventListSort.nextOccurrence:
      sorted.sort((a, b) {
        final byDate = a.date.compareTo(b.date);
        if (byDate != 0) return byDate;
        return compareEventTitles(a.event.title, b.event.title);
      });
      break;
    case EventListSort.createdAt:
      sorted.sort((a, b) {
        final byCreated = b.event.createdAt.compareTo(a.event.createdAt);
        if (byCreated != 0) return byCreated;
        return compareEventTitles(a.event.title, b.event.title);
      });
      break;
    case EventListSort.title:
      sorted.sort(
        (a, b) => compareEventTitles(a.event.title, b.event.title),
      );
      break;
  }
  return sorted;
}

/// Sắp xếp danh sách sự kiện (tab “Tất cả”).
///
/// Với “Gần nhất”, sự kiện không còn lần xuất hiện nào trong phạm vi lịch được
/// xếp cuối cùng, cùng tiêu đề A→Z; sự kiện cùng ngày được xếp theo tiêu đề.
List<AppEvent> sortAppEvents(
  List<AppEvent> events,
  EventListSort sort, {
  required SolarDate today,
}) {
  final sorted = List<AppEvent>.of(events);
  switch (sort) {
    case EventListSort.nextOccurrence:
      final nextDates = <String, SolarDate?>{};
      for (final event in sorted) {
        nextDates[event.id] = EventRecurrence.nextOccurrence(event, today);
      }
      sorted.sort((a, b) {
        final aDate = nextDates[a.id];
        final bDate = nextDates[b.id];
        if (aDate == null && bDate == null) {
          return compareEventTitles(a.title, b.title);
        }
        if (aDate == null) return 1;
        if (bDate == null) return -1;
        final byDate = aDate.compareTo(bDate);
        if (byDate != 0) return byDate;
        return compareEventTitles(a.title, b.title);
      });
      break;
    case EventListSort.createdAt:
      sorted.sort((a, b) {
        final byCreated = b.createdAt.compareTo(a.createdAt);
        if (byCreated != 0) return byCreated;
        return compareEventTitles(a.title, b.title);
      });
      break;
    case EventListSort.title:
      sorted.sort((a, b) => compareEventTitles(a.title, b.title));
      break;
  }
  return sorted;
}
