import 'dart:async';
import 'dart:io';

import '../domain/firebase_sync_models.dart';
import '../domain/firebase_sync_remote.dart';
import '../domain/record_crypto.dart';

/// Chuẩn hóa lỗi từ mạng, Firebase và lớp mã hóa thành trạng thái đồng bộ.
///
/// Tách bộ chuyển đổi lỗi khỏi engine để luồng đồng bộ không phải kiêm nhiệm
/// việc phân loại lỗi của từng tầng.
class FirebaseSyncErrorTranslator {
  const FirebaseSyncErrorTranslator._();

  static FirebaseSyncFailure translate(Object error) {
    if (error is FirebaseSyncFailure) return error;
    if (error is SyncCryptoException) {
      return FirebaseSyncFailure(
        FirebaseSyncState.cryptoError,
        error.message,
      );
    }
    if (error is FirebaseSyncException) {
      return FirebaseSyncFailure(
        error.message.toLowerCase().contains('chưa cấu hình')
            ? FirebaseSyncState.notConfigured
            : FirebaseSyncState.error,
        error.message,
      );
    }
    if (error is FirebaseSyncFormatException) {
      return FirebaseSyncFailure(FirebaseSyncState.error, error.message);
    }
    if (error is SocketException ||
        error is HttpException ||
        error is TimeoutException) {
      return const FirebaseSyncFailure(
        FirebaseSyncState.waitingForNetwork,
        'Chưa có kết nối mạng. Dữ liệu trên máy vẫn được giữ và sẽ tự đồng bộ '
        'khi có Internet.',
      );
    }
    final code = _errorCode(error);
    if (code != null) {
      switch (code) {
        case 'network-request-failed':
        case 'unavailable':
        case 'deadline-exceeded':
          return const FirebaseSyncFailure(
            FirebaseSyncState.waitingForNetwork,
            'Không kết nối được Firebase. Dữ liệu trên máy vẫn được giữ và sẽ '
            'tự đồng bộ khi có Internet.',
          );
        case 'permission-denied':
          return const FirebaseSyncFailure(
            FirebaseSyncState.permissionError,
            'Firestore từ chối truy cập dữ liệu của tài khoản này.',
          );
        case 'unauthenticated':
        case 'user-disabled':
        case 'user-not-found':
        case 'user-token-expired':
        case 'requires-recent-login':
        case 'invalid-credential':
        case 'account-exists-with-different-credential':
          return const FirebaseSyncFailure(
            FirebaseSyncState.authError,
            'Phiên đăng nhập Firebase không còn hợp lệ. Hãy đăng nhập lại bằng '
            'Google.',
          );
        case 'resource-exhausted':
        case 'quota-exceeded':
        case 'too-many-requests':
          return const FirebaseSyncFailure(
            FirebaseSyncState.quotaExceeded,
            'Đã vượt hạn mức Firebase. Dữ liệu trên máy vẫn dùng bình thường; '
            'đồng bộ sẽ thử lại sau.',
          );
        default:
          return FirebaseSyncFailure(
            FirebaseSyncState.error,
            'Lỗi Firebase: $code.',
          );
      }
    }
    return FirebaseSyncFailure(
      FirebaseSyncState.error,
      'Lỗi đồng bộ: $error',
    );
  }

  static String? _errorCode(Object error) {
    try {
      final dynamic dynamicError = error;
      final Object? code = dynamicError.code;
      return code is String ? code : null;
    } catch (_) {
      return null;
    }
  }
}

/// Lỗi đã được phân loại, dùng chung giữa engine và bộ chuyển đổi.
class FirebaseSyncFailure implements Exception {
  const FirebaseSyncFailure(this.state, this.message);

  final FirebaseSyncState state;
  final String message;

  @override
  String toString() => message;
}
