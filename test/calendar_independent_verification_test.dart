import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/can_chi.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/lunar_date.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/solar_date.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/vietnam_calendar_engine.dart';

/// Bộ dữ liệu âm lịch Việt Nam công bố sẵn (bảng năm 1800–2199) của Hồ Ngọc
/// Đức trong `amlich-hnd.js` (mảng TK19–TK22). Đây là bảng đã tính sẵn, không
/// phải kết quả của Calendar Engine trong ứng dụng; dùng làm nguồn đối chiếu độc
/// lập cho Tết, tháng nhuận, ngày đầu và độ dài mọi tháng âm.
///
/// Nguồn:
/// <https://raw.githubusercontent.com/hochanh/amlich/master/amlich-hnd.js>
/// Bản quyền Hồ Ngọc Đức (2004), dùng cho mục đích cá nhân, phi thương mại.
///
/// Đối chiếu chéo 1901–2099 với bảng công bố tại
/// <https://agereckoner.com/reference/tet-dates/> (bảng này ghi rõ đã nhập từ
/// bộ dữ liệu Hồ Ngọc Đức, không tính lại).
const List<int> _tk19 = <int>[
  0x30baa3, 0x56ab50, 0x422ba0, 0x2cab61, 0x52a370, 0x3c51e8, 0x60d160,
  0x4ae4b0, 0x376926, 0x58daa0, 0x445b50, 0x3116d2, 0x562ae0, 0x3ea2e0,
  0x28e2d2, 0x4ec950, 0x38d556, 0x5cb520, 0x46b690, 0x325da4, 0x5855d0,
  0x4225d0, 0x2ca5b3, 0x52a2b0, 0x3da8b7, 0x60a950, 0x4ab4a0, 0x35b2a5,
  0x5aad50, 0x4455b0, 0x302b74, 0x562570, 0x4052f9, 0x6452b0, 0x4e6950,
  0x386d56, 0x5e5aa0, 0x46ab50, 0x3256d4, 0x584ae0, 0x42a570, 0x2d4553,
  0x50d2a0, 0x3be8a7, 0x60d550, 0x4a5aa0, 0x34ada5, 0x5a95d0, 0x464ae0,
  0x2eaab4, 0x54a4d0, 0x3ed2b8, 0x64b290, 0x4cb550, 0x385757, 0x5e2da0,
  0x4895d0, 0x324d75, 0x5849b0, 0x42a4b0, 0x2da4b3, 0x506a90, 0x3aad98,
  0x606b50, 0x4c2b60, 0x359365, 0x5a9370, 0x464970, 0x306964, 0x52e4a0,
  0x3cea6a, 0x62da90, 0x4e5ad0, 0x392ad6, 0x5e2ae0, 0x4892e0, 0x32cad5,
  0x56c950, 0x40d4a0, 0x2bd4a3, 0x50b690, 0x3a57a7, 0x6055b0, 0x4c25d0,
  0x3695b5, 0x5a92b0, 0x44a950, 0x2ed954, 0x54b4a0, 0x3cb550, 0x286b52,
  0x4e55b0, 0x3a2776, 0x5e2570, 0x4852b0, 0x32aaa5, 0x56e950, 0x406aa0,
  0x2abaa3, 0x50ab50,
];

const List<int> _tk20 = <int>[
  0x3c4bd8, 0x624ae0, 0x4ca570, 0x3854d5, 0x5cd260, 0x44d950, 0x315554,
  0x5656a0, 0x409ad0, 0x2a55d2, 0x504ae0, 0x3aa5b6, 0x60a4d0, 0x48d250,
  0x33d255, 0x58b540, 0x42d6a0, 0x2cada2, 0x5295b0, 0x3f4977, 0x644970,
  0x4ca4b0, 0x36b4b5, 0x5c6a50, 0x466d50, 0x312b54, 0x562b60, 0x409570,
  0x2c52f2, 0x504970, 0x3a6566, 0x5ed4a0, 0x48ea50, 0x336a95, 0x585ad0,
  0x442b60, 0x2f86e3, 0x5292e0, 0x3dc8d7, 0x62c950, 0x4cd4a0, 0x35d8a6,
  0x5ab550, 0x4656a0, 0x31a5b4, 0x5625d0, 0x4092d0, 0x2ad2b2, 0x50a950,
  0x38b557, 0x5e6ca0, 0x48b550, 0x355355, 0x584da0, 0x42a5b0, 0x2f4573,
  0x5452b0, 0x3ca9a8, 0x60e950, 0x4c6aa0, 0x36aea6, 0x5aab50, 0x464b60,
  0x30aae4, 0x56a570, 0x405260, 0x28f263, 0x4ed940, 0x38db47, 0x5cd6a0,
  0x4896d0, 0x344dd5, 0x5a4ad0, 0x42a4d0, 0x2cd4b4, 0x52b250, 0x3cd558,
  0x60b540, 0x4ab5a0, 0x3755a6, 0x5c95b0, 0x4649b0, 0x30a974, 0x56a4b0,
  0x40aa50, 0x29aa52, 0x4e6d20, 0x39ad47, 0x5eab60, 0x489370, 0x344af5,
  0x5a4970, 0x4464b0, 0x2c74a3, 0x50ea50, 0x3d6a58, 0x6256a0, 0x4aaad0,
  0x3696d5, 0x5c92e0,
];

