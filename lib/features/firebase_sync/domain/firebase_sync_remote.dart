import 'firebase_sync_models.dart';

/// Cổng truy cập Firestore cho đồng bộ E2EE.
///
/// Đường dẫn:
/// `users/{uid}/vaults/{vaultId}`
/// `users/{uid}/vaults/{vaultId}/devices/{deviceId}`
/// `users/{uid}/vaults/{vaultId}/records/{recordId}`
/// `users/{uid}/vaults/{vaultId}/syncMetadata/{deviceId}`
abstract class FirebaseSyncRemote {
  Future<SyncVaultInfo?> readVault(String uid, String vaultId);

  Future<void> writeVault(String uid, String vaultId, SyncVaultInfo vault);

  Future<SyncDeviceInfo?> readDevice(
    String uid,
    String vaultId,
    String deviceId,
  );

  Future<void> writeDevice(
    String uid,
    String vaultId,
    SyncDeviceInfo device,
  );

  Future<List<SyncRemoteRecord>> readRecords(String uid, String vaultId);

  /// Ghi bản ghi theo cơ chế so sánh revision trong giao dịch Firestore.
  ///
  /// [expectedRevision] = 0 nghĩa là kỳ vọng bản ghi chưa tồn tại. Khi bản ghi
  /// trên Firestore đã khác kỳ vọng, không ghi và trả lại bản ghi hiện tại.
  Future<SyncWriteOutcome> putRecord(
    String uid,
    String vaultId,
    SyncRemoteRecord record, {
    required int expectedRevision,
  });

  Future<void> writeSyncMetadata(
    String uid,
    String vaultId,
    String deviceId, {
    required int lastRevision,
  });
}

/// Đăng nhập Google tùy chọn (Firebase Authentication).
abstract class GoogleAccountGateway {
  bool get isConfigured;

  Future<FirebaseSyncAccount?> currentAccount();

  /// Trả null nếu người dùng hủy hộp thoại đăng nhập.
  Future<FirebaseSyncAccount?> signInWithGoogle();

  Future<void> signOut();
}

/// Đọc/ghi thiết lập ứng dụng như một bản ghi đồng bộ.
abstract class SyncSettingsStore {
  Future<Map<String, Object?>> readSettings();

  Future<void> writeSettings(Map<String, Object?> values);
}

/// Nguồn vault Cloudflare cũ để nhập dữ liệu sang Firebase.
abstract class LegacyVaultSource {
  Future<Map<String, Object?>?> fetchPayload();
}
