import '../../calendar/domain/lunar_date.dart';
import '../../calendar/domain/solar_date.dart';

enum EventKind {
  birthday('Sinh nhật', true),
  deathAnniversary('Ngày giỗ', true),
  anniversary('Kỷ niệm', false),
  lunarEvent('Sự kiện âm lịch', false),
  solarEvent('Sự kiện dương lịch', false),
  other('Khác', false);

  const EventKind(this.label, this.isPersonal);

  final String label;
  final bool isPersonal;
}

enum EventCategory {
  family('Gia đình'),
  birthday('Sinh nhật'),
  memorial('Giỗ, tưởng niệm'),
  holiday('Lễ, Tết'),
  work('Công việc'),
  study('Học tập'),
  health('Sức khỏe'),
  other('Khác');

  const EventCategory(this.label);

  final String label;
}

enum CalendarType { solar, lunar }

enum LeapPolicy {
  regular('Tháng thường'),
  leapOnly('Chỉ tháng nhuận'),
  both('Cả tháng thường và tháng nhuận');

  const LeapPolicy(this.label);

  final String label;
}

enum EventSource { calendar, personal }

class AppEvent {
  const AppEvent({
    required this.id,
    required this.title,
    this.description = '',
    required this.kind,
    required this.calendarType,
    this.solarDate,
    this.lunarDay,
    this.lunarMonth,
    this.lunarYear,
    this.lunarLeap = false,
    this.repeatYearly = false,
    this.leapPolicy = LeapPolicy.regular,
    required this.category,
    this.reminderMinutesBefore = 0,
    this.timeMinutes = 480,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    required this.source,
  });

  final String id;
  final String title;
  final String description;
  final EventKind kind;
  final CalendarType calendarType;
  final SolarDate? solarDate;
  final int? lunarDay;
  final int? lunarMonth;
  final int? lunarYear;
  final bool lunarLeap;
  final bool repeatYearly;
  final LeapPolicy leapPolicy;
  final EventCategory category;
  final int reminderMinutesBefore;
  final int timeMinutes;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final EventSource source;

  bool get isDeleted => deletedAt != null;

  LunarDate? get lunarDate {
    if (lunarDay == null || lunarMonth == null || lunarYear == null)
      return null;
    return LunarDate(
      day: lunarDay!,
      month: lunarMonth!,
      year: lunarYear!,
      isLeap: lunarLeap,
    );
  }

  AppEvent copyWith({
    String? id,
    String? title,
    String? description,
    EventKind? kind,
    CalendarType? calendarType,
    SolarDate? solarDate,
    bool clearSolarDate = false,
    int? lunarDay,
    int? lunarMonth,
    int? lunarYear,
    bool? lunarLeap,
    bool? repeatYearly,
    LeapPolicy? leapPolicy,
    EventCategory? category,
    int? reminderMinutesBefore,
    int? timeMinutes,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? deletedAt,
    bool clearDeletedAt = false,
    EventSource? source,
  }) {
    return AppEvent(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      kind: kind ?? this.kind,
      calendarType: calendarType ?? this.calendarType,
      solarDate: clearSolarDate ? null : (solarDate ?? this.solarDate),
      lunarDay: lunarDay ?? this.lunarDay,
      lunarMonth: lunarMonth ?? this.lunarMonth,
      lunarYear: lunarYear ?? this.lunarYear,
      lunarLeap: lunarLeap ?? this.lunarLeap,
      repeatYearly: repeatYearly ?? this.repeatYearly,
      leapPolicy: leapPolicy ?? this.leapPolicy,
      category: category ?? this.category,
      reminderMinutesBefore:
          reminderMinutesBefore ?? this.reminderMinutesBefore,
      timeMinutes: timeMinutes ?? this.timeMinutes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: clearDeletedAt ? null : (deletedAt ?? this.deletedAt),
      source: source ?? this.source,
    );
  }

  Map<String, Object?> toMap() {
    return <String, Object?>{
      'id': id,
      'title': title,
      'description': description,
      'kind': kind.name,
      'calendar_type': calendarType.name,
      'solar_date': solarDate?.iso,
      'lunar_day': lunarDay,
      'lunar_month': lunarMonth,
      'lunar_year': lunarYear,
      'lunar_leap': lunarLeap ? 1 : 0,
      'repeat_yearly': repeatYearly ? 1 : 0,
      'leap_policy': leapPolicy.name,
      'category': category.name,
      'reminder_minutes_before': reminderMinutesBefore,
      'time_minutes': timeMinutes,
      'created_at': createdAt.millisecondsSinceEpoch,
      'updated_at': updatedAt.millisecondsSinceEpoch,
      'deleted_at': deletedAt?.millisecondsSinceEpoch,
    };
  }

  factory AppEvent.fromMap(
    Map<String, Object?> map, {
    required EventSource source,
  }) {
    return AppEvent(
      id: map['id']! as String,
      title: (map['title'] ?? '') as String,
      description: (map['description'] ?? '') as String,
      kind: EventKind.values.firstWhere(
        (value) => value.name == map['kind'],
        orElse: () => EventKind.other,
      ),
      calendarType: CalendarType.values.firstWhere(
        (value) => value.name == map['calendar_type'],
        orElse: () => CalendarType.solar,
      ),
      solarDate: _parseSolarDate(map['solar_date'] as String?),
      lunarDay: map['lunar_day'] as int?,
      lunarMonth: map['lunar_month'] as int?,
      lunarYear: map['lunar_year'] as int?,
      lunarLeap: (map['lunar_leap'] as int? ?? 0) == 1,
      repeatYearly: (map['repeat_yearly'] as int? ?? 0) == 1,
      leapPolicy: LeapPolicy.values.firstWhere(
        (value) => value.name == map['leap_policy'],
        orElse: () => LeapPolicy.regular,
      ),
      category: EventCategory.values.firstWhere(
        (value) => value.name == map['category'],
        orElse: () => EventCategory.other,
      ),
      reminderMinutesBefore: (map['reminder_minutes_before'] as int?) ?? 0,
      timeMinutes: (map['time_minutes'] as int?) ?? 480,
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (map['created_at'] as int?) ?? 0,
      ),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(
        (map['updated_at'] as int?) ?? 0,
      ),
      deletedAt:
          map['deleted_at'] == null
              ? null
              : DateTime.fromMillisecondsSinceEpoch(map['deleted_at']! as int),
      source: source,
    );
  }

  static SolarDate? _parseSolarDate(String? value) {
    if (value == null || value.isEmpty) return null;
    final parts = value.split('-');
    if (parts.length != 3) return null;
    final year = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    final day = int.tryParse(parts[2]);
    if (year == null || month == null || day == null) return null;
    if (!SolarDate.isValidDate(year, month, day)) return null;
    return SolarDate(year: year, month: month, day: day);
  }
}
