import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart' as crypto;
import 'package:cryptography/cryptography.dart';

import '../../../core/database/app_database.dart';
import '../../sync/data/sync_service.dart' show SecureKeyValueStore;
import '../domain/firebase_sync_models.dart';
import '../domain/firebase_sync_remote.dart';
import '../domain/record_crypto.dart';
import '../domain/record_merge.dart';
import '../domain/recovery_key.dart';
import 'firebase_client_config.dart';
import 'sync_local_store.dart';

/// Sync Engine hai chiều với Firestore, mã hóa đầu cuối trên thiết bị.
///
/// Ứng dụng không phụ thuộc vào Sync Engine để hoạt động: mọi lỗi mạng/Firebase
/// chỉ cập nhật trạng thái đồng bộ, dữ liệu local vẫn được giữ nguyên.
class FirebaseSyncEngine {
  FirebaseSyncEngine({
    required AppDatabase database,
    required SecureKeyValueStore storage,
    required GoogleAccountGateway auth,
    required FirebaseSyncRemote remote,
    required SyncSettingsStore settingsStore,
    required FirebaseClientConfig config,
    Random? random,
    DateTime Function()? clock,
  })  : _storage = storage,
        _auth = auth,
        _remote = remote,
        _config = config,
        _local = FirebaseSyncLocalStore(database, settingsStore),
        _random = random ?? Random.secure(),
        _clock = clock ?? DateTime.now;

  // Cùng khóa Secure Storage với SyncService Cloudflare để giữ nguyên vault và
  // thiết bị khi chuyển sang Firebase.
  static const String _deviceIdKey = 'sync_device_id';
  static const String _identitySeedKey = 'sync_identity_seed';
  static const String _exchangeSeedKey = 'sync_exchange_seed';
  static const String _vaultIdKey = 'sync_vault_id';
  static const String _vaultKeyKey = 'sync_vault_key';
  static const String _vaultKeyVersionKey = 'sync_vault_key_version';
  static const String _pendingVaultRotationKey =
      'sync_vault_key_rotation_pending';
  static const String _vaultRegistryKeyPrefix = 'sync_vault_registry_';
  static const String _linkUsedNoncesKeyPrefix = 'firebase_link_used_nonces_';
  static const int _linkUsedNoncesLimit = 20;
  static const int _incrementalFullSyncEvery = 10;
  static const int _incrementalCheckpointMaxAgeMs = 24 * 60 * 60 * 1000;
  static const int _clockSkewToleranceMs = 5 * 60 * 1000;

  static const String _stateMetaKey = 'firebase_sync_state';
  static const String _lastSyncMetaKey = 'firebase_last_sync_at';
  static const String _legacyImportedMetaKey = 'legacy_cloudflare_imported_at';
  static const String _envelopeInfoPrefix = 'lichviet-firebase-key-v1';

  final SecureKeyValueStore _storage;
  final GoogleAccountGateway _auth;
  final FirebaseSyncRemote _remote;
  final FirebaseClientConfig _config;
  final FirebaseSyncLocalStore _local;
  final Random _random;
  final DateTime Function() _clock;

  bool _running = false;
  int _rejectionsThisRun = 0;

  bool get isConfigured => _config.isConfigured;

  Future<FirebaseSyncStatus> status() async {
    if (!_config.isConfigured) return _notConfiguredStatus();
    final account = await _safeAccount();
    return _statusFor(account);
  }

  Future<FirebaseSyncStatus> signInWithGoogle() async {
    if (!_config.isConfigured) return _notConfiguredStatus();
    try {
      final account = await _auth.signInWithGoogle();
      if (account == null) return await status();
      return sync();
    } catch (error) {
      final failure = _translateError(error);
      await _persistState(failure.state, failure.message);
      return _statusFor(await _safeAccount());
    }
  }

  Future<FirebaseSyncStatus> signOut() async {
    if (!_config.isConfigured) return _notConfiguredStatus();
    try {
      await _auth.signOut();
    } catch (error) {
      final failure = _translateError(error);
      await _persistState(failure.state, failure.message);
      return _statusFor(await _safeAccount());
    }
    await _persistState(FirebaseSyncState.notSignedIn, null);
    return _statusFor(null);
  }

  Future<FirebaseSyncStatus> sync() async {
    if (!_config.isConfigured) return _notConfiguredStatus();
    if (_running) return status();
    _running = true;
    try {
      final account = await _auth.currentAccount();
      if (account == null) {
        await _persistState(FirebaseSyncState.notSignedIn, null);
        await _recordActivity(FirebaseSyncState.notSignedIn, null);
        return _statusFor(null);
      }
      await _persistState(FirebaseSyncState.connecting, null);
      final identity = await _ensureIdentity();
      final pendingRotation = await _readPendingVaultRotation();
      if (pendingRotation != null &&
          pendingRotation.vaultId == identity.vaultId) {
        await _resumePendingVaultRotation(
          account: account,
          identity: identity,
          pending: pendingRotation,
        );
      }
      final vaultKey = await _resolveVaultKey(identity, account);
      final recordCrypto = SyncRecordCrypto(
        vaultKeyBytes: vaultKey,
        random: _random,
      );
      await _persistState(FirebaseSyncState.syncing, null);
      _rejectionsThisRun = 0;
      await _runSync(
        account: account,
        identity: identity,
        crypto: recordCrypto,
      );
      final rejected = _rejectionsThisRun;
      final syncedMessage = rejected > 0
          ? 'Đã từ chối $rejected bản ghi Firestore do phát lại hoặc sai '
              'revision/metadata; dữ liệu trên máy vẫn giữ nguyên.'
          : null;
      await _local.writeMeta(_lastSyncMetaKey, '${_nowMillis()}');
      await _persistState(FirebaseSyncState.synced, syncedMessage);
      await _recordActivity(FirebaseSyncState.synced, syncedMessage);
      return _statusFor(account);
    } catch (error) {
      final failure = _translateError(error);
      await _persistState(failure.state, failure.message);
      await _recordActivity(failure.state, failure.message);
      return _statusFor(await _safeAccount());
    } finally {
      _running = false;
    }
  }

  /// Device ID cục bộ hiện tại (chỉ để hiển thị, không dùng xác thực).
  Future<String?> currentDeviceId() async {
    if (!_config.isConfigured) return null;
    final account = await _safeAccount();
    if (account == null) return null;
    final identity = await _ensureIdentity();
    return identity.deviceId;
  }

  /// Danh sách thiết bị đã liên kết với vault, thiết bị hiện tại đứng đầu.
  Future<List<SyncDeviceInfo>> devices() async {
    if (!_config.isConfigured) return const <SyncDeviceInfo>[];
    final account = await _safeAccount();
    if (account == null) return const <SyncDeviceInfo>[];
    final identity = await _ensureIdentity();
    final vault = await _remote.readVault(account.uid, identity.vaultId);
    if (vault == null) return const <SyncDeviceInfo>[];
    final list = await _remote.readDevices(account.uid, identity.vaultId);
    list.sort((a, b) {
      if (a.deviceId == identity.deviceId && b.deviceId != identity.deviceId) {
        return -1;
      }
      if (b.deviceId == identity.deviceId && a.deviceId != identity.deviceId) {
        return 1;
      }
      return a.createdAt.compareTo(b.createdAt);
    });
    return list;
  }

  /// Thông tin vault hiện tại (trạng thái khóa khôi phục, thời điểm cập nhật).
  Future<SyncVaultInfo?> vaultInfo() async {
    if (!_config.isConfigured) return null;
    final account = await _safeAccount();
    if (account == null) return null;
    final identity = await _ensureIdentity();
    return _remote.readVault(account.uid, identity.vaultId);
  }

  /// Danh sách vault của tài khoản hiện tại; ưu tiên vault đang dùng rồi mới
  /// nhất trước. Khi offline, trả danh sách vault đã lưu trên thiết bị.
  Future<List<SyncVaultSummary>> listVaults() async {
    if (!_config.isConfigured) return const <SyncVaultSummary>[];
    final account = await _safeAccount();
    if (account == null) return const <SyncVaultSummary>[];
    await _registerCurrentVaultInRegistry(account.uid);
    final currentVaultId = await _storage.read(key: _vaultIdKey);
    final registry = await _readVaultRegistry(account.uid);
    final summaries = <String, SyncVaultSummary>{};
    for (final entry in registry.values) {
      summaries[entry.vaultId] = SyncVaultSummary(
        vaultId: entry.vaultId,
        name: entry.name,
        deviceCount: entry.deviceCount,
        updatedAt: entry.updatedAt,
        isCurrent: entry.vaultId == currentVaultId,
        hasLocalKey: entry.keyBase64 != null,
        keyEnvelopeVersion: entry.keyVersion,
      );
    }
    try {
      final vaultIds = await _remote.listVaultIds(account.uid);
      for (final vaultId in vaultIds) {
        final vault = await _remote.readVault(account.uid, vaultId);
        if (vault == null) continue;
        var deviceCount = 0;
        try {
          deviceCount =
              (await _remote.readDevices(account.uid, vaultId)).length;
        } catch (_) {
          deviceCount = registry[vaultId]?.deviceCount ?? 0;
        }
        final existing = registry[vaultId];
        summaries[vaultId] = SyncVaultSummary(
          vaultId: vaultId,
          name: vault.name,
          deviceCount: deviceCount,
          updatedAt: vault.updatedAt,
          isCurrent: vaultId == currentVaultId,
          hasLocalKey: existing?.keyBase64 != null,
          keyEnvelopeVersion: vault.keyEnvelopeVersion,
        );
        registry[vaultId] = _KnownVault(
          vaultId: vaultId,
          keyBase64: existing?.keyBase64,
          keyVersion: existing?.keyBase64 != null
              ? existing!.keyVersion
              : vault.keyEnvelopeVersion,
          name: vault.name,
          updatedAt: vault.updatedAt,
          deviceCount: deviceCount,
        );
      }
      await _writeVaultRegistry(account.uid, registry);
    } catch (_) {
      // Offline: chỉ hiển thị các vault đã biết trên thiết bị.
    }
    if (currentVaultId != null && !summaries.containsKey(currentVaultId)) {
      final entry = registry[currentVaultId];
      summaries[currentVaultId] = SyncVaultSummary(
        vaultId: currentVaultId,
        name: entry?.name ?? '',
        deviceCount: entry?.deviceCount ?? 0,
        updatedAt: entry?.updatedAt ?? 0,
        isCurrent: true,
        hasLocalKey: entry?.keyBase64 != null,
        keyEnvelopeVersion: entry?.keyVersion ?? 1,
      );
    }
    final list = summaries.values.toList();
    list.sort((a, b) {
      if (a.isCurrent != b.isCurrent) return a.isCurrent ? -1 : 1;
      final byUpdated = b.updatedAt.compareTo(a.updatedAt);
      if (byUpdated != 0) return byUpdated;
      return a.displayName.compareTo(b.displayName);
    });
    return List<SyncVaultSummary>.unmodifiable(list);
  }

  /// Tạo vault mới độc lập (khóa vault, envelope, thiết bị riêng) và chọn làm
  /// vault hiện tại.
  Future<SyncVaultSummary> createVault(String name) async {
    if (!_config.isConfigured) {
      throw const FirebaseSyncException('Bản dựng này chưa cấu hình Firebase.');
    }
    final trimmed = _normalizeVaultName(name);
    final account = await _auth.currentAccount();
    if (account == null) {
      throw const FirebaseSyncException('Chưa đăng nhập bằng Google.');
    }
    final identity = await _ensureIdentity();
    await _registerCurrentVaultInRegistry(account.uid);
    String vaultId;
    do {
      vaultId = _randomHex(16);
    } while (vaultId == identity.vaultId);
    final vaultKey = _randomBytes(32);
    final now = _nowMillis();
    var vaultWritten = false;
    try {
      final envelope = await _wrapVaultKeyFor(
        identity,
        vaultKey,
        vaultId,
        identity.deviceId,
      );
      await _remote.writeVault(
        account.uid,
        vaultId,
        SyncVaultInfo(
          schemaVersion: firebaseSyncSchemaVersion,
          cryptoVersion: firebaseSyncCryptoVersion,
          keyEnvelope: envelope,
          keyEnvelopeVersion: 1,
          createdAt: now,
          updatedAt: now,
          createdByDeviceId: identity.deviceId,
          name: trimmed,
        ),
      );
      vaultWritten = true;
      await _remote.writeDevice(
        account.uid,
        vaultId,
        _deviceInfo(
          identity,
          createdAt: now,
          keyEnvelope: envelope,
          keyEnvelopeWrappedBy: identity.deviceId,
        ),
      );
    } on _SyncFailure catch (failure) {
      if (vaultWritten) {
        try {
          await _remote.deleteVault(account.uid, vaultId);
        } catch (_) {
          // Dọn vault dở dang thất bại khi mất mạng; bỏ qua.
        }
      }
      throw FirebaseSyncException(failure.message);
    } on SyncCryptoException catch (error) {
      if (vaultWritten) {
        try {
          await _remote.deleteVault(account.uid, vaultId);
        } catch (_) {
          // Bỏ qua lỗi dọn dẹp.
        }
      }
      throw FirebaseSyncException(error.message);
    } catch (error) {
      if (vaultWritten) {
        try {
          await _remote.deleteVault(account.uid, vaultId);
        } catch (_) {
          // Bỏ qua lỗi dọn dẹp.
        }
      }
      final failure = _translateError(error);
      throw FirebaseSyncException(failure.message);
    }
    final keyBase64 = base64.encode(vaultKey);
    await _rememberVault(
      uid: account.uid,
      vaultId: vaultId,
      keyBase64: keyBase64,
      keyVersion: 1,
      name: trimmed,
      updatedAt: now,
      deviceCount: 1,
    );
    await _setCurrentVault(
      vaultId: vaultId,
      keyBase64: keyBase64,
      keyVersion: 1,
    );
    return SyncVaultSummary(
      vaultId: vaultId,
      name: trimmed,
      deviceCount: 1,
      updatedAt: now,
      isCurrent: true,
      hasLocalKey: true,
      keyEnvelopeVersion: 1,
    );
  }

