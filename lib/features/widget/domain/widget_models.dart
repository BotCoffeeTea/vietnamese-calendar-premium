import 'dart:convert';

/// Bốn kích thước widget màn hình chính.
enum WidgetSize {
  small('1x1', '1×1', 1, 1),
  medium('2x2', '2×2', 2, 2),
  wide('2x4', '2×4', 4, 2),
  large('4x4', '4×4', 4, 4);

  const WidgetSize(this.id, this.label, this.columns, this.rows);

  final String id;
  final String label;
  final int columns;
  final int rows;

  static WidgetSize fromId(String? id) {
    for (final size in values) {
      if (size.id == id) return size;
    }
    return WidgetSize.small;
  }
}

/// Chủ đề màu của widget.
enum WidgetColorTheme {
  jade('Xanh ngọc'),
  ivory('Trắng ngà'),
  champagne('Vàng champagne');

  const WidgetColorTheme(this.label);

  final String label;

  static WidgetColorTheme fromName(String? name) {
    for (final theme in values) {
      if (theme.name == name) return theme;
    }
    return WidgetColorTheme.jade;
  }
}

/// Nền sáng/tối của widget, độc lập với giao diện ứng dụng nếu người dùng chọn.
enum WidgetThemeMode {
  system('Theo máy'),
  light('Sáng'),
  dark('Tối');

  const WidgetThemeMode(this.label);

  final String label;

  static WidgetThemeMode fromName(String? name) {
    for (final mode in values) {
      if (mode.name == name) return mode;
    }
    return WidgetThemeMode.system;
  }
}

/// Cỡ chữ hiển thị trên widget.
enum WidgetTextSize {
  small('Nhỏ', 0.85),
  medium('Vừa', 1.0),
  large('Lớn', 1.15);

  const WidgetTextSize(this.label, this.scale);

  final String label;
  final double scale;

  static WidgetTextSize fromName(String? name) {
    for (final size in values) {
      if (size.name == name) return size;
    }
    return WidgetTextSize.medium;
  }
}

/// Cấu hình riêng cho một hồ sơ/widget.
class WidgetConfig {
  const WidgetConfig({
    required this.profileId,
    required this.size,
    this.colorTheme = WidgetColorTheme.jade,
    this.themeMode = WidgetThemeMode.system,
    this.textSize = WidgetTextSize.medium,
    this.showClock = true,
    this.showSolarDate = true,
    this.showLunarDate = true,
    this.showWeekday = true,
    this.showMonthCalendar = false,
    this.showEvents = true,
    this.showEventDots = true,
    this.showCanChi = false,
    this.showSolarTerm = false,
    this.showPhongThuy = false,
    this.use24Hour = true,
    this.eventLimit = 3,
    this.hideEventTitles = false,
  });

  static const int minEventLimit = 1;
  static const int maxEventLimit = 10;

  final String profileId;
  final WidgetSize size;
  final WidgetColorTheme colorTheme;
  final WidgetThemeMode themeMode;
  final WidgetTextSize textSize;
  final bool showClock;
  final bool showSolarDate;
  final bool showLunarDate;
  final bool showWeekday;
  final bool showMonthCalendar;
  final bool showEvents;
  final bool showEventDots;
  final bool showCanChi;
  final bool showSolarTerm;
  final bool showPhongThuy;
  final bool use24Hour;
  final int eventLimit;
  final bool hideEventTitles;

  static String profileIdForSize(WidgetSize size) => 'size:${size.id}';