const List<int> _tk21 = <int>[
  0x46c960, 0x2ed954, 0x54d4a0, 0x3eda50, 0x2a7552, 0x4e56a0, 0x38a7a7,
  0x5ea5d0, 0x4a92b0, 0x32aab5, 0x58a950, 0x42b4a0, 0x2cbaa4, 0x50ad50,
  0x3c55d9, 0x624ba0, 0x4ca5b0, 0x375176, 0x5c5270, 0x466930, 0x307934,
  0x546aa0, 0x3ead50, 0x2a5b52, 0x504b60, 0x38a6e6, 0x5ea4e0, 0x48d260,
  0x32ea65, 0x56d520, 0x40daa0, 0x2d56a3, 0x5256d0, 0x3c4afb, 0x6249d0,
  0x4ca4d0, 0x37d0b6, 0x5ab250, 0x44b520, 0x2edd25, 0x54b5a0, 0x3e55d0,
  0x2a55b2, 0x5049b0, 0x3aa577, 0x5ea4b0, 0x48aa50, 0x33b255, 0x586d20,
  0x40ad60, 0x2d4b63, 0x525370, 0x3e49e8, 0x60c970, 0x4c54b0, 0x3768a6,
  0x5ada50, 0x445aa0, 0x2fa6a4, 0x54aad0, 0x4052e0, 0x28d2e3, 0x4ec950,
  0x38d557, 0x5ed4a0, 0x46d950, 0x325d55, 0x5856a0, 0x42a6d0, 0x2c55d4,
  0x5252b0, 0x3ca9b8, 0x62a930, 0x4ab490, 0x34b6a6, 0x5aad50, 0x4655a0,
  0x2eab64, 0x54a570, 0x4052b0, 0x2ab173, 0x4e6930, 0x386b37, 0x5e6aa0,
  0x48ad50, 0x332ad5, 0x582b60, 0x42a570, 0x2e52e4, 0x50d160, 0x3ae958,
  0x60d520, 0x4ada90, 0x355aa6, 0x5a56d0, 0x462ae0, 0x30a9d4, 0x54a2d0,
  0x3ed150, 0x28e952,
];

const List<int> _tk22 = <int>[
  0x4eb520, 0x38d727, 0x5eada0, 0x4a55b0, 0x362db5, 0x5a45b0, 0x44a2b0,
  0x2eb2b4, 0x54a950, 0x3cb559, 0x626b20, 0x4cad50, 0x385766, 0x5c5370,
  0x484570, 0x326574, 0x5852b0, 0x406950, 0x2a7953, 0x505aa0, 0x3baaa7,
  0x5ea6d0, 0x4a4ae0, 0x35a2e5, 0x5aa550, 0x42d2a0, 0x2de2a4, 0x52d550,
  0x3e5abb, 0x6256a0, 0x4c96d0, 0x3949b6, 0x5e4ab0, 0x46a8d0, 0x30d4b5,
  0x56b290, 0x40b550, 0x2a6d52, 0x504da0, 0x3b9567, 0x609570, 0x4a49b0,
  0x34a975, 0x5a64b0, 0x446a90, 0x2cba94, 0x526b50, 0x3e2b60, 0x28ab61,
  0x4c9570, 0x384ae6, 0x5cd160, 0x46e4a0, 0x2eed25, 0x54da90, 0x405b50,
  0x2c36d3, 0x502ae0, 0x3a93d7, 0x6092d0, 0x4ac950, 0x32d556, 0x58b4a0,
  0x42b690, 0x2e5d94, 0x5255b0, 0x3e25fa, 0x6425b0, 0x4e92b0, 0x36aab6,
  0x5c6950, 0x4674a0, 0x31b2a5, 0x54ad50, 0x4055a0, 0x2aab73, 0x522570,
  0x3a5377, 0x6052b0, 0x4a6950, 0x346d56, 0x585aa0, 0x42ab50, 0x2e56d4,
  0x544ae0, 0x3ca570, 0x2864d2, 0x4cd260, 0x36eaa6, 0x5ad550, 0x465aa0,
  0x30ada5, 0x5695d0, 0x404ad0, 0x2aa9b3, 0x50a4d0, 0x3ad2b7, 0x5eb250,
  0x48b540, 0x33d556,
];

