import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Cấu hình client Firebase, truyền lúc build bằng
/// `--dart-define-from-file=firebase_config.json` hoặc `--dart-define`.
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
  });

  factory FirebaseClientConfig.fromEnvironment() {
    return const FirebaseClientConfig(
      projectId: String.fromEnvironment('FIREBASE_PROJECT_ID'),
      apiKey: String.fromEnvironment('FIREBASE_API_KEY'),
      appId: String.fromEnvironment('FIREBASE_APP_ID'),
      messagingSenderId: String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID'),
      iosAppId: String.fromEnvironment('FIREBASE_IOS_APP_ID'),
      authDomain: String.fromEnvironment('FIREBASE_AUTH_DOMAIN'),
      storageBucket: String.fromEnvironment('FIREBASE_STORAGE_BUCKET'),
      googleServerClientId: String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID'),
      googleIosClientId: String.fromEnvironment('GOOGLE_IOS_CLIENT_ID'),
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

  bool get isConfigured =>
      projectId.isNotEmpty &&
      apiKey.isNotEmpty &&
      appId.isNotEmpty &&
      messagingSenderId.isNotEmpty;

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