  /// Chọn vault hiện tại từ danh sách vault đã biết trên thiết bị.
  Future<void> selectVault(String vaultId) async {
    if (!_config.isConfigured) {
      throw const FirebaseSyncException('Bản dựng này chưa cấu hình Firebase.');
    }
    final account = await _auth.currentAccount();
    if (account == null) {
      throw const FirebaseSyncException('Chưa đăng nhập bằng Google.');
    }
    await _registerCurrentVaultInRegistry(account.uid);
    final currentVaultId = await _storage.read(key: _vaultIdKey);
    if (currentVaultId == vaultId) return;
    final registry = await _readVaultRegistry(account.uid);
    final target = registry[vaultId];
    if (target == null) {
      throw const FirebaseSyncException(
        'Không tìm thấy vault trên thiết bị này.',
      );
    }
    await _setCurrentVault(
      vaultId: vaultId,
      keyBase64: target.keyBase64,
      keyVersion: target.keyVersion,
    );
  }

  /// Đổi tên vault trên Firestore (không đổi khóa hay envelope).
  Future<void> renameVault(String vaultId, String name) async {
    if (!_config.isConfigured) {
      throw const FirebaseSyncException('Bản dựng này chưa cấu hình Firebase.');
    }
    final trimmed = _normalizeVaultName(name);
    final account = await _auth.currentAccount();
    if (account == null) {
      throw const FirebaseSyncException('Chưa đăng nhập bằng Google.');
    }
    try {
      final vault = await _remote.readVault(account.uid, vaultId);
      if (vault == null) {
        throw const FirebaseSyncException(
          'Không tìm thấy vault trên Firestore.',
        );
      }
      final now = max(_nowMillis(), vault.updatedAt);
      await _remote.writeVault(
        account.uid,
        vaultId,
        SyncVaultInfo(
          schemaVersion: vault.schemaVersion,
          cryptoVersion: vault.cryptoVersion,
          keyEnvelope: vault.keyEnvelope,
          keyEnvelopeVersion: vault.keyEnvelopeVersion,
          createdAt: vault.createdAt,
          updatedAt: now,
          createdByDeviceId: vault.createdByDeviceId,
          name: trimmed,
          recoveryKeyEnvelope: vault.recoveryKeyEnvelope,
          recoveryKeyVersion: vault.recoveryKeyVersion,
          recoveryKeyUpdatedAt: vault.recoveryKeyUpdatedAt,
        ),
      );
      await _rememberVault(
        uid: account.uid,
        vaultId: vaultId,
        name: trimmed,
        updatedAt: now,
      );
    } on FirebaseSyncException {
      rethrow;
    } on _SyncFailure catch (failure) {
      throw FirebaseSyncException(failure.message);
    } catch (error) {
      final failure = _translateError(error);
      throw FirebaseSyncException(failure.message);
    }
  }

  /// Xóa vault khỏi Firestore (cùng thiết bị, bản ghi, metadata, mã liên kết)
  /// sau khi người dùng xác nhận đã có khóa khôi phục hoặc mã liên kết.
  Future<void> deleteVault(String vaultId, {bool confirmed = false}) async {
    if (!confirmed) {
      throw const FirebaseSyncException(
        'Cần xác nhận bạn đã có khóa khôi phục hoặc mã liên kết của vault '
        'trước khi xóa.',
      );
    }
    if (!_config.isConfigured) {
      throw const FirebaseSyncException('Bản dựng này chưa cấu hình Firebase.');
    }
    final account = await _auth.currentAccount();
    if (account == null) {
      throw const FirebaseSyncException('Chưa đăng nhập bằng Google.');
    }
    await _registerCurrentVaultInRegistry(account.uid);
    final currentVaultId = await _storage.read(key: _vaultIdKey);
    try {
      await _remote.deleteVault(account.uid, vaultId);
    } on FirebaseSyncException {
      rethrow;
    } on _SyncFailure catch (failure) {
      throw FirebaseSyncException(failure.message);
    } catch (error) {
      final failure = _translateError(error);
      throw FirebaseSyncException(failure.message);
    }
    await _local.deleteVaultLocalData(vaultId);
    await _removeVaultFromRegistry(account.uid, vaultId);
    final pending = await _readPendingVaultRotation();
    if (pending != null && pending.vaultId == vaultId) {
      await _storage.delete(key: _pendingVaultRotationKey);
    }
    if (currentVaultId == vaultId) {
      final registry = await _readVaultRegistry(account.uid);
      if (registry.isNotEmpty) {
        final remaining = registry.values.toList()
          ..sort((a, b) {
            final aHasKey = a.keyBase64 != null;
            final bHasKey = b.keyBase64 != null;
            if (aHasKey != bHasKey) return aHasKey ? -1 : 1;
            return b.updatedAt.compareTo(a.updatedAt);
          });
        final target = remaining.first;
        await _setCurrentVault(
          vaultId: target.vaultId,
          keyBase64: target.keyBase64,
          keyVersion: target.keyVersion,
        );
      } else {
        await _storage.delete(key: _vaultIdKey);
        await _storage.delete(key: _vaultKeyKey);
        await _storage.delete(key: _vaultKeyVersionKey);
        await _persistState(FirebaseSyncState.signedIn, null);
      }
    }
  }

  /// Tạo/đổi khóa khôi phục mới (CSPRNG 160-bit), wrapper lại vault key và
  /// envelope cho mọi thiết bị còn hoạt động. Trả khóa dạng hiển thị một lần.
  Future<String> rotateRecoveryKey() async {
    final access = await _requireActiveVault();
    final vault = await _remote.readVault(
      access.account.uid,
      access.identity.vaultId,
    );
    if (vault == null) {
      throw const FirebaseSyncException(
        'Chưa có vault trên Firestore để tạo khóa khôi phục.',
      );
    }
    final rawCode = generateFirebaseRecoveryKey(_random);
    final formatted = formatFirebaseRecoveryKey(rawCode);
    Map<String, Object?> envelope;
    try {
      envelope = await RecoveryKeyEnvelopeCodec(
        random: _random,
      ).wrap(vaultKeyBytes: access.vaultKey, recoveryKey: rawCode);
    } on SyncCryptoException catch (error) {
      throw FirebaseSyncException(error.message);
    }
    final now = _nowMillis();
    await _remote.writeVault(
      access.account.uid,
      access.identity.vaultId,
      SyncVaultInfo(
        schemaVersion: vault.schemaVersion,
        cryptoVersion: vault.cryptoVersion,
        keyEnvelope: vault.keyEnvelope,
        keyEnvelopeVersion: vault.keyEnvelopeVersion,
        createdAt: vault.createdAt,
        updatedAt: now,
        createdByDeviceId: vault.createdByDeviceId,
        name: vault.name,
        recoveryKeyEnvelope: envelope,
        recoveryKeyVersion: (vault.recoveryKeyVersion ?? 0) + 1,
        recoveryKeyUpdatedAt: now,
      ),
    );
    await _rememberVault(
      uid: access.account.uid,
      vaultId: access.identity.vaultId,
      name: vault.name,
      updatedAt: now,
    );
    await _rewrapActiveDevices(
      account: access.account,
      identity: access.identity,
      vaultKey: access.vaultKey,
    );
    return formatted;
  }

  /// Xoay khóa vault: sinh khóa 256-bit mới từ CSPRNG, mã hóa lại toàn bộ bản
  /// ghi hiện có trên Firestore, bọc envelope mới cho mọi thiết bị còn hoạt
  /// động, tăng `keyEnvelopeVersion` và lưu bản cũ trong lịch sử để khôi phục.
  ///
  /// Trạng thái tạm được lưu trong Secure Storage trước khi ghi Firestore để
  /// nếu mất mạng giữa chừng, dữ liệu local vẫn nguyên và lần đồng bộ sau tiếp
  /// tục hoàn tất thay vì bỏ dở xoay khóa.
  Future<void> rotateVaultKey() async {
    if (!_config.isConfigured) {
      throw const FirebaseSyncException('Bản dựng này chưa cấu hình Firebase.');
    }
    final account = await _auth.currentAccount();
    if (account == null) {
      throw const FirebaseSyncException('Chưa đăng nhập bằng Google.');
    }
    try {
      final identity = await _ensureIdentity();
      final pending = await _readPendingVaultRotation();
      if (pending != null && pending.vaultId == identity.vaultId) {
        await _resumePendingVaultRotation(
          account: account,
          identity: identity,
          pending: pending,
        );
        return;
      }
      final access = await _requireActiveVault();
      await _startAndCompleteVaultRotation(access);
    } on _SyncFailure catch (failure) {
      throw FirebaseSyncException(failure.message);
    } on SyncCryptoException catch (error) {
      throw FirebaseSyncException(error.message);
    } catch (error) {
      final failure = _translateError(error);
      throw FirebaseSyncException(failure.message);
    }
  }

  Future<void> _startAndCompleteVaultRotation(_VaultAccess access) async {
    final pending = await _readPendingVaultRotation();
    if (pending != null) {
      if (pending.vaultId == access.identity.vaultId) {
        await _resumePendingVaultRotation(
          account: access.account,
          identity: access.identity,
          pending: pending,
        );
        return;
      }
      await _storage.delete(key: _pendingVaultRotationKey);
    }
    final vault = await _remote.readVault(
      access.account.uid,
      access.identity.vaultId,
    );
    if (vault == null) {
      throw const FirebaseSyncException(
        'Chưa có vault trên Firestore để xoay khóa.',
      );
    }
    final oldKey = access.vaultKey;
    List<int> newKey;
    do {
      newKey = _randomBytes(32);
    } while (_bytesEqual(newKey, oldKey));
    final rotation = _PendingVaultRotation(
      vaultId: access.identity.vaultId,
      oldKey: oldKey,
      newKey: newKey,
      oldVersion: vault.keyEnvelopeVersion,
      newVersion: vault.keyEnvelopeVersion + 1,
      startedAt: _nowMillis(),
    );
    await _writePendingVaultRotation(rotation);
    await _completeVaultRotation(
      account: access.account,
      identity: access.identity,
      vault: vault,
      rotation: rotation,
    );
  }

  /// Khôi phục vault key trên thiết bị mới bằng khóa khôi phục, sau đó đăng
  /// ký thiết bị mới (khóa riêng mới). Không dùng deviceId làm bằng chứng.
  Future<void> recoverWithRecoveryKey(
    String recoveryKey, {
    String? deviceName,
  }) async {
    if (!_config.isConfigured) {
      throw const FirebaseSyncException('Bản dựng này chưa cấu hình Firebase.');
    }
    final account = await _auth.currentAccount();
    if (account == null) {
      throw const FirebaseSyncException('Chưa đăng nhập bằng Google.');
    }
    final normalized = normalizeFirebaseRecoveryKey(recoveryKey);
    if (normalized.length != firebaseRecoveryKeyLength) {
      throw const FirebaseSyncException('Khóa khôi phục không hợp lệ.');
    }
    final identity = await _ensureIdentity();
    final vaultIds = await _remote.listVaultIds(account.uid);
    String? resolvedVaultId;
    String resolvedVaultName = '';
    List<int>? vaultKey;
    int? resolvedVaultVersion;
    var foundEnvelope = false;
    for (final vaultId in vaultIds) {
      final vault = await _remote.readVault(account.uid, vaultId);
      final envelope = vault?.recoveryKeyEnvelope;
      if (envelope == null) continue;
      foundEnvelope = true;
      try {
        final clear = await RecoveryKeyEnvelopeCodec(
          random: _random,
        ).unwrap(envelope: envelope, recoveryKey: normalized);
        if (clear.length == 32) {
          resolvedVaultId = vaultId;
          resolvedVaultName = vault?.name ?? '';
          vaultKey = clear;
          resolvedVaultVersion = vault?.keyEnvelopeVersion;
          break;
        }
      } on SyncCryptoException {
        continue;
      }
    }
    if (!foundEnvelope) {
      throw const FirebaseSyncException(
        'Vault chưa có khóa khôi phục. Hãy tạo khóa khôi phục trên thiết bị '
        'đã liên kết trước.',
      );
    }
    if (resolvedVaultId == null || vaultKey == null) {
      throw const FirebaseSyncException(
        'Khóa khôi phục không đúng. Hãy kiểm tra lại khóa đã lưu.',
      );
    }
    await _registerCurrentVaultInRegistry(account.uid);
    await _storage.write(key: _vaultIdKey, value: resolvedVaultId);
    await _storage.write(key: _vaultKeyKey, value: base64.encode(vaultKey));
    await _storage.write(
      key: _vaultKeyVersionKey,
      value: '${resolvedVaultVersion ?? 1}',
    );
    await _rememberVault(
      uid: account.uid,
      vaultId: resolvedVaultId,
      keyBase64: base64.encode(vaultKey),
      keyVersion: resolvedVaultVersion ?? 1,
      name: resolvedVaultName.isEmpty ? null : resolvedVaultName,
    );
    await _writeSelfDevice(
      account: account,
      identity: identity,
      vaultId: resolvedVaultId,
      vaultKey: vaultKey,
      deviceName: deviceName,
    );
  }

  /// Thiết bị cũ tạo mã liên kết một lần (CSPRNG 12 ký tự = 56 bit, hạn 10
  /// phút, tối đa 5 lượt thử). Firestore chỉ lưu băm của mã, không lưu
  /// plaintext.
  Future<FirebaseLinkCode> createLinkCode() async {
    final access = await _requireActiveVault();
    final code = generateFirebaseLinkCode(_random);
    final linkId = _randomHex(16);
    final now = _nowMillis();
    final expiresAt = now + const Duration(minutes: 10).inMilliseconds;
    final link = SyncLinkInfo(
      linkId: linkId,
      codeHash: hashFirebaseLinkCode(linkId, code),
      createdByDeviceId: access.identity.deviceId,
      createdAt: now,
      expiresAt: expiresAt,
      attemptsLeft: 5,
      revision: 1,
    );
    await _remote.writeLink(access.account.uid, access.identity.vaultId, link);
    return FirebaseLinkCode(
      linkId: linkId,
      code: formatFirebaseLinkCode(code),
      expiresAt: expiresAt,
      attemptsLeft: 5,
    );
  }

