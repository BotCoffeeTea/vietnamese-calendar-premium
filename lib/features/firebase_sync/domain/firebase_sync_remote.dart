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
    required int updatedAt,
  });

  /// Đọc mốc đồng bộ của các thiết bị trong vault (`syncMetadata/{deviceId}`)
  /// để phát hiện lệch đồng hồ giữa các thiết bị (không đọc bản ghi/dữ liệu).
  Future<List<SyncDeviceSyncMetadata>> readSyncMetadata(
    String uid,
    String vaultId,
  );

  Future<void> writeLink(String uid, String vaultId, SyncLinkInfo link);

  Future<SyncLinkInfo?> readLink(String uid, String vaultId, String linkId);

  Future<List<SyncLinkInfo>> readLinks(String uid, String vaultId);

  /// Nhận yêu cầu liên kết trong một giao dịch nguyên tử: kiểm tra mã, hạn, số
  /// lượt thử và trạng thái chưa có thiết bị mới, trừ lượt thử, gắn thông tin
  /// thiết bị mới/challenge và tăng `revision` thêm 1. Hai yêu cầu đồng thời
  /// không thể cùng nhận một mã hoặc cùng trừ vượt số lượt thử.
  Future<SyncLinkClaimOutcome> claimLinkJoin(
    String uid,
    String normalizedCode,
    List<SyncLinkCandidate> candidates, {
    required String joinerDeviceId,
    required String joinerDeviceName,
    required String joinerIdentityPublicKey,
    required String joinerExchangePublicKey,
    required String challenge,
    required int now,
  });

  /// Ghi link theo giao dịch, chỉ ghi khi `revision` hiện tại bằng
  /// [expectedRevision]. Không ghi và trả link hiện tại nếu có thay đổi khác.
  Future<SyncLinkUpdateOutcome> updateLink(
    String uid,
    String vaultId,
    SyncLinkInfo link, {
    required int expectedRevision,
  });

  /// Tiêu mã liên kết trong giao dịch (chỉ một lần): chỉ đặt `usedAt` khi link
  /// chưa dùng, đã xác nhận, thuộc đúng thiết bị mới và `revision` khớp.
  Future<SyncLinkUpdateOutcome> consumeLink(
    String uid,
    String vaultId,
    String linkId, {
    required int expectedRevision,
    required String joinerDeviceId,
    required int usedAt,
  });

  /// Xóa toàn bộ dữ liệu Firestore của một Firebase UID.
  Future<void> deleteUserData(String uid);
}

/// Một liên kết ứng viên để đối chiếu mã trong giao dịch nguyên tử.
class SyncLinkCandidate {
  const SyncLinkCandidate({required this.vaultId, required this.linkId});

  final String vaultId;
  final String linkId;
}

/// Kết quả nhận yêu cầu liên kết trong giao dịch.
class SyncLinkClaimOutcome {
  const SyncLinkClaimOutcome({required this.matched, this.vaultId, this.link});

  final bool matched;
  final String? vaultId;
  final SyncLinkInfo? link;
}

/// Kết quả cập nhật hoặc tiêu mã liên kết theo giao dịch.
class SyncLinkUpdateOutcome {
  const SyncLinkUpdateOutcome({required this.written, this.current});

  final bool written;
  final SyncLinkInfo? current;
}

/// Đăng nhập Google tùy chọn (Firebase Authentication).
abstract class GoogleAccountGateway {
  bool get isConfigured;

  Future<FirebaseSyncAccount?> currentAccount();

  /// Trả null nếu người dùng hủy hộp thoại đăng nhập.
  Future<FirebaseSyncAccount?> signInWithGoogle();

  Future<void> signOut();

  /// Xác thực lại người dùng hiện tại bằng Google trước khi xóa tài khoản.
  ///
  /// Trả false nếu người dùng hủy hộp thoại chọn tài khoản Google; ném lỗi
  /// khi chưa cấu hình Firebase, chưa đăng nhập hoặc cần đăng nhập gần đây.
  Future<bool> reauthenticateWithGoogle();

  /// Xóa tài khoản đăng nhập hiện tại khỏi Firebase Auth/Google.
  Future<void> deleteAccount();
}

/// Mốc đồng bộ của một thiết bị (`syncMetadata/{deviceId}`).
///
/// `updatedAt` do thiết bị ghi nên chỉ dùng để phát hiện lệch đồng hồ, không
/// dùng làm mốc quyết định bản ghi đã đổi hay chưa.
class SyncDeviceSyncMetadata {
  const SyncDeviceSyncMetadata({
    required this.deviceId,
    required this.lastRevision,
    required this.updatedAt,
  });

  final String deviceId;
  final int lastRevision;
  final int updatedAt;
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
