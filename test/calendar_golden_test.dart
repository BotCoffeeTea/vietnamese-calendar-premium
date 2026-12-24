import 'package:flutter_test/flutter_test.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/lunar_date.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/solar_date.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/solar_terms.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/vietnam_calendar_engine.dart';

/// Mốc ngày Tết Nguyên Đán (mùng 1 tháng Giêng) theo các nguồn lịch công bố
/// phổ biến. Mỗi mốc là một trường hợp golden cho chuyển đổi dương ↔ âm.
const Map<int, List<int>> goldenTetDates = <int, List<int>>{
  2000: <int>[2, 5],
  2001: <int>[1, 24],
  2002: <int>[2, 12],
  2003: <int>[2, 1],
  2004: <int>[1, 22],
  2005: <int>[2, 9],
  2006: <int>[1, 29],
  2007: <int>[2, 17],
  2008: <int>[2, 7],
  2009: <int>[1, 26],
  2010: <int>[2, 14],
  2011: <int>[2, 3],
  2012: <int>[1, 23],
  2013: <int>[2, 10],
  2014: <int>[1, 31],
  2015: <int>[2, 19],
  2016: <int>[2, 8],
  2017: <int>[1, 28],
  2018: <int>[2, 16],
  2019: <int>[2, 5],
  2020: <int>[1, 25],
  2021: <int>[2, 12],
  2022: <int>[2, 1],
  2023: <int>[1, 22],
  2024: <int>[2, 10],
  2025: <int>[1, 29],
  2026: <int>[2, 17],
};

/// Mốc 1968: các nguồn không thống nhất về ngày mùng 1 Tết Mậu Thân.
///
/// - lichviet.app: Tết Nguyên Đán 1968 là thứ 2, 29/1/1968.
/// - Báo Quân đội nhân dân: 30-1-1968 mở màn Cuộc Tổng tiến công Tết Mậu
///   Thân; Wikipedia tiếng Việt ghi ngày 29/1/1968 là 30 tháng Chạp (tức mùng
///   1 là 30/1/1968).
/// - Một bài viết về Tết Mậu Thân ghi 2 giờ 33 phút ngày 31/1/1968 là mồng
///   Một Tết Âm lịch (giờ mở đầu ở Sài Gòn).
const List<SolarDate> golden1968TetCandidates = <SolarDate>[
  SolarDate(year: 1968, month: 1, day: 29),
  SolarDate(year: 1968, month: 1, day: 30),
  SolarDate(year: 1968, month: 1, day: 31),
];

