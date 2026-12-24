import 'can_chi.dart';
import 'lunar_date.dart';
import 'solar_date.dart';

const String almanacDisclaimer =
    'Thông tin ngày tốt/xấu, giờ hoàng đạo và hướng xuất hành mang tính tham khảo '
    'theo lệ truyền thống, không phải tư vấn khoa học, pháp lý hay tài chính.';

class TrucInfo {
  const TrucInfo({
    required this.name,
    required this.isGood,
    required this.summary,
    required this.goodFor,
    required this.avoid,
  });

  final String name;
  final bool isGood;
  final String summary;
  final List<String> goodFor;
  final List<String> avoid;
}

class HourSlot {
  const HourSlot({
    required this.branchIndex,
    required this.branchName,
    required this.timeRange,
    required this.isAuspicious,
  });

  final int branchIndex;
  final String branchName;
  final String timeRange;
  final bool isAuspicious;
}

class DirectionInfo {
  const DirectionInfo({required this.name, required this.direction});

  final String name;
  final String direction;
}

class AlmanacInfo {
  const AlmanacInfo({
    required this.solarDate,
    required this.lunarDate,
    required this.dayCanChi,
    required this.monthCanChi,
    required this.yearCanChi,
    required this.truc,
    required this.hours,
    required this.hyThan,
    required this.taiThan,
    required this.disclaimer,
    required this.monthBranchByTietKhi,
    required this.trucByLunarMonth,
  });

  final SolarDate solarDate;
  final LunarDate lunarDate;
  final CanChi dayCanChi;
  final CanChi monthCanChi;
  final CanChi yearCanChi;
  final TrucInfo truc;
  final List<HourSlot> hours;
  final DirectionInfo hyThan;
  final DirectionInfo taiThan;
  final String disclaimer;

  /// Chi tháng lệnh theo tiết khí (tháng Dần bắt đầu từ Lập Xuân).
  final String monthBranchByTietKhi;

  /// Tên Trực theo dị bản tháng âm lịch (mùng Một đổi tháng).
  final String trucByLunarMonth;

  bool get trucDiffersFromLunarMonth => trucByLunarMonth != truc.name;

  List<HourSlot> get auspiciousHours =>
      hours.where((hour) => hour.isAuspicious).toList(growable: false);

  String get dayQualityLabel =>
      truc.isGood
          ? 'Ngày tốt (tham khảo theo Trực)'
          : 'Ngày xấu (tham khảo theo Trực)';

  String get monthCanChiLabel {
    final base = monthCanChi.name;
    return lunarDate.isLeap ? '$base nhuận' : base;
  }
}

/// Bảng quy tắc lịch vạn niên truyền thống.
///
/// Chỉ dùng các quy tắc đã đối chiếu rõ ràng:
/// - 12 Trực ngày.
/// - 6 giờ hoàng đạo theo địa chi ngày (bảng 12 giờ).
/// - Hướng Hỷ thần, Tài thần theo thiên can ngày.
class AlmanacRules {
  AlmanacRules._();

  static const List<String> _hourRanges = <String>[
    '23:00–01:00',
    '01:00–03:00',
    '03:00–05:00',
    '05:00–07:00',
    '07:00–09:00',
    '09:00–11:00',
    '11:00–13:00',
    '13:00–15:00',
    '15:00–17:00',
    '17:00–19:00',
    '19:00–21:00',
    '21:00–23:00',
  ];

  static const List<List<int>> _auspiciousHourBranches = <List<int>>[
    <int>[0, 1, 3, 6, 8, 9], // Tý, Ngọ
    <int>[2, 3, 5, 8, 10, 11], // Sửu, Mùi
    <int>[0, 1, 4, 5, 7, 10], // Dần, Thân
    <int>[0, 2, 3, 6, 7, 9], // Mão, Dậu
    <int>[2, 4, 5, 8, 9, 11], // Thìn, Tuất
    <int>[1, 4, 6, 7, 10, 11], // Tỵ, Hợi
  ];

  static const List<String> _hyThanDirections = <String>[
    'Đông Bắc',
    'Tây Bắc',
    'Tây Nam',
    'chính Nam',
    'Đông Nam',
    'Đông Bắc',
    'Tây Bắc',
    'Tây Nam',
    'chính Nam',
    'Đông Nam',
  ];

  static const List<String> _taiThanDirections = <String>[
    'Đông Nam',
    'Đông Nam',
    'chính Đông',
    'chính Đông',
    'chính Bắc',
    'chính Nam',
    'Tây Nam',
    'Tây Nam',
    'chính Tây',
    'Tây Bắc',
  ];

