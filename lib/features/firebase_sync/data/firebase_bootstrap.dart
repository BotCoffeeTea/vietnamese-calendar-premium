import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;

import 'firebase_client_config.dart';

/// Khởi tạo Firebase theo nhu cầu (lazy).
///
/// Ứng dụng vẫn chạy đầy đủ offline khi chưa cấu hình Firebase hoặc khi chưa
/// đăng nhập; Firebase chỉ được khởi tạo khi người dùng thực sự đăng nhập/đồng bộ.
class FirebaseBootstrap {
  FirebaseBootstrap._();

  static Future<bool>? _pending;

  static Future<bool> ensureInitialized(FirebaseClientConfig config) {
    if (!config.isConfigured) return Future<bool>.value(false);
    return _pending ??= _initialize(config);
  }

  static Future<bool> _initialize(FirebaseClientConfig config) async {
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(options: config.options);
      }
      return true;
    } catch (_) {
      // Khởi tạo lỗi (ví dụ thiếu cấu hình nền tảng): cho phép thử lại lần sau.
      _pending = null;
      rethrow;
    }
  }

  @visibleForTesting
  static void resetForTests() {
    _pending = null;
  }
}
