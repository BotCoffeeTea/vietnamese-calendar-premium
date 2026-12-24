import 'lunar_date.dart';
import 'solar_date.dart';
import 'vietnam_calendar_engine.dart';

enum HolidayKind { official, traditional, commemoration }

class HolidayOccurrence {
  const HolidayOccurrence({
    required this.name,
    required this.date,
    required this.kind,
    required this.description,
    this.isOfficialDayOff = false,
  });

  final String name;
  final SolarDate date;
  final HolidayKind kind;
  final String description;
  final bool isOfficialDayOff;
}

class VietnamHolidays {
  VietnamHolidays._();

  static const List<_SolarHolidayRule> _solarRules = <_SolarHolidayRule>[
    _SolarHolidayRule(
      day: 1,
      month: 1,
      name: 'Tết Dương lịch',
      kind: HolidayKind.official,
      isOfficialDayOff: true,
      description: 'Ngày nghỉ lễ đầu năm dương lịch theo quy định.',
    ),
    _SolarHolidayRule(
      day: 3,
      month: 2,
      name: 'Ngày thành lập Đảng Cộng sản Việt Nam',
      kind: HolidayKind.commemoration,
      description: 'Ngày kỷ niệm thành lập Đảng (3/2/1930).',
    ),
    _SolarHolidayRule(
      day: 8,
      month: 3,
      name: 'Ngày Quốc tế Phụ nữ',
      kind: HolidayKind.commemoration,
      description: 'Ngày tôn vinh phụ nữ trên toàn thế giới.',
    ),
    _SolarHolidayRule(
      day: 26,
      month: 3,
      name: 'Ngày thành lập Đoàn TNCS Hồ Chí Minh',
      kind: HolidayKind.commemoration,
      description: 'Ngày thành lập Đoàn Thanh niên Cộng sản Hồ Chí Minh.',
    ),
    _SolarHolidayRule(
      day: 30,
      month: 4,
      name: 'Ngày Giải phóng miền Nam, thống nhất đất nước',
      kind: HolidayKind.official,
      isOfficialDayOff: true,
      description: 'Ngày nghỉ lễ 30/4 theo quy định.',
    ),
    _SolarHolidayRule(
      day: 1,
      month: 5,
      name: 'Ngày Quốc tế Lao động',
      kind: HolidayKind.official,
      isOfficialDayOff: true,
      description: 'Ngày nghỉ lễ 1/5 theo quy định.',
    ),
    _SolarHolidayRule(
      day: 19,
      month: 5,
      name: 'Ngày sinh Chủ tịch Hồ Chí Minh',
      kind: HolidayKind.commemoration,
      description: 'Ngày kỷ niệm sinh nhật Chủ tịch Hồ Chí Minh (19/5/1890).',
    ),
    _SolarHolidayRule(
      day: 1,
      month: 6,
      name: 'Ngày Quốc tế Thiếu nhi',
      kind: HolidayKind.commemoration,
      description: 'Ngày dành cho trẻ em.',
    ),
    _SolarHolidayRule(
      day: 27,
      month: 7,
      name: 'Ngày Thương binh - Liệt sĩ',
      kind: HolidayKind.commemoration,
      description: 'Ngày tri ân thương binh, liệt sĩ.',
    ),
    _SolarHolidayRule(
      day: 2,
      month: 9,
      name: 'Ngày Quốc khánh',
      kind: HolidayKind.official,
      isOfficialDayOff: true,
      description:
          'Ngày Quốc khánh 2/9. Theo quy định hiện hành, kỳ nghỉ Quốc khánh '
          'có thể gồm ngày 2/9 và một ngày liền kề do Chính phủ quyết định.',
    ),
    _SolarHolidayRule(
      day: 20,
      month: 10,
      name: 'Ngày Phụ nữ Việt Nam',
      kind: HolidayKind.commemoration,
      description: 'Ngày kỷ niệm thành lập Hội Liên hiệp Phụ nữ Việt Nam.',
    ),
    _SolarHolidayRule(
      day: 20,
      month: 11,
      name: 'Ngày Nhà giáo Việt Nam',
      kind: HolidayKind.commemoration,
      description: 'Ngày tôn vinh người thầy, người cô.',
    ),
    _SolarHolidayRule(
      day: 22,
      month: 12,
      name: 'Ngày thành lập Quân đội nhân dân Việt Nam',
      kind: HolidayKind.commemoration,
      description: 'Ngày kỷ niệm thành lập Quân đội nhân dân Việt Nam.',
    ),
  ];

