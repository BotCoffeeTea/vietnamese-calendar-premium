import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Cấu hình client Firebase, truyền lúc build bằng
/// `--dart-define-from-file=firebase_config.json` hoặc `--dart-define`.
///
/// Có thể chạy với Firebase Emulator trước khi có cấu hình Firebase thật:
/// đặt `FIREBASE_USE_EMULATOR=true` (và tùy chọn `FIREBASE_EMULATOR_HOST`,
/// `FIREBASE_AUTH_EMULATOR_PORT`, `FIREBASE_FIRESTORE_EMULATOR_PORT`). Khi
/// thiếu thông tin project, chế độ emulator dùng project demo `demo-lichviet`.
///
/// Firebase App Check được bật mặc định khi đã cấu hình Firebase
/// (`FIREBASE_APP_CHECK_ENABLED=true`); đặt `false` để tắt. Khi thử nghiệm với
/// emulator hoặc bản debug cần `FIREBASE_APP_CHECK_DEBUG=true` (hoặc để trống
/// khi `FIREBASE_USE_EMULATOR=true`) để dùng debug provider; token debug chỉ
/// dùng cho môi trường thử nghiệm và không được dùng cho bản phát hành.
///
/// Đây là cấu hình client (apiKey/appId/projectId…), không phải khóa bí mật
/// phía máy chủ và không thay thế Firestore Security Rules. Không chứa khóa
/// Admin SDK hoặc mật khẩu dịch vụ.
class FirebaseClientConfig {
  const FirebaseClientConfig({
    required this.projectId,
    required this.apiKey,
    required this.appId,
    required this.messagingSenderId,
    this.iosAppId = '',
    this.authDomain = '',
    this.storageBucket = '',
    this.googleServerClientId = '',
    this.googleIosClientId = '',
    this.useEmulator = false,
    this.emulatorHost = '',
    this.authEmulatorPort = 9099,
    this.firestoreEmulatorPort = 8080,
    this.appCheckEnabled = true,
    this.appCheckDebug = false,
  });

  factory FirebaseClientConfig.fromEnvironment() {
    const projectIdRaw = String.fromEnvironment('FIREBASE_PROJECT_ID');
    const apiKeyRaw = String.fromEnvironment('FIREBASE_API_KEY');
    const appIdRaw = String.fromEnvironment('FIREBASE_APP_ID');
    const messagingSenderIdRaw = String.fromEnvironment(
      'FIREBASE_MESSAGING_SENDER_ID',
    );
    const iosAppIdRaw = String.fromEnvironment('FIREBASE_IOS_APP_ID');
    const authDomain = String.fromEnvironment('FIREBASE_AUTH_DOMAIN');
    const storageBucket = String.fromEnvironment('FIREBASE_STORAGE_BUCKET');
    const googleServerClientId = String.fromEnvironment(
      'GOOGLE_SERVER_CLIENT_ID',
    );
    const googleIosClientId = String.fromEnvironment('GOOGLE_IOS_CLIENT_ID');
    const useEmulatorFlag = String.fromEnvironment('FIREBASE_USE_EMULATOR');
    const emulatorHost = String.fromEnvironment('FIREBASE_EMULATOR_HOST');
    const authPortRaw = String.fromEnvironment('FIREBASE_AUTH_EMULATOR_PORT');
    const firestorePortRaw = String.fromEnvironment(
      'FIREBASE_FIRESTORE_EMULATOR_PORT',
    );
    const appCheckEnabledRaw = String.fromEnvironment(
      'FIREBASE_APP_CHECK_ENABLED',
      defaultValue: 'true',
    );
    const appCheckDebugRaw = String.fromEnvironment('FIREBASE_APP_CHECK_DEBUG');

    final useEmulator = useEmulatorFlag == 'true' || emulatorHost.isNotEmpty;
    // Debug provider cho môi trường thử nghiệm/emulator; chỉ bật khi
    // FIREBASE_APP_CHECK_DEBUG=true hoặc khi chạy emulator mà không tắt rõ ràng.
    final appCheckDebug =
        appCheckDebugRaw == 'true' || (useEmulator && appCheckDebugRaw.isEmpty);
    return FirebaseClientConfig(
      projectId:
          projectIdRaw.isEmpty && useEmulator ? 'demo-lichviet' : projectIdRaw,
      apiKey: apiKeyRaw.isEmpty && useEmulator ? 'demo-api-key' : apiKeyRaw,
      appId:
          appIdRaw.isEmpty && useEmulator
              ? '1:000000000000:android:demo'
              : appIdRaw,
      messagingSenderId:
          messagingSenderIdRaw.isEmpty && useEmulator
              ? '000000000000'
              : messagingSenderIdRaw,
      iosAppId:
          iosAppIdRaw.isEmpty && useEmulator
              ? '1:000000000000:ios:demo'
              : iosAppIdRaw,
      authDomain: authDomain,
      storageBucket: storageBucket,
      googleServerClientId: googleServerClientId,
      googleIosClientId: googleIosClientId,
      useEmulator: useEmulator,
      emulatorHost: emulatorHost,
      authEmulatorPort: int.tryParse(authPortRaw) ?? 9099,
      firestoreEmulatorPort: int.tryParse(firestorePortRaw) ?? 8080,
      appCheckEnabled: appCheckEnabledRaw != 'false',
      appCheckDebug: appCheckDebug,
    );
  }

