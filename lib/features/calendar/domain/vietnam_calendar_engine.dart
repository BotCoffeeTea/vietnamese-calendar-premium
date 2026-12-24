import 'dart:math' as math;

import 'almanac.dart';
import 'can_chi.dart';
import 'lunar_date.dart';
import 'solar_date.dart';
import 'solar_terms.dart';

/// Calendar Engine cho lịch Việt Nam, phạm vi 1800–2199.
///
/// Thuật toán dựa trên phương pháp thiên văn của Hồ Ngọc Đức:
/// - Ngày đầu tháng âm là ngày chứa điểm Sóc.
/// - Đông chí luôn nằm trong tháng 11 âm lịch.
/// - Tháng nhuận là tháng đầu tiên sau Đông chí không có Trung khí.
///
/// Quy tắc múi giờ theo đặc tả dự án:
/// - UTC+8 trước năm 1968.
/// - UTC+7 từ năm 1968.
///
/// Đây là quy tắc của sản phẩm; không dùng một múi giờ cố định cho toàn bộ
/// lịch sử. Các kết quả nên được đối chiếu với lịch công bố chính thức khi
/// dùng cho mốc pháp lý hoặc sự kiện lịch sử nhạy cảm.
class VietnamCalendarEngine {
  VietnamCalendarEngine._();

  static const int minYear = 1800;
  static const int maxYear = 2199;

  static const double _synodicMonth = 29.530588853;
  static const double _newMoonBaseJd = 2415021.076998695;

  static int _int(double value) => value.floor();

  static bool isSupportedSolarDate(SolarDate date) {
    return date.year >= minYear && date.year <= maxYear;
  }

  static bool isSupportedLunarDate(LunarDate date) {
    return date.year >= 1799 && date.year <= 2200;
  }

  /// Múi giờ lịch sử theo đặc tả sản phẩm.
  static double timeZoneOffsetForYear(int year) {
    return year < 1968 ? 8.0 : 7.0;
  }

  /// Số ngày Julius của ngày dương lịch (Gregorian).
  static int julianDayFromSolar(SolarDate date) => date.julianDay;

  /// Đổi số ngày Julius sang ngày dương lịch.
  static SolarDate solarFromJulianDay(int jd) {
    int a;
    int b;
    int c;
    if (jd > 2299160) {
      a = jd + 32044;
      b = (4 * a + 3) ~/ 146097;
      c = a - (b * 146097) ~/ 4;
    } else {
      b = 0;
      c = jd + 32082;
    }
    final d = (4 * c + 3) ~/ 1461;
    final e = c - (1461 * d) ~/ 4;
    final m = (5 * e + 2) ~/ 153;
    final day = e - (153 * m + 2) ~/ 5 + 1;
    final month = m + 3 - 12 * (m ~/ 10);
    final year = b * 100 + d - 4800 + m ~/ 10;
    return SolarDate(year: year, month: month, day: day);
  }

  /// Ngày Sóc thứ k (tính từ điểm Sóc gần 1/1/1900).
  static int newMoonDay(int k, double timeZone) {
    const double dr = math.pi / 180.0;
    final double t = k / 1236.85;
    final double t2 = t * t;
    final double t3 = t2 * t;

    double jd1 =
        2415020.75933 + 29.53058868 * k + 0.0001178 * t2 - 0.000000155 * t3;
    jd1 += 0.00033 * math.sin((166.56 + 132.87 * t - 0.009173 * t2) * dr);

    final double m =
        359.2242 + 29.10535608 * k - 0.0000333 * t2 - 0.00000347 * t3;
    final double mpr =
        306.0253 + 385.81691806 * k + 0.0107306 * t2 + 0.00001236 * t3;
    final double f =
        21.2964 + 390.67050646 * k - 0.0016528 * t2 - 0.00000239 * t3;

    double c1 =
        (0.1734 - 0.000393 * t) * math.sin(m * dr) +
        0.0021 * math.sin(2 * dr * m);
    c1 += -0.4068 * math.sin(mpr * dr) + 0.0161 * math.sin(dr * 2 * mpr);
    c1 += -0.0004 * math.sin(dr * 3 * mpr);
    c1 += 0.0104 * math.sin(dr * 2 * f) - 0.0051 * math.sin(dr * (m + mpr));
    c1 +=
        0.0074 * math.sin(dr * (m - mpr)) + 0.0004 * math.sin(dr * (2 * f + m));
    c1 +=
        -0.0004 * math.sin(dr * (2 * f - m)) -
        0.0006 * math.sin(dr * (2 * f + mpr));
    c1 +=
        0.0010 * math.sin(dr * (2 * f - mpr)) +
        0.0005 * math.sin(dr * (2 * mpr + m));

    final double deltaT;
    if (t < -11) {
      deltaT =
          0.001 +
          0.000839 * t +
          0.0002261 * t2 -
          0.00000845 * t3 -
          0.000000081 * t * t3;
    } else {
      deltaT = -0.000278 + 0.000265 * t + 0.000262 * t2;
    }

    final double jdNew = jd1 + c1 - deltaT;
    return _int(jdNew + 0.5 + timeZone / 24.0);
  }

