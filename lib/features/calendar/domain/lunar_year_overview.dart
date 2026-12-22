import 'holidays.dart';
import 'lunar_date.dart';
import 'solar_date.dart';
import 'vietnam_calendar_engine.dart';

/// Một ngày đặc biệt trong tháng âm: mùng 1, rằm hoặc ngày lễ hiện có.
class LunarMonthSpecialDay {
  const LunarMonthSpecialDay({
    required this.label,
    required this.solar,
    required this.isFestival,
  });

  final String label;
  final SolarDate solar;

  /// Là ngày lễ trong danh sách ngày lễ hiện có (không chỉ mùng 1/rằm).
  final bool isFestival;
}

/// Một tháng âm của năm: tên tháng, khoảng ngày dương và ngày đặc biệt.
class LunarYearMonth {
  const LunarYearMonth({
    required this.lunarMonth,
    required this.start,
    required this.end,
    required this.days,
    required this.specialDays,
  });

  final LunarDate lunarMonth;
  final SolarDate start;
  final SolarDate end;
  final int days;
  final List<LunarMonthSpecialDay> specialDays;

  int get month => lunarMonth.month;
  bool get isLeap => lunarMonth.isLeap;

  String get name => VietnamCalendarEngine.lunarMonthDisplay(
        lunarMonth.month,
        isLeap: lunarMonth.isLeap,
      );
}

/// Dữ liệu màn hình “Lịch âm năm” cho một năm âm trong phạm vi 1800–2199.
///
/// Chỉ đọc lại lịch âm đã tính và danh sách ngày lễ hiện có: không đổi lịch
/// âm, không thêm công thức, không sửa dữ liệu hay đồng bộ.
class LunarYearOverview {
  LunarYearOverview._();

  static const int minYear = 1800;
  static const int maxYear = 2199;

  static List<LunarYearMonth> monthsFor(int lunarYear) {
    if (lunarYear < minYear || lunarYear > maxYear) {
      throw RangeError(
          'Năm âm nằm ngoài phạm vi $minYear–$maxYear: $lunarYear');
    }
    final lunarMonths = VietnamCalendarEngine.monthsInLunarYear(lunarYear);
    final holidays = VietnamHolidays.lunarHolidaysForLunarYear(lunarYear);
    final months = <LunarYearMonth>[];
    for (final lunarMonth in lunarMonths) {
      final span = _monthSpan(lunarMonth);
      if (span == null) continue;
      final start = span.start;
      final end = start.addDays(span.days - 1);
      final ram = start.addDays(14);
      final labels = <String, List<String>>{};
      final dates = <String, SolarDate>{};
      final festivalDays = <String>{};
      void addDay(SolarDate solar, String label, {bool festival = false}) {
        final key = solar.iso;
        dates[key] = solar;
        final list = labels.putIfAbsent(key, () => <String>[]);
        if (!list.contains(label)) list.add(label);
        if (festival) festivalDays.add(key);
      }

      addDay(start, 'Mùng 1');
      if (end.compareTo(ram) >= 0) addDay(ram, 'Rằm');
      for (final holiday in holidays) {
        if (holiday.date.compareTo(start) >= 0 &&
            holiday.date.compareTo(end) <= 0) {
          addDay(holiday.date, holiday.name, festival: true);
        }
      }
      final keys = labels.keys.toList()
        ..sort((a, b) => dates[a]!.compareTo(dates[b]!));
      final specialDays = <LunarMonthSpecialDay>[
        for (final key in keys)
          LunarMonthSpecialDay(
            label: labels[key]!.join(' • '),
            solar: dates[key]!,
            isFestival: festivalDays.contains(key),
          ),
      ];
      months.add(
        LunarYearMonth(
          lunarMonth: lunarMonth,
          start: start,
          end: end,
          days: span.days,
          specialDays: specialDays,
        ),
      );
    }
    months.sort((a, b) => a.start.compareTo(b.start));
    return months;
  }
}

class _MonthSpan {
  const _MonthSpan({required this.start, required this.days});

  final SolarDate start;
  final int days;
}

_MonthSpan? _monthSpan(LunarDate lunarMonth) {
  try {
    final start = VietnamCalendarEngine.lunarToSolar(lunarMonth);
    final days = VietnamCalendarEngine.daysInLunarMonth(lunarMonth);
    return _MonthSpan(start: start, days: days);
  } on ArgumentError {
    // Dị bản tháng nhuận sát tháng 11 (ví dụ năm 2034, 2129): lunarToSolar từ
    // chối tháng nhuận của năm kế tiếp nên tìm mốc ngày dương bằng
    // solarToLunar, không đổi thuật toán lịch âm.
    final start = _findLeapMonthStart(lunarMonth);
    if (start == null) return null;
    var days = 0;
    var cursor = start;
    while (days < 30) {
      final LunarDate lunar;
      try {
        lunar = VietnamCalendarEngine.solarToLunar(cursor);
      } on RangeError {
        break;
      }
      if (lunar.month != lunarMonth.month || !lunar.isLeap) break;
      days += 1;
      cursor = cursor.addDays(1);
    }
    if (days == 0) return null;
    return _MonthSpan(start: start, days: days);
  }
}

SolarDate? _findLeapMonthStart(LunarDate lunarMonth) {
  var date = SolarDate(year: lunarMonth.year - 1, month: 12, day: 1);
  final limit = SolarDate(year: lunarMonth.year, month: 3, day: 1);
  while (date.compareTo(limit) <= 0) {
    final LunarDate lunar;
    try {
      lunar = VietnamCalendarEngine.solarToLunar(date);
    } on RangeError {
      date = date.addDays(1);
      continue;
    }
    if (lunar.month == lunarMonth.month && lunar.isLeap) return date;
    date = date.addDays(1);
  }
  return null;
}
