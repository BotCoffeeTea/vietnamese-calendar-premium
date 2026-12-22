import '../../calendar/domain/solar_date.dart';
import 'event_models.dart';
import 'event_recurrence.dart';

/// Múi giờ Việt Nam hiện hành (UTC+7, không có giờ mùa hè) dùng cho nhắc lịch.
const int vietnamReminderUtcOffsetHours = 7;

/// Cách giữ giờ nhắc khi thiết bị đổi múi giờ hoặc đi du lịch.
enum ReminderTimezoneMode {
  vietnam(
    'Giờ Việt Nam',
    'Giữ giờ nhắc theo múi giờ Việt Nam (UTC+7) dù thiết bị đổi múi giờ '
        'hay đi du lịch.',
  ),
  device(
    'Giờ thiết bị',
    'Giữ giờ nhắc theo múi giờ hiện tại của thiết bị; khi đổi múi giờ, '
        'nhắc được tính lại theo giờ địa phương.',
  );

  const ReminderTimezoneMode(this.label, this.description);

  final String label;
  final String description;

  static ReminderTimezoneMode fromName(String? name) {
    for (final mode in values) {
      if (mode.name == name) return mode;
    }
    return vietnam;
  }

  /// Độ lệch UTC dạng `UTC+7` (Việt Nam) hoặc độ lệch hiện tại của thiết bị.
  String utcLabel({DateTime? now}) {
    switch (this) {
      case ReminderTimezoneMode.vietnam:
        return 'UTC+$vietnamReminderUtcOffsetHours';
      case ReminderTimezoneMode.device:
        return formatUtcOffset((now ?? DateTime.now()).timeZoneOffset);
    }
  }

  /// Nhãn đầy đủ hiển thị trong chi tiết nhắc và ghi chú giải thích.
  String fullLabel({DateTime? now}) => '$label (${utcLabel(now: now)})';
}

/// Độ lệch UTC dạng `UTC+HH:MM` hoặc `UTC-HH:MM`.
String formatUtcOffset(Duration offset) {
  final minutes = offset.inMinutes;
  final sign = minutes < 0 ? '-' : '+';
  final absolute = minutes.abs();
  final hours = (absolute ~/ 60).toString().padLeft(2, '0');
  final mins = (absolute % 60).toString().padLeft(2, '0');
  return 'UTC$sign$hours:$mins';
}

/// Giờ:phút trong ngày của thời điểm sự kiện/nhắc.
String formatReminderClock(int timeMinutes) {
  final normalized = ((timeMinutes % 1440) + 1440) % 1440;
  final hour = (normalized ~/ 60).toString().padLeft(2, '0');
  final minute = (normalized % 60).toString().padLeft(2, '0');
  return '$hour:$minute';
}

/// Kế hoạch đặt một lần nhắc cho lần xuất hiện sắp tới của sự kiện.
class ReminderPlan {
  const ReminderPlan({
    required this.event,
    required this.date,
    required this.reminderAtUtc,
    required this.mode,
  });

  final AppEvent event;

  /// Ngày dương lịch của lần xuất hiện (không đổi lịch âm đã tính).
  final SolarDate date;

  /// Thời điểm nhắc theo UTC (đã trừ số phút/ngày đặt trước).
  final DateTime reminderAtUtc;

  final ReminderTimezoneMode mode;

  DateTime get reminderAt => reminderAtUtc.toLocal();

  String timezoneLabel({DateTime? now}) => mode.fullLabel(now: now);
}

/// Ngày “hôm nay” để tìm lần xuất hiện kế tiếp theo chế độ múi giờ đã chọn.
///
/// Chỉ dùng để xác định lần xuất hiện sắp tới; phép tính âm lịch cho từng
/// ngày dương lịch không thay đổi.
SolarDate reminderToday({
  required DateTime now,
  required ReminderTimezoneMode mode,
}) {
  switch (mode) {
    case ReminderTimezoneMode.vietnam:
      final wall = now.toUtc().add(
            const Duration(hours: vietnamReminderUtcOffsetHours),
          );
      return SolarDate(year: wall.year, month: wall.month, day: wall.day);
    case ReminderTimezoneMode.device:
      return SolarDate.fromDateTime(now);
  }
}

/// Thời điểm UTC của lần nhắc cho một lần xuất hiện.
///
/// - `vietnam`: giờ:phút được hiểu theo giờ Việt Nam (UTC+7).
/// - `device`: giờ:phút được hiểu theo múi giờ hiện tại của thiết bị
///   (DateTime địa phương, có tính giờ mùa hè nếu hệ điều hành áp dụng).
DateTime reminderInstantUtc({
  required SolarDate date,
  required int timeMinutes,
  required int minutesBefore,
  required ReminderTimezoneMode mode,
}) {
  final normalized = ((timeMinutes % 1440) + 1440) % 1440;
  final hour = normalized ~/ 60;
  final minute = normalized % 60;
  final DateTime eventInstantUtc;
  switch (mode) {
    case ReminderTimezoneMode.vietnam:
      eventInstantUtc = DateTime.utc(
        date.year,
        date.month,
        date.day,
        hour,
        minute,
      ).subtract(const Duration(hours: vietnamReminderUtcOffsetHours));
      break;
    case ReminderTimezoneMode.device:
      eventInstantUtc = DateTime(
        date.year,
        date.month,
        date.day,
        hour,
        minute,
      ).toUtc();
      break;
  }
  return eventInstantUtc.subtract(Duration(minutes: minutesBefore));
}

/// Lập kế hoạch nhắc cho lần xuất hiện sắp tới của từng sự kiện còn hiệu lực.
///
/// Với sự kiện lặp hằng năm (giỗ, sinh nhật), nếu thời điểm nhắc của lần xuất
/// hiện kế tiếp đã qua (ví dụ đã đặt trước 5 ngày nhưng hôm nay đã gần tới
/// ngày giỗ), hệ thống chuyển sang lần xuất hiện kế tiếp còn ở tương lai thay
/// vì bỏ qua hoàn toàn.
List<ReminderPlan> buildReminderPlans({
  required Iterable<AppEvent> events,
  required DateTime now,
  required ReminderTimezoneMode mode,
}) {
  final nowUtc = now.toUtc();
  final today = reminderToday(now: now, mode: mode);
  final plans = <ReminderPlan>[];
  for (final event in events) {
    if (event.isDeleted) continue;
    var searchFrom = today;
    for (var attempt = 0; attempt < 4; attempt++) {
      final next = EventRecurrence.nextOccurrence(event, searchFrom);
      if (next == null) break;
      final reminderAtUtc = reminderInstantUtc(
        date: next,
        timeMinutes: event.timeMinutes,
        minutesBefore: event.reminderMinutesBefore,
        mode: mode,
      );
      if (reminderAtUtc.isAfter(nowUtc)) {
        plans.add(
          ReminderPlan(
            event: event,
            date: next,
            reminderAtUtc: reminderAtUtc,
            mode: mode,
          ),
        );
        break;
      }
      if (!event.repeatYearly) break;
      searchFrom = next.addDays(1);
    }
  }
  plans.sort((a, b) => a.reminderAtUtc.compareTo(b.reminderAtUtc));
  return plans;
}