  /// Thiết bị cũ ký challenge của thiết bị mới bằng khóa riêng Ed25519 và
  /// bọc khóa vault cho public key của thiết bị mới. Chữ ký v2 ràng buộc
  /// approverDeviceId, envelope, revision và nonce xác nhận một lần; ghi theo
  /// giao dịch để không xác nhận hai lần.
  Future<int> approvePendingLinkJoins() async {
    final access = await _requireActiveVault();
    final uid = access.account.uid;
    final vaultId = access.identity.vaultId;
    final links = await _remote.readLinks(uid, vaultId);
    final now = _nowMillis();
    final codec = VaultKeyEnvelopeCodec(random: _random);
    var approved = 0;
    for (final initial in links) {
      if (initial.createdByDeviceId != access.identity.deviceId) continue;
      var link = initial;
      for (var attempt = 0; attempt < 2; attempt++) {
        if (link.joinerDeviceId == null ||
            link.joinerIdentityPublicKey == null ||
            link.joinerExchangePublicKey == null ||
            link.challenge == null) {
          break;
        }
        if (link.approvedAt != null || link.usedAt != null) break;
        if (link.expiresAt < now) break;
        try {
          final joinerExchange = SimplePublicKey(
            base64.decode(link.joinerExchangePublicKey!),
            type: KeyPairType.x25519,
          );
          final envelope = await codec.wrap(
            vaultKeyBytes: access.vaultKey,
            ownExchangeKeyPair: access.identity.exchangeKeyPair,
            otherExchangePublicKey: joinerExchange,
            info: _envelopeInfo(vaultId, link.joinerDeviceId!),
          );
          final approvalNonce = _randomHex(16);
          final nextRevision = link.revision + 1;
          final signature = await Ed25519().sign(
            utf8.encode(
              firebaseLinkApprovalMessageV2(
                linkId: link.linkId,
                revision: nextRevision,
                approverDeviceId: access.identity.deviceId,
                joinerDeviceId: link.joinerDeviceId!,
                joinerIdentityPublicKey: link.joinerIdentityPublicKey!,
                joinerExchangePublicKey: link.joinerExchangePublicKey!,
                challenge: link.challenge!,
                envelopeHash: hashFirebaseLinkEnvelope(envelope),
                approvalNonce: approvalNonce,
              ),
            ),
            keyPair: access.identity.identityKeyPair,
          );
          final outcome = await _remote.updateLink(
            uid,
            vaultId,
            link.copyWith(
              revision: nextRevision,
              approverDeviceId: access.identity.deviceId,
              signature: base64.encode(signature.bytes),
              encryptedKeyEnvelope: envelope,
              approvalNonce: approvalNonce,
              approvedAt: now,
            ),
            expectedRevision: link.revision,
          );
          if (outcome.written) {
            approved += 1;
            break;
          }
          final current = outcome.current;
          if (current == null) break;
          link = current;
        } on FormatException {
          break;
        } on SyncCryptoException {
          break;
        }
      }
    }
    return approved;
  }

  /// Thiết bị mới gửi yêu cầu thêm vào vault bằng mã liên kết một lần. Chấp
  /// nhận mã mới 12 ký tự và mã cũ 8 ký tự còn hạn; việc kiểm tra mã, hạn, số
  /// lượt thử và tiêu một lượt thử diễn ra trong giao dịch nguyên tử nên hai
  /// yêu cầu đồng thời không thể cùng nhận một mã hoặc vượt số lượt thử.
  Future<FirebaseLinkJoinRequest> requestLinkJoin(
    String code, {
    String? deviceName,
  }) async {
    if (!_config.isConfigured) {
      throw const FirebaseSyncException('Bản dựng này chưa cấu hình Firebase.');
    }
    final account = await _auth.currentAccount();
    if (account == null) {
      throw const FirebaseSyncException('Chưa đăng nhập bằng Google.');
    }
    final normalized = normalizeFirebaseLinkCode(code);
    if (normalized.length != firebaseLinkCodeLength &&
        normalized.length != firebaseLinkCodeLegacyLength) {
      throw const FirebaseSyncException(
        'Mã liên kết gồm $firebaseLinkCodeLength ký tự.',
      );
    }
    final identity = await _ensureIdentity();
    final now = _nowMillis();
    final vaultIds = await _remote.listVaultIds(account.uid);
    final candidates = <SyncLinkCandidate>[];
    for (final vaultId in vaultIds) {
      final links = await _remote.readLinks(account.uid, vaultId);
      for (final link in links) {
        if (link.usedAt == null &&
            link.approvedAt == null &&
            link.expiresAt >= now &&
            link.attemptsLeft > 0 &&
            link.joinerDeviceId == null) {
          candidates.add(
            SyncLinkCandidate(vaultId: vaultId, linkId: link.linkId),
          );
        }
      }
    }
    final joinerName = deviceName != null && deviceName.trim().isNotEmpty
        ? deviceName.trim()
        : 'Thiết bị ${identity.deviceId.substring(0, 6)}';
    final challenge = _randomHex(32);
    final outcome = await _remote.claimLinkJoin(
      account.uid,
      normalized,
      candidates,
      joinerDeviceId: identity.deviceId,
      joinerDeviceName: joinerName,
      joinerIdentityPublicKey: base64.encode(identity.identityPublicKey.bytes),
      joinerExchangePublicKey: base64.encode(identity.exchangePublicKey.bytes),
      challenge: challenge,
      now: now,
    );
    final updated = outcome.link;
    final vaultId = outcome.vaultId;
    if (!outcome.matched || updated == null || vaultId == null) {
      throw const FirebaseSyncException(
        'Mã liên kết không đúng, đã hết hạn hoặc đã hết lượt thử.',
      );
    }
    return FirebaseLinkJoinRequest(
      linkId: updated.linkId,
      vaultId: vaultId,
      expiresAt: updated.expiresAt,
      attemptsLeft: updated.attemptsLeft,
      challenge: challenge,
      revision: updated.revision,
    );
  }

  /// Thiết bị mới kiểm tra chữ ký của thiết bị cũ, giải bọc khóa vault và
  /// đăng ký thiết bị mới. Trả false nếu thiết bị cũ chưa xác nhận.
  Future<bool> completeLinkJoin(FirebaseLinkJoinRequest request) async {
    if (!_config.isConfigured) {
      throw const FirebaseSyncException('Bản dựng này chưa cấu hình Firebase.');
    }
    final account = await _auth.currentAccount();
    if (account == null) {
      throw const FirebaseSyncException('Chưa đăng nhập bằng Google.');
    }
    final identity = await _ensureIdentity();
    final link = await _remote.readLink(
      account.uid,
      request.vaultId,
      request.linkId,
    );
    if (link == null) {
      throw const FirebaseSyncException('Không tìm thấy yêu cầu liên kết.');
    }
    if (link.joinerDeviceId != identity.deviceId) {
      throw const FirebaseSyncException(
        'Yêu cầu liên kết không thuộc thiết bị này.',
      );
    }
    if (link.usedAt != null) return true;
    if (link.approvedAt == null) {
      if (_nowMillis() > link.expiresAt) {
        throw const FirebaseSyncException('Mã liên kết đã hết hạn.');
      }
      return false;
    }
    final approverDeviceId = link.approverDeviceId;
    final signature = link.signature;
    final envelope = link.encryptedKeyEnvelope;
    if (approverDeviceId == null || signature == null || envelope == null) {
      throw const FirebaseSyncException('Thiết bị cũ chưa xác nhận đầy đủ.');
    }
    final approver = await _remote.readDevice(
      account.uid,
      request.vaultId,
      approverDeviceId,
    );
    if (approver == null || approver.revokedAt != null) {
      throw const FirebaseSyncException('Thiết bị xác nhận không còn hợp lệ.');
    }
    if (link.joinerIdentityPublicKey == null ||
        link.joinerExchangePublicKey == null ||
        link.challenge == null) {
      throw const FirebaseSyncException(
        'Yêu cầu liên kết thiếu thông tin xác thực.',
      );
    }
    try {
      final approvalMessage = link.approvalNonce != null
          ? firebaseLinkApprovalMessageV2(
              linkId: link.linkId,
              revision: link.revision,
              approverDeviceId: approverDeviceId,
              joinerDeviceId: identity.deviceId,
              joinerIdentityPublicKey: link.joinerIdentityPublicKey!,
              joinerExchangePublicKey: link.joinerExchangePublicKey!,
              challenge: link.challenge!,
              envelopeHash: hashFirebaseLinkEnvelope(envelope),
              approvalNonce: link.approvalNonce!,
            )
          : firebaseLinkApprovalMessage(
              linkId: link.linkId,
              joinerDeviceId: identity.deviceId,
              joinerIdentityPublicKey: link.joinerIdentityPublicKey!,
              joinerExchangePublicKey: link.joinerExchangePublicKey!,
              challenge: link.challenge!,
            );
      final verified = await Ed25519().verify(
        utf8.encode(approvalMessage),
        signature: Signature(
          base64.decode(signature),
          publicKey: SimplePublicKey(
            base64.decode(approver.identityPublicKey),
            type: KeyPairType.ed25519,
          ),
        ),
      );
      if (!verified) {
        throw const FirebaseSyncException(
          'Chữ ký xác nhận thiết bị không hợp lệ.',
        );
      }
    } on FormatException {
      throw const FirebaseSyncException(
        'Chữ ký xác nhận thiết bị không hợp lệ.',
      );
    }
    if (link.challenge != request.challenge ||
        link.revision < request.revision) {
      throw const FirebaseSyncException(
        'Yêu cầu liên kết đã bị thay đổi hoặc phát lại.',
      );
    }
    final approvalNonce = link.approvalNonce;
    if (approvalNonce != null) {
      final usedNonces = await _readUsedLinkNonces(request.vaultId);
      if (usedNonces.contains('${link.linkId}|$approvalNonce')) {
        throw const FirebaseSyncException(
          'Xác nhận liên kết đã được dùng một lần (phát lại).',
        );
      }
    }
    List<int> vaultKey;
    try {
      vaultKey = await VaultKeyEnvelopeCodec(random: _random).unwrap(
        envelope: envelope,
        ownExchangeKeyPair: identity.exchangeKeyPair,
        otherExchangePublicKey: SimplePublicKey(
          base64.decode(approver.exchangePublicKey),
          type: KeyPairType.x25519,
        ),
        info: _envelopeInfo(request.vaultId, identity.deviceId),
      );
    } on SyncCryptoException catch (error) {
      throw FirebaseSyncException(error.message);
    }
    if (vaultKey.length != 32) {
      throw const FirebaseSyncException(
        'Khóa vault trong phong bọc không hợp lệ.',
      );
    }
    final remoteVault = await _remote.readVault(
      account.uid,
      request.vaultId,
    );
    await _registerCurrentVaultInRegistry(account.uid);
    await _storage.write(key: _vaultIdKey, value: request.vaultId);
    await _storage.write(key: _vaultKeyKey, value: base64.encode(vaultKey));
    await _storage.write(
      key: _vaultKeyVersionKey,
      value: '${remoteVault?.keyEnvelopeVersion ?? 1}',
    );
    await _rememberVault(
      uid: account.uid,
      vaultId: request.vaultId,
      keyBase64: base64.encode(vaultKey),
      keyVersion: remoteVault?.keyEnvelopeVersion ?? 1,
      name: (remoteVault?.name ?? '').isEmpty ? null : remoteVault!.name,
    );
    await _writeSelfDevice(
      account: account,
      identity: identity,
      vaultId: request.vaultId,
      vaultKey: vaultKey,
      deviceName: link.joinerDeviceName,
    );
    final consumption = await _remote.consumeLink(
      account.uid,
      request.vaultId,
      link.linkId,
      expectedRevision: link.revision,
      joinerDeviceId: identity.deviceId,
      usedAt: _nowMillis(),
    );
    final consumed = consumption.current;
    if (consumed == null) {
      throw const FirebaseSyncException('Không tìm thấy yêu cầu liên kết.');
    }
    if (consumed.usedAt == null) {
      throw const FirebaseSyncException(
        'Yêu cầu liên kết đã bị thay đổi hoặc phát lại.',
      );
    }
    if (approvalNonce != null) {
      await _rememberLinkNonce(
        request.vaultId,
        link.linkId,
        approvalNonce,
      );
    }
    return true;
  }

  /// Thu hồi một thiết bị khác và tự động xoay khóa vault ngay sau đó.
  ///
  /// Thiết bị bị thu hồi được đánh dấu `revokedAt` trước nên không nhận
  /// envelope mới khi xoay khóa: nó chỉ còn khóa cũ và không giải mã được các
  /// bản ghi mới. Khóa mới được mã hóa lại toàn bộ bản ghi và trạng thái xoay
  /// khóa tạm được lưu để nếu mất mạng giữa chừng, lần đồng bộ sau tự hoàn tất.
  Future<void> revokeDevice(String deviceId) async {
    if (!_config.isConfigured) {
      throw const FirebaseSyncException('Bản dựng này chưa cấu hình Firebase.');
    }
    final account = await _auth.currentAccount();
    if (account == null) {
      throw const FirebaseSyncException('Chưa đăng nhập bằng Google.');
    }
    try {
      final access = await _requireActiveVault();
      if (deviceId == access.identity.deviceId) {
        throw const FirebaseSyncException(
          'Không thu hồi chính thiết bị đang dùng.',
        );
      }
      final target = await _remote.readDevice(
        access.account.uid,
        access.identity.vaultId,
        deviceId,
      );
      if (target == null) {
        throw const FirebaseSyncException(
          'Không tìm thấy thiết bị trong vault.',
        );
      }
      final pending = await _readPendingVaultRotation();
      if (target.revokedAt != null) {
        if (pending != null && pending.vaultId == access.identity.vaultId) {
          await _startAndCompleteVaultRotation(access);
        }
        return;
      }
      final now = _nowMillis();
      await _remote.writeDevice(
        access.account.uid,
        access.identity.vaultId,
        SyncDeviceInfo(
          deviceId: target.deviceId,
          deviceName: target.deviceName,
          identityPublicKey: target.identityPublicKey,
          exchangePublicKey: target.exchangePublicKey,
          createdAt: target.createdAt,
          lastSeenAt: target.lastSeenAt,
          revokedAt: now,
          keyEnvelope: target.keyEnvelope,
          keyEnvelopeWrappedBy: target.keyEnvelopeWrappedBy,
        ),
      );
      try {
        await _startAndCompleteVaultRotation(access);
      } catch (_) {
        throw const FirebaseSyncException(
          'Đã thu hồi thiết bị nhưng chưa hoàn tất xoay khóa vault (mất mạng '
          'giữa chừng). Dữ liệu trên máy vẫn giữ nguyên; lần đồng bộ sau sẽ '
          'tự hoàn tất xoay khóa.',
        );
      }
    } on FirebaseSyncException {
      rethrow;
    } on _SyncFailure catch (failure) {
      throw FirebaseSyncException(failure.message);
    } on SyncCryptoException catch (error) {
      throw FirebaseSyncException(error.message);
    } catch (error) {
      final failure = _translateError(error);
      throw FirebaseSyncException(failure.message);
    }
  }

