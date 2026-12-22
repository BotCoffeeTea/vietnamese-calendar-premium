import 'firebase_sync_models.dart';

/// Cổng truy cập Firestore cho đồng bộ E2EE.
///
/// Đường dẫn:
/// `users/{uid}/vaults/{vaultId}`
/// `users/{uid}/vaults/{vaultId}/devices/{deviceId}`
/// `users/{uid}/vaults/{vaultId}/records/{recordId}`
/// `users/{uid}/vaults/{vaultId}/syncMetadata/{deviceId}`
abstract class FirebaseSyncRemote {
  Future<List<String>> listVaultIds(String uid);

  Future<SyncVaultInfo?> readVault(String uid, String vaultId);

  Future<void> writeVault(String uid, String vaultId, SyncVaultInfo vault);

  /// Xóa một vault cùng toàn bộ thiết bị, bản ghi, metadata và mã liên kết.
  Future<void> deleteVault(String uid, String vaultId);

  Future<SyncDeviceInfo?> readDevice(
    String uid,
    String vaultId,
    String deviceId,
  );

  Future<List<SyncDeviceInfo>> readDevices(String uid, String vaultId);

  Future<void> writeDevice(String uid, String vaultId, SyncDeviceInfo device);

  Future<List<SyncRemoteRecord>> readRecords(String uid, String vaultId);

  /// Chỉ đọc các bản ghi có `updatedAt >= updatedAtOrAfter` để đồng bộ tăng
  /// dần; dùng kèm kiểm tra đầy đủ định kỳ để phát hiện trường hợp lệch đồng hồ
  /// hoặc bản ghi bị xóa ngoài luồng.
  Future<List<SyncRemoteRecord>> readRecordsSince(
    String uid,
    String vaultId, {
    required int updatedAtOrAfter,
  });

  Future<SyncRemoteRecord?> readRecord(
    String uid,
    String vaultId,
    String recordId,
  );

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

  Future<void> writeLink(String uid, String vaultId, SyncLinkInfo link);

  Future<SyncLinkInfo?> readLink(String uid, String vaultId, String linkId);

  Future<List<SyncLinkInfo>> readLinks(String uid, String vaultId);

  /// Xóa toàn bộ dữ liệu Firestore của một Firebase UID.
  Future<void> deleteUserData(String uid);
}

/// Đăng nhập Google tùy chọn (Firebase Authentication).
abstract class GoogleAccountGateway {
  bool get isConfigured;

  Future<FirebaseSyncAccount?> currentAccount();

  /// Trả null nếu người dùng hủy hộp thoại đăng nhập.
  Future<FirebaseSyncAccount?> signInWithGoogle();

  Future<void> signOut();

  /// Xóa tài khoản đăng nhập hiện tại khỏi Firebase Auth/Google.
  Future<void> deleteAccount();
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