  static const List<_LunarHolidayRule> _lunarRules = <_LunarHolidayRule>[
    _LunarHolidayRule(
      day: 1,
      month: 1,
      name: 'Tết Nguyên Đán',
      kind: HolidayKind.official,
      isOfficialDayOff: true,
      description:
          'Tết Nguyên Đán. Kỳ nghỉ Tết được quy định theo Bộ luật Lao động; '
          'số ngày nghỉ và ngày nghỉ bù cụ thể do Chính phủ quyết định hằng năm.',
    ),
    _LunarHolidayRule(
      day: 15,
      month: 1,
      name: 'Tết Nguyên tiêu',
      kind: HolidayKind.traditional,
      description: 'Rằm tháng Giêng, ngày trăng tròn đầu năm âm lịch.',
    ),
    _LunarHolidayRule(
      day: 3,
      month: 3,
      name: 'Tết Hàn thực',
      kind: HolidayKind.traditional,
      description: 'Ngày 3/3 âm lịch theo phong tục truyền thống.',
    ),
    _LunarHolidayRule(
      day: 10,
      month: 3,
      name: 'Giỗ Tổ Hùng Vương',
      kind: HolidayKind.official,
      isOfficialDayOff: true,
      description:
          'Ngày giỗ Quốc Tổ Hùng Vương (10/3 âm lịch) là ngày nghỉ lễ theo quy định.',
    ),
    _LunarHolidayRule(
      day: 15,
      month: 4,
      name: 'Phật Đản',
      kind: HolidayKind.traditional,
      description: 'Rằm tháng Tư âm lịch, ngày Phật Đản theo truyền thống.',
    ),
    _LunarHolidayRule(
      day: 5,
      month: 5,
      name: 'Tết Đoan ngọ',
      kind: HolidayKind.traditional,
      description: 'Ngày 5/5 âm lịch, Tết Đoan ngọ theo phong tục.',
    ),
    _LunarHolidayRule(
      day: 15,
      month: 7,
      name: 'Vu Lan - Tết Trung nguyên',
      kind: HolidayKind.traditional,
      description: 'Rằm tháng Bảy âm lịch, ngày Vu Lan báo hiếu.',
    ),
    _LunarHolidayRule(
      day: 15,
      month: 8,
      name: 'Tết Trung thu',
      kind: HolidayKind.traditional,
      description: 'Rằm tháng Tám âm lịch, Tết Trung thu.',
    ),
    _LunarHolidayRule(
      day: 23,
      month: 12,
      name: 'Tết ông Công, ông Táo',
      kind: HolidayKind.traditional,
      description: 'Ngày 23 tháng Chạp âm lịch, tiễn Táo Quân về trời.',
    ),
  ];