  /// Xóa tài khoản: yêu cầu xác thực lại bằng Google trước, rồi xóa dữ liệu
  /// Firestore theo UID, tài khoản Auth và dữ liệu đồng bộ cục bộ (giữ dữ liệu
  /// ứng dụng trên máy). Nếu xác thực lại bị hủy/thất bại, cần đăng nhập gần
  /// đây, mất mạng hoặc phiên đăng xuất giữa chừng thì dữ liệu Firestore và
  /// local vẫn giữ nguyên để người dùng thử lại.
  Future<void> deleteAccountAndCloudData() async {
    if (!_config.isConfigured) {
      const message = 'Bản dựng này chưa cấu hình Firebase.';
      await _persistState(FirebaseSyncState.notConfigured, message);
      throw const FirebaseSyncException(message);
    }
    final account = await _auth.currentAccount();
    if (account == null) {
      const message = 'Chưa đăng nhập bằng Google.';
      await _persistState(FirebaseSyncState.notSignedIn, message);
      throw const FirebaseSyncException(message);
    }
    bool reauthenticated;
    try {
      reauthenticated = await _auth.reauthenticateWithGoogle();
    } catch (error) {
      final failure = _translateError(error);
      if (failure.state == FirebaseSyncState.waitingForNetwork) {
        await _persistState(failure.state, failure.message);
        throw FirebaseSyncException(failure.message);
      }
      const message = 'Cần xác thực lại bằng Google gần đây để xóa tài khoản. '
          'Dữ liệu Firestore và dữ liệu đồng bộ trên máy vẫn giữ nguyên; '
          'hãy thử lại.';
      await _persistState(FirebaseSyncState.reauthRequired, message);
      throw const FirebaseSyncException(message);
    }
    if (!reauthenticated) {
      const message =
          'Chưa xác thực lại bằng Google. Dữ liệu Firestore và dữ liệu đồng bộ '
          'trên máy vẫn giữ nguyên; hãy thử lại.';
      await _persistState(FirebaseSyncState.reauthRequired, message);
      throw const FirebaseSyncException(message);
    }
    final confirmed = await _safeAccount();
    if (confirmed == null || confirmed.uid != account.uid) {
      const message =
          'Phiên đăng nhập đã kết thúc trước khi xóa tài khoản. Dữ liệu '
          'Firestore và dữ liệu đồng bộ trên máy vẫn giữ nguyên; hãy đăng nhập '
          'và thử lại.';
      await _persistState(FirebaseSyncState.notSignedIn, message);
      throw const FirebaseSyncException(message);
    }
    try {
      await _remote.deleteUserData(account.uid);
    } catch (error) {
      final failure = _translateError(error);
      await _persistState(failure.state, failure.message);
      throw FirebaseSyncException(failure.message);
    }
    try {
      await _auth.deleteAccount();
    } catch (error) {
      final failure = _translateError(error);
      final needsReauth = _errorCode(error) == 'requires-recent-login';
      final state =
          needsReauth ? FirebaseSyncState.reauthRequired : failure.state;
      final message = needsReauth
          ? 'Dữ liệu Firestore đã xóa nhưng cần xác thực lại bằng Google gần '
              'đây để xóa tài khoản; dữ liệu trên máy vẫn giữ nguyên. Hãy thử '
              'lại.'
          : failure.message;
      await _persistState(state, message);
      throw FirebaseSyncException(message);
    }
    await _local.clearLocalSyncData();
    for (final key in const <String>[
      _deviceIdKey,
      _identitySeedKey,
      _exchangeSeedKey,
      _vaultIdKey,
      _vaultKeyKey,
      _vaultKeyVersionKey,
      _pendingVaultRotationKey,
    ]) {
      await _storage.delete(key: key);
    }
    for (final key in const <String>[
      _stateMetaKey,
      _lastSyncMetaKey,
      _legacyImportedMetaKey,
    ]) {
      await _local.deleteMeta(key);
    }
    await _storage.delete(key: _vaultRegistryKeyFor(account.uid));
    await _persistState(FirebaseSyncState.notSignedIn, null);
  }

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
    final raw = await _local.readMeta(_legacyImportedMetaKey);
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

  /// Xóa trạng thái đồng bộ Firestore sau khi nhập vault Cloudflare cũ.
  Future<void> resetLocalSyncState() async {
    await _local.clearSyncRows();
    await _local.clearSyncCheckpoints();
    await _storage.delete(key: _pendingVaultRotationKey);
    await _local.deleteMeta(FirebaseSyncLocalStore.activityMetaKey);
    await _local.deleteMeta(FirebaseSyncLocalStore.rejectionsMetaKey);
    await _local.writeMeta(_legacyImportedMetaKey, '${_nowMillis()}');
  }

  FirebaseSyncStatus _notConfiguredStatus() {
    return const FirebaseSyncStatus(
      state: FirebaseSyncState.notConfigured,
      configured: false,
      message: 'Bản dựng này chưa cấu hình Firebase; ứng dụng vẫn chạy đầy đủ '
          'offline. Xem docs/auth/GOOGLE_SIGN_IN.md để cấu hình.',
    );
  }

  Future<FirebaseSyncAccount?> _safeAccount() async {
    if (!_config.isConfigured) return null;
    try {
      return await _auth.currentAccount();
    } catch (_) {
      return null;
    }
  }

  Future<FirebaseSyncStatus> _statusFor(FirebaseSyncAccount? account) async {
    final lastSync = await _readLastSyncAt();
    final vaultId = await _currentVaultScope();
    if (vaultId.isNotEmpty) await _local.adoptLegacyVaultScope(vaultId);
    final pending = await _countPendingRecords(vaultId);
    final conflicts = await _local.countConflicts(vaultId);
    if (account == null) {
      return FirebaseSyncStatus(
        state: FirebaseSyncState.notSignedIn,
        configured: true,
        lastSyncAt: lastSync,
        pendingRecords: pending,
        conflictCount: conflicts,
      );
    }
    final persisted = await _readPersistedState();
    return FirebaseSyncStatus(
      state: persisted?.state ?? FirebaseSyncState.signedIn,
      message: persisted?.message,
      configured: true,
      uid: account.uid,
      email: account.email,
      displayName: account.displayName,
      lastSyncAt: lastSync,
      pendingRecords: pending,
      conflictCount: conflicts,
    );
  }

  Future<int> _countPendingRecords(String vaultId) async {
    try {
      final localRecords = await _local.readLocalRecords();
      final rows = await _local.readSyncRows(vaultId);
      _applyVanishedTombstones(
        localRecords: localRecords,
        rows: rows,
        now: _nowMillis(),
      );
      var pending = 0;
      final ids = <String>{...localRecords.keys, ...rows.keys};
      for (final id in ids) {
        final local = localRecords[id];
        if (local == null) continue;
        final row = rows[id];
        final base = row?.baseFields;
        if (base == null) {
          if (local.fields['deleted_at'] != null) continue;
          pending += 1;
          continue;
        }
        if (!syncFieldsEqual(local.fields, base)) pending += 1;
      }
      return pending;
    } catch (_) {
      return 0;
    }
  }

  Future<void> _runSync({
    required FirebaseSyncAccount account,
    required _DeviceIdentity identity,
    required SyncRecordCrypto crypto,
  }) async {
    final vaultId = identity.vaultId;
    final now = _nowMillis();
    final checkpoint = await _readSyncCheckpoint(vaultId);
    final localRecords = await _local.readLocalRecords();
    final rows = await _local.readSyncRows(vaultId);
    _applyVanishedTombstones(localRecords: localRecords, rows: rows, now: now);
    final useIncrementalCandidate = checkpoint != null &&
        rows.isNotEmpty &&
        checkpoint.recordRevisions.isNotEmpty &&
        checkpoint.syncCount < _incrementalFullSyncEvery &&
        now - checkpoint.fullSyncAt < _incrementalCheckpointMaxAgeMs &&
        now >= checkpoint.fullSyncAt - _clockSkewToleranceMs &&
        checkpoint.updatedAt <= now + _clockSkewToleranceMs;
    var useIncremental = useIncrementalCandidate;
    if (useIncremental) {
      final skewed = await _detectClockSkew(
        account: account,
        identity: identity,
        checkpoint: checkpoint!,
        now: now,
      );
      if (skewed) useIncremental = false;
    }
    final List<SyncRemoteRecord> remoteRecords;
    if (useIncremental) {
      final since = await _remote.readRecordsSince(
        account.uid,
        vaultId,
        updatedAtOrAfter: checkpoint!.updatedAt,
      );
      if (_hasFutureTimestamp(since, now)) {
        // Có bản ghi mang updatedAt vượt xa đồng hồ máy: đọc đầy đủ để không
        // bỏ sót bản ghi có đồng hồ chậm hơn mốc cũ.
        useIncremental = false;
        remoteRecords = await _remote.readRecords(account.uid, vaultId);
      } else {
        remoteRecords = since;
      }
    } else {
      remoteRecords = await _remote.readRecords(account.uid, vaultId);
    }
    final remoteById = <String, SyncRemoteRecord>{};
    for (final record in remoteRecords) {
      remoteById[record.recordId] = record;
    }

    final ids = <String>{
      ...localRecords.keys,
      ...rows.keys,
      ...remoteById.keys,
    }.toList()
      ..sort();

    for (final id in ids) {
      final local = localRecords[id];
      final row = rows[id];
      final remote = remoteById[id];
      try {
        if (useIncremental && remote == null) {
          await _syncUnchangedRemoteRecord(
            recordId: id,
            account: account,
            identity: identity,
            crypto: crypto,
            local: local,
            row: row,
            now: now,
          );
          continue;
        }
        await _syncOne(
          recordId: id,
          account: account,
          identity: identity,
          crypto: crypto,
          local: local,
          row: row,
          remote: remote,
          now: now,
        );
      } on SyncCryptoException {
        if (remote != null) {
          await _recordRejection(
            recordId: id,
            recordType: remote.recordType,
            reason: SyncRejectionReasons.integrityFailed,
            remote: remote,
            row: row,
          );
        }
        rethrow;
      }
    }

    var maxRevision = useIncremental ? (checkpoint?.lastRevision ?? 0) : 0;
    var maxUpdatedAt = useIncremental ? (checkpoint?.updatedAt ?? 0) : 0;
    for (final record in remoteRecords) {
      if (record.revision > maxRevision) maxRevision = record.revision;
      if (record.updatedAt > maxUpdatedAt) maxUpdatedAt = record.updatedAt;
    }
    final rowsAfterSync = await _local.readSyncRows(vaultId);
    for (final row in rowsAfterSync.values) {
      if (row.revision > maxRevision) maxRevision = row.revision;
      if (row.updatedAt > maxUpdatedAt) maxUpdatedAt = row.updatedAt;
    }
    await _remote.writeSyncMetadata(
      account.uid,
      vaultId,
      identity.deviceId,
      lastRevision: maxRevision,
      updatedAt: now,
    );
    await _writeSyncCheckpoint(
      vaultId,
      _SyncCheckpoint(
        updatedAt: maxUpdatedAt,
        lastRevision: maxRevision,
        fullSyncAt: useIncremental ? (checkpoint?.fullSyncAt ?? now) : now,
        syncCount: useIncremental ? (checkpoint?.syncCount ?? 0) + 1 : 0,
        recordRevisions: <String, int>{
          for (final row in rowsAfterSync.values)
            row.recordId: row.revision,
        },
      ),
    );
  }

  /// Phát hiện lệch đồng hồ giữa thiết bị này và mốc đồng bộ trong Firestore.
  ///
  /// `updatedAt` của bản ghi và `syncMetadata` do thiết bị ghi nên có thể lệch;
  /// khi lệch quá [_clockSkewToleranceMs] (hoặc không đọc được mốc thiết bị
  /// khác) thì trả true để đọc đầy đủ bản ghi thay vì tin mốc `updatedAt`.
  Future<bool> _detectClockSkew({
    required FirebaseSyncAccount account,
    required _DeviceIdentity identity,
    required _SyncCheckpoint checkpoint,
    required int now,
  }) async {
    if (checkpoint.updatedAt > now + _clockSkewToleranceMs) return true;
    if (checkpoint.fullSyncAt > now + _clockSkewToleranceMs) return true;
    try {
      final metadata = await _remote.readSyncMetadata(
        account.uid,
        identity.vaultId,
      );
      for (final entry in metadata) {
        if (entry.deviceId == identity.deviceId) continue;
        if (entry.updatedAt <= 0) continue;
        final diff = entry.updatedAt - now;
        if (diff > _clockSkewToleranceMs || diff < -_clockSkewToleranceMs) {
          return true;
        }
      }
    } catch (_) {
      // Không đọc được mốc thiết bị khác: đọc đầy đủ để an toàn.
      return true;
    }
    return false;
  }

  bool _hasFutureTimestamp(List<SyncRemoteRecord> records, int now) {
    for (final record in records) {
      if (record.updatedAt > now + _clockSkewToleranceMs) return true;
    }
    return false;
  }

