import 'solar_date.dart';

/// 24 tiết khí theo thứ tự kinh độ mặt trời (độ).
///
/// Các tiết khí "trung khí" nằm ở các kinh độ chia hết cho 30°.
enum SolarTerm {
  lapXuan('Lập Xuân', 315, false),
  vuThuy('Vũ Thủy', 330, true),
  kinhTrap('Kinh Trập', 345, false),
  xuanPhan('Xuân Phân', 0, true),
  thanhMinh('Thanh Minh', 15, false),
  cocVu('Cốc Vũ', 30, true),
  lapHa('Lập Hạ', 45, false),
  tieuMan('Tiểu Mãn', 60, true),
  mangChung('Mang Chủng', 75, false),
  haChi('Hạ Chí', 90, true),
  tieuThu('Tiểu Thử', 105, false),
  daiThu('Đại Thử', 120, true),
  lapThu('Lập Thu', 135, false),
  xuThu('Xử Thử', 150, true),
  bachLo('Bạch Lộ', 165, false),
  thuPhan('Thu Phân', 180, true),
  hanLo('Hàn Lộ', 195, false),
  suongGiang('Sương Giáng', 210, true),
  lapDong('Lập Đông', 225, false),
  tieuTuyet('Tiểu Tuyết', 240, true),
  daiTuyet('Đại Tuyết', 255, false),
  dongChi('Đông Chí', 270, true),
  tieuHan('Tiểu Hàn', 285, false),
  daiHan('Đại Hàn', 300, true);

  const SolarTerm(this.label, this.longitude, this.isMajor);

  final String label;
  final double longitude;
  final bool isMajor;

  /// Khoảng 0..23 tương ứng với 15° gần nhất.
  int get bin => (longitude ~/ 15) % 24;
}

class SolarTermOccurrence {
  const SolarTermOccurrence({required this.term, required this.date});

  final SolarTerm term;
  final SolarDate date;

  String get label => term.label;
}
