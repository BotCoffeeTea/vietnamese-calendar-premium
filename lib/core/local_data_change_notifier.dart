import 'dart:async';

/// Tín hiệu khi dữ liệu người dùng thay đổi trên máy.
///
/// Các repository/kho lưu gọi [notifyChanged] sau khi lưu/sửa/xóa thành công;
/// Sync Engine (qua `FirebaseSyncAutoSync`) lắng nghe để tự lập lịch đồng bộ
/// (gộp các thay đổi liên tiếp bằng debounce ngắn). Tín hiệu chỉ ở trong bộ nhớ
/// ứng dụng, không lưu và không gửi lên mạng.
class LocalDataChangeNotifier {
  LocalDataChangeNotifier._();

  static final LocalDataChangeNotifier instance = LocalDataChangeNotifier._();

  final StreamController<void> _controller = StreamController<void>.broadcast();

  Stream<void> get stream => _controller.stream;

  void notifyChanged() {
    if (!_controller.isClosed) {
      _controller.add(null);
    }
  }
}
