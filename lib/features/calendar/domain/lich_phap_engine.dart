import 'can_chi.dart';
import 'lich_phap_catalog.dart';
import 'lunar_date.dart';
import 'solar_date.dart';
import 'vietnam_calendar_engine.dart';

/// Một mục đích chọn ngày được đánh giá theo từng lớp lịch pháp.
class LichPhapPurpose {
  const LichPhapPurpose(this.id, this.label, this.keywords);

  final String id;
  final String label;

  /// Từ khóa so khớp với nội dung "nên làm/kiêng" của bản ghi.
  final List<String> keywords;
}

const List<LichPhapPurpose> lichPhapPurposes = <LichPhapPurpose>[
  LichPhapPurpose('cuoi_hoi', 'Cưới hỏi', <String>['Cưới', 'Hôn nhân']),
  LichPhapPurpose('khai_truong', 'Khai trương', <String>['Khai trương']),
  LichPhapPurpose('dong_tho', 'Động thổ', <String>[
    'Động thổ',
    'Phá dỡ',
    'Xây',
  ]),
  LichPhapPurpose('nhap_trach', 'Nhập trạch', <String>['Nhập trạch']),
  LichPhapPurpose('xuat_hanh', 'Xuất hành', <String>[
    'Xuất hành',
    'Đi xa',
    'Gặp gỡ',
    'Việc công',
  ]),
  LichPhapPurpose('an_tang', 'An táng', <String>['Mai táng', 'An táng']),
  LichPhapPurpose('cau_an', 'Cầu an', <String>[
    'Cầu an',
    'Cầu phúc',
    'Cúng tế',
  ]),
  LichPhapPurpose('ky_ket', 'Ký kết', <String>['Ký kết']),
  LichPhapPurpose('giao_dich', 'Giao dịch', <String>['Giao dịch']),
];

enum LichPhapFactorKind { positive, negative }

class LichPhapFactor {
  const LichPhapFactor({
    required this.layer,
    required this.entryId,
    required this.text,
    required this.kind,
    required this.ruleSummary,
    required this.sourceIds,
    required this.verifiedRule,
  });

  final String layer;
  final String? entryId;
  final String text;
  final LichPhapFactorKind kind;
  final String ruleSummary;
  final List<String> sourceIds;

  /// Công thức đã triển khai và tính được (chưa đối chiếu bản in).
  final bool verifiedRule;
}

class LichPhapPurposeEvaluation {
  const LichPhapPurposeEvaluation({
    required this.purpose,
    required this.factors,
    required this.verdict,
    required this.verdictLabel,
    required this.priorityRule,
  });

  final LichPhapPurpose purpose;
  final List<LichPhapFactor> factors;

  /// `thuan_loi`, `co_yeu_to_ky`, `xung_dot` hoặc `khong_co_yeu_to`.
  final String verdict;
  final String verdictLabel;
  final String priorityRule;
}

/// Kết quả tính lịch pháp cho một ngày, tách theo từng lớp.
class LichPhapDayInfo {
  const LichPhapDayInfo({
    required this.solar,
    required this.lunar,
    required this.monthBranchByTietKhi,
    required this.truc,
    required this.trucByLunarMonth,
    required this.monthBranchLunar,
    required this.thanNgay,
    required this.isHoangDao,
    required this.catHits,
    required this.hungHits,
    required this.purposes,
    required this.priorityRule,
    required this.catalog,
  });

  final SolarDate solar;
  final LunarDate lunar;

  /// Chi tháng lệnh theo tiết khí (tháng Dần từ Lập Xuân).
  final String monthBranchByTietKhi;
  final LichPhapEntry? truc;

  /// Trực theo dị bản tháng âm lịch (mùng Một đổi tháng).
  final String trucByLunarMonth;
  final String monthBranchLunar;

  /// Thần ngày trong 12 thần ngày (hoàng đạo/hắc đạo).
  final LichPhapEntry? thanNgay;
  final bool isHoangDao;

  /// Các cát tinh/hung tinh có công thức đã triển khai và ứng với ngày này.
  final List<LichPhapEntry> catHits;
  final List<LichPhapEntry> hungHits;
  final List<LichPhapPurposeEvaluation> purposes;
  final String priorityRule;
  final LichPhapCatalog catalog;

  bool get trucDiffersFromLunarMonth =>
      truc != null && truc!.name != trucByLunarMonth;

  /// Tú chưa được tính vì mốc khởi đầu chu kỳ 28 ngày chưa xác minh.
  bool get tuComputed => catalog.tuAnchorStatus == 'verified';

  static const String priorityRuleText =
      'Không cộng điểm và không tự quy ra một nhãn tốt/xấu duy nhất. Thứ tự '
      'xem xét: (1) yếu tố kỵ theo tháng/năm đã có công thức tính (Nguyệt Phá, '
      'Tuế Phá, Tam Sát) và điều kiện kiêng của Trực; (2) ngày hoàng đạo/hắc '
      'đạo theo 12 thần ngày; (3) cát tinh đã có công thức tính (Thiên Mã). '
      'Khi cát tinh và hung tinh cùng xuất hiện, ứng dụng hiển thị đủ từng yếu '
      'tố kèm nguồn thay vì kết luận thay người dùng.';