/// Bảng công bố tại agereckoner.com/reference/tet-dates/ (1901–2099):
/// năm âm → (tháng, ngày dương của Tết, tháng nhuận; 0 = không nhuận).
const Map<int, (int, int, int)> _publishedTet = <int, (int, int, int)>{
  1925: (1, 25, 4),
  1968: (1, 29, 7),
  1969: (2, 16, 0),
  1985: (1, 21, 2),
  2007: (2, 17, 0),
  2020: (1, 25, 4),
  2023: (1, 22, 2),
  2024: (2, 10, 0),
  2025: (1, 29, 6),
  2030: (2, 2, 0),
  2033: (1, 31, 11),
  2034: (2, 19, 0),
  2053: (2, 18, 0),
};

class _RefMonth {
  const _RefMonth({
    required this.jd,
    required this.month,
    required this.isLeap,
    required this.days,
  });

  final int jd;
  final int month;
  final bool isLeap;
  final int days;
}

int _jdn(int day, int month, int year) {
  final a = (14 - month) ~/ 12;
  final y = year + 4800 - a;
  final m = month + 12 * a - 3;
  return day +
      (153 * m + 2) ~/ 5 +
      365 * y +
      y ~/ 4 -
      y ~/ 100 +
      y ~/ 400 -
      32045;
}