  factory WidgetConfig.defaultsFor(WidgetSize size) {
    switch (size) {
      case WidgetSize.small:
        return WidgetConfig(
          profileId: profileIdForSize(size),
          size: size,
          showClock: true,
          showSolarDate: true,
          showLunarDate: true,
          showWeekday: true,
          showMonthCalendar: false,
          showEvents: false,
          showEventDots: true,
          showCanChi: false,
          showSolarTerm: false,
          showPhongThuy: false,
          eventLimit: 1,
        );
      case WidgetSize.medium:
        return WidgetConfig(
          profileId: profileIdForSize(size),
          size: size,
          showClock: true,
          showSolarDate: true,
          showLunarDate: true,
          showWeekday: true,
          showMonthCalendar: false,
          showEvents: true,
          showEventDots: true,
          showCanChi: true,
          showSolarTerm: false,
          showPhongThuy: false,
          eventLimit: 2,
        );
      case WidgetSize.wide:
        return WidgetConfig(
          profileId: profileIdForSize(size),
          size: size,
          showClock: true,
          showSolarDate: true,
          showLunarDate: true,
          showWeekday: true,
          showMonthCalendar: true,
          showEvents: true,
          showEventDots: true,
          showCanChi: false,
          showSolarTerm: false,
          showPhongThuy: false,
          eventLimit: 3,
        );
      case WidgetSize.large:
        return WidgetConfig(
          profileId: profileIdForSize(size),
          size: size,
          showClock: true,
          showSolarDate: true,
          showLunarDate: true,
          showWeekday: true,
          showMonthCalendar: true,
          showEvents: true,
          showEventDots: true,
          showCanChi: true,
          showSolarTerm: true,
          showPhongThuy: true,
          eventLimit: 5,
        );
    }
  }

  WidgetConfig copyWith({
    String? profileId,
    WidgetSize? size,
    WidgetColorTheme? colorTheme,
    WidgetThemeMode? themeMode,
    WidgetTextSize? textSize,
    bool? showClock,
    bool? showSolarDate,
    bool? showLunarDate,
    bool? showWeekday,
    bool? showMonthCalendar,
    bool? showEvents,
    bool? showEventDots,
    bool? showCanChi,
    bool? showSolarTerm,
    bool? showPhongThuy,
    bool? use24Hour,
    int? eventLimit,
    bool? hideEventTitles,
  }) {
    return WidgetConfig(
      profileId: profileId ?? this.profileId,
      size: size ?? this.size,
      colorTheme: colorTheme ?? this.colorTheme,
      themeMode: themeMode ?? this.themeMode,
      textSize: textSize ?? this.textSize,
      showClock: showClock ?? this.showClock,
      showSolarDate: showSolarDate ?? this.showSolarDate,
      showLunarDate: showLunarDate ?? this.showLunarDate,
      showWeekday: showWeekday ?? this.showWeekday,
      showMonthCalendar: showMonthCalendar ?? this.showMonthCalendar,
      showEvents: showEvents ?? this.showEvents,
      showEventDots: showEventDots ?? this.showEventDots,
      showCanChi: showCanChi ?? this.showCanChi,
      showSolarTerm: showSolarTerm ?? this.showSolarTerm,
      showPhongThuy: showPhongThuy ?? this.showPhongThuy,
      use24Hour: use24Hour ?? this.use24Hour,
      eventLimit:
          (eventLimit ?? this.eventLimit)
              .clamp(minEventLimit, maxEventLimit)
              .toInt(),
      hideEventTitles: hideEventTitles ?? this.hideEventTitles,
    );
  }

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'profileId': profileId,
      'size': size.id,
      'colorTheme': colorTheme.name,
      'themeMode': themeMode.name,
      'textSize': textSize.name,
      'showClock': showClock,
      'showSolarDate': showSolarDate,
      'showLunarDate': showLunarDate,
      'showWeekday': showWeekday,
      'showMonthCalendar': showMonthCalendar,
      'showEvents': showEvents,
      'showEventDots': showEventDots,
      'showCanChi': showCanChi,
      'showSolarTerm': showSolarTerm,
      'showPhongThuy': showPhongThuy,
      'use24Hour': use24Hour,
      'eventLimit': eventLimit,
      'hideEventTitles': hideEventTitles,
    };
  }

  factory WidgetConfig.fromJson(Map<String, Object?> json) {
    final size = WidgetSize.fromId(json['size'] as String?);
    final defaults = WidgetConfig.defaultsFor(size);
    return WidgetConfig(
      profileId: (json['profileId'] as String?) ?? defaults.profileId,
      size: size,
      colorTheme: WidgetColorTheme.fromName(json['colorTheme'] as String?),
      themeMode: WidgetThemeMode.fromName(json['themeMode'] as String?),
      textSize: WidgetTextSize.fromName(json['textSize'] as String?),
      showClock: (json['showClock'] as bool?) ?? defaults.showClock,
      showSolarDate: (json['showSolarDate'] as bool?) ?? defaults.showSolarDate,
      showLunarDate: (json['showLunarDate'] as bool?) ?? defaults.showLunarDate,
      showWeekday: (json['showWeekday'] as bool?) ?? defaults.showWeekday,
      showMonthCalendar:
          (json['showMonthCalendar'] as bool?) ?? defaults.showMonthCalendar,
      showEvents: (json['showEvents'] as bool?) ?? defaults.showEvents,
      showEventDots: (json['showEventDots'] as bool?) ?? defaults.showEventDots,
      showCanChi: (json['showCanChi'] as bool?) ?? defaults.showCanChi,
      showSolarTerm: (json['showSolarTerm'] as bool?) ?? defaults.showSolarTerm,
      showPhongThuy: (json['showPhongThuy'] as bool?) ?? defaults.showPhongThuy,
      use24Hour: (json['use24Hour'] as bool?) ?? defaults.use24Hour,
      eventLimit:
          ((json['eventLimit'] as num?)?.toInt() ?? defaults.eventLimit)
              .clamp(minEventLimit, maxEventLimit)
              .toInt(),
      hideEventTitles:
          (json['hideEventTitles'] as bool?) ?? defaults.hideEventTitles,
    );
  }

  String toJsonString() => jsonEncode(toJson());
}