  /// Cấu hình chạy với Firebase Emulator, dùng project demo không cần
  /// cấu hình Firebase thật.
  factory FirebaseClientConfig.demoForEmulator({
    String host = '127.0.0.1',
    int authPort = 9099,
    int firestorePort = 8080,
  }) {
    return FirebaseClientConfig(
      projectId: 'demo-lichviet',
      apiKey: 'demo-api-key',
      appId: '1:000000000000:android:demo',
      messagingSenderId: '000000000000',
      iosAppId: '1:000000000000:ios:demo',
      useEmulator: true,
      emulatorHost: host,
      authEmulatorPort: authPort,
      firestoreEmulatorPort: firestorePort,
      appCheckEnabled: false,
    );
  }

  final String projectId;
  final String apiKey;
  final String appId;
  final String messagingSenderId;
  final String iosAppId;
  final String authDomain;
  final String storageBucket;
  final String googleServerClientId;
  final String googleIosClientId;
  final bool useEmulator;
  final String emulatorHost;
  final int authEmulatorPort;
  final int firestoreEmulatorPort;

  /// Bật Firebase App Check (Play Integrity trên Android, DeviceCheck trên
  /// iOS/macOS). Mặc định bật khi đã cấu hình Firebase.
  final bool appCheckEnabled;

  /// Dùng debug provider của App Check cho môi trường thử nghiệm.
  final bool appCheckDebug;

  bool get isConfigured =>
      projectId.isNotEmpty &&
      apiKey.isNotEmpty &&
      appId.isNotEmpty &&
      messagingSenderId.isNotEmpty;

  /// Host emulator: `10.0.2.2` cho Android emulator nếu không khai báo;
  /// `localhost` cho iOS simulator/desktop.
  String get effectiveEmulatorHost {
    if (emulatorHost.isNotEmpty) return emulatorHost;
    return defaultTargetPlatform == TargetPlatform.android
        ? '10.0.2.2'
        : 'localhost';
  }

  FirebaseOptions get options {
    final isIos = defaultTargetPlatform == TargetPlatform.iOS;
    final resolvedAppId = isIos && iosAppId.isNotEmpty ? iosAppId : appId;
    return FirebaseOptions(
      apiKey: apiKey,
      appId: resolvedAppId,
      messagingSenderId: messagingSenderId,
      projectId: projectId,
      authDomain: authDomain.isEmpty ? null : authDomain,
      storageBucket: storageBucket.isEmpty ? null : storageBucket,
      iosClientId: googleIosClientId.isEmpty ? null : googleIosClientId,
    );
  }

  /// Client ID máy chủ (web) dùng để lấy idToken trên Android.
  String get serverClientId => googleServerClientId;
}
