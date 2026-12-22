import 'solar_date.dart';

/// Can Chi của ngày, tháng, năm theo cách tính truyền thống Việt Nam.
///
/// Quy ước: Can bắt đầu bằng Giáp, Chi bắt đầu bằng Tý.
class CanChi {
  const CanChi({required this.canIndex, required this.chiIndex});

  final int canIndex;
  final int chiIndex;

  static const List<String> cans = <String>[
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

  static const List<String> chis = <String>[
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

  String get can => cans[canIndex % 10];
  String get chi => chis[chiIndex % 12];
  String get name => '$can $chi';

  /// Can Chi của ngày dương lịch.
  ///
  /// Công thức: Can = (JD + 9) mod 10, Chi = (JD + 1) mod 12.
  factory CanChi.forSolarDate(SolarDate date) {
    return CanChi(
      canIndex: (date.julianDay + 9) % 10,
      chiIndex: (date.julianDay + 1) % 12,
    );
  }

  /// Can Chi của tháng âm lịch.
  ///
  /// Tháng 11 là tháng Tý, tháng 12 là tháng Sửu, tháng Giêng là tháng Dần.
  factory CanChi.forLunarMonth({
    required int lunarYear,
    required int lunarMonth,
  }) {
    return CanChi(
      canIndex: (lunarYear * 12 + lunarMonth + 3) % 10,
      chiIndex: (lunarMonth + 1) % 12,
    );
  }

  /// Can Chi của năm âm lịch.
  factory CanChi.forLunarYear(int lunarYear) {
    return CanChi(
      canIndex: (lunarYear + 6) % 10,
      chiIndex: (lunarYear + 8) % 12,
    );
  }

  @override
  String toString() => name;
}