  static LichPhapDayInfo compute({
    required SolarDate solar,
    required LichPhapCatalog catalog,
  }) {
    final lunar = VietnamCalendarEngine.solarToLunar(solar);
    final monthBranch = VietnamCalendarEngine.monthBranchByTietKhi(solar);
    final dayChi = CanChi.forSolarDate(solar).chiIndex;
    final yearChi = CanChi.forLunarYear(lunar.year).chiIndex;
    final trucIndex = (dayChi - monthBranch + 12) % 12;
    final truc = catalog.trucAt(trucIndex);
    final monthBranchLunar = (lunar.month + 1) % 12;
    final trucLunarIndex = (dayChi - monthBranchLunar + 12) % 12;
    final trucLunar = catalog.trucAt(trucLunarIndex);

    final officerIndex = LichPhapEngine.dayOfficerIndex(
      monthBranch: monthBranch,
      dayChi: dayChi,
    );
    final thanNgay = catalog.thanNgayAt(officerIndex);
    final isHoangDao = thanNgay?.polarity == 'hoang_dao';

    final catHits = <LichPhapEntry>[];
    final hungHits = <LichPhapEntry>[];
    for (final entry in catalog.catStars) {
      if (!entry.hasImplementedFormula) continue;
      if (LichPhapEngine.starApplies(
        formula: entry.formula!,
        monthBranch: monthBranch,
        yearChi: yearChi,
        dayChi: dayChi,
      )) {
        catHits.add(entry);
      }
    }
    for (final entry in catalog.hungStars) {
      if (!entry.hasImplementedFormula) continue;
      if (LichPhapEngine.starApplies(
        formula: entry.formula!,
        monthBranch: monthBranch,
        yearChi: yearChi,
        dayChi: dayChi,
      )) {
        hungHits.add(entry);
      }
    }

    final purposes = <LichPhapPurposeEvaluation>[];
    for (final purpose in lichPhapPurposes) {
      purposes.add(
        LichPhapEngine.evaluatePurpose(
          purpose: purpose,
          catalog: catalog,
          truc: truc,
          thanNgay: thanNgay,
          isHoangDao: isHoangDao,
          catHits: catHits,
          hungHits: hungHits,
        ),
      );
    }

    return LichPhapDayInfo(
      solar: solar,
      lunar: lunar,
      monthBranchByTietKhi: CanChi.chis[monthBranch % 12],
      truc: truc,
      trucByLunarMonth: trucLunar?.name ?? '',
      monthBranchLunar: CanChi.chis[monthBranchLunar % 12],
      thanNgay: thanNgay,
      isHoangDao: isHoangDao,
      catHits: catHits,
      hungHits: hungHits,
      purposes: purposes,
      priorityRule: priorityRuleText,
      catalog: catalog,
    );
  }
}

/// Quy tắc tính lịch pháp đã triển khai.
///
/// Chỉ gồm các quy tắc phổ biến, đơn giản và có thể diễn đạt thành công thức
/// rõ ràng; mọi công thức đều ghi nguồn là tài liệu truyền thống chưa đối
/// chiếu bản in. Bản ghi không có công thức ở đây không được tính.
class LichPhapEngine {
  LichPhapEngine._();

  static const List<String> knownFormulas = <String>[
    'truc_by_tiet_khi',
    'day_chi_chong_month',
    'day_chi_chong_year',
    'tam_sat_by_year',
    'thien_ma_by_month_triad',
    'day_officer_by_month',
  ];

  /// Thần ngày trong 12 thần ngày: 0 = Thanh Long … 11 = Câu Trần.
  ///
  /// Quy tắc: (2 × (chi tháng mod 6) + 8) mod 12 là ngày khởi Thanh Long;
  /// lần lượt Thanh Long, Minh Đường, Thiên Hình, Chu Tước, Kim Quỹ, Thiên
  /// Đức, Bạch Hổ, Ngọc Đường, Thiên Lao, Huyền Vũ, Tư Mệnh, Câu Trần.
  static int dayOfficerIndex({required int monthBranch, required int dayChi}) {
    final start = (2 * (monthBranch % 6) + 8) % 12;
    return (dayChi - start + 12) % 12;
  }

  static bool isHoangDaoIndex(int index) =>
      const <int>[0, 1, 4, 5, 7, 10].contains(index % 12);

  static bool starApplies({
    required String formula,
    required int monthBranch,
    required int yearChi,
    required int dayChi,
  }) {
    switch (formula) {
      case 'day_chi_chong_month':
        return dayChi == (monthBranch + 6) % 12;
      case 'day_chi_chong_year':
        return dayChi == (yearChi + 6) % 12;
      case 'tam_sat_by_year':
        final start = _tamSatStart(yearChi);
        return dayChi == start ||
            dayChi == (start + 1) % 12 ||
            dayChi == (start + 2) % 12;
      case 'thien_ma_by_month_triad':
        return dayChi == _thienMaTarget(monthBranch);
      default:
        return false;
    }
  }

