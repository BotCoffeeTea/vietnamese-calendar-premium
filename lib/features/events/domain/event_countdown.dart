import '../../calendar/domain/solar_date.dart';
import 'event_models.dart';
import 'event_recurrence.dart';

/// Một mốc đếm ngược tới lần xuất hiện sắp tới của sự kiện.
class EventCountdown {
  const EventCountdown({
    required this.event,
    required this.date,
    required this.daysRemaining,
  });

  final AppEvent event;
  final SolarDate date;
  final int daysRemaining;
}

/// Tính danh sách đếm ngược cho các sự kiện sắp tới từ dữ liệu hiện có.
///
/// - Dùng [EventRecurrence.nextOccurrence] nên không đổi dữ liệu hay quy tắc lặp.
/// - Bỏ qua sự kiện đã xóa mềm, sự kiện đã qua và sự kiện không còn lần lặp.
/// - Gồm cả sự kiện hôm nay ([EventCountdown.daysRemaining] bằng 0).
/// - Sắp theo ngày gần nhất, rồi theo tiêu đề và mã sự kiện.
List<EventCountdown> upcomingEventCountdowns(
  List<AppEvent> events,
  SolarDate today, {
  int? limit,
}) {
  final result = <EventCountdown>[];
  for (final event in events) {
    if (event.isDeleted) continue;
    final next = EventRecurrence.nextOccurrence(event, today);
    if (next == null) continue;
    final daysRemaining = next.differenceInDays(today);
    if (daysRemaining < 0) continue;
    result.add(
      EventCountdown(
        event: event,
        date: next,
        daysRemaining: daysRemaining,
      ),
    );
  }
  result.sort((a, b) {
    final byDate = a.date.compareTo(b.date);
    if (byDate != 0) return byDate;
    final byTitle = a.event.title.compareTo(b.event.title);
    if (byTitle != 0) return byTitle;
    return a.event.id.compareTo(b.event.id);
  });
  if (limit != null && limit >= 0 && result.length > limit) {
    return result.sublist(0, limit);
  }
  return result;
}

/// Nhãn tiếng Việt cho số ngày còn lại; hôm nay hiển thị “Hôm nay”.
String countdownDaysLabel(int daysRemaining) {
  if (daysRemaining <= 0) return 'Hôm nay';
  return 'Còn $daysRemaining ngày';
}