  /// Xử lý bản ghi không nằm trong kết quả đọc tăng dần (máy chủ chưa đổi).
  Future<void> _syncUnchangedRemoteRecord({
    required String recordId,
    required FirebaseSyncAccount account,
    required _DeviceIdentity identity,
    required SyncRecordCrypto crypto,
    required SyncPlainRecord? local,
    required FirebaseSyncRow? row,
    required int now,
  }) async {
    if (local == null) return;
    if (row == null) {
      final remote = await _remote.readRecord(
        account.uid,
        identity.vaultId,
        recordId,
      );
      await _syncOne(
        recordId: recordId,
        account: account,
        identity: identity,
        crypto: crypto,
        local: local,
        row: row,
        remote: remote,
        now: now,
      );
      return;
    }
    if (syncFieldsEqual(local.fields, row.baseFields)) return;
    final outcome = await _pushFields(
      recordId: recordId,
      recordType: local.recordType,
      entityId: local.entityId,
      fields: local.fields,
      revision: row.revision + 1,
      expectedRevision: row.revision,
      account: account,
      identity: identity,
      crypto: crypto,
      now: now,
      source: 'local',
    );
    if (outcome.written) return;
    final conflict = outcome.conflict;
    if (conflict != null) {
      await _syncOne(
        recordId: recordId,
        account: account,
        identity: identity,
        crypto: crypto,
        local: local,
        row: row,
        remote: conflict,
        now: now,
      );
      return;
    }
    await _syncOne(
      recordId: recordId,
      account: account,
      identity: identity,
      crypto: crypto,
      local: local,
      row: row,
      remote: null,
      now: now,
    );
  }

  /// Bản ghi đã biến mất khỏi bảng dữ liệu (ví dụ bỏ yêu thích) được xem là
  /// tombstone địa phương để bản xóa lan sang thiết bị khác.
  void _applyVanishedTombstones({
    required Map<String, SyncPlainRecord> localRecords,
    required Map<String, FirebaseSyncRow> rows,
    required int now,
  }) {
    for (final row in rows.values) {
      if (localRecords.containsKey(row.recordId)) continue;
      if (!SyncRecordTypes.isKnown(row.recordType)) continue;
      final base = row.baseFields;
      final fields = base['deleted_at'] != null
          ? base
          : <String, Object?>{...base, 'deleted_at': now};
      localRecords[row.recordId] = SyncPlainRecord(
        recordId: row.recordId,
        recordType: row.recordType,
        entityId: row.entityId,
        fields: fields,
      );
    }
  }

  String? _replayIssue(SyncRemoteRecord remote, FirebaseSyncRow? row) {
    if (row == null) return null;
    if (remote.recordType != row.recordType) return null;
    final remoteRevision = remote.revision;
    final knownRevision = row.revision;
    if (remoteRevision < knownRevision) {
      if (row.deletedAt != null && remote.deletedAt == null) {
        return SyncRejectionReasons.tombstoneResurrected;
      }
      return SyncRejectionReasons.revisionRegression;
    }
    if (remoteRevision == knownRevision) {
      final sameMetadata = remote.updatedAt == row.updatedAt &&
          remote.deletedAt == row.deletedAt &&
          remote.deviceId == row.deviceId &&
          remote.schemaVersion == row.schemaVersion &&
          remote.cryptoVersion == row.cryptoVersion;
      if (sameMetadata) return null;
      if (row.deletedAt != null && remote.deletedAt == null) {
        return SyncRejectionReasons.tombstoneResurrected;
      }
      if (remote.updatedAt < row.updatedAt) {
        return SyncRejectionReasons.updatedAtRegressed;
      }
      if (remote.deletedAt != row.deletedAt) {
        return SyncRejectionReasons.deletedAtInvalid;
      }
      return SyncRejectionReasons.revisionReused;
    }
    // remoteRevision > knownRevision
    if (remote.updatedAt < row.updatedAt) {
      return SyncRejectionReasons.updatedAtRegressed;
    }
    if (row.deletedAt != null && remote.deletedAt != null) {
      if (remote.deletedAt! < row.deletedAt!) {
        return SyncRejectionReasons.deletedAtInvalid;
      }
      if (remote.updatedAt < remote.deletedAt!) {
        return SyncRejectionReasons.deletedAtInvalid;
      }
    }
    if (row.deletedAt == null && remote.deletedAt != null) {
      if (remote.deletedAt! < row.updatedAt ||
          remote.deletedAt! > remote.updatedAt) {
        return SyncRejectionReasons.deletedAtInvalid;
      }
    }
    if (remoteRevision > knownRevision + 1 &&
        remote.updatedAt == row.updatedAt) {
      return SyncRejectionReasons.revisionJump;
    }
    return null;
  }

  Future<void> _recordRejection({
    required String recordId,
    required String recordType,
    required String reason,
    required SyncRemoteRecord remote,
    required FirebaseSyncRow? row,
  }) async {
    _rejectionsThisRun += 1;
    try {
      await _local.addRejection(
        SyncRejectedRecord(
          recordId: recordId,
          recordType: recordType,
          reason: reason,
          remoteRevision: remote.revision,
          remoteUpdatedAt: remote.updatedAt,
          remoteDeletedAt: remote.deletedAt,
          knownRevision: row?.revision,
          knownUpdatedAt: row?.updatedAt,
          knownDeletedAt: row?.deletedAt,
          detectedAt: _nowMillis(),
        ),
      );
    } catch (_) {
      // Ghi lý do từ chối không được làm hỏng đồng bộ.
    }
  }

  Future<void> _rememberValidRemoteBase(
    String vaultId,
    FirebaseSyncRow row,
  ) async {
    try {
      final history = await _local.historyFor(vaultId, row.recordId);
      final exists = history.any(
        (entry) =>
            entry.revision == row.revision &&
            syncFieldsEqual(entry.fields, row.baseFields),
      );
      if (exists) return;
      await _local.addHistory(
        vaultId: vaultId,
        recordId: row.recordId,
        recordType: row.recordType,
        entityId: row.entityId,
        revision: row.revision,
        deviceId: row.deviceId,
        source: 'remote',
        fields: row.baseFields,
        savedAt: _nowMillis(),
      );
    } catch (_) {
      // Không chặn đồng bộ nếu không ghi được lịch sử khôi phục.
    }
  }

  Future<void> _rejectRemote({
    required String recordId,
    required String recordType,
    required FirebaseSyncAccount account,
    required _DeviceIdentity identity,
    required SyncRecordCrypto crypto,
    required FirebaseSyncRow? row,
    required SyncPlainRecord? local,
    required SyncRemoteRecord remote,
    required int now,
    String? reason,
  }) async {
    final resolvedReason = reason ?? _replayIssue(remote, row);
    if (resolvedReason == null) return;
    await _recordRejection(
      recordId: recordId,
      recordType: recordType,
      reason: resolvedReason,
      remote: remote,
      row: row,
    );
    if (row == null) return;
    await _rememberValidRemoteBase(identity.vaultId, row);
    final localFields = local?.fields;
    if (localFields == null || syncFieldsEqual(localFields, row.baseFields)) {
      return;
    }
    // Đẩy bản local hợp lệ lên revision kế tiếp của máy chủ để tự phục hồi.
    await _pushFields(
      recordId: recordId,
      recordType: recordType,
      entityId: row.entityId,
      fields: localFields,
      revision: remote.revision + 1,
      expectedRevision: remote.revision,
      account: account,
      identity: identity,
      crypto: crypto,
      now: now,
      source: 'local',
    );
  }

  Future<void> _syncOne({
    required String recordId,
    required FirebaseSyncAccount account,
    required _DeviceIdentity identity,
    required SyncRecordCrypto crypto,
    required SyncPlainRecord? local,
    required FirebaseSyncRow? row,
    required SyncRemoteRecord? remote,
    required int now,
  }) async {
    final vaultId = identity.vaultId;
    final recordType =
        local?.recordType ?? row?.recordType ?? remote?.recordType;
    if (recordType == null || !SyncRecordTypes.isKnown(recordType)) return;
    final entityId = local?.entityId ??
        row?.entityId ??
        SyncRecordTypes.entityIdFromRecordId(recordId, recordType);
    final baseFields = row?.baseFields;
    final localFields = local?.fields;

    Map<String, Object?>? remoteFields;
    if (remote != null) {
      if (remote.recordType != recordType) {
        throw _SyncFailure(
          FirebaseSyncState.cryptoError,
          'Loại bản ghi trên máy chủ không khớp: $recordId.',
        );
      }
      if (_replayIssue(remote, row) != null) {
        await _rejectRemote(
          recordId: recordId,
          recordType: recordType,
          account: account,
          identity: identity,
          crypto: crypto,
          row: row,
          local: local,
          remote: remote,
          now: now,
        );
        return;
      }
      remoteFields = (await crypto.decryptRecord(
        vaultId: identity.vaultId,
        record: remote,
      ))
          .fields;
      if (row != null &&
          remote.revision == row.revision &&
          !syncFieldsEqual(remoteFields, row.baseFields)) {
        // Cùng revision nhưng nội dung đã khác: bản ghi bị sửa/thay bản mã mà
        // không tăng revision → từ chối.
        await _recordRejection(
          recordId: recordId,
          recordType: recordType,
          reason: SyncRejectionReasons.revisionReused,
          remote: remote,
          row: row,
        );
        await _rememberValidRemoteBase(identity.vaultId, row);
        if (localFields != null &&
            !syncFieldsEqual(localFields, row.baseFields)) {
          await _pushFields(
            recordId: recordId,
            recordType: recordType,
            entityId: entityId,
            fields: localFields,
            revision: remote.revision + 1,
            expectedRevision: remote.revision,
            account: account,
            identity: identity,
            crypto: crypto,
            now: now,
            source: 'local',
          );
        }
        return;
      }
    }

    // 1. Firestore chưa có bản ghi này.
    if (remote == null || remoteFields == null) {
      if (localFields == null) {
        if (row != null) await _local.deleteSyncRow(vaultId, recordId);
        return;
      }
      if (baseFields == null && localFields['deleted_at'] != null) {
        return;
      }
      final outcome = await _pushFields(
        recordId: recordId,
        recordType: recordType,
        entityId: entityId,
        fields: localFields,
        revision: (row?.revision ?? 0) + 1,
        expectedRevision: 0,
        account: account,
        identity: identity,
        crypto: crypto,
        now: now,
        source: 'local',
      );
      if (!outcome.written) {
        throw _SyncFailure(
          FirebaseSyncState.conflict,
          'Bản ghi $recordId vừa được thiết bị khác tạo trên Firestore. Dữ liệu '
          'trên máy vẫn được giữ; lần đồng bộ sau sẽ hợp nhất.',
        );
      }
      return;
    }

    // 2. Thiết bị này chưa từng biết bản ghi: nhận bản trên máy chủ.
    if (localFields == null && row == null) {
      await _local.applyFields(
        SyncPlainRecord(
          recordId: recordId,
          recordType: recordType,
          entityId: entityId,
          fields: remoteFields,
        ),
        remoteFields,
      );
      await _local.writeSyncRow(
        vaultId,
        FirebaseSyncRow(
          recordId: recordId,
          recordType: recordType,
          entityId: entityId,
          revision: remote.revision,
          deviceId: remote.deviceId,
          schemaVersion: remote.schemaVersion,
          cryptoVersion: remote.cryptoVersion,
          deletedAt: remote.deletedAt,
          updatedAt: remote.updatedAt,
          baseFields: remoteFields,
        ),
      );
      await _local.addHistory(
        vaultId: vaultId,
        recordId: recordId,
        recordType: recordType,
        entityId: entityId,
        revision: remote.revision,
        deviceId: remote.deviceId,
        source: 'remote',
        fields: remoteFields,
        savedAt: now,
      );
      return;
    }

    // 3. Có dữ liệu ở cả hai phía: hợp nhất ba chiều theo trường.
    if (row == null && recordType == SyncRecordTypes.settings) {
      // Thiết lập của vault đã có trên Firestore: thiết bị mới nhận theo vault
      // thay vì ghi đè bằng giá trị mặc định của máy.
      await _local.applyFields(
        SyncPlainRecord(
          recordId: recordId,
          recordType: recordType,
          entityId: entityId,
          fields: remoteFields,
        ),
        remoteFields,
      );
      await _local.writeSyncRow(
        vaultId,
        FirebaseSyncRow(
          recordId: recordId,
          recordType: recordType,
          entityId: entityId,
          revision: remote.revision,
          deviceId: remote.deviceId,
          schemaVersion: remote.schemaVersion,
          cryptoVersion: remote.cryptoVersion,
          deletedAt: remote.deletedAt,
          updatedAt: remote.updatedAt,
          baseFields: remoteFields,
        ),
      );
      await _local.addHistory(
        vaultId: vaultId,
        recordId: recordId,
        recordType: recordType,
        entityId: entityId,
        revision: remote.revision,
        deviceId: remote.deviceId,
        source: 'remote',
        fields: remoteFields,
        savedAt: now,
      );
      return;
    }

    final originalLocal = localFields ??
        (baseFields == null
            ? const <String, Object?>{}
            : <String, Object?>{...baseFields, 'deleted_at': now});
    var activeRemote = remote;
    var activeRemoteFields = remoteFields;
    var attempt = 0;
    while (true) {
      final localRevision = (row?.revision ?? 0) + 1;
      final merged = mergeSyncRecordFields(
        base: baseFields,
        local: originalLocal,
        remote: activeRemoteFields,
        localRevision: localRevision,
        remoteRevision: activeRemote.revision,
        localDeviceId: identity.deviceId,
        remoteDeviceId: activeRemote.deviceId,
      );

      if (merged.conflictingFields.isNotEmpty) {
        await _local.recordConflict(
          vaultId: vaultId,
          recordId: recordId,
          localFields: originalLocal,
          localRevision: localRevision,
          remoteFields: activeRemoteFields,
          remoteRevision: activeRemote.revision,
          remoteDeviceId: activeRemote.deviceId,
          conflictingFields: merged.conflictingFields,
          resolution: 'merged_${merged.winner}',
          createdAt: now,
        );
        // Giữ phiên bản địa phương bị thua trong lịch sử để còn khôi phục được.
        await _local.addHistory(
          vaultId: vaultId,
          recordId: recordId,
          recordType: recordType,
          entityId: entityId,
          revision: localRevision,
          deviceId: identity.deviceId,
          source: 'local',
          fields: originalLocal,
          savedAt: now,
        );
      }

      if (syncFieldsEqual(merged.fields, activeRemoteFields)) {
        if (!syncFieldsEqual(merged.fields, originalLocal)) {
          await _local.applyFields(
            SyncPlainRecord(
              recordId: recordId,
              recordType: recordType,
              entityId: entityId,
              fields: merged.fields,
            ),
            merged.fields,
          );
        }
        final rowChanged = row == null ||
            row.revision != activeRemote.revision ||
            !syncFieldsEqual(row.baseFields, merged.fields);
        if (rowChanged) {
          await _local.writeSyncRow(
            vaultId,
            FirebaseSyncRow(
              recordId: recordId,
              recordType: recordType,
              entityId: entityId,
              revision: activeRemote.revision,
              deviceId: activeRemote.deviceId,
              schemaVersion: activeRemote.schemaVersion,
              cryptoVersion: activeRemote.cryptoVersion,
              deletedAt: activeRemote.deletedAt,
              updatedAt: activeRemote.updatedAt,
              baseFields: merged.fields,
            ),
          );
          await _local.addHistory(
            vaultId: vaultId,
            recordId: recordId,
            recordType: recordType,
            entityId: entityId,
            revision: activeRemote.revision,
            deviceId: activeRemote.deviceId,
            source: 'remote',
            fields: merged.fields,
            savedAt: now,
          );
        }
        return;
      }

      final rowRevision = row?.revision ?? 0;
      final nextRevision = (rowRevision > activeRemote.revision
              ? rowRevision
              : activeRemote.revision) +
          1;
      final outcome = await _pushFields(
        recordId: recordId,
        recordType: recordType,
        entityId: entityId,
        fields: merged.fields,
        revision: nextRevision,
        expectedRevision: activeRemote.revision,
        account: account,
        identity: identity,
        crypto: crypto,
        now: now,
        source: merged.conflictingFields.isEmpty ? 'local' : 'merge',
      );
      if (outcome.written) {
        if (!syncFieldsEqual(merged.fields, originalLocal)) {
          await _local.applyFields(
            SyncPlainRecord(
              recordId: recordId,
              recordType: recordType,
              entityId: entityId,
              fields: merged.fields,
            ),
            merged.fields,
          );
        }
        return;
      }
      final conflict = outcome.conflict;
      attempt += 1;
      if (conflict == null || attempt > 1) {
        throw _SyncFailure(
          FirebaseSyncState.conflict,
          'Có xung đột dữ liệu khi đồng bộ ($recordId). Dữ liệu trên máy vẫn '
          'được giữ và sẽ thử lại.',
        );
      }
      activeRemote = conflict;
      activeRemoteFields = (await crypto.decryptRecord(
        vaultId: identity.vaultId,
        record: conflict,
      ))
          .fields;
    }
  }

