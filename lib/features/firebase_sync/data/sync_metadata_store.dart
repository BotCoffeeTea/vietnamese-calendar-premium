import 'dart:convert';

import '../../sync/data/sync_service.dart' show SecureKeyValueStore;
import '../domain/firebase_sync_models.dart';
import 'sync_local_store.dart';

/// Lưu trữ metadata cục bộ cho Firebase Sync.
///
/// Gồm checkpoint đồng bộ tăng dần, nonce liên kết đã dùng, danh sách vault
/// đã biết và trạng thái đồng bộ gần nhất. Khóa lưu trữ và cấu trúc JSON phải
/// giữ nguyên để dữ liệu cũ trên thiết bị vẫn đọc được.
class FirebaseSyncMetadataStore {
  FirebaseSyncMetadataStore(this._local, this._storage);

  static const String _vaultRegistryKeyPrefix = 'sync_vault_registry_';
  static const String _linkUsedNoncesKeyPrefix = 'firebase_link_used_nonces_';
  static const int linkUsedNoncesLimit = 20;
  static const String _stateMetaKey = 'firebase_sync_state';
  static const String _lastSyncMetaKey = 'firebase_last_sync_at';
  static const String _legacyImportedMetaKey = 'legacy_cloudflare_imported_at';

  final FirebaseSyncLocalStore _local;
  final SecureKeyValueStore _storage;

  static String syncCheckpointMetaKey(String vaultId) =>
      '${FirebaseSyncLocalStore.syncCheckpointMetaPrefix}$vaultId';

  static String vaultRegistryKeyFor(String uid) =>
      '$_vaultRegistryKeyPrefix$uid';

  Future<FirebaseSyncCheckpoint?> readCheckpoint(String vaultId) async {
    final raw = await _local.readMeta(syncCheckpointMetaKey(vaultId));
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<Object?, Object?>) return null;
      final map = decoded.map((key, value) => MapEntry(key.toString(), value));
      final updatedAt = map['updatedAt'];
      final lastRevision = map['lastRevision'];
      final fullSyncAt = map['fullSyncAt'];
      final syncCount = map['syncCount'];
      if (updatedAt is! num ||
          lastRevision is! num ||
          fullSyncAt is! num ||
          syncCount is! num) {
        return null;
      }
      final recordRevisions = <String, int>{};
      final rawRevisions = map['revisions'];
      if (rawRevisions is Map<Object?, Object?>) {
        for (final entry in rawRevisions.entries) {
          final key = entry.key;
          final value = entry.value;
          if (key is String && value is num) {
            recordRevisions[key] = value.toInt();
          }
        }
      }
      return FirebaseSyncCheckpoint(
        updatedAt: updatedAt.toInt(),
        lastRevision: lastRevision.toInt(),
        fullSyncAt: fullSyncAt.toInt(),
        syncCount: syncCount.toInt(),
        recordRevisions: recordRevisions,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> writeCheckpoint(
    String vaultId,
    FirebaseSyncCheckpoint checkpoint,
  ) {
    return _local.writeMeta(
      syncCheckpointMetaKey(vaultId),
      jsonEncode(checkpoint.toJson()),
    );
  }

  Future<List<String>> readUsedLinkNonces(String vaultId) async {
    final raw = await _storage.read(
      key: '$_linkUsedNoncesKeyPrefix$vaultId',
    );
    if (raw == null || raw.isEmpty) return <String>[];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return <String>[];
      return decoded.whereType<String>().toList();
    } on FormatException {
      return <String>[];
    }
  }

  Future<void> rememberLinkNonce(
    String vaultId,
    String linkId,
    String nonce,
  ) async {
    final entry = '$linkId|$nonce';
    final used = await readUsedLinkNonces(vaultId);
    used.remove(entry);
    used.insert(0, entry);
    if (used.length > linkUsedNoncesLimit) {
      used.removeRange(linkUsedNoncesLimit, used.length);
    }
    await _storage.write(
      key: '$_linkUsedNoncesKeyPrefix$vaultId',
      value: jsonEncode(used),
    );
  }

