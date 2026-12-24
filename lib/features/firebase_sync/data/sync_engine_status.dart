part of 'sync_engine.dart';

/// Lịch sử, nhật ký và chẩn đoán trạng thái đồng bộ.
mixin _FirebaseSyncStatusOperations {
  FirebaseSyncLocalStore get _local;
  FirebaseClientConfig get _config;
  FirebaseSyncRemote get _remote;

  Future<FirebaseSyncStatus> status();
  Future<FirebaseSyncAccount?> _safeAccount();
  Future<_DeviceIdentity> _ensureIdentity();
  Future<Map<String, _KnownVault>> _readVaultRegistry(String uid);
  Future<String> _currentVaultScope();
  Future<DateTime?> _readLastSyncAt();
  Future<_PersistedState?> _readPersistedState();
  Future<void> _persistState(FirebaseSyncState state, String? message);
  int _nowMillis();

  /// Khôi phục một phiên bản cũ của bản ghi thành dữ liệu hiện tại.
  ///
  /// Đây là một chỉnh sửa địa phương: lần đồng bộ sau sẽ hợp nhất và đẩy lên
  /// như một revision mới, không ghi đè âm thầm bản trên máy chủ.
  Future<void> restoreHistory(String historyId) async {
    final entry = await _local.historyEntry(historyId);
    if (entry == null) return;
    if (!SyncRecordTypes.isKnown(entry.recordType)) return;
    await _local.applyFields(
      SyncPlainRecord(
        recordId: entry.recordId,
        recordType: entry.recordType,
        entityId: entry.entityId,
        fields: entry.fields,
      ),
      entry.fields,
    );
  }

  Future<List<SyncHistoryEntry>> historyFor(String recordId) async =>
      _local.historyFor(await _currentVaultScope(), recordId);

  Future<List<SyncHistoryEntry>> recentHistory({int limit = 40}) async =>
      _local.recentHistory(await _currentVaultScope(), limit: limit);

  Future<List<SyncConflictEntry>> conflicts({int limit = 40}) async =>
      _local.conflicts(await _currentVaultScope(), limit: limit);

  Future<DateTime?> lastLegacyImportAt() async {
    final raw = await _local.readMeta(
      FirebaseSyncEngine._legacyImportedMetaKey,
    );
    final millis = int.tryParse(raw ?? '');
    if (millis == null) return null;
    return DateTime.fromMillisecondsSinceEpoch(millis);
  }

  /// Nhật ký các lần đồng bộ gần đây (mới nhất trước).
  Future<List<SyncActivityEntry>> recentActivity({int limit = 20}) =>
      _local.recentActivity(limit: limit);

  /// Các bản ghi Firestore bị từ chối gần đây do phát lại/sai metadata
  /// (chỉ metadata, không có khóa hay plaintext).
  Future<List<SyncRejectedRecord>> recentRejections({int limit = 20}) =>
      _local.recentRejections(limit: limit);

  /// Tổng hợp trạng thái, bộ đếm, App Check và thiết bị hiện tại cho chẩn
  /// đoán; không đọc hay trả về token, khóa hay plaintext.
  Future<FirebaseSyncDiagnostics> diagnostics() async {
    final status = await this.status();
    final activity = await _local.recentActivity();
    final rejections = await _local.recentRejections();
    var vaultCount = 0;
    var deviceCount = 0;
    String? currentDeviceId;
    String? currentDeviceName;
    if (_config.isConfigured && status.uid != null) {
      try {
        final account = await _safeAccount();
        if (account != null) {
          final identity = await _ensureIdentity();
          currentDeviceId = identity.deviceId;
          try {
            final vaultIds = await _remote.listVaultIds(account.uid);
            vaultCount = vaultIds.length;
          } catch (_) {
            // Hiển thị số vault đã biết trên thiết bị nếu offline.
            final registry = await _readVaultRegistry(account.uid);
            vaultCount = registry.length;
          }
          if (vaultCount == 0) vaultCount = 1;
          try {
            final devices = await _remote.readDevices(
              account.uid,
              identity.vaultId,
            );
            deviceCount = devices.length;
            for (final device in devices) {
              if (device.deviceId == identity.deviceId) {
                currentDeviceName = device.deviceName;
                break;
              }
            }
          } catch (_) {
            // Không đọc được danh sách thiết bị khi offline.
          }
          if (deviceCount == 0) deviceCount = 1;
          if (currentDeviceName == null || currentDeviceName.trim().isEmpty) {
            final shortId = identity.deviceId.length > 6
                ? identity.deviceId.substring(0, 6)
                : identity.deviceId;
            currentDeviceName = 'Thiết bị $shortId';
          }
        }
      } catch (_) {
        // Chẩn đoán không được làm hỏng màn hình khi Firebase lỗi.
      }
    }
    return FirebaseSyncDiagnostics(
      status: status,
      activity: activity,
      rejections: rejections,
      vaultCount: vaultCount,
      deviceCount: deviceCount,
      currentDeviceId: currentDeviceId,
      currentDeviceName: currentDeviceName,
      appCheckEnabled: _config.appCheckEnabled,
      appCheckDebug: _config.appCheckDebug,
      generatedAt: _nowMillis(),
    );
  }
}