  Future<SyncWriteOutcome> _pushFields({
    required String recordId,
    required String recordType,
    required String entityId,
    required Map<String, Object?> fields,
    required int revision,
    required int expectedRevision,
    required FirebaseSyncAccount account,
    required _DeviceIdentity identity,
    required SyncRecordCrypto crypto,
    required int now,
    required String source,
  }) async {
    final vaultId = identity.vaultId;
    final record = await crypto.encryptRecord(
      vaultId: identity.vaultId,
      record: SyncPlainRecord(
        recordId: recordId,
        recordType: recordType,
        entityId: entityId,
        fields: fields,
      ),
      revision: revision,
      updatedAt: now,
      deviceId: identity.deviceId,
    );
    final outcome = await _remote.putRecord(
      account.uid,
      identity.vaultId,
      record,
      expectedRevision: expectedRevision,
    );
    if (outcome.written) {
      await _local.writeSyncRow(
        vaultId,
        FirebaseSyncRow(
          recordId: recordId,
          recordType: recordType,
          entityId: entityId,
          revision: revision,
          deviceId: identity.deviceId,
          schemaVersion: record.schemaVersion,
          cryptoVersion: record.cryptoVersion,
          deletedAt: record.deletedAt,
          updatedAt: now,
          baseFields: fields,
        ),
      );
      await _local.addHistory(
        vaultId: vaultId,
        recordId: recordId,
        recordType: recordType,
        entityId: entityId,
        revision: revision,
        deviceId: identity.deviceId,
        source: source,
        fields: fields,
        savedAt: now,
      );
    }
    return outcome;
  }

  Future<_DeviceIdentity> _ensureIdentity() async {
    var identitySeed = await _storage.read(key: _identitySeedKey);
    if (identitySeed == null || identitySeed.isEmpty) {
      final keyPair = await Ed25519().newKeyPair();
      identitySeed = base64.encode(await keyPair.extractPrivateKeyBytes());
      await _storage.write(key: _identitySeedKey, value: identitySeed);
    }
    var exchangeSeed = await _storage.read(key: _exchangeSeedKey);
    if (exchangeSeed == null || exchangeSeed.isEmpty) {
      final keyPair = await X25519().newKeyPair();
      exchangeSeed = base64.encode(await keyPair.extractPrivateKeyBytes());
      await _storage.write(key: _exchangeSeedKey, value: exchangeSeed);
    }
    final identityKeyPair = await Ed25519().newKeyPairFromSeed(
      base64.decode(identitySeed),
    );
    final exchangeKeyPair = await X25519().newKeyPairFromSeed(
      base64.decode(exchangeSeed),
    );
    final identityPublicKey = await identityKeyPair.extractPublicKey();
    final exchangePublicKey = await exchangeKeyPair.extractPublicKey();

    var deviceId = await _storage.read(key: _deviceIdKey);
    if (deviceId == null || deviceId.isEmpty) {
      deviceId = crypto.sha256
          .convert(identityPublicKey.bytes)
          .toString()
          .substring(0, 32);
      await _storage.write(key: _deviceIdKey, value: deviceId);
    }
    var vaultId = await _storage.read(key: _vaultIdKey);
    if (vaultId == null || vaultId.isEmpty) {
      vaultId = _randomHex(16);
      await _storage.write(key: _vaultIdKey, value: vaultId);
    }
    await _local.adoptLegacyVaultScope(vaultId);
    final vaultKeyBase64 = await _storage.read(key: _vaultKeyKey);
    final vaultKeyVersionRaw = await _storage.read(key: _vaultKeyVersionKey);
    return _DeviceIdentity(
      deviceId: deviceId,
      identityKeyPair: identityKeyPair,
      exchangeKeyPair: exchangeKeyPair,
      identityPublicKey: identityPublicKey,
      exchangePublicKey: exchangePublicKey,
      vaultId: vaultId,
      vaultKeyBase64: vaultKeyBase64 == null || vaultKeyBase64.isEmpty
          ? null
          : vaultKeyBase64,
      vaultKeyVersion: int.tryParse(vaultKeyVersionRaw ?? ''),
    );
  }

  Future<List<int>> _resolveVaultKey(
    _DeviceIdentity identity,
    FirebaseSyncAccount account,
  ) async {
    final remoteVault = await _remote.readVault(account.uid, identity.vaultId);
    if (remoteVault == null) {
      List<int> vaultKey;
      final stored = identity.vaultKeyBase64;
      if (stored == null) {
        vaultKey = _randomBytes(32);
        await _storage.write(key: _vaultKeyKey, value: base64.encode(vaultKey));
        await _storage.write(key: _vaultKeyVersionKey, value: '1');
      } else {
        vaultKey = base64.decode(stored);
        await _storage.write(key: _vaultKeyVersionKey, value: '1');
      }
      if (vaultKey.length != 32) {
        throw const _SyncFailure(
          FirebaseSyncState.cryptoError,
          'Khóa vault trên thiết bị không hợp lệ.',
        );
      }
      final envelope = await _wrapVaultKey(identity, vaultKey);
      final now = _nowMillis();
      await _remote.writeVault(
        account.uid,
        identity.vaultId,
        SyncVaultInfo(
          schemaVersion: firebaseSyncSchemaVersion,
          cryptoVersion: firebaseSyncCryptoVersion,
          keyEnvelope: envelope,
          keyEnvelopeVersion: 1,
          createdAt: now,
          updatedAt: now,
          createdByDeviceId: identity.deviceId,
        ),
      );
      await _remote.writeDevice(
        account.uid,
        identity.vaultId,
        _deviceInfo(
          identity,
          createdAt: now,
          keyEnvelope: envelope,
          keyEnvelopeWrappedBy: identity.deviceId,
        ),
      );
      await _rememberVault(
        uid: account.uid,
        vaultId: identity.vaultId,
        keyBase64: base64.encode(vaultKey),
        keyVersion: 1,
        updatedAt: now,
      );
      return vaultKey;
    }

    final stored = identity.vaultKeyBase64;
    if (stored == null) {
      throw const _SyncFailure(
        FirebaseSyncState.cryptoError,
        'Vault đã có trên Firestore nhưng thiết bị này chưa có khóa vault. Cần '
        'khôi phục bằng khóa khôi phục hoặc mã liên kết thiết bị trước khi '
        'đồng bộ.',
      );
    }
    List<int> vaultKey = base64.decode(stored);
    if (vaultKey.length != 32) {
      throw const _SyncFailure(
        FirebaseSyncState.cryptoError,
        'Khóa vault trên thiết bị không hợp lệ.',
      );
    }
    final localVersion = identity.vaultKeyVersion ?? 1;
    final remoteVersion = remoteVault.keyEnvelopeVersion;
    if (identity.vaultKeyVersion == null) {
      await _storage.write(key: _vaultKeyVersionKey, value: '$localVersion');
    }

    final device = await _remote.readDevice(
      account.uid,
      identity.vaultId,
      identity.deviceId,
    );
    if (device != null && device.revokedAt != null) {
      throw const _SyncFailure(
        FirebaseSyncState.permissionError,
        'Thiết bị này đã bị thu hồi. Cần xác minh lại bằng khóa khôi phục '
        'hoặc mã liên kết mới trước khi đồng bộ.',
      );
    }
    if (device == null) {
      final syncRows = await _local.readSyncRows(identity.vaultId);
      if (syncRows.isNotEmpty) {
        throw const _SyncFailure(
          FirebaseSyncState.permissionError,
          'Thiết bị này chưa được xác minh lại trong vault. Hãy dùng khóa '
          'khôi phục hoặc mã liên kết mới trước khi đồng bộ.',
        );
      }
      final envelope = await _wrapVaultKey(identity, vaultKey);
      await _remote.writeDevice(
        account.uid,
        identity.vaultId,
        _deviceInfo(
          identity,
          createdAt: _nowMillis(),
          keyEnvelope: envelope,
          keyEnvelopeWrappedBy: identity.deviceId,
        ),
      );
      await _rememberVault(
        uid: account.uid,
        vaultId: identity.vaultId,
        keyBase64: base64.encode(vaultKey),
        keyVersion: int.tryParse(
              await _storage.read(key: _vaultKeyVersionKey) ?? '',
            ) ??
            localVersion,
        name: remoteVault.name.isEmpty ? null : remoteVault.name,
        updatedAt: remoteVault.updatedAt,
      );
      return vaultKey;
    }

    final envelope = device.keyEnvelope;
    final wrappedBy = device.keyEnvelopeWrappedBy;
    if (envelope != null) {
      final wrapperId = wrappedBy ?? identity.deviceId;
      final wrapperKey = wrapperId == identity.deviceId
          ? identity.exchangePublicKey
          : await _exchangePublicKeyFor(account, identity, wrapperId);
      final codec = VaultKeyEnvelopeCodec(random: _random);
      try {
        final unwrapped = await codec.unwrap(
          envelope: envelope,
          ownExchangeKeyPair: identity.exchangeKeyPair,
          otherExchangePublicKey: wrapperKey,
          info: _envelopeInfo(identity.vaultId, identity.deviceId),
        );
        if (unwrapped.length != 32) {
          throw const _SyncFailure(
            FirebaseSyncState.cryptoError,
            'Khóa vault trong phong bọc trên Firestore không hợp lệ.',
          );
        }
        if (remoteVersion > localVersion) {
          // Thiết bị khác đã xoay khóa vault: nhận khóa mới từ envelope đã
          // được bọc lại cho thiết bị này nếu envelope đã đổi khóa.
          if (!_bytesEqual(unwrapped, vaultKey)) {
            vaultKey = unwrapped;
            await _storage.write(
              key: _vaultKeyKey,
              value: base64.encode(vaultKey),
            );
            await _storage.write(
              key: _vaultKeyVersionKey,
              value: '$remoteVersion',
            );
          }
        } else if (!_bytesEqual(unwrapped, vaultKey)) {
          throw const _SyncFailure(
            FirebaseSyncState.cryptoError,
            'Khóa vault trên thiết bị không khớp với khóa đã bọc trên '
            'Firestore.',
          );
        }
      } on SyncCryptoException catch (error) {
        throw _SyncFailure(FirebaseSyncState.cryptoError, error.message);
      }
    }
    await _remote.writeDevice(
      account.uid,
      identity.vaultId,
      _deviceInfo(
        identity,
        createdAt: device.createdAt,
        deviceName: device.deviceName,
        keyEnvelope: envelope,
        keyEnvelopeWrappedBy: device.keyEnvelopeWrappedBy,
      ),
    );
    await _rememberVault(
      uid: account.uid,
      vaultId: identity.vaultId,
      keyBase64: base64.encode(vaultKey),
      keyVersion: int.tryParse(
            await _storage.read(key: _vaultKeyVersionKey) ?? '',
          ) ??
          localVersion,
      name: remoteVault.name.isEmpty ? null : remoteVault.name,
      updatedAt: remoteVault.updatedAt,
    );
    return vaultKey;
  }

  Future<SimplePublicKey> _exchangePublicKeyFor(
    FirebaseSyncAccount account,
    _DeviceIdentity identity,
    String deviceId,
  ) async {
    final device = await _remote.readDevice(
      account.uid,
      identity.vaultId,
      deviceId,
    );
    if (device == null || device.exchangePublicKey.isEmpty) {
      throw const _SyncFailure(
        FirebaseSyncState.cryptoError,
        'Không tìm thấy thiết bị đã bọc khóa vault để kiểm tra.',
      );
    }
    try {
      return SimplePublicKey(
        base64.decode(device.exchangePublicKey),
        type: KeyPairType.x25519,
      );
    } on FormatException {
      throw const _SyncFailure(
        FirebaseSyncState.cryptoError,
        'Khóa công khai của thiết bị đã bọc không hợp lệ.',
      );
    }
  }

