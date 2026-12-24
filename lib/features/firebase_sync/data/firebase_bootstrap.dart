import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, visibleForTesting;

import 'firebase_client_config.dart';

/// Khởi tạo Firebase theo nhu cầu (lazy).
///
/// Ứng dụng vẫn chạy đầy đủ offline khi chưa cấu hình Firebase hoặc khi chưa
/// đăng nhập; Firebase chỉ được khởi tạo khi người dùng thực sự đăng nhập/đồng
/// bộ. Nếu bật `FIREBASE_USE_EMULATOR`, sau khi khởi tạo sẽ trỏ Firebase Auth
/// và Firestore vào emulator theo host/port cấu hình. Nếu bật
/// `FIREBASE_APP_CHECK_ENABLED`, App Check được kích hoạt với Play Integrity
/// (Android) và DeviceCheck (iOS/macOS), hoặc debug provider khi
/// `FIREBASE_APP_CHECK_DEBUG=true`.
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
      if (config.useEmulator) {
        final host = config.effectiveEmulatorHost;
        await FirebaseAuth.instance.useAuthEmulator(
          host,
          config.authEmulatorPort,
        );
        FirebaseFirestore.instance.useFirestoreEmulator(
          host,
          config.firestoreEmulatorPort,
        );
      }
      if (config.appCheckEnabled) {
        await _activateAppCheck(config);
      }
      return true;
    } catch (_) {
      // Khởi tạo lỗi (ví dụ thiếu cấu hình nền tảng): cho phép thử lại lần sau.
      _pending = null;
      rethrow;
    }
  }

  /// Kích hoạt App Check; lỗi App Check (chưa đăng ký app trên Firebase
  /// Console, thiếu Google Play Services…) không được làm hỏng ứng dụng offline.
  /// Khi máy chủ chưa bật cưỡng chế App Check, request vẫn chạy bình thường.
  static Future<void> _activateAppCheck(FirebaseClientConfig config) async {
    if (defaultTargetPlatform != TargetPlatform.android &&
        defaultTargetPlatform != TargetPlatform.iOS &&
        defaultTargetPlatform != TargetPlatform.macOS) {
      return;
    }
    final debug = config.appCheckDebug;
    try {
      await FirebaseAppCheck.instance.activate(
        providerAndroid:
            debug
                ? const AndroidDebugProvider()
                : const AndroidPlayIntegrityProvider(),
        providerApple:
            debug
                ? const AppleDebugProvider()
                : const AppleDeviceCheckProvider(),
      );
    } catch (_) {
      // Không chặn đồng bộ/khởi động offline nếu App Check không khả dụng.
    }
  }

  @visibleForTesting
  static void resetForTests() {
    _pending = null;
  }
}