  static const List<TrucInfo> _truc = <TrucInfo>[
    TrucInfo(
      name: 'Kiến',
      isGood: true,
      summary: 'Khởi đầu, nhiều việc thuận để bắt đầu nhẹ nhàng.',
      goodFor: <String>['Xuất hành', 'Gặp gỡ', 'Ký kết', 'Cầu phúc'],
      avoid: <String>['Việc lớn cần sự yên ổn', 'Mai táng theo một số lệ'],
    ),
    TrucInfo(
      name: 'Trừ',
      isGood: false,
      summary: 'Trừ bỏ, thiên về dọn dẹp và loại bỏ điều cũ.',
      goodFor: <String>['Dọn dẹp', 'Chữa bệnh', 'Xử lý việc tồn đọng'],
      avoid: <String>['Cưới hỏi', 'Khai trương', 'Khởi sự lớn'],
    ),
    TrucInfo(
      name: 'Mãn',
      isGood: true,
      summary: 'Viên mãn, thuận cho việc cầu phúc và sum họp.',
      goodFor: <String>['Cúng tế', 'Cầu phúc', 'Hội họp', 'Giao dịch'],
      avoid: <String>['Mai táng theo một số lệ'],
    ),
    TrucInfo(
      name: 'Bình',
      isGood: true,
      summary: 'Bình ổn, phù hợp việc thường ngày.',
      goodFor: <String>['Việc thường ngày', 'Sửa chữa nhỏ', 'Học tập'],
      avoid: <String>['Khởi sự quá lớn'],
    ),
    TrucInfo(
      name: 'Định',
      isGood: true,
      summary: 'Ổn định, thuận cho việc cần sự chắc chắn.',
      goodFor: <String>['Cưới hỏi', 'Nhập trạch', 'Ký kết', 'Cầu an'],
      avoid: <String>['Tranh chấp', 'Thay đổi lớn'],
    ),
    TrucInfo(
      name: 'Chấp',
      isGood: false,
      summary: 'Giữ chặt, thiên về cố định và bảo thủ.',
      goodFor: <String>['Thu xếp nội bộ', 'Bảo quản tài sản'],
      avoid: <String>['Xuất hành', 'Khởi sự lớn', 'Cưới hỏi'],
    ),
    TrucInfo(
      name: 'Phá',
      isGood: false,
      summary: 'Phá vỡ, thuận cho việc phá dỡ hoặc làm mới.',
      goodFor: <String>['Phá dỡ', 'Dọn dẹp', 'Chữa bệnh', 'Sửa chữa'],
      avoid: <String>['Hôn nhân', 'Khai trương', 'Ký kết lớn'],
    ),
    TrucInfo(
      name: 'Nguy',
      isGood: false,
      summary: 'Nguy hiểm, nên thận trọng và hạn chế việc lớn.',
      goodFor: <String>['Việc nhỏ', 'Kiểm tra', 'Phòng ngừa rủi ro'],
      avoid: <String>['Xuất hành xa', 'Khởi sự lớn', 'Cưới hỏi'],
    ),
    TrucInfo(
      name: 'Thành',
      isGood: true,
      summary: 'Thành công, thuận cho việc khởi sự và hoàn tất.',
      goodFor: <String>['Khai trương', 'Cưới hỏi', 'Nhập trạch', 'Ký kết'],
      avoid: <String>['Việc cần phá bỏ'],
    ),
    TrucInfo(
      name: 'Thu',
      isGood: false,
      summary: 'Thu vào, thuận cho việc thu hoạch và thu hồi.',
      goodFor: <String>['Thu hoạch', 'Thu hồi', 'Thu xếp tài chính'],
      avoid: <String>['Xuất hành', 'Cho vay', 'Khởi sự lớn'],
    ),
    TrucInfo(
      name: 'Khai',
      isGood: true,
      summary: 'Mở mang, thuận cho việc mở đầu và giao tiếp.',
      goodFor: <String>['Khai trương', 'Xuất hành', 'Học tập', 'Gặp gỡ'],
      avoid: <String>['Mai táng theo một số lệ'],
    ),
    TrucInfo(
      name: 'Bế',
      isGood: false,
      summary: 'Khép kín, thuận cho việc kết thúc và thu xếp.',
      goodFor: <String>['Kết thúc', 'Thu xếp', 'Bảo quản'],
      avoid: <String>['Khởi sự mới', 'Xuất hành', 'Khai trương'],
    ),
  ];

  static String hyThanDirectionForCan(int canIndex) =>
      _hyThanDirections[canIndex % 10];

  static String taiThanDirectionForCan(int canIndex) =>
      _taiThanDirections[canIndex % 10];

  static AlmanacInfo build({
    required SolarDate solar,
    required LunarDate lunar,
    int? monthBranchByTietKhi,
  }) {
    final dayCanChi = CanChi.forSolarDate(solar);
    final monthCanChi = CanChi.forLunarMonth(
      lunarYear: lunar.year,
      lunarMonth: lunar.month,
    );
    final yearCanChi = CanChi.forLunarYear(lunar.year);

    // Trực theo tháng lệnh tiết khí (nguồn chính); dị bản tháng âm lịch được
    // giữ lại để hiển thị khi khác nhau.
    final monthBranchTietKhi = monthBranchByTietKhi ?? (lunar.month + 1) % 12;
    final trucIndex = (dayCanChi.chiIndex - monthBranchTietKhi + 12) % 12;
    final monthBranchLunar = (lunar.month + 1) % 12;
    final trucIndexLunar = (dayCanChi.chiIndex - monthBranchLunar + 12) % 12;

    final group = dayCanChi.chiIndex % 6;
    final auspiciousBranches = _auspiciousHourBranches[group];
    final hours = List<HourSlot>.generate(12, (index) {
      return HourSlot(
        branchIndex: index,
        branchName: CanChi.chis[index],
        timeRange: _hourRanges[index],
        isAuspicious: auspiciousBranches.contains(index),
      );
    }, growable: false);

    return AlmanacInfo(
      solarDate: solar,
      lunarDate: lunar,
      dayCanChi: dayCanChi,
      monthCanChi: monthCanChi,
      yearCanChi: yearCanChi,
      truc: _truc[trucIndex],
      hours: hours,
      hyThan: DirectionInfo(
        name: 'Hỷ thần',
        direction: hyThanDirectionForCan(dayCanChi.canIndex),
      ),
      taiThan: DirectionInfo(
        name: 'Tài thần',
        direction: taiThanDirectionForCan(dayCanChi.canIndex),
      ),
      disclaimer: almanacDisclaimer,
      monthBranchByTietKhi: CanChi.chis[monthBranchTietKhi % 12],
      trucByLunarMonth: _truc[trucIndexLunar].name,
    );
  }
}