  Future<_VaultAccess> _requireActiveVault() async {
    if (!_config.isConfigured) {
      throw const FirebaseSyncException('Bản dựng này chưa cấu hình Firebase.');
    }
    final account = await _auth.currentAccount();
    if (account == null) {
      throw const FirebaseSyncException('Chưa đăng nhập bằng Google.');
    }
    final identity = await _ensureIdentity();
    try {
      final vaultKey = await _resolveVaultKey(identity, account);
      return _VaultAccess(
        account: account,
        identity: identity,
        vaultKey: vaultKey,
      );
    } on _SyncFailure catch (failure) {
      throw FirebaseSyncException(failure.message);
    } on SyncCryptoException catch (error) {
      throw FirebaseSyncException(error.message);
    }
  }

  Future<void> _writeSelfDevice({
    required FirebaseSyncAccount account,
    required _DeviceIdentity identity,
    required String vaultId,
    required List<int> vaultKey,
    String? deviceName,
  }) async {
    final existing = await _remote.readDevice(
      account.uid,
      vaultId,
      identity.deviceId,
    );
    final now = _nowMillis();
    final envelope = await _wrapVaultKeyFor(
      identity,
      vaultKey,
      vaultId,
      identity.deviceId,
    );
    final name = deviceName != null && deviceName.trim().isNotEmpty
        ? deviceName.trim()
        : existing != null && existing.deviceName.trim().isNotEmpty
            ? existing.deviceName
            : 'Thiết bị ${identity.deviceId.substring(0, 6)}';
    await _remote.writeDevice(
      account.uid,
      vaultId,
      SyncDeviceInfo(
        deviceId: identity.deviceId,
        deviceName: name,
        identityPublicKey: base64.encode(identity.identityPublicKey.bytes),
        exchangePublicKey: base64.encode(identity.exchangePublicKey.bytes),
        createdAt: existing?.createdAt ?? now,
        lastSeenAt: now,
        revokedAt: null,
        keyEnvelope: envelope,
        keyEnvelopeWrappedBy: identity.deviceId,
      ),
    );
  }

  Future<void> _rewrapActiveDevices({
    required FirebaseSyncAccount account,
    required _DeviceIdentity identity,
    required List<int> vaultKey,
  }) async {
    final devices = await _remote.readDevices(account.uid, identity.vaultId);
    final codec = VaultKeyEnvelopeCodec(random: _random);
    for (final device in devices) {
      if (device.revokedAt != null) continue;
      try {
        final otherKey = device.deviceId == identity.deviceId
            ? identity.exchangePublicKey
            : SimplePublicKey(
                base64.decode(device.exchangePublicKey),
                type: KeyPairType.x25519,
              );
        final envelope = await codec.wrap(
          vaultKeyBytes: vaultKey,
          ownExchangeKeyPair: identity.exchangeKeyPair,
          otherExchangePublicKey: otherKey,
          info: _envelopeInfo(identity.vaultId, device.deviceId),
        );
        await _remote.writeDevice(
          account.uid,
          identity.vaultId,
          SyncDeviceInfo(
            deviceId: device.deviceId,
            deviceName: device.deviceName,
            identityPublicKey: device.identityPublicKey,
            exchangePublicKey: device.exchangePublicKey,
            createdAt: device.createdAt,
            lastSeenAt: device.lastSeenAt,
            revokedAt: null,
            keyEnvelope: envelope,
            keyEnvelopeWrappedBy: identity.deviceId,
          ),
        );
      } on FormatException {
        continue;
      } on SyncCryptoException {
        continue;
      }
    }
  }

  Future<void> _resumePendingVaultRotation({
    required FirebaseSyncAccount account,
    required _DeviceIdentity identity,
    required _PendingVaultRotation pending,
  }) async {
    final vault = await _remote.readVault(account.uid, identity.vaultId);
    if (vault == null) {
      await _storage.delete(key: _pendingVaultRotationKey);
      return;
    }
    final device = await _remote.readDevice(
      account.uid,
      identity.vaultId,
      identity.deviceId,
    );
    if (device == null || device.revokedAt != null) {
      throw const _SyncFailure(
        FirebaseSyncState.permissionError,
        'Thiết bị này đã bị thu hồi hoặc chưa được xác minh lại; chưa thể '
        'hoàn tất xoay khóa vault.',
      );
    }
    await _completeVaultRotation(
      account: account,
      identity: identity,
      vault: vault,
      rotation: pending,
    );
  }

  Future<void> _completeVaultRotation({
    required FirebaseSyncAccount account,
    required _DeviceIdentity identity,
    required SyncVaultInfo vault,
    required _PendingVaultRotation rotation,
  }) async {
    await _rotateRecordsToKey(
      account: account,
      identity: identity,
      rotation: rotation,
    );
    final devices = await _prepareActiveDeviceEnvelopes(
      account: account,
      identity: identity,
      vaultKey: rotation.newKey,
    );
    for (final device in devices) {
      await _remote.writeDevice(account.uid, identity.vaultId, device);
    }
    final vaultEnvelope = await _wrapVaultKey(identity, rotation.newKey);
    final nextVersion = vault.keyEnvelopeVersion > rotation.newVersion
        ? vault.keyEnvelopeVersion
        : rotation.newVersion;
    final now = max(_nowMillis(), vault.updatedAt);
    await _remote.writeVault(
      account.uid,
      identity.vaultId,
      SyncVaultInfo(
        schemaVersion: vault.schemaVersion,
        cryptoVersion: vault.cryptoVersion,
        keyEnvelope: vaultEnvelope,
        keyEnvelopeVersion: nextVersion,
        createdAt: vault.createdAt,
        updatedAt: now,
        createdByDeviceId: vault.createdByDeviceId,
        name: vault.name,
        recoveryKeyEnvelope: vault.recoveryKeyEnvelope,
        recoveryKeyVersion: vault.recoveryKeyVersion,
        recoveryKeyUpdatedAt: vault.recoveryKeyUpdatedAt,
      ),
    );
    await _storage.write(
      key: _vaultKeyKey,
      value: base64.encode(rotation.newKey),
    );
    await _storage.write(key: _vaultKeyVersionKey, value: '$nextVersion');
    await _rememberVault(
      uid: account.uid,
      vaultId: identity.vaultId,
      keyBase64: base64.encode(rotation.newKey),
      keyVersion: nextVersion,
      name: vault.name,
      updatedAt: now,
    );
    await _storage.delete(key: _pendingVaultRotationKey);
  }

  Future<void> _rotateRecordsToKey({
    required FirebaseSyncAccount account,
    required _DeviceIdentity identity,
    required _PendingVaultRotation rotation,
  }) async {
    final vaultId = identity.vaultId;
    final oldCrypto = SyncRecordCrypto(
      vaultKeyBytes: rotation.oldKey,
      random: _random,
    );
    final newCrypto = SyncRecordCrypto(
      vaultKeyBytes: rotation.newKey,
      random: _random,
    );
    final records = await _remote.readRecords(account.uid, identity.vaultId);
    for (final record in records) {
      final recordId = record.recordId;
      final entityId = SyncRecordTypes.entityIdFromRecordId(
        recordId,
        record.recordType,
      );
      late SyncPlainRecord plain;
      var alreadyRotated = false;
      try {
        plain = await newCrypto.decryptRecord(
          vaultId: identity.vaultId,
          record: record,
        );
        alreadyRotated = true;
      } on SyncCryptoException {
        try {
          plain = await oldCrypto.decryptRecord(
            vaultId: identity.vaultId,
            record: record,
          );
        } on SyncCryptoException catch (error) {
          throw _SyncFailure(FirebaseSyncState.cryptoError, error.message);
        }
      }
      if (alreadyRotated &&
          !SyncRecordCrypto.isLegacyCryptoVersion(record.cryptoVersion)) {
        // Đã được mã hóa bằng khóa mới với AAD v2 từ lần chạy trước; chỉ bảo
        // đảm lịch sử và bản ghi đồng bộ local khớp bản trên Firestore.
        await _rememberRotationHistory(
          vaultId: vaultId,
          recordId: recordId,
          recordType: record.recordType,
          entityId: entityId,
          oldRevision: record.revision - 1,
          deviceId: record.deviceId,
          fields: plain.fields,
        );
        await _local.writeSyncRow(
          vaultId,
          FirebaseSyncRow(
            recordId: recordId,
            recordType: record.recordType,
            entityId: entityId,
            revision: record.revision,
            deviceId: record.deviceId,
            schemaVersion: record.schemaVersion,
            cryptoVersion: record.cryptoVersion,
            deletedAt: record.deletedAt,
            updatedAt: record.updatedAt,
            baseFields: plain.fields,
          ),
        );
        continue;
      }

      var active = record;
      var activePlain = plain;
      var attempt = 0;
      while (true) {
        final nextRevision = active.revision + 1;
        final now = _nowMillis();
        final next = await newCrypto.encryptRecord(
          vaultId: identity.vaultId,
          record: activePlain,
          revision: nextRevision,
          updatedAt: now,
          deviceId: identity.deviceId,
        );
        final outcome = await _remote.putRecord(
          account.uid,
          identity.vaultId,
          next,
          expectedRevision: active.revision,
        );
        if (outcome.written) {
          await _rememberRotationHistory(
            vaultId: vaultId,
            recordId: recordId,
            recordType: record.recordType,
            entityId: entityId,
            oldRevision: active.revision,
            deviceId: active.deviceId,
            fields: activePlain.fields,
          );
          await _local.writeSyncRow(
            vaultId,
            FirebaseSyncRow(
              recordId: recordId,
              recordType: record.recordType,
              entityId: entityId,
              revision: next.revision,
              deviceId: identity.deviceId,
              schemaVersion: next.schemaVersion,
              cryptoVersion: next.cryptoVersion,
              deletedAt: next.deletedAt,
              updatedAt: next.updatedAt,
              baseFields: activePlain.fields,
            ),
          );
          break;
        }
        final conflict = outcome.conflict;
        attempt += 1;
        if (conflict == null || attempt > 2) {
          throw _SyncFailure(
            FirebaseSyncState.conflict,
            'Có xung đột dữ liệu khi xoay khóa vault ($recordId). Dữ liệu '
            'trên máy vẫn được giữ; lần đồng bộ sau sẽ tiếp tục.',
          );
        }
        try {
          final conflictPlain = await newCrypto.decryptRecord(
            vaultId: identity.vaultId,
            record: conflict,
          );
          await _rememberRotationHistory(
            vaultId: vaultId,
            recordId: recordId,
            recordType: record.recordType,
            entityId: entityId,
            oldRevision: conflict.revision - 1,
            deviceId: conflict.deviceId,
            fields: conflictPlain.fields,
          );
          await _local.writeSyncRow(
            vaultId,
            FirebaseSyncRow(
              recordId: recordId,
              recordType: record.recordType,
              entityId: entityId,
              revision: conflict.revision,
              deviceId: conflict.deviceId,
              schemaVersion: conflict.schemaVersion,
              cryptoVersion: conflict.cryptoVersion,
              deletedAt: conflict.deletedAt,
              updatedAt: conflict.updatedAt,
              baseFields: conflictPlain.fields,
            ),
          );
          break;
        } on SyncCryptoException {
          final conflictPlain = await oldCrypto.decryptRecord(
            vaultId: identity.vaultId,
            record: conflict,
          );
          active = conflict;
          activePlain = conflictPlain;
        }
      }
    }
  }

  Future<void> _rememberRotationHistory({
    required String vaultId,
    required String recordId,
    required String recordType,
    required String entityId,
    required int oldRevision,
    required String deviceId,
    required Map<String, Object?> fields,
  }) async {
    if (oldRevision <= 0) return;
    final history = await _local.historyFor(vaultId, recordId);
    final exists = history.any(
      (entry) => entry.source == 'rotation' && entry.revision == oldRevision,
    );
    if (exists) return;
    await _local.addHistory(
      vaultId: vaultId,
      recordId: recordId,
      recordType: recordType,
      entityId: entityId,
      revision: oldRevision,
      deviceId: deviceId,
      source: 'rotation',
      fields: fields,
      savedAt: _nowMillis(),
    );
  }

  Future<List<SyncDeviceInfo>> _prepareActiveDeviceEnvelopes({
    required FirebaseSyncAccount account,
    required _DeviceIdentity identity,
    required List<int> vaultKey,
  }) async {
    final devices = await _remote.readDevices(account.uid, identity.vaultId);
    final codec = VaultKeyEnvelopeCodec(random: _random);
    final result = <SyncDeviceInfo>[];
    var hasSelf = false;
    for (final device in devices) {
      if (device.revokedAt != null) continue;
      if (device.deviceId == identity.deviceId) hasSelf = true;
      late SimplePublicKey otherKey;
      try {
        otherKey = device.deviceId == identity.deviceId
            ? identity.exchangePublicKey
            : SimplePublicKey(
                base64.decode(device.exchangePublicKey),
                type: KeyPairType.x25519,
              );
      } on FormatException {
        throw const _SyncFailure(
          FirebaseSyncState.cryptoError,
          'Khóa công khai của thiết bị trong vault không hợp lệ.',
        );
      }
      late Map<String, Object?> envelope;
      try {
        envelope = await codec.wrap(
          vaultKeyBytes: vaultKey,
          ownExchangeKeyPair: identity.exchangeKeyPair,
          otherExchangePublicKey: otherKey,
          info: _envelopeInfo(identity.vaultId, device.deviceId),
        );
      } on SyncCryptoException catch (error) {
        throw _SyncFailure(FirebaseSyncState.cryptoError, error.message);
      }
      result.add(
        SyncDeviceInfo(
          deviceId: device.deviceId,
          deviceName: device.deviceName,
          identityPublicKey: device.identityPublicKey,
          exchangePublicKey: device.exchangePublicKey,
          createdAt: device.createdAt,
          lastSeenAt: device.lastSeenAt,
          revokedAt: null,
          keyEnvelope: envelope,
          keyEnvelopeWrappedBy: identity.deviceId,
        ),
      );
    }
    if (!hasSelf) {
      final envelope = await _wrapVaultKey(identity, vaultKey);
      result.add(
        _deviceInfo(
          identity,
          createdAt: _nowMillis(),
          keyEnvelope: envelope,
          keyEnvelopeWrappedBy: identity.deviceId,
        ),
      );
    }
    return result;
  }