void main() {
  test('golden Tết Nguyên Đán 2000–2026 khớp các nguồn lịch công bố', () {
    goldenTetDates.forEach((year, monthDay) {
      final solar = SolarDate(year: year, month: monthDay[0], day: monthDay[1]);
      final expected = LunarDate(day: 1, month: 1, year: year);
      final lunar = VietnamCalendarEngine.solarToLunar(solar);
      expect(lunar, expected, reason: 'Tết $year ngày $solar');
      expect(
        VietnamCalendarEngine.lunarToSolar(expected),
        solar,
        reason: 'round-trip Tết $year',
      );
    });
  });

  test('golden tháng 11 nhuận 2033/2034 và 2128/2129 nhất quán', () {
    const leap2033Start = SolarDate(year: 2033, month: 12, day: 22);
    const leap2033End = SolarDate(year: 2034, month: 1, day: 19);
    expect(
      VietnamCalendarEngine.solarToLunar(leap2033Start),
      const LunarDate(day: 1, month: 11, year: 2033, isLeap: true),
    );
    expect(
      VietnamCalendarEngine.solarToLunar(leap2033End),
      const LunarDate(day: 29, month: 11, year: 2033, isLeap: true),
    );
    expect(
      VietnamCalendarEngine.lunarToSolar(
        const LunarDate(day: 1, month: 11, year: 2033, isLeap: true),
      ),
      leap2033Start,
    );
    // Tên năm dương kế tiếp vẫn được chấp nhận cho tháng nhuận sát cuối năm.
    expect(
      VietnamCalendarEngine.lunarToSolar(
        const LunarDate(day: 1, month: 11, year: 2034, isLeap: true),
      ),
      leap2033Start,
    );
    expect(
      VietnamCalendarEngine.solarToLunar(
        const SolarDate(year: 2034, month: 2, day: 19),
      ),
      const LunarDate(day: 1, month: 1, year: 2034),
    );
    expect(
      VietnamCalendarEngine.monthsInLunarYear(
        2034,
      ).where((month) => month.isLeap),
      isEmpty,
    );

    for (final canonicalYear in const <int>[2128]) {
      final boundaryYear = canonicalYear + 1;
      final leap = VietnamCalendarEngine.monthsInLunarYear(
        canonicalYear,
      ).singleWhere((month) => month.isLeap);
      expect(leap.month, 11);
      final start = VietnamCalendarEngine.lunarToSolar(leap);
      final days = VietnamCalendarEngine.daysInLunarMonth(leap);
      final end = start.addDays(days - 1);
      expect(
        VietnamCalendarEngine.solarToLunar(start),
        LunarDate(day: 1, month: 11, year: canonicalYear, isLeap: true),
      );
      expect(
        VietnamCalendarEngine.solarToLunar(end),
        LunarDate(day: days, month: 11, year: canonicalYear, isLeap: true),
      );
      expect(
        VietnamCalendarEngine.lunarToSolar(
          LunarDate(day: 1, month: 11, year: boundaryYear, isLeap: true),
        ),
        start,
      );
      expect(
        VietnamCalendarEngine.monthsInLunarYear(
          boundaryYear,
        ).where((month) => month.isLeap),
        isEmpty,
      );
    }
  });

  test('mốc 1967–1968: quy tắc múi giờ và khác biệt nguồn Tết Mậu Thân', () {
    expect(VietnamCalendarEngine.timeZoneOffsetForYear(1967), 8.0);
    expect(VietnamCalendarEngine.timeZoneOffsetForYear(1968), 7.0);

    // Ngày sườn quanh mốc đổi múi giờ vẫn phải round-trip.
    for (final date in const <SolarDate>[
      SolarDate(year: 1967, month: 12, day: 31),
      SolarDate(year: 1968, month: 1, day: 1),
      SolarDate(year: 1968, month: 1, day: 29),
      SolarDate(year: 1968, month: 1, day: 30),
      SolarDate(year: 1968, month: 1, day: 31),
      SolarDate(year: 1968, month: 2, day: 1),
    ]) {
      final lunar = VietnamCalendarEngine.solarToLunar(date);
      expect(
        VietnamCalendarEngine.lunarToSolar(lunar),
        date,
        reason: 'round-trip quanh mốc 1968: $date',
      );
    }

    // Các nguồn không thống nhất ngày mùng 1 Tết Mậu Thân (29/1, 30/1 hoặc
    // 31/1/1968). Golden test không ép một nguồn mà ghi nhận: kết quả của
    // Calendar Engine phải trùng một trong các mốc đã ghi và toàn bộ khác biệt
    // được lưu tại golden1968TetCandidates.
    final matches =
        golden1968TetCandidates
            .where(
              (candidate) =>
                  VietnamCalendarEngine.solarToLunar(candidate) ==
                  const LunarDate(day: 1, month: 1, year: 1968),
            )
            .toList();
    expect(
      matches.length,
      1,
      reason:
          'Calendar Engine phải tính đúng một ngày mùng 1 Tết 1968 và ngày '
          'đó phải nằm trong các nguồn đã ghi (29/1, 30/1 hoặc 31/1/1968)',
    );
    expect(golden1968TetCandidates.length, 3);
    // Ngày liền trước thuộc tháng Chạp năm 1967, ngày liền sau là mùng 2 Tết.
    final tet = matches.single;
    final previous = SolarDate.fromDateTime(
      DateTime(tet.year, tet.month, tet.day).subtract(const Duration(days: 1)),
    );
    final next = SolarDate.fromDateTime(
      DateTime(tet.year, tet.month, tet.day).add(const Duration(days: 1)),
    );
    final previousLunar = VietnamCalendarEngine.solarToLunar(previous);
    expect(previousLunar.month, 12);
    expect(previousLunar.year, 1967);
    expect(previousLunar.day, anyOf(29, 30));
    expect(
      VietnamCalendarEngine.solarToLunar(next),
      const LunarDate(day: 2, month: 1, year: 1968),
    );
  });

  test('golden 1800–2199: vòng lặp dương ↔ âm và tháng nhuận hợp lệ', () {
    for (var year = 1800; year <= 2199; year++) {
      final firstDay = SolarDate(year: year, month: 1, day: 1);
      final lastDay = SolarDate(year: year, month: 12, day: 31);
      for (final date in <SolarDate>[firstDay, lastDay]) {
        final lunar = VietnamCalendarEngine.solarToLunar(date);
        expect(
          VietnamCalendarEngine.lunarToSolar(lunar),
          date,
          reason: 'round-trip $date',
        );
      }

      final months = VietnamCalendarEngine.monthsInLunarYear(year);
      final monthNumbers = <int>{};
      var leapCount = 0;
      for (final month in months) {
        expect(month.day, 1);
        if (month.isLeap) {
          leapCount += 1;
          expect(
            monthNumbers.contains(month.month),
            isTrue,
            reason: 'Tháng nhuận $month phải đi sau tháng thường cùng số',
          );
        }
        monthNumbers.add(month.month);
        final solar = VietnamCalendarEngine.lunarToSolar(month);
        if (!VietnamCalendarEngine.isSupportedSolarDate(solar)) {
          // Tháng 11/12 âm lịch của năm cuối phạm vi rơi sang năm 2200.
          expect(
            year,
            VietnamCalendarEngine.maxYear,
            reason: 'Tháng âm $month ra ngoài phạm vi: $solar',
          );
          continue;
        }
        expect(
          VietnamCalendarEngine.solarToLunar(solar),
          month,
          reason: 'round-trip tháng âm $month',
        );
      }
      expect(monthNumbers, <int>{1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12});
      expect(leapCount, lessThanOrEqualTo(1));
      expect(months.length, anyOf(12, 13));
    }
  });

  test('golden 1800–2199: mỗi năm có 24 tiết khí theo đúng thứ tự', () {
    for (var year = 1800; year <= 2199; year++) {
      final terms = VietnamCalendarEngine.solarTermsForYear(year);
      expect(terms.first.term, SolarTerm.tieuHan, reason: 'năm $year');
      expect(terms.last.term, SolarTerm.dongChi, reason: 'năm $year');
      expect(terms.length, inInclusiveRange(23, 25), reason: 'năm $year');
      for (var index = 1; index < terms.length; index++) {
        expect(
          terms[index].date.compareTo(terms[index - 1].date),
          greaterThan(0),
          reason: 'tiết khí phải tăng dần năm $year',
        );
      }
    }
  });

  test('golden tiết khí 2024 khớp ngày công bố (sai số một ngày)', () {
    final terms = VietnamCalendarEngine.solarTermsForYear(2024);
    final byTerm = <SolarTerm, SolarDate>{
      for (final occurrence in terms) occurrence.term: occurrence.date,
    };
    final expected = <SolarTerm, SolarDate>{
      SolarTerm.lapXuan: SolarDate(year: 2024, month: 2, day: 4),
      SolarTerm.xuanPhan: SolarDate(year: 2024, month: 3, day: 20),
      SolarTerm.haChi: SolarDate(year: 2024, month: 6, day: 21),
      SolarTerm.thuPhan: SolarDate(year: 2024, month: 9, day: 22),
      SolarTerm.dongChi: SolarDate(year: 2024, month: 12, day: 21),
    };
    expected.forEach((term, date) {
      final actual = byTerm[term];
      expect(actual, isNotNull, reason: term.label);
      final diff = (actual!.julianDay - date.julianDay).abs();
      expect(
        diff,
        lessThanOrEqualTo(1),
        reason: '${term.label} 2024: engine $actual, công bố $date',
      );
    });
  });
}
