import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vietnamese_calendar_premium/features/firebase_sync/data/firebase_sync_error_translator.dart';
import 'package:vietnamese_calendar_premium/features/firebase_sync/domain/firebase_sync_models.dart';

void main() {
  group('FirebaseSyncErrorTranslator', () {
    test('maps network exceptions to retryable offline state', () {
      final failure = FirebaseSyncErrorTranslator.translate(
        const SocketException('offline'),
      );

      expect(failure.state, FirebaseSyncState.waitingForNetwork);
      expect(failure.message, contains('Dữ liệu trên máy vẫn được giữ'));
    });

    test('maps Firestore permission errors', () {
      final failure = FirebaseSyncErrorTranslator.translate(
        _FirebaseLikeError('permission-denied'),
      );

      expect(failure.state, FirebaseSyncState.permissionError);
    });

    test('maps expired authentication errors', () {
      final failure = FirebaseSyncErrorTranslator.translate(
        _FirebaseLikeError('requires-recent-login'),
      );

      expect(failure.state, FirebaseSyncState.authError);
    });

    test('maps quota errors without treating local data as unavailable', () {
      final failure = FirebaseSyncErrorTranslator.translate(
        _FirebaseLikeError('resource-exhausted'),
      );

      expect(failure.state, FirebaseSyncState.quotaExceeded);
      expect(failure.message, contains('Dữ liệu trên máy vẫn dùng bình thường'));
    });

    test('keeps unknown Firebase codes visible as a generic error', () {
      final failure = FirebaseSyncErrorTranslator.translate(
        _FirebaseLikeError('internal'),
      );

      expect(failure.state, FirebaseSyncState.error);
      expect(failure.message, 'Lỗi Firebase: internal.');
    });

    test('maps unclassified errors to a generic sync error', () {
      final failure = FirebaseSyncErrorTranslator.translate(
        StateError('unexpected'),
      );

      expect(failure.state, FirebaseSyncState.error);
      expect(failure.message, contains('unexpected'));
    });
  });
}

class _FirebaseLikeError {
  const _FirebaseLikeError(this.code);

  final String code;
}