/// Thông tin một widget đang được đặt trên màn hình chính (nếu nền tảng cung cấp).
class WidgetInstanceInfo {
  const WidgetInstanceInfo({
    required this.id,
    required this.size,
    this.profileId,
  });

  final String id;
  final WidgetSize size;
  final String? profileId;

  factory WidgetInstanceInfo.fromJson(Map<String, Object?> json) {
    return WidgetInstanceInfo(
      id: (json['id'] as String?) ?? '',
      size: WidgetSize.fromId(json['size'] as String?),
      profileId: json['profileId'] as String?,
    );
  }
}

class WidgetEventEntry {
  const WidgetEventEntry({
    required this.title,
    required this.kindLabel,
    required this.date,
    required this.daysRemaining,
    required this.isToday,
  });

  final String title;
  final String kindLabel;
  final String date;
  final int daysRemaining;
  final bool isToday;

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'title': title,
      'kindLabel': kindLabel,
      'date': date,
      'daysRemaining': daysRemaining,
      'isToday': isToday,
    };
  }
}

class WidgetHolidayEntry {
  const WidgetHolidayEntry({
    required this.name,
    required this.date,
    required this.kindLabel,
    required this.isToday,
  });

  final String name;
  final String date;
  final String kindLabel;
  final bool isToday;

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'name': name,
      'date': date,
      'kindLabel': kindLabel,
      'isToday': isToday,
    };
  }
}

class WidgetMonthDay {
  const WidgetMonthDay({
    required this.solarDay,
    required this.lunarDay,
    required this.lunarMonth,
    required this.lunarLeap,
    required this.isToday,
    required this.hasEvent,
    required this.eventCount,
    required this.isHoliday,
    required this.holidayName,
  });

  final int solarDay;
  final int lunarDay;
  final int lunarMonth;
  final bool lunarLeap;
  final bool isToday;
  final bool hasEvent;
  final int eventCount;
  final bool isHoliday;
  final String holidayName;

  String get lunarLabel =>
      lunarLeap ? '$lunarDay/$lunarMonth nhuận' : '$lunarDay/$lunarMonth';

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'solarDay': solarDay,
      'lunarDay': lunarDay,
      'lunarMonth': lunarMonth,
      'lunarLeap': lunarLeap,
      'isToday': isToday,
      'hasEvent': hasEvent,
      'eventCount': eventCount,
      'isHoliday': isHoliday,
      'holidayName': holidayName,
    };
  }
}