  /// Kinh độ mặt trời biểu kiến tại nửa đêm địa phương, trả về [0, 360).
  static double sunLongitudeDegrees(int jdn, double timeZone) {
    const double dr = math.pi / 180.0;
    final double t = (jdn - 2451545.5 - timeZone / 24.0) / 36525.0;
    final double t2 = t * t;

    final double m =
        357.52910 + 35999.05030 * t - 0.0001559 * t2 - 0.00000048 * t * t2;
    final double l0 = 280.46645 + 36000.76983 * t + 0.0003032 * t2;

    double dl = (1.914600 - 0.004817 * t - 0.000014 * t2) * math.sin(dr * m);
    dl +=
        (0.019993 - 0.000101 * t) * math.sin(dr * 2 * m) +
        0.000290 * math.sin(dr * 3 * m);

    double l = (l0 + dl) * dr;
    l = l - 2 * math.pi * _int(l / (2 * math.pi));
    return l / dr;
  }

  /// Chỉ số 0..11 của cung hoàng đạo 30° (dùng cho quy tắc tháng nhuận).
  static int sunLongitude12(int jdn, double timeZone) {
    return _int(sunLongitudeDegrees(jdn, timeZone) / 30.0) % 12;
  }

  /// Ngày bắt đầu tháng 11 âm lịch của năm dương lịch [yy].
  static int lunarMonth11(int yy, double timeZone) {
    final off =
        julianDayFromSolar(SolarDate(year: yy, month: 12, day: 31)) - 2415021;
    final k = _int(off / _synodicMonth);
    var nm = newMoonDay(k, timeZone);
    final sunLong = sunLongitude12(nm, timeZone);
    if (sunLong >= 9) {
      nm = newMoonDay(k - 1, timeZone);
    }
    return nm;
  }

  /// Vị trí tháng nhuận sau tháng 11 (1-based, tính từ tháng sau tháng 11).
  static int leapMonthOffset(int a11, double timeZone) {
    final k = _int((a11 - _newMoonBaseJd) / _synodicMonth + 0.5);
    var last = 0;
    var i = 1;
    var arc = sunLongitude12(newMoonDay(k + i, timeZone), timeZone);
    do {
      last = arc;
      i++;
      arc = sunLongitude12(newMoonDay(k + i, timeZone), timeZone);
    } while (arc != last && i < 14);
    return i - 1;
  }

  static LunarDate solarToLunar(SolarDate solar) {
    if (!isSupportedSolarDate(solar)) {
      throw RangeError(
        'Ngày dương lịch nằm ngoài phạm vi $minYear–$maxYear: $solar',
      );
    }

    final timeZone = timeZoneOffsetForYear(solar.year);
    final dayNumber = julianDayFromSolar(solar);
    var k = _int((dayNumber - _newMoonBaseJd) / _synodicMonth);
    var monthStart = newMoonDay(k + 1, timeZone);
    while (monthStart > dayNumber) {
      k -= 1;
      monthStart = newMoonDay(k + 1, timeZone);
    }

    var a11 = lunarMonth11(solar.year, timeZone);
    var b11 = a11;
    int lunarYear;
    if (a11 >= monthStart) {
      lunarYear = solar.year;
      a11 = lunarMonth11(solar.year - 1, timeZone);
    } else {
      lunarYear = solar.year + 1;
      b11 = lunarMonth11(solar.year + 1, timeZone);
    }

    final lunarDay = dayNumber - monthStart + 1;
    final diff = _int((monthStart - a11) / 29.0);
    var lunarLeap = false;
    var lunarMonth = diff + 11;

    if (b11 - a11 > 365) {
      final leapMonthDiff = leapMonthOffset(a11, timeZone);
      if (diff >= leapMonthDiff) {
        lunarMonth = diff + 10;
        if (diff == leapMonthDiff) {
          lunarLeap = true;
        }
      }
    }

    if (lunarMonth > 12) {
      lunarMonth -= 12;
    }
    if (lunarMonth >= 11 && diff < 4) {
      lunarYear -= 1;
    }

    return LunarDate(
      day: lunarDay,
      month: lunarMonth,
      year: lunarYear,
      isLeap: lunarLeap,
    );
  }

