import 'package:flutter_test/flutter_test.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/can_chi.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/holidays.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/lunar_date.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/solar_date.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/solar_terms.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/vietnam_calendar_engine.dart';

void main() {
  group('Calendar Engine', () {
    test('múi giờ lịch sử theo đặc tả sản phẩm', () {
      expect(VietnamCalendarEngine.timeZoneOffsetForYear(1800), 8.0);
      expect(VietnamCalendarEngine.timeZoneOffsetForYear(1967), 8.0);
      expect(VietnamCalendarEngine.timeZoneOffsetForYear(1968), 7.0);
      expect(VietnamCalendarEngine.timeZoneOffsetForYear(2199), 7.0);
    });

    test('chuyển ngày dương sang âm với các mốc đã đối chiếu', () {
      const cases = <(SolarDate, LunarDate)>[
        (
          SolarDate(year: 2024, month: 2, day: 10),
          LunarDate(day: 1, month: 1, year: 2024),
        ),
        (
          SolarDate(year: 2025, month: 1, day: 29),
          LunarDate(day: 1, month: 1, year: 2025),
        ),
        (
          SolarDate(year: 2026, month: 2, day: 17),
          LunarDate(day: 1, month: 1, year: 2026),
        ),
        (
          SolarDate(year: 2023, month: 1, day: 22),
          LunarDate(day: 1, month: 1, year: 2023),
        ),
        (
          SolarDate(year: 2020, month: 5, day: 23),
          LunarDate(day: 1, month: 4, year: 2020, isLeap: true),
        ),
        (
          SolarDate(year: 2023, month: 3, day: 22),
          LunarDate(day: 1, month: 2, year: 2023, isLeap: true),
        ),
        (
          SolarDate(year: 1968, month: 1, day: 29),
          LunarDate(day: 1, month: 1, year: 1968),
        ),
        (
          SolarDate(year: 1968, month: 1, day: 30),
          LunarDate(day: 2, month: 1, year: 1968),
        ),
        (
          SolarDate(year: 1800, month: 1, day: 1),
          LunarDate(day: 7, month: 12, year: 1799),
        ),
        (
          SolarDate(year: 2199, month: 12, day: 31),
          LunarDate(day: 14, month: 11, year: 2199),
        ),
      ];

      for (final item in cases) {
        final actual = VietnamCalendarEngine.solarToLunar(item.$1);
        expect(actual, item.$2, reason: 'Ngày ${item.$1.display}');
      }
    });

    test('chuyển ngày âm sang dương và round-trip', () {
      final solarDates = <SolarDate>[
        SolarDate(year: 1800, month: 1, day: 1),
        SolarDate(year: 1968, month: 1, day: 29),
        SolarDate(year: 2020, month: 5, day: 23),
        SolarDate(year: 2023, month: 3, day: 22),
        SolarDate(year: 2024, month: 2, day: 10),
        SolarDate(year: 2025, month: 1, day: 29),
        SolarDate(year: 2026, month: 2, day: 17),
        SolarDate(year: 2199, month: 12, day: 31),
      ];
      for (final solar in solarDates) {
        final lunar = VietnamCalendarEngine.solarToLunar(solar);
        final back = VietnamCalendarEngine.lunarToSolar(lunar);
        expect(back, solar, reason: 'Round-trip ${solar.display}');
      }
    });

    test('xác định tháng nhuận', () {
      expect(VietnamCalendarEngine.isLeapMonth(2020, 4), isTrue);
      expect(VietnamCalendarEngine.isLeapMonth(2023, 2), isTrue);
      expect(VietnamCalendarEngine.isLeapMonth(2024, 4), isFalse);
      expect(VietnamCalendarEngine.isLeapMonth(2025, 6), isTrue);

      final months2020 = VietnamCalendarEngine.monthsInLunarYear(2020);
      expect(months2020.length, 13);
      expect(
        months2020.any((month) => month.month == 4 && month.isLeap),
        isTrue,
      );

      final months2023 = VietnamCalendarEngine.monthsInLunarYear(2023);
      expect(months2023.length, 13);
      expect(
        months2023.any((month) => month.month == 2 && month.isLeap),
        isTrue,
      );

      final months2024 = VietnamCalendarEngine.monthsInLunarYear(2024);
      expect(months2024.length, 12);
      expect(months2024.any((month) => month.isLeap), isFalse);
    });

    test('số ngày trong tháng âm và kiểm tra ngày không hợp lệ', () {
      final leapMonth = VietnamCalendarEngine.daysInLunarMonth(
        const LunarDate(day: 1, month: 4, year: 2020, isLeap: true),
      );
      expect(leapMonth, inInclusiveRange(29, 30));

      expect(
        () => VietnamCalendarEngine.lunarToSolar(
          const LunarDate(day: 31, month: 1, year: 2024),
        ),
        throwsArgumentError,
      );
      expect(
        () => VietnamCalendarEngine.lunarToSolar(
          const LunarDate(day: 1, month: 4, year: 2024, isLeap: true),
        ),
        throwsArgumentError,
      );
    });

    test('Can Chi ngày, tháng, năm', () {
      final solar = SolarDate(year: 2024, month: 2, day: 10);
      final lunar = VietnamCalendarEngine.solarToLunar(solar);

      expect(CanChi.forSolarDate(solar).name, 'Giáp Thìn');
      expect(
        CanChi.forLunarMonth(
          lunarYear: lunar.year,
          lunarMonth: lunar.month,
        ).name,
        'Bính Dần',
      );
      expect(CanChi.forLunarYear(2024).name, 'Giáp Thìn');
      expect(CanChi.forLunarYear(2025).name, 'Ất Tỵ');
    });

    test('24 tiết khí năm 2024', () {
      final terms = VietnamCalendarEngine.solarTermsForYear(2024);
      expect(terms.length, 24);

      SolarDate dateOf(SolarTerm term) {
        return terms.firstWhere((item) => item.term == term).date;
      }

      expect(
        dateOf(SolarTerm.lapXuan),
        SolarDate(year: 2024, month: 2, day: 4),
      );
      expect(
        dateOf(SolarTerm.xuanPhan),
        SolarDate(year: 2024, month: 3, day: 20),
      );
      expect(dateOf(SolarTerm.haChi), SolarDate(year: 2024, month: 6, day: 21));
      expect(
        dateOf(SolarTerm.thuPhan),
        SolarDate(year: 2024, month: 9, day: 22),
      );
      expect(
        dateOf(SolarTerm.dongChi),
        SolarDate(year: 2024, month: 12, day: 21),
      );

      expect(
        VietnamCalendarEngine.solarTermOnDate(
          SolarDate(year: 2024, month: 2, day: 4),
        )?.term,
        SolarTerm.lapXuan,
      );
      expect(
        VietnamCalendarEngine.nextSolarTerm(
          SolarDate(year: 2024, month: 2, day: 5),
        )?.term,
        SolarTerm.vuThuy,
      );
    });

    test('lịch vạn niên: Trực, giờ hoàng đạo, hướng xuất hành', () {
      final almanac = VietnamCalendarEngine.almanacFor(
        SolarDate(year: 2024, month: 2, day: 10),
      );
      expect(almanac.dayCanChi.name, 'Giáp Thìn');
      expect(almanac.truc.name, 'Mãn');
      expect(almanac.truc.isGood, isTrue);
      expect(almanac.auspiciousHours.length, 6);
      expect(
        almanac.auspiciousHours.map((hour) => hour.branchName).toList(),
        <String>['Dần', 'Thìn', 'Tỵ', 'Thân', 'Dậu', 'Hợi'],
      );
      expect(almanac.hyThan.direction, 'Đông Bắc');
      expect(almanac.taiThan.direction, 'Đông Nam');
      expect(almanac.disclaimer, isNotEmpty);
    });

    test('tuần, tháng dương lịch', () {
      final week = VietnamCalendarEngine.weekContaining(
        SolarDate(year: 2024, month: 2, day: 10),
      );
      expect(week.length, 7);
      expect(week.first, SolarDate(year: 2024, month: 2, day: 5));
      expect(week.last, SolarDate(year: 2024, month: 2, day: 11));
      expect(VietnamCalendarEngine.daysInSolarMonth(2024, 2).length, 29);
    });

    test('phạm vi hỗ trợ', () {
      expect(
        () => VietnamCalendarEngine.solarToLunar(
          SolarDate(year: 1799, month: 12, day: 31),
        ),
        throwsRangeError,
      );
      expect(
        () => VietnamCalendarEngine.solarToLunar(
          SolarDate(year: 2200, month: 1, day: 1),
        ),
        throwsRangeError,
      );
    });
  });

  group('Ngày lễ', () {
    test('Tết và Giao thừa 2024', () {
      final holidays = VietnamHolidays.forSolarYear(2024);
      expect(
        holidays.any(
          (holiday) =>
              holiday.name == 'Tết Nguyên Đán' &&
              holiday.date == SolarDate(year: 2024, month: 2, day: 10),
        ),
        isTrue,
      );
      expect(
        holidays.any(
          (holiday) =>
              holiday.name == 'Giao thừa' &&
              holiday.date == SolarDate(year: 2024, month: 2, day: 9),
        ),
        isTrue,
      );
      expect(
        VietnamHolidays.holidaysOn(
          SolarDate(year: 2024, month: 9, day: 2),
        ).any((holiday) => holiday.name == 'Ngày Quốc khánh'),
        isTrue,
      );
    });

    test('danh sách ngày lễ được sắp xếp và không trùng', () {
      final holidays = VietnamHolidays.forSolarYear(2024);
      for (var index = 1; index < holidays.length; index++) {
        expect(
          holidays[index].date.compareTo(holidays[index - 1].date) >= 0,
          isTrue,
        );
      }
      final keys =
          holidays
              .map((holiday) => '${holiday.date.iso}|${holiday.name}')
              .toSet();
      expect(keys.length, holidays.length);
    });
  });
}