SolarDate _solarFromJdn(int jd) {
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

int _yearCode(int year) {
  if (year < 1800 || year > 2199) {
    throw RangeError('Ngoài phạm vi bảng công bố: $year');
  }
  if (year < 1900) return _tk19[year - 1800];
  if (year < 2000) return _tk20[year - 1900];
  if (year < 2100) return _tk21[year - 2000];
  return _tk22[year - 2100];
}

List<_RefMonth> _decodeYear(int year) {
  final code = _yearCode(year);
  final monthLengths = <int>[29, 30];
  final offsetOfTet = code >> 17;
  final leapMonth = code & 0xf;
  final leapMonthLength = monthLengths[(code >> 16) & 0x1];
  final solarNewYear = _jdn(1, 1, year);
  var currentJd = solarNewYear + offsetOfTet;
  final regularMonths = List<int>.filled(12, 0);
  var j = code >> 4;
  for (var i = 0; i < 12; i++) {
    regularMonths[12 - i - 1] = monthLengths[j & 0x1];
    j >>= 1;
  }
  final months = <_RefMonth>[];
  if (leapMonth == 0) {
    for (var month = 1; month <= 12; month++) {
      final days = regularMonths[month - 1];
      months.add(
        _RefMonth(jd: currentJd, month: month, isLeap: false, days: days),
      );
      currentJd += days;
    }
  } else {
    for (var month = 1; month <= leapMonth; month++) {
      final days = regularMonths[month - 1];
      months.add(
        _RefMonth(jd: currentJd, month: month, isLeap: false, days: days),
      );
      currentJd += days;
    }
    months.add(
      _RefMonth(
        jd: currentJd,
        month: leapMonth,
        isLeap: true,
        days: leapMonthLength,
      ),
    );
    currentJd += leapMonthLength;
    for (var month = leapMonth + 1; month <= 12; month++) {
      final days = regularMonths[month - 1];
      months.add(
        _RefMonth(jd: currentJd, month: month, isLeap: false, days: days),
      );
      currentJd += days;
    }
  }
  return months;
}

double _refTimeZone(int year) => year < 1968 ? 8.0 : 7.0;

/// Kinh độ mặt trời theo thuật toán công bố của Hồ Ngọc Đức
/// (<https://www.xemamlich.uhm.vn/calrules.html>), cài đặt độc lập trong test.
double _refSunLongitudeDegrees(int jdn, double timeZone) {
  const dr = math.pi / 180.0;
  final t = (jdn - 2451545.5 - timeZone / 24.0) / 36525.0;
  final t2 = t * t;
  final m =
      357.52910 + 35999.05030 * t - 0.0001559 * t2 - 0.00000048 * t * t2;
  final l0 = 280.46645 + 36000.76983 * t + 0.0003032 * t2;
  var dl = (1.914600 - 0.004817 * t - 0.000014 * t2) * math.sin(dr * m);
  dl +=
      (0.019993 - 0.000101 * t) * math.sin(dr * 2 * m) +
      0.000290 * math.sin(dr * 3 * m);
  var l = (l0 + dl) * dr;
  l = l - 2 * math.pi * (l / (2 * math.pi)).floor();
  return l / dr;
}

Map<int, SolarDate> _refTermDates(int year, double timeZone) {
  final start = _jdn(1, 1, year);
  final end = _jdn(31, 12, year);
  final result = <int, SolarDate>{};
  var previous = (_refSunLongitudeDegrees(start, timeZone) / 15.0).floor() % 24;
  for (var jd = start + 1; jd <= end + 1; jd++) {
    final current =
        (_refSunLongitudeDegrees(jd, timeZone) / 15.0).floor() % 24;
    if (current != previous) {
      result[current] = _solarFromJdn(jd - 1);
    }
    previous = current;
  }
  return result;
}

void main() {
  group('Đối chiếu độc lập lịch âm 1800–2199', () {
    test('bảng Tết/tháng nhuận công bố: 1800–2199 (Tết, nhuận, tháng)', () {
      final post1968 = <String>[];
      final pre1968Leap = <String>[];
      final pre1968Years = <int>{};
      for (var year = 1800; year <= 2199; year++) {
        final expectedMonths = _decodeYear(year);
        final actualMonths = VietnamCalendarEngine.monthsInLunarYear(year);
        final expectedLeap = expectedMonths
            .where((month) => month.isLeap)
            .map((month) => month.month)
            .toSet();
        final actualLeap = actualMonths
            .where((month) => month.isLeap)
            .map((month) => month.month)
            .toSet();
        if (actualLeap != expectedLeap) {
          if (year >= 1968) {
            post1968.add(
              'năm $year: tháng nhuận engine $actualLeap, '
              'bảng công bố $expectedLeap',
            );
          } else {
            pre1968Leap.add(
              'năm $year: tháng nhuận engine $actualLeap, '
              'bảng công bố $expectedLeap',
            );
          }
        }
        if (actualMonths.length != expectedMonths.length) {
          final message =
              'năm $year: số tháng engine ${actualMonths.length}, '
              'bảng công bố ${expectedMonths.length}';
          if (year >= 1968) {
            post1968.add(message);
          } else {
            pre1968Years.add(year);
          }
        }
        for (final expected in expectedMonths) {
          final lunar = LunarDate(
            day: 1,
            month: expected.month,
            year: year,
            isLeap: expected.isLeap,
          );
          final expectedSolar = _solarFromJdn(expected.jd);
          SolarDate? actualStart;
          try {
            actualStart = VietnamCalendarEngine.lunarToSolar(lunar);
          } on ArgumentError catch (error) {
            final message =
                'năm $year tháng ${expected.month}'
                '${expected.isLeap ? ' nhuận' : ''}: lunarToSolar lỗi '
                '($error), bảng công bố $expectedSolar';
            if (year >= 1968) {
              post1968.add(message);
            } else {
              pre1968Years.add(year);
            }
            continue;
          }
          if (actualStart == null) continue;
          if (actualStart != expectedSolar) {
            final message =
                'năm $year tháng ${expected.month}'
                '${expected.isLeap ? ' nhuận' : ''}: ngày đầu engine '
                '$actualStart, bảng công bố $expectedSolar';
            if (year >= 1968) {
              post1968.add(message);
            } else {
              pre1968Years.add(year);
            }
          }
          final actualDays = VietnamCalendarEngine.daysInLunarMonth(lunar);
          if (actualDays != expected.days) {
            final message =
                'năm $year tháng ${expected.month}'
                '${expected.isLeap ? ' nhuận' : ''}: số ngày engine '
                '$actualDays, bảng công bố ${expected.days}';
            if (year >= 1968) {
              post1968.add(message);
            } else {
              pre1968Years.add(year);
            }
          }
        }
        for (var month = 1; month <= 12; month++) {
          final actual = VietnamCalendarEngine.isLeapMonth(year, month);
          if (actual != expectedLeap.contains(month)) {
            final message =
                'năm $year tháng $month: isLeapMonth engine $actual, '
                'bảng công bố ${expectedLeap.contains(month)}';
            if (year >= 1968) {
              post1968.add(message);
            } else {
              pre1968Leap.add(message);
            }
          }
        }
        final tet = _solarFromJdn(expectedMonths.first.jd);
        final tetLunar = VietnamCalendarEngine.solarToLunar(tet);
        if (tetLunar != LunarDate(day: 1, month: 1, year: year)) {
          final message = 'Tết $year: engine $tetLunar, bảng công bố $tet';
          if (year >= 1968) {
            post1968.add(message);
          } else {
            pre1968Years.add(year);
          }
        }
      }
      expect(
        post1968,
        isEmpty,
        reason: 'Sai lệch sau 1968 (${post1968.length}):\n'
            '${post1968.join('\n')}',
      );
      expect(
        pre1968Leap,
        isEmpty,
        reason: 'PRE1968 LEAP (${pre1968Leap.length}):\n'
            '${pre1968Leap.join('\n')}',
      );
      expect(
        pre1968Years,
        isEmpty,
        reason: 'PRE1968 YEARS (${pre1968Years.length}): '
            '${pre1968Years.join(', ')}',
      );
    });

    test('mọi ngày 1800–2199: âm lịch từng ngày khớp bảng công bố', () {
      final refDays = <int, LunarDate>{};
      for (var year = 1800; year <= 2199; year++) {
        for (final month in _decodeYear(year)) {
          for (var day = 1; day <= month.days; day++) {
            refDays[month.jd + day - 1] = LunarDate(
              day: day,
              month: month.month,
              year: year,
              isLeap: month.isLeap,
            );
          }
        }
      }
      final problems = <String>[];
      final firstSolarJd = _jdn(1, 1, 1800);
      final lastSolarJd = _jdn(31, 12, 2199);
      for (var jd = firstSolarJd; jd <= lastSolarJd; jd++) {
        final solar = _solarFromJdn(jd);
        final expected = refDays[jd];
        if (expected == null) {
          // 1–24/1/1800 thuộc tháng 12 năm 1799, ngoài bảng 1800–2199;
          // kiểm tra liên tục với mốc Tết 1800 ở ngày 25/1/1800.
          final actual = VietnamCalendarEngine.solarToLunar(solar);
          if (actual.year != 1799 || actual.month != 12) {
            problems.add('biên 1800 $solar: engine $actual');
          }
          if (VietnamCalendarEngine.lunarToSolar(actual) != solar) {
            problems.add('biên 1800 round-trip $solar: $actual');
          }
          continue;
        }
        final actual = VietnamCalendarEngine.solarToLunar(solar);
        if (jd >= _jdn(1, 1, 1968) && actual != expected) {
          problems.add('$solar (JD $jd): engine $actual, bảng $expected');
        }
        if (jd >= _jdn(1, 1, 1968) &&
            (jd == _jdn(1, 1, 1968) ||
                expected.day == 1 ||
                expected.day == 29 ||
                expected.day == 30)) {
          final back = VietnamCalendarEngine.lunarToSolar(expected);
          if (back != solar) {
            problems.add('đảo $solar (JD $jd): $expected → $back');
          }
        }
        if (jd < _jdn(1, 1, 1968)) {
          try {
            final back = VietnamCalendarEngine.lunarToSolar(actual);
            if (back != solar) {
              problems.add('đảo trước 1968 $solar (JD $jd): $actual → $back');
            }
          } on ArgumentError catch (error) {
            problems.add(
              'đảo trước 1968 $solar (JD $jd): $actual lỗi ($error)',
            );
          }
        }
      }
      expect(
        problems,
        isEmpty,
        reason: 'Sai lệch ngày (${problems.length}):\n'
            '${problems.take(80).join('\n')}',
      );
    });

    test('tháng nhuận sát tháng 11: 2033/2034 và 2128/2129', () {
      for (final year in const <int>[2033, 2128]) {
        final months = VietnamCalendarEngine.monthsInLunarYear(year);
        final leap = months.where((month) => month.isLeap).toList();
        expect(leap.length, 1, reason: 'năm $year');
        expect(leap.single.month, 11, reason: 'năm $year');
        expect(VietnamCalendarEngine.isLeapMonth(year, 11), isTrue);
        final start = VietnamCalendarEngine.lunarToSolar(leap.single);
        expect(start, _solarFromJdn(_decodeYear(year)[months.indexOf(leap.single)].jd));
      }
      for (final year in const <int>[2034, 2129]) {
        final months = VietnamCalendarEngine.monthsInLunarYear(year);
        expect(months.where((month) => month.isLeap), isEmpty, reason: '$year');
        expect(VietnamCalendarEngine.isLeapMonth(year, 11), isFalse);
      }
    });

    test('Can Chi ngày/tháng/năm 1800–2199 theo công thức công bố', () {
      const cans = <String>[
        'Giáp',
        'Ất',
        'Bính',
        'Đinh',
        'Mậu',
        'Kỷ',
        'Canh',
        'Tân',
        'Nhâm',
        'Quý',
      ];
      const chis = <String>[
        'Tý',
        'Sửu',
        'Dần',
        'Mão',
        'Thìn',
        'Tỵ',
        'Ngọ',
        'Mùi',
        'Thân',
        'Dậu',
        'Tuất',
        'Hợi',
      ];
      final problems = <String>[];
      for (
        var jd = _jdn(1, 1, 1800);
        jd <= _jdn(31, 12, 2199);
        jd++
      ) {
        final actual = CanChi.forSolarDate(_solarFromJdn(jd));
        final canIndex = (jd + 9) % 10;
        final chiIndex = (jd + 1) % 12;
        if (actual.canIndex != canIndex ||
            actual.chiIndex != chiIndex ||
            actual.name != '${cans[canIndex]} ${chis[chiIndex]}') {
          problems.add('ngày JD $jd: engine $actual, công thức $canIndex/$chiIndex');
        }
      }
      for (var year = 1800; year <= 2199; year++) {
        final actualYear = CanChi.forLunarYear(year);
        final yearCan = (year + 6) % 10;
        final yearChi = (year + 8) % 12;
        if (actualYear.canIndex != yearCan ||
            actualYear.chiIndex != yearChi) {
          problems.add('năm $year: engine $actualYear, công thức $yearCan/$yearChi');
        }
        for (final month in _decodeYear(year)) {
          final actualMonth = CanChi.forLunarMonth(
            lunarYear: year,
            lunarMonth: month.month,
          );
          final monthCan = (year * 12 + month.month + 3) % 10;
          final monthChi = (month.month + 1) % 12;
          if (actualMonth.canIndex != monthCan ||
              actualMonth.chiIndex != monthChi) {
            problems.add(
              'tháng ${month.month}/${year}: engine $actualMonth, '
              'công thức $monthCan/$monthChi',
            );
          }
        }
      }
      expect(
        problems,
        isEmpty,
        reason: 'Sai lệch Can Chi (${problems.length}):\n'
            '${problems.take(40).join('\n')}',
      );
    });

    test('tiết khí 1800–2199 theo công thức công bố', () {
      final problems = <String>[];
      for (var year = 1800; year <= 2199; year++) {
        final expected = _refTermDates(year, _refTimeZone(year));
        final actual = VietnamCalendarEngine.solarTermsForYear(year);
        if (actual.length != expected.length) {
          problems.add(
            'năm $year: số tiết khí engine ${actual.length}, '
            'công thức ${expected.length}',
          );
        }
        for (final occurrence in actual) {
          final refDate = expected[occurrence.term.bin];
          if (refDate != occurrence.date) {
            problems.add(
              'năm $year ${occurrence.term.label}: engine '
              '${occurrence.date}, công thức $refDate',
            );
          }
        }
        for (final entry in expected.entries) {
          final found = actual.any((item) => item.term.bin == entry.key);
          if (!found) {
            problems.add('năm $year: thiếu tiết khí bin ${entry.key}');
          }
        }
      }
      expect(
        problems,
        isEmpty,
        reason: 'Sai lệch tiết khí (${problems.length}):\n'
            '${problems.take(40).join('\n')}',
      );
    });

    test('bảng công bố agereckoner 1901–2099: Tết và tháng nhuận', () {
      _publishedTet.forEach((year, expected) {
        final months = _decodeYear(year);
        final tet = _solarFromJdn(months.first.jd);
        expect(
          tet,
          SolarDate(year: year, month: expected.$1, day: expected.$2),
          reason: 'Tết $year',
        );
        final expectedLeaps = expected.$3 == 0
            ? const <int>[]
            : <int>[expected.$3];
        expect(
          months
              .where((month) => month.isLeap)
              .map((month) => month.month)
              .toList(),
          expectedLeaps,
          reason: 'tháng nhuận $year',
        );
        if (year >= 1968) {
          expect(
            VietnamCalendarEngine.solarToLunar(tet),
            LunarDate(day: 1, month: 1, year: year),
            reason: 'engine Tết $year',
          );
        } else {
          // Trước 1968 sản phẩm dùng UTC+8 (khóa theo đặc tả) còn bảng công bố
          // Hồ Ngọc Đức dùng múi giờ Việt Nam UTC+7; Tết 1925 lệch một ngày.
          expect(year, 1925);
          expect(
            VietnamCalendarEngine.solarToLunar(
              SolarDate(year: 1925, month: 1, day: 24),
            ),
            const LunarDate(day: 1, month: 1, year: 1925),
          );
        }
      });
    });

    test('mốc chuyển múi giờ 1967–1968 và biên 1800/2199', () {
      expect(VietnamCalendarEngine.timeZoneOffsetForYear(1967), 8.0);
      expect(VietnamCalendarEngine.timeZoneOffsetForYear(1968), 7.0);
      expect(
        VietnamCalendarEngine.solarToLunar(
          SolarDate(year: 1967, month: 2, day: 9),
        ),
        const LunarDate(day: 1, month: 1, year: 1967),
      );
      expect(
        VietnamCalendarEngine.solarToLunar(
          SolarDate(year: 1968, month: 1, day: 29),
        ),
        const LunarDate(day: 1, month: 1, year: 1968),
      );

      final tet1800 = _solarFromJdn(_decodeYear(1800).first.jd);
      expect(tet1800, SolarDate(year: 1800, month: 1, day: 25));
      expect(
        VietnamCalendarEngine.solarToLunar(tet1800),
        const LunarDate(day: 1, month: 1, year: 1800),
      );
      expect(
        VietnamCalendarEngine.lunarToSolar(
          const LunarDate(day: 1, month: 1, year: 1800),
        ),
        tet1800,
      );
      final beforeTet = _solarFromJdn(_jdn(24, 1, 1800));
      final beforeLunar = VietnamCalendarEngine.solarToLunar(beforeTet);
      expect(beforeLunar.year, 1799);
      expect(beforeLunar.month, 12);
      expect(beforeLunar.day, 30);
      expect(
        VietnamCalendarEngine.lunarToSolar(
          const LunarDate(day: 30, month: 12, year: 1799),
        ),
        beforeTet,
      );

      expect(
        VietnamCalendarEngine.solarToLunar(
          SolarDate(year: 1800, month: 1, day: 1),
        ),
        const LunarDate(day: 7, month: 12, year: 1799),
      );
      expect(
        VietnamCalendarEngine.solarToLunar(
          SolarDate(year: 2199, month: 12, day: 31),
        ),
        const LunarDate(day: 14, month: 11, year: 2199),
      );
      final ref2199 = _decodeYear(2199)
          .singleWhere((month) => !month.isLeap && month.month == 11);
      expect(
        ref2199.jd + 14 - 1,
        _jdn(31, 12, 2199),
        reason: 'bảng công bố phải khớp biên 2199',
      );
      final lastMonths = VietnamCalendarEngine.monthsInLunarYear(2199);
      for (final month in lastMonths.where((item) => item.month >= 11)) {
        final refMonth = _decodeYear(2199).firstWhere(
          (item) => item.month == month.month && item.isLeap == month.isLeap,
        );
        expect(
          VietnamCalendarEngine.lunarToSolar(month),
          _solarFromJdn(refMonth.jd),
          reason: 'biên 2199: $month',
        );
      }
    });
  });
}