  static SolarDate lunarToSolar(LunarDate lunar) {
    if (!isSupportedLunarDate(lunar)) {
      throw RangeError('Năm âm lịch nằm ngoài phạm vi hỗ trợ: ${lunar.year}');
    }
    final span = _lunarMonthSpan(
      lunarYear: lunar.year,
      lunarMonth: lunar.month,
      isLeap: lunar.isLeap,
    );
    final dayCount = span.nextStart - span.start;
    if (lunar.day < 1 || lunar.day > dayCount) {
      throw ArgumentError(
        'Ngày ${lunar.day} không tồn tại trong tháng ${lunar.month}'
        '${lunar.isLeap ? ' nhuận' : ''} năm ${lunar.year} '
        '(tháng có $dayCount ngày).',
      );
    }
    return solarFromJulianDay(span.start + lunar.day - 1);
  }

  static _LunarMonthSpan _lunarMonthSpan({
    required int lunarYear,
    required int lunarMonth,
    required bool isLeap,
  }) {
    final timeZone = timeZoneOffsetForYear(lunarYear);
    final int a11;
    final int b11;
    if (lunarMonth < 11) {
      a11 = lunarMonth11(lunarYear - 1, timeZone);
      b11 = lunarMonth11(lunarYear, timeZone);
    } else {
      a11 = lunarMonth11(lunarYear, timeZone);
      b11 = lunarMonth11(lunarYear + 1, timeZone);
    }

    var off = lunarMonth - 11;
    if (off < 0) {
      off += 12;
    }

    if (b11 - a11 > 365) {
      final leapOff = leapMonthOffset(a11, timeZone);
      var leapMonth = leapOff - 2;
      if (leapMonth < 0) {
        leapMonth += 12;
      }
      if (isLeap && lunarMonth != leapMonth) {
        throw ArgumentError(
          'Tháng $lunarMonth năm $lunarYear không phải tháng nhuận.',
        );
      }
      if (isLeap || off >= leapOff) {
        off += 1;
      }
    } else if (isLeap) {
      // Tháng nhuận sát cuối năm có thể được gọi bằng năm dương kế tiếp
      // (ví dụ LunarDate(1/11 nhuận, year: 2034) cho tháng 11 nhuận của năm
      // âm 2033 kéo sang đầu năm dương 2034). Tháng nhuận vẫn thuộc năm âm
      // trước; solarToLunar trả đúng năm âm đó.
      if (lunarMonth >= 11 && isLeapMonth(lunarYear - 1, lunarMonth)) {
        return _lunarMonthSpan(
          lunarYear: lunarYear - 1,
          lunarMonth: lunarMonth,
          isLeap: true,
        );
      }
      throw ArgumentError('Năm $lunarYear không có tháng nhuận.');
    }

    final k = _int(0.5 + (a11 - _newMoonBaseJd) / _synodicMonth);
    final start = newMoonDay(k + off, timeZone);
    // Tháng 12 âm lịch (kể cả nhuận) kết thúc ở tháng Giêng năm kế tiếp; múi
    // giờ của tháng kế tiếp có thể khác tại mốc chuyển 1967→1968.
    final nextTimeZone =
        lunarMonth == 12 ? timeZoneOffsetForYear(lunarYear + 1) : timeZone;
    final next = newMoonDay(k + off + 1, nextTimeZone);
    return _LunarMonthSpan(start: start, nextStart: next);
  }