  Future<Map<String, FirebaseSyncKnownVault>> readVaultRegistry(
    String uid,
  ) async {
    final raw = await _storage.read(key: vaultRegistryKeyFor(uid));
    if (raw == null || raw.isEmpty) return <String, FirebaseSyncKnownVault>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<Object?, Object?>) {
        return <String, FirebaseSyncKnownVault>{};
      }
      final registry = <String, FirebaseSyncKnownVault>{};
      for (final entry in decoded.entries) {
        final vaultId = entry.key.toString();
        final value = entry.value;
        if (value is! Map<Object?, Object?>) continue;
        final map = value.map(
          (key, value) => MapEntry(key.toString(), value),
        );
        String? keyBase64;
        final keyRaw = map['key'];
        if (keyRaw is String && keyRaw.isNotEmpty) {
          try {
            if (base64.decode(keyRaw).length == 32) keyBase64 = keyRaw;
          } on FormatException {
            keyBase64 = null;
          }
        }
        final versionRaw = map['version'];
        final nameRaw = map['name'];
        final updatedRaw = map['updatedAt'];
        final deviceCountRaw = map['deviceCount'];
        registry[vaultId] = FirebaseSyncKnownVault(
          vaultId: vaultId,
          keyBase64: keyBase64,
          keyVersion: versionRaw is num ? versionRaw.toInt() : 1,
          name: nameRaw is String ? nameRaw.trim() : '',
          updatedAt: updatedRaw is num ? updatedRaw.toInt() : 0,
          deviceCount: deviceCountRaw is num ? deviceCountRaw.toInt() : 0,
        );
      }
      return registry;
    } catch (_) {
      return <String, FirebaseSyncKnownVault>{};
    }
  }

  Future<void> writeVaultRegistry(
    String uid,
    Map<String, FirebaseSyncKnownVault> registry,
  ) {
    final data = <String, Object?>{
      for (final entry in registry.values) entry.vaultId: entry.toJson(),
    };
    return _storage.write(
      key: vaultRegistryKeyFor(uid),
      value: jsonEncode(data),
    );
  }

  Future<void> rememberVault({
    required String uid,
    required String vaultId,
    String? keyBase64,
    int? keyVersion,
    String? name,
    int? updatedAt,
    int? deviceCount,
  }) async {
    final registry = await readVaultRegistry(uid);
    final existing = registry[vaultId];
    registry[vaultId] = FirebaseSyncKnownVault(
      vaultId: vaultId,
      keyBase64: keyBase64 ?? existing?.keyBase64,
      keyVersion: keyVersion ?? existing?.keyVersion ?? 1,
      name: name ?? existing?.name ?? '',
      updatedAt: updatedAt ?? existing?.updatedAt ?? 0,
      deviceCount: deviceCount ?? existing?.deviceCount ?? 0,
    );
    await writeVaultRegistry(uid, registry);
  }

  Future<void> removeVaultFromRegistry(String uid, String vaultId) async {
    final registry = await readVaultRegistry(uid);
    if (registry.remove(vaultId) == null) return;
    await writeVaultRegistry(uid, registry);
  }

  Future<void> deleteVaultRegistry(String uid) =>
      _storage.delete(key: vaultRegistryKeyFor(uid));

  Future<void> writeState({
    required FirebaseSyncState state,
    required String? message,
    required int updatedAt,
  }) {
    return _local.writeMeta(
      _stateMetaKey,
      jsonEncode(<String, Object?>{
        'state': state.name,
        'message': message,
        'updatedAt': updatedAt,
      }),
    );
  }

  Future<FirebaseSyncPersistedState?> readPersistedState() async {
    final raw = await _local.readMeta(_stateMetaKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<Object?, Object?>) return null;
      final name = decoded['state'];
      if (name is! String) return null;
      final state = FirebaseSyncState.values.firstWhere(
        (value) => value.name == name,
        orElse: () => FirebaseSyncState.error,
      );
      if (state == FirebaseSyncState.connecting ||
          state == FirebaseSyncState.syncing) {
        // Trạng thái tạm của lần chạy bị ngắt giữa chừng: coi như chưa có.
        return null;
      }
      final message = decoded['message'];
      return FirebaseSyncPersistedState(
        state: state,
        message: message is String ? message : null,
      );
    } catch (_) {
      return null;
    }
  }

  Future<DateTime?> readLastSyncAt() async {
    final raw = await _local.readMeta(_lastSyncMetaKey);
    final millis = int.tryParse(raw ?? '');
    if (millis == null) return null;
    return DateTime.fromMillisecondsSinceEpoch(millis);
  }

  Future<void> writeLastSyncAt(int millis) =>
      _local.writeMeta(_lastSyncMetaKey, '$millis');

  Future<DateTime?> readLegacyImportAt() async {
    final raw = await _local.readMeta(_legacyImportedMetaKey);
    final millis = int.tryParse(raw ?? '');
    if (millis == null) return null;
    return DateTime.fromMillisecondsSinceEpoch(millis);
  }

  Future<void> writeLegacyImportAt(int millis) =>
      _local.writeMeta(_legacyImportedMetaKey, '$millis');

  Future<void> deleteSyncStateMetadata() async {
    for (final key in const <String>[
      _stateMetaKey,
      _lastSyncMetaKey,
      _legacyImportedMetaKey,
    ]) {
      await _local.deleteMeta(key);
    }
  }
}

/// Mốc đồng bộ tăng dần đã lưu trên thiết bị.
class FirebaseSyncCheckpoint {
  const FirebaseSyncCheckpoint({
    required this.updatedAt,
    required this.lastRevision,
    required this.fullSyncAt,
    required this.syncCount,
    this.recordRevisions = const <String, int>{},
  });

  final int updatedAt;
  final int lastRevision;
  final int fullSyncAt;
  final int syncCount;

  /// Revision của từng bản ghi đã biết lấy từ Firestore (hoặc bản đã đẩy lên),
  /// dùng làm mốc revision thay vì chỉ dựa vào `updatedAt` do thiết bị ghi.
  final Map<String, int> recordRevisions;

  Map<String, Object?> toJson() => <String, Object?>{
        'updatedAt': updatedAt,
        'lastRevision': lastRevision,
        'fullSyncAt': fullSyncAt,
        'syncCount': syncCount,
        'revisions': recordRevisions,
      };
}

/// Một vault đã biết trên thiết bị (lưu trong Secure Storage theo UID).
class FirebaseSyncKnownVault {
  const FirebaseSyncKnownVault({
    required this.vaultId,
    required this.keyBase64,
    required this.keyVersion,
    required this.name,
    required this.updatedAt,
    required this.deviceCount,
  });

  final String vaultId;
  final String? keyBase64;
  final int keyVersion;
  final String name;
  final int updatedAt;
  final int deviceCount;

  Map<String, Object?> toJson() => <String, Object?>{
        if (keyBase64 != null) 'key': keyBase64,
        'version': keyVersion,
        'name': name,
        'updatedAt': updatedAt,
        'deviceCount': deviceCount,
      };
}

/// Trạng thái đồng bộ gần nhất được lưu lại để hiển thị sau khi mở ứng dụng.
class FirebaseSyncPersistedState {
  const FirebaseSyncPersistedState({
    required this.state,
    required this.message,
  });

  final FirebaseSyncState state;
  final String? message;
}