class WidgetMonthData {
  const WidgetMonthData({
    required this.offset,
    required this.year,
    required this.month,
    required this.label,
    required this.firstWeekday,
    required this.days,
  });

  final int offset;
  final int year;
  final int month;
  final String label;

  /// Thứ của ngày mùng 1, 1 = Thứ Hai … 7 = Chủ Nhật.
  final int firstWeekday;
  final List<WidgetMonthDay> days;

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'offset': offset,
      'year': year,
      'month': month,
      'label': label,
      'firstWeekday': firstWeekday,
      'days': days.map((day) => day.toJson()).toList(growable: false),
    };
  }
}

/// Dữ liệu đã chuẩn bị từ Calendar Engine/database hiện có để chia sẻ cho
/// widget native, không yêu cầu Internet và không sao chép thuật toán lịch.
class WidgetPayload {
  const WidgetPayload({
    required this.generatedAt,
    required this.date,
    required this.solarDay,
    required this.solarMonth,
    required this.solarYear,
    required this.weekday,
    required this.weekdayLabel,
    required this.lunarDay,
    required this.lunarMonth,
    required this.lunarYear,
    required this.lunarLeap,
    required this.lunarShortLabel,
    required this.lunarDisplay,
    required this.dayCanChi,
    required this.monthCanChiLabel,
    required this.yearCanChi,
    required this.solarTermLabel,
    required this.trucName,
    required this.trucGood,
    required this.goodStars,
    required this.badStars,
    required this.thanNgayName,
    required this.isHoangDao,
    required this.auspiciousHours,
    required this.taiThanDirection,
    required this.hyThanDirection,
    required this.events,
    required this.eventTotalCount,
    required this.holidays,
    required this.months,
    this.isSample = false,
  });

  final String generatedAt;
  final String date;
  final int solarDay;
  final int solarMonth;
  final int solarYear;
  final int weekday;
  final String weekdayLabel;
  final int lunarDay;
  final int lunarMonth;
  final int lunarYear;
  final bool lunarLeap;
  final String lunarShortLabel;
  final String lunarDisplay;
  final String dayCanChi;
  final String monthCanChiLabel;
  final String yearCanChi;
  final String solarTermLabel;
  final String trucName;
  final bool trucGood;
  final List<String> goodStars;
  final List<String> badStars;
  final String thanNgayName;
  final bool isHoangDao;
  final List<String> auspiciousHours;
  final String taiThanDirection;
  final String hyThanDirection;
  final List<WidgetEventEntry> events;
  final int eventTotalCount;
  final List<WidgetHolidayEntry> holidays;
  final List<WidgetMonthData> months;
  final bool isSample;

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'generatedAt': generatedAt,
      'date': date,
      'solarDay': solarDay,
      'solarMonth': solarMonth,
      'solarYear': solarYear,
      'weekday': weekday,
      'weekdayLabel': weekdayLabel,
      'lunarDay': lunarDay,
      'lunarMonth': lunarMonth,
      'lunarYear': lunarYear,
      'lunarLeap': lunarLeap,
      'lunarShortLabel': lunarShortLabel,
      'lunarDisplay': lunarDisplay,
      'dayCanChi': dayCanChi,
      'monthCanChiLabel': monthCanChiLabel,
      'yearCanChi': yearCanChi,
      'solarTermLabel': solarTermLabel,
      'trucName': trucName,
      'trucGood': trucGood,
      'goodStars': goodStars,
      'badStars': badStars,
      'thanNgayName': thanNgayName,
      'isHoangDao': isHoangDao,
      'auspiciousHours': auspiciousHours,
      'taiThanDirection': taiThanDirection,
      'hyThanDirection': hyThanDirection,
      'events': events.map((event) => event.toJson()).toList(growable: false),
      'eventTotalCount': eventTotalCount,
      'holidays': holidays
          .map((holiday) => holiday.toJson())
          .toList(growable: false),
      'months': months.map((month) => month.toJson()).toList(growable: false),
      'isSample': isSample,
    };
  }

  String toJsonString() => jsonEncode(toJson());
}