  static bool isLeapMonth(int lunarYear, int lunarMonth) {
    final timeZone = timeZoneOffsetForYear(lunarYear);
    final int a11;
    final int b11;
    if (lunarMonth < 11) {
      a11 = lunarMonth11(lunarYear - 1, timeZone);
      b11 = lunarMonth11(lunarYear, timeZone);
    } else {
      a11 = lunarMonth11(lunarYear, timeZone);
      b11 = lunarMonth11(lunarYear + 1, timeZone);
    }
    if (b11 - a11 <= 365) return false;
    final leapOff = leapMonthOffset(a11, timeZone);
    var leapMonth = leapOff - 2;
    if (leapMonth < 0) leapMonth += 12;
    return leapMonth == lunarMonth;
  }

  static int daysInLunarMonth(LunarDate lunar) {
    final span = _lunarMonthSpan(
      lunarYear: lunar.year,
      lunarMonth: lunar.month,
      isLeap: lunar.isLeap,
    );
    return span.nextStart - span.start;
  }

  static List<LunarDate> monthsInLunarYear(int lunarYear) {
    final timeZone = timeZoneOffsetForYear(lunarYear);
    final a11 = lunarMonth11(lunarYear - 1, timeZone);
    final b11 = lunarMonth11(lunarYear, timeZone);
    int? leapMonth;
    if (b11 - a11 > 365) {
      final leapOff = leapMonthOffset(a11, timeZone);
      final month = leapOff - 2;
      // Tháng nhuận sau tháng 11/12 thuộc về cuối năm âm lịch trước, không
      // thuộc năm đang xét (ví dụ tháng 11 nhuận năm 2033, không phải 2034).
      if (month >= 1 && month <= 10) {
        leapMonth = month;
      }
    }
    if (leapMonth == null) {
      final next11 = lunarMonth11(lunarYear + 1, timeZone);
      if (next11 - b11 > 365) {
        final leapOff = leapMonthOffset(b11, timeZone);
        final rawMonth = leapOff - 2;
        final month = rawMonth < 0 ? rawMonth + 12 : rawMonth;
        if (month == 11 || month == 12) {
          leapMonth = month;
        }
      }
    }

    final months = <LunarDate>[];
    for (var month = 1; month <= 12; month++) {
      months.add(LunarDate(day: 1, month: month, year: lunarYear));
      if (leapMonth == month) {
        months.add(
          LunarDate(day: 1, month: month, year: lunarYear, isLeap: true),
        );
      }
    }
    return months;
  }

  static List<SolarTermOccurrence> solarTermsForYear(int year) {
    if (year < minYear || year > maxYear) {
      throw RangeError('Năm ngoài phạm vi $minYear–$maxYear: $year');
    }
    final timeZone = timeZoneOffsetForYear(year);
    final startJd = julianDayFromSolar(SolarDate(year: year, month: 1, day: 1));
    final endJd = julianDayFromSolar(SolarDate(year: year, month: 12, day: 31));

    final occurrences = <SolarTermOccurrence>[];
    var previousBin = _solarTermBin(startJd, timeZone);
    for (var jd = startJd + 1; jd <= endJd + 1; jd++) {
      final currentBin = _solarTermBin(jd, timeZone);
      if (currentBin != previousBin) {
        final term = SolarTerm.values.firstWhere(
          (candidate) => candidate.bin == currentBin,
        );
        occurrences.add(
          SolarTermOccurrence(term: term, date: solarFromJulianDay(jd - 1)),
        );
      }
      previousBin = currentBin;
    }
    occurrences.sort((a, b) => a.date.compareTo(b.date));
    return occurrences;
  }

  static int _solarTermBin(int jd, double timeZone) {
    return _int(sunLongitudeDegrees(jd, timeZone) / 15.0) % 24;
  }

  static SolarTermOccurrence? solarTermOnDate(SolarDate date) {
    if (!isSupportedSolarDate(date)) return null;
    for (final occurrence in solarTermsForYear(date.year)) {
      if (occurrence.date == date) return occurrence;
    }
    return null;
  }

  static SolarTermOccurrence? nextSolarTerm(SolarDate date) {
    if (!isSupportedSolarDate(date)) return null;
    final currentYear = solarTermsForYear(date.year);
    for (final occurrence in currentYear) {
      if (occurrence.date.compareTo(date) >= 0) return occurrence;
    }
    if (date.year >= maxYear) return null;
    final nextYear = solarTermsForYear(date.year + 1);
    return nextYear.isEmpty ? null : nextYear.first;
  }

