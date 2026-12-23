/// Trạng thái kiểm chứng của dữ liệu lịch pháp.
enum LichPhapVerificationStatus {
  verified(
    'Đã xác minh',
    'Đã đối chiếu với nguồn in hoặc nguồn nghiên cứu cụ thể; chỉ dùng khi có '
        'bằng chứng.',
  ),
  reference(
    'Tham khảo',
    'Dùng làm tài liệu tham khảo hoặc bảng hiện có; chưa đối chiếu bản in cụ '
        'thể.',
  ),
  unverified(
    'Chưa xác minh',
    'Chưa đối chiếu nguồn in cụ thể; chỉ hiển thị để tham khảo.',
  );

  const LichPhapVerificationStatus(this.label, this.description);

  final String label;
  final String description;

  static LichPhapVerificationStatus fromConfidence(String? confidence) {
    switch (confidence) {
      case 'verified':
        return LichPhapVerificationStatus.verified;
      case 'reference':
      case 'implemented':
        return LichPhapVerificationStatus.reference;
      default:
        return LichPhapVerificationStatus.unverified;
    }
  }
}