  static List<HolidayOccurrence> forSolarYear(int year) {
    if (year < VietnamCalendarEngine.minYear ||
        year > VietnamCalendarEngine.maxYear) {
      throw RangeError(
        'Năm nằm ngoài phạm vi ${VietnamCalendarEngine.minYear}–'
        '${VietnamCalendarEngine.maxYear}: $year',
      );
    }

    final results = <HolidayOccurrence>[];

    for (final rule in _solarRules) {
      results.add(
        HolidayOccurrence(
          name: rule.name,
          date: SolarDate(year: year, month: rule.month, day: rule.day),
          kind: rule.kind,
          description: rule.description,
          isOfficialDayOff: rule.isOfficialDayOff,
        ),
      );
    }

    for (final lunarYear in <int>[year - 1, year]) {
      final tetSolar = _safeLunarToSolar(
        LunarDate(day: 1, month: 1, year: lunarYear),
      );
      for (final rule in _lunarRules) {
        final solar = _safeLunarToSolar(
          LunarDate(day: rule.day, month: rule.month, year: lunarYear),
        );
        if (solar != null && solar.year == year) {
          results.add(
            HolidayOccurrence(
              name: rule.name,
              date: solar,
              kind: rule.kind,
              description: rule.description,
              isOfficialDayOff: rule.isOfficialDayOff,
            ),
          );
        }
      }
      if (tetSolar != null && tetSolar.year == year) {
        final giaoThua = tetSolar.addDays(-1);
        results.add(
          HolidayOccurrence(
            name: 'Giao thừa',
            date: giaoThua,
            kind: HolidayKind.traditional,
            description: 'Đêm giao thừa, chuyển tiếp sang năm mới âm lịch.',
          ),
        );
      }
    }

    final unique = <String, HolidayOccurrence>{};
    for (final holiday in results) {
      unique['${holiday.date.iso}|${holiday.name}'] = holiday;
    }
    final sorted =
        unique.values.toList()..sort((a, b) => a.date.compareTo(b.date));
    return sorted;
  }

  static List<HolidayOccurrence> holidaysOn(SolarDate date) {
    return forSolarYear(
      date.year,
    ).where((holiday) => holiday.date == date).toList(growable: false);
  }

  /// Các ngày lễ âm lịch của năm âm [lunarYear], gồm Giao thừa cuối năm.
  ///
  /// Không đổi quy tắc tính ngày lễ hiện có; chỉ liệt kê theo năm âm để màn
  /// hình lịch âm năm dùng lại đúng danh sách ngày lễ của ứng dụng.
  static List<HolidayOccurrence> lunarHolidaysForLunarYear(int lunarYear) {
    final results = <HolidayOccurrence>[];
    for (final rule in _lunarRules) {
      final solar = _safeLunarToSolar(
        LunarDate(day: rule.day, month: rule.month, year: lunarYear),
      );
      if (solar == null) continue;
      results.add(
        HolidayOccurrence(
          name: rule.name,
          date: solar,
          kind: rule.kind,
          description: rule.description,
          isOfficialDayOff: rule.isOfficialDayOff,
        ),
      );
    }
    final nextTet = _safeLunarToSolar(
      LunarDate(day: 1, month: 1, year: lunarYear + 1),
    );
    if (nextTet != null) {
      results.add(
        HolidayOccurrence(
          name: 'Giao thừa',
          date: nextTet.addDays(-1),
          kind: HolidayKind.traditional,
          description: 'Đêm giao thừa, chuyển tiếp sang năm mới âm lịch.',
        ),
      );
    }
    results.sort((a, b) => a.date.compareTo(b.date));
    return results;
  }

  static SolarDate? _safeLunarToSolar(LunarDate lunar) {
    try {
      return VietnamCalendarEngine.lunarToSolar(lunar);
    } on ArgumentError {
      return null;
    }
  }
}

class _SolarHolidayRule {
  const _SolarHolidayRule({
    required this.day,
    required this.month,
    required this.name,
    required this.kind,
    required this.description,
    this.isOfficialDayOff = false,
  });

  final int day;
  final int month;
  final String name;
  final HolidayKind kind;
  final String description;
  final bool isOfficialDayOff;
}

class _LunarHolidayRule {
  const _LunarHolidayRule({
    required this.day,
    required this.month,
    required this.name,
    required this.kind,
    required this.description,
    this.isOfficialDayOff = false,
  });

  final int day;
  final int month;
  final String name;
  final HolidayKind kind;
  final String description;
  final bool isOfficialDayOff;
}
