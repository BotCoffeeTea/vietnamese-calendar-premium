import '../../calendar/domain/lich_phap_catalog.dart';
import '../../calendar/domain/lich_phap_engine.dart';
import '../../calendar/domain/solar_date.dart';

/// Một ngày có ít nhất một yếu tố thuận/kỵ đã xác minh cho mục đích đang xét.
class GoodDayResult {
  const GoodDayResult({required this.day, required this.evaluation});

  final LichPhapDayInfo day;
  final LichPhapPurposeEvaluation evaluation;

  bool get hasPositive =>
      evaluation.verdict == 'thuan_loi' || evaluation.verdict == 'xung_dot';

  bool get hasNegative =>
      evaluation.verdict == 'co_yeu_to_ky' || evaluation.verdict == 'xung_dot';

  /// Thứ hạng hiển thị: 0 = thuận lợi, 1 = có cả thuận và kỵ, 2 = có yếu tố
  /// kỵ; 3 dành cho giá trị không xác định (không được đưa vào kết quả).
  int get rank {
    switch (evaluation.verdict) {
      case 'thuan_loi':
        return 0;
      case 'xung_dot':
        return 1;
      case 'co_yeu_to_ky':
        return 2;
      default:
        return 3;
    }
  }
}

/// Quét từng ngày trong [days] ngày kể từ [start] và trả về các ngày có yếu
/// tố thuận/kỵ đã xác minh cho [purpose], xếp ngày thuận lên trước (thuận
/// lợi, rồi có cả thuận và kỵ, rồi có yếu tố kỵ); cùng thứ hạng giữ thứ tự
/// ngày tăng dần.
///
/// Không cộng điểm và không tự tạo công thức mới: mỗi ngày đều được tính
/// bằng [LichPhapDayInfo.compute] từ kho lịch pháp đã nạp.
List<GoodDayResult> findGoodDays({
  required LichPhapPurpose purpose,
  required SolarDate start,
  required int days,
  required LichPhapCatalog catalog,
}) {
  final results = <GoodDayResult>[];
  for (var offset = 0; offset < days; offset++) {
    final solar = start.addDays(offset);
    final info = LichPhapDayInfo.compute(solar: solar, catalog: catalog);
    LichPhapPurposeEvaluation? evaluation;
    for (final item in info.purposes) {
      if (item.purpose.id == purpose.id) {
        evaluation = item;
        break;
      }
    }
    if (evaluation == null || evaluation.factors.isEmpty) continue;
    results.add(GoodDayResult(day: info, evaluation: evaluation));
  }
  results.sort((a, b) {
    final byRank = a.rank.compareTo(b.rank);
    if (byRank != 0) return byRank;
    return a.day.solar.compareTo(b.day.solar);
  });
  return results;
}