  static int _tamSatStart(int yearChi) {
    final group = yearChi % 4;
    return const <int>[5, 2, 11, 8][group];
  }

  static int _thienMaTarget(int monthBranch) {
    final group = monthBranch % 4;
    return const <int>[2, 11, 8, 5][group];
  }

  static LichPhapPurposeEvaluation evaluatePurpose({
    required LichPhapPurpose purpose,
    required LichPhapCatalog catalog,
    required LichPhapEntry? truc,
    required LichPhapEntry? thanNgay,
    required bool isHoangDao,
    required List<LichPhapEntry> catHits,
    required List<LichPhapEntry> hungHits,
  }) {
    final factors = <LichPhapFactor>[];

    if (truc != null) {
      final good = _matchedTexts(truc.goodFor, purpose);
      if (good.isNotEmpty) {
        factors.add(
          LichPhapFactor(
            layer: 'Trực',
            entryId: truc.id,
            text: 'Trực ${truc.name} ghi việc nên làm: ${good.join(', ')}.',
            kind: LichPhapFactorKind.positive,
            ruleSummary: catalog.trucCalculationMethod,
            sourceIds: truc.sourceIds,
            verifiedRule: true,
          ),
        );
      }
      final avoid = _matchedTexts(truc.avoid, purpose);
      if (avoid.isNotEmpty) {
        factors.add(
          LichPhapFactor(
            layer: 'Trực',
            entryId: truc.id,
            text: 'Trực ${truc.name} ghi việc kiêng: ${avoid.join(', ')}.',
            kind: LichPhapFactorKind.negative,
            ruleSummary: catalog.trucCalculationMethod,
            sourceIds: truc.sourceIds,
            verifiedRule: true,
          ),
        );
      }
    }

    if (thanNgay != null) {
      factors.add(
        LichPhapFactor(
          layer: '12 thần ngày',
          entryId: thanNgay.id,
          text:
              isHoangDao
                  ? 'Ngày hoàng đạo (${thanNgay.name}) theo 12 thần ngày; quan niệm truyền thống coi là thuận cho việc thường ngày.'
                  : 'Ngày hắc đạo (${thanNgay.name}) theo 12 thần ngày; quan niệm truyền thống thường coi là kỵ việc lớn.',
          kind:
              isHoangDao
                  ? LichPhapFactorKind.positive
                  : LichPhapFactorKind.negative,
          ruleSummary: catalog.methodFor('day_officer_by_month'),
          sourceIds: thanNgay.sourceIds,
          verifiedRule: true,
        ),
      );
    }

    for (final entry in catHits) {
      final matched = _matchedTexts(entry.goodFor, purpose);
      if (matched.isEmpty) continue;
      factors.add(
        LichPhapFactor(
          layer: 'Cát tinh',
          entryId: entry.id,
          text:
              'Cát tinh ${entry.name} ghi việc phù hợp: ${matched.join(', ')}.',
          kind: LichPhapFactorKind.positive,
          ruleSummary: catalog.methodFor(entry.formula),
          sourceIds: entry.sourceIds,
          verifiedRule: true,
        ),
      );
    }

    for (final entry in hungHits) {
      final matched = _matchedTexts(entry.avoid, purpose);
      if (matched.isEmpty) continue;
      factors.add(
        LichPhapFactor(
          layer: 'Hung tinh',
          entryId: entry.id,
          text:
              'Hung tinh ${entry.name} ghi việc kiêng: ${matched.join(', ')}.',
          kind: LichPhapFactorKind.negative,
          ruleSummary: catalog.methodFor(entry.formula),
          sourceIds: entry.sourceIds,
          verifiedRule: true,
        ),
      );
    }

    final hasPositive = factors.any(
      (factor) => factor.kind == LichPhapFactorKind.positive,
    );
    final hasNegative = factors.any(
      (factor) => factor.kind == LichPhapFactorKind.negative,
    );
    final String verdict;
    final String label;
    if (hasPositive && hasNegative) {
      verdict = 'xung_dot';
      label = 'Có cả yếu tố thuận và yếu tố kỵ — xem từng yếu tố';
    } else if (hasNegative) {
      verdict = 'co_yeu_to_ky';
      label = 'Có yếu tố được nêu là kỵ';
    } else if (hasPositive) {
      verdict = 'thuan_loi';
      label = 'Có yếu tố được nêu là thuận (không có yếu tố kỵ đã xác minh)';
    } else {
      verdict = 'khong_co_yeu_to';
      label = 'Không có yếu tố thuận/kỵ đã xác minh cho mục đích này';
    }

    return LichPhapPurposeEvaluation(
      purpose: purpose,
      factors: factors,
      verdict: verdict,
      verdictLabel: label,
      priorityRule: LichPhapDayInfo.priorityRuleText,
    );
  }

  static List<String> _matchedTexts(
    List<String> texts,
    LichPhapPurpose purpose,
  ) {
    final matched = <String>[];
    for (final text in texts) {
      final lower = text.toLowerCase();
      for (final keyword in purpose.keywords) {
        if (lower.contains(keyword.toLowerCase())) {
          matched.add(text);
          break;
        }
      }
    }
    return matched;
  }
}
