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

const Map<String, String> _vietnameseBaseLetters = <String, String>{
  'à': 'a',
  'á': 'a',
  'ạ': 'a',
  'ả': 'a',
  'ã': 'a',
  'â': 'a',
  'ầ': 'a',
  'ấ': 'a',
  'ậ': 'a',
  'ẩ': 'a',
  'ẫ': 'a',
  'ă': 'a',
  'ằ': 'a',
  'ắ': 'a',
  'ặ': 'a',
  'ẳ': 'a',
  'ẵ': 'a',
  'è': 'e',
  'é': 'e',
  'ẹ': 'e',
  'ẻ': 'e',
  'ẽ': 'e',
  'ê': 'e',
  'ề': 'e',
  'ế': 'e',
  'ệ': 'e',
  'ể': 'e',
  'ễ': 'e',
  'ì': 'i',
  'í': 'i',
  'ị': 'i',
  'ỉ': 'i',
  'ĩ': 'i',
  'ò': 'o',
  'ó': 'o',
  'ọ': 'o',
  'ỏ': 'o',
  'õ': 'o',
  'ô': 'o',
  'ồ': 'o',
  'ố': 'o',
  'ộ': 'o',
  'ổ': 'o',
  'ỗ': 'o',
  'ơ': 'o',
  'ờ': 'o',
  'ớ': 'o',
  'ợ': 'o',
  'ở': 'o',
  'ỡ': 'o',
  'ù': 'u',
  'ú': 'u',
  'ụ': 'u',
  'ủ': 'u',
  'ũ': 'u',
  'ư': 'u',
  'ừ': 'u',
  'ứ': 'u',
  'ự': 'u',
  'ử': 'u',
  'ữ': 'u',
  'ỳ': 'y',
  'ý': 'y',
  'ỵ': 'y',
  'ỷ': 'y',
  'ỹ': 'y',
  'đ': 'd',
};

/// So sánh tiêu đề theo thứ tự chữ cái tiếng Việt cơ bản (bỏ dấu, đ→d),
/// không phân biệt hoa thường; bằng nhau thì so chuỗi gốc để ổn định.
int compareEventTitles(String a, String b) {
  final byBase = _titleSortKey(a).compareTo(_titleSortKey(b));
  if (byBase != 0) return byBase;
  final byLower = a.toLowerCase().compareTo(b.toLowerCase());
  if (byLower != 0) return byLower;
  return a.compareTo(b);
}

String _titleSortKey(String value) {
  final lower = value.toLowerCase();
  final buffer = StringBuffer();
  for (final rune in lower.runes) {
    final char = String.fromCharCode(rune);
    buffer.write(_vietnameseBaseLetters[char] ?? char);
  }
  return buffer.toString();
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