  Future<Map<String, Object?>> _wrapVaultKey(
    _DeviceIdentity identity,
    List<int> vaultKey,
  ) {
    return _wrapVaultKeyFor(
      identity,
      vaultKey,
      identity.vaultId,
      identity.deviceId,
    );
  }

  Future<Map<String, Object?>> _wrapVaultKeyFor(
    _DeviceIdentity identity,
    List<int> vaultKey,
    String vaultId,
    String targetDeviceId,
  ) {
    final codec = VaultKeyEnvelopeCodec(random: _random);
    return codec.wrap(
      vaultKeyBytes: vaultKey,
      ownExchangeKeyPair: identity.exchangeKeyPair,
      otherExchangePublicKey: identity.exchangePublicKey,
      info: _envelopeInfo(vaultId, targetDeviceId),
    );
  }

  String _envelopeInfo(String vaultId, String deviceId) =>
      '$_envelopeInfoPrefix|$vaultId|$deviceId';

  SyncDeviceInfo _deviceInfo(
    _DeviceIdentity identity, {
    required int createdAt,
    String? deviceName,
    Map<String, Object?>? keyEnvelope,
    String? keyEnvelopeWrappedBy,
  }) {
    final deviceId = identity.deviceId;
    return SyncDeviceInfo(
      deviceId: deviceId,
      deviceName: deviceName != null && deviceName.trim().isNotEmpty
          ? deviceName.trim()
          : 'Thiết bị ${deviceId.substring(0, 6)}',
      identityPublicKey: base64.encode(identity.identityPublicKey.bytes),
      exchangePublicKey: base64.encode(identity.exchangePublicKey.bytes),
      createdAt: createdAt,
      lastSeenAt: _nowMillis(),
      revokedAt: null,
      keyEnvelope: keyEnvelope,
      keyEnvelopeWrappedBy: keyEnvelope == null
          ? null
          : (keyEnvelopeWrappedBy ?? identity.deviceId),
    );
  }

  String _syncCheckpointMetaKey(String vaultId) =>
      '${FirebaseSyncLocalStore.syncCheckpointMetaPrefix}$vaultId';

  Future<_SyncCheckpoint?> _readSyncCheckpoint(String vaultId) async {
    final raw = await _local.readMeta(_syncCheckpointMetaKey(vaultId));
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
      return _SyncCheckpoint(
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

  Future<void> _writeSyncCheckpoint(
    String vaultId,
    _SyncCheckpoint checkpoint,
  ) {
    return _local.writeMeta(
      _syncCheckpointMetaKey(vaultId),
      jsonEncode(<String, Object?>{
        'updatedAt': checkpoint.updatedAt,
        'lastRevision': checkpoint.lastRevision,
        'fullSyncAt': checkpoint.fullSyncAt,
        'syncCount': checkpoint.syncCount,
        'revisions': checkpoint.recordRevisions,
      }),
    );
  }

  Future<_PendingVaultRotation?> _readPendingVaultRotation() async {
    final raw = await _storage.read(key: _pendingVaultRotationKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<Object?, Object?>) return null;
      final map = decoded.map((key, value) => MapEntry(key.toString(), value));
      final vaultId = map['vaultId'];
      final oldKey = map['oldKey'];
      final newKey = map['newKey'];
      final oldVersion = map['oldVersion'];
      final newVersion = map['newVersion'];
      final startedAt = map['startedAt'];
      if (vaultId is! String ||
          oldKey is! String ||
          newKey is! String ||
          oldVersion is! num ||
          newVersion is! num ||
          startedAt is! num) {
        return null;
      }
      final oldBytes = base64.decode(oldKey);
      final newBytes = base64.decode(newKey);
      if (oldBytes.length != 32 || newBytes.length != 32) return null;
      return _PendingVaultRotation(
        vaultId: vaultId,
        oldKey: oldBytes,
        newKey: newBytes,
        oldVersion: oldVersion.toInt(),
        newVersion: newVersion.toInt(),
        startedAt: startedAt.toInt(),
      );
    } on FormatException {
      return null;
    }
  }

  Future<void> _writePendingVaultRotation(_PendingVaultRotation rotation) {
    return _storage.write(
      key: _pendingVaultRotationKey,
      value: jsonEncode(<String, Object?>{
        'vaultId': rotation.vaultId,
        'oldKey': base64.encode(rotation.oldKey),
        'newKey': base64.encode(rotation.newKey),
        'oldVersion': rotation.oldVersion,
        'newVersion': rotation.newVersion,
        'startedAt': rotation.startedAt,
      }),
    );
  }

  static String _vaultRegistryKeyFor(String uid) =>
      '$_vaultRegistryKeyPrefix$uid';

  Future<String> _currentVaultScope() async =>
      (await _storage.read(key: _vaultIdKey)) ?? '';

  Future<List<String>> _readUsedLinkNonces(String vaultId) async {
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

  Future<void> _rememberLinkNonce(
    String vaultId,
    String linkId,
    String nonce,
  ) async {
    final entry = '$linkId|$nonce';
    final used = await _readUsedLinkNonces(vaultId);
    used.remove(entry);
    used.insert(0, entry);
    if (used.length > _linkUsedNoncesLimit) {
      used.removeRange(_linkUsedNoncesLimit, used.length);
    }
    await _storage.write(
      key: '$_linkUsedNoncesKeyPrefix$vaultId',
      value: jsonEncode(used),
    );
  }

  String _normalizeVaultName(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw const FirebaseSyncException('Hãy nhập tên vault.');
    }
    if (trimmed.length > 80) {
      throw const FirebaseSyncException('Tên vault tối đa 80 ký tự.');
    }
    return trimmed;
  }

  Future<Map<String, _KnownVault>> _readVaultRegistry(String uid) async {
    final raw = await _storage.read(key: _vaultRegistryKeyFor(uid));
    if (raw == null || raw.isEmpty) return <String, _KnownVault>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<Object?, Object?>) return <String, _KnownVault>{};
      final registry = <String, _KnownVault>{};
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
        registry[vaultId] = _KnownVault(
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
      return <String, _KnownVault>{};
    }
  }

  Future<void> _writeVaultRegistry(
    String uid,
    Map<String, _KnownVault> registry,
  ) {
    final data = <String, Object?>{
      for (final entry in registry.values) entry.vaultId: entry.toJson(),
    };
    return _storage.write(
      key: _vaultRegistryKeyFor(uid),
      value: jsonEncode(data),
    );
  }

  Future<void> _rememberVault({
    required String uid,
    required String vaultId,
    String? keyBase64,
    int? keyVersion,
    String? name,
    int? updatedAt,
    int? deviceCount,
  }) async {
    final registry = await _readVaultRegistry(uid);
    final existing = registry[vaultId];
    registry[vaultId] = _KnownVault(
      vaultId: vaultId,
      keyBase64: keyBase64 ?? existing?.keyBase64,
      keyVersion: keyVersion ?? existing?.keyVersion ?? 1,
      name: name ?? existing?.name ?? '',
      updatedAt: updatedAt ?? existing?.updatedAt ?? 0,
      deviceCount: deviceCount ?? existing?.deviceCount ?? 0,
    );
    await _writeVaultRegistry(uid, registry);
  }

  Future<void> _removeVaultFromRegistry(String uid, String vaultId) async {
    final registry = await _readVaultRegistry(uid);
    if (registry.remove(vaultId) == null) return;
    await _writeVaultRegistry(uid, registry);
  }

  Future<void> _registerCurrentVaultInRegistry(String uid) async {
    final vaultId = await _storage.read(key: _vaultIdKey);
    if (vaultId == null || vaultId.isEmpty) return;
    final key = await _storage.read(key: _vaultKeyKey);
    if (key == null || key.isEmpty) return;
    final versionRaw = await _storage.read(key: _vaultKeyVersionKey);
    await _rememberVault(
      uid: uid,
      vaultId: vaultId,
      keyBase64: key,
      keyVersion: int.tryParse(versionRaw ?? '') ?? 1,
    );
  }

  Future<void> _setCurrentVault({
    required String vaultId,
    required String? keyBase64,
    required int keyVersion,
  }) async {
    await _storage.write(key: _vaultIdKey, value: vaultId);
    if (keyBase64 != null && keyBase64.isNotEmpty) {
      await _storage.write(key: _vaultKeyKey, value: keyBase64);
      await _storage.write(key: _vaultKeyVersionKey, value: '$keyVersion');
    } else {
      await _storage.delete(key: _vaultKeyKey);
      await _storage.delete(key: _vaultKeyVersionKey);
    }
    await _persistState(FirebaseSyncState.signedIn, null);
  }

  Future<void> _recordActivity(
    FirebaseSyncState state,
    String? message,
  ) async {
    try {
      final trimmed = message?.trim();
      final safeMessage = trimmed == null || trimmed.isEmpty
          ? null
          : trimmed.length > 300
              ? trimmed.substring(0, 300)
              : trimmed;
      await _local.addActivity(
        SyncActivityEntry(
          timestamp: _nowMillis(),
          state: state,
          message: safeMessage,
        ),
      );
    } catch (_) {
      // Ghi nhật ký lỗi không được làm hỏng đồng bộ.
    }
  }

  Future<void> _persistState(FirebaseSyncState state, String? message) async {
    await _local.writeMeta(
      _stateMetaKey,
      jsonEncode(<String, Object?>{
        'state': state.name,
        'message': message,
        'updatedAt': _nowMillis(),
      }),
    );
  }

  Future<_PersistedState?> _readPersistedState() async {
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
      return _PersistedState(
        state: state,
        message: message is String ? message : null,
      );
    } catch (_) {
      return null;
    }
  }

  Future<DateTime?> _readLastSyncAt() async {
    final raw = await _local.readMeta(_lastSyncMetaKey);
    final millis = int.tryParse(raw ?? '');
    if (millis == null) return null;
    return DateTime.fromMillisecondsSinceEpoch(millis);
  }

  _SyncFailure _translateError(Object error) {
    if (error is _SyncFailure) return error;
    if (error is SyncCryptoException) {
      return _SyncFailure(FirebaseSyncState.cryptoError, error.message);
    }
    if (error is FirebaseSyncException) {
      return _SyncFailure(
        error.message.toLowerCase().contains('chưa cấu hình')
            ? FirebaseSyncState.notConfigured
            : FirebaseSyncState.error,
        error.message,
      );
    }
    if (error is FirebaseSyncFormatException) {
      return _SyncFailure(FirebaseSyncState.error, error.message);
    }
    if (error is SocketException ||
        error is HttpException ||
        error is TimeoutException) {
      return const _SyncFailure(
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
          return const _SyncFailure(
            FirebaseSyncState.waitingForNetwork,
            'Không kết nối được Firebase. Dữ liệu trên máy vẫn được giữ và sẽ '
            'tự đồng bộ khi có Internet.',
          );
        case 'permission-denied':
          return const _SyncFailure(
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
          return const _SyncFailure(
            FirebaseSyncState.authError,
            'Phiên đăng nhập Firebase không còn hợp lệ. Hãy đăng nhập lại bằng '
            'Google.',
          );
        case 'resource-exhausted':
        case 'quota-exceeded':
        case 'too-many-requests':
          return const _SyncFailure(
            FirebaseSyncState.quotaExceeded,
            'Đã vượt hạn mức Firebase. Dữ liệu trên máy vẫn dùng bình thường; '
            'đồng bộ sẽ thử lại sau.',
          );
        default:
          return _SyncFailure(FirebaseSyncState.error, 'Lỗi Firebase: $code.');
      }
    }
    return _SyncFailure(FirebaseSyncState.error, 'Lỗi đồng bộ: $error');
  }

  String? _errorCode(Object error) {
    try {
      final dynamic dynamicError = error;
      final Object? code = dynamicError.code;
      return code is String ? code : null;
    } catch (_) {
      return null;
    }
  }

  int _nowMillis() => _clock().millisecondsSinceEpoch;

  bool _bytesEqual(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (var index = 0; index < a.length; index++) {
      if (a[index] != b[index]) return false;
    }
    return true;
  }

  List<int> _randomBytes(int length) =>
      List<int>.generate(length, (_) => _random.nextInt(256));

  String _randomHex(int byteLength) => _randomBytes(
        byteLength,
      ).map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
}

class _DeviceIdentity {
  const _DeviceIdentity({
    required this.deviceId,
    required this.identityKeyPair,
    required this.exchangeKeyPair,
    required this.identityPublicKey,
    required this.exchangePublicKey,
    required this.vaultId,
    required this.vaultKeyBase64,
    required this.vaultKeyVersion,
  });

  final String deviceId;
  final SimpleKeyPair identityKeyPair;
  final SimpleKeyPair exchangeKeyPair;
  final SimplePublicKey identityPublicKey;
  final SimplePublicKey exchangePublicKey;
  final String vaultId;
  final String? vaultKeyBase64;
  final int? vaultKeyVersion;
}

class _VaultAccess {
  const _VaultAccess({
    required this.account,
    required this.identity,
    required this.vaultKey,
  });

  final FirebaseSyncAccount account;
  final _DeviceIdentity identity;
  final List<int> vaultKey;
}

class _PersistedState {
  const _PersistedState({required this.state, required this.message});

  final FirebaseSyncState state;
  final String? message;
}

class _PendingVaultRotation {
  const _PendingVaultRotation({
    required this.vaultId,
    required this.oldKey,
    required this.newKey,
    required this.oldVersion,
    required this.newVersion,
    required this.startedAt,
  });

  final String vaultId;
  final List<int> oldKey;
  final List<int> newKey;
  final int oldVersion;
  final int newVersion;
  final int startedAt;
}

class _SyncCheckpoint {
  const _SyncCheckpoint({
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
}

class _KnownVault {
  const _KnownVault({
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

class _SyncFailure implements Exception {
  const _SyncFailure(this.state, this.message);

  final FirebaseSyncState state;
  final String message;

  @override
  String toString() => message;
}