  static AlmanacInfo almanacFor(SolarDate solar) {
    final lunar = solarToLunar(solar);
    return AlmanacRules.build(
      solar: solar,
      lunar: lunar,
      monthBranchByTietKhi: monthBranchByTietKhi(solar),
    );
  }

  /// Chi tháng lệnh (月建) theo tiết khí của một ngày dương lịch.
  ///
  /// Quy tắc: tháng Dần bắt đầu từ tiết khí Lập Xuân (315°), mỗi tiết khí
  /// "tiết" (không phải trung khí) cách nhau 30° mở một tháng, lần lượt Mão,
  /// Thìn, …, Tý, Sửu. Cùng quy ước với [solarTermsForYear]: tiết khí được
  /// tính theo ngày (kinh độ mặt trời tại nửa đêm giờ Việt Nam của ngày kế
  /// tiếp), nên ngày bắt đầu tiết khí thuộc tháng mới.
  static int monthBranchByTietKhi(SolarDate solar) {
    if (!isSupportedSolarDate(solar)) {
      throw RangeError('Ngày ngoài phạm vi hỗ trợ: $solar');
    }
    final timeZone = timeZoneOffsetForYear(solar.year);
    final longitude = sunLongitudeDegrees(solar.julianDay + 1, timeZone);
    final position = ((longitude - 315) % 360 + 360) % 360 ~/ 30;
    return (2 + position) % 12;
  }

  /// Chỉ số Trực (0 = Kiến … 11 = Bế) của ngày theo tháng lệnh tiết khí.
  static int trucIndexByTietKhi(SolarDate solar) {
    final monthBranch = monthBranchByTietKhi(solar);
    final dayChi = CanChi.forSolarDate(solar).chiIndex;
    return (dayChi - monthBranch + 12) % 12;
  }

  /// Chỉ số Trực theo dị bản tháng âm lịch (mùng Một đổi tháng).
  static int trucIndexByLunarMonth(SolarDate solar, LunarDate lunar) {
    final dayChi = CanChi.forSolarDate(solar).chiIndex;
    final monthBranch = (lunar.month + 1) % 12;
    return (dayChi - monthBranch + 12) % 12;
  }

  static List<SolarDate> daysInSolarMonth(int year, int month) {
    final count = SolarDate.daysInMonth(year, month);
    return List<SolarDate>.generate(
      count,
      (index) => SolarDate(year: year, month: month, day: index + 1),
      growable: false,
    );
  }

  /// Các ngày trong tuần (thứ Hai đến Chủ nhật) chứa ngày [date].
  static List<SolarDate> weekContaining(SolarDate date) {
    final monday = date.addDays(1 - date.weekday);
    return List<SolarDate>.generate(
      7,
      (index) => monday.addDays(index),
      growable: false,
    );
  }

  static String weekdayLabel(int weekday) {
    switch (weekday) {
      case DateTime.monday:
        return 'Thứ Hai';
      case DateTime.tuesday:
        return 'Thứ Ba';
      case DateTime.wednesday:
        return 'Thứ Tư';
      case DateTime.thursday:
        return 'Thứ Năm';
      case DateTime.friday:
        return 'Thứ Sáu';
      case DateTime.saturday:
        return 'Thứ Bảy';
      case DateTime.sunday:
        return 'Chủ nhật';
      default:
        return '';
    }
  }

  static String monthLabel(int month) {
    const names = <String>[
      'Giêng',
      'Hai',
      'Ba',
      'Tư',
      'Năm',
      'Sáu',
      'Bảy',
      'Tám',
      'Chín',
      'Mười',
      'Mười một',
      'Chạp',
    ];
    return names[(month - 1).clamp(0, 11).toInt()];
  }

  static String lunarMonthDisplay(int month, {bool isLeap = false}) {
    final base = month == 1 ? 'Giêng' : monthLabel(month);
    return 'Tháng $base${isLeap ? ' nhuận' : ''}';
  }
}

class _LunarMonthSpan {
  const _LunarMonthSpan({required this.start, required this.nextStart});

  final int start;
  final int nextStart;
}
