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
  })  : _storage = storage,
        _auth = auth,
        _remote = remote,
        _config = config,
        _local = FirebaseSyncLocalStore(database, settingsStore),
        _random = random ?? Random.secure();

  // Cùng khóa Secure Storage với SyncService Cloudflare để giữ nguyên vault và
  // thiết bị khi chuyển sang Firebase.
  static const String _deviceIdKey = 'sync_device_id';
  static const String _identitySeedKey = 'sync_identity_seed';
  static const String _exchangeSeedKey = 'sync_exchange_seed';
  static const String _vaultIdKey = 'sync_vault_id';
  static const String _vaultKeyKey = 'sync_vault_key';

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

  bool _running = false;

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
        return _statusFor(null);
      }
      await _persistState(FirebaseSyncState.connecting, null);
      final identity = await _ensureIdentity();
      final vaultKey = await _resolveVaultKey(identity, account);
      final recordCrypto = SyncRecordCrypto(
        vaultKeyBytes: vaultKey,
        random: _random,
      );
      await _persistState(FirebaseSyncState.syncing, null);
      await _runSync(
        account: account,
        identity: identity,
        crypto: recordCrypto,
      );
      await _local.writeMeta(_lastSyncMetaKey, '${_nowMillis()}');
      await _persistState(FirebaseSyncState.synced, null);
      return _statusFor(account);
    } catch (error) {
      final failure = _translateError(error);
      await _persistState(failure.state, failure.message);
      return _statusFor(await _safeAccount());
    } finally {
      _running = false;
    }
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

  Future<List<SyncHistoryEntry>> historyFor(String recordId) =>
      _local.historyFor(recordId);

  Future<List<SyncHistoryEntry>> recentHistory({int limit = 40}) =>
      _local.recentHistory(limit: limit);

  Future<List<SyncConflictEntry>> conflicts({int limit = 40}) =>
      _local.conflicts(limit: limit);

  Future<DateTime?> lastLegacyImportAt() async {
    final raw = await _local.readMeta(_legacyImportedMetaKey);
    final millis = int.tryParse(raw ?? '');
    if (millis == null) return null;
    return DateTime.fromMillisecondsSinceEpoch(millis);
  }

  /// Xóa trạng thái đồng bộ Firestore sau khi nhập vault Cloudflare cũ.
  Future<void> resetLocalSyncState() async {
    await _local.clearSyncRows();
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
    final pending = await _countPendingRecords();
    final conflicts = await _local.countConflicts();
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

  Future<int> _countPendingRecords() async {
    try {
      final localRecords = await _local.readLocalRecords();
      final rows = await _local.readSyncRows();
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
    final remoteRecords = await _remote.readRecords(account.uid, identity.vaultId);
    final remoteById = <String, SyncRemoteRecord>{};
    for (final record in remoteRecords) {
      remoteById[record.recordId] = record;
    }

    final localRecords = await _local.readLocalRecords();
    final rows = await _local.readSyncRows();
    final now = _nowMillis();
    _applyVanishedTombstones(localRecords: localRecords, rows: rows, now: now);

    final ids = <String>{
      ...localRecords.keys,
      ...rows.keys,
      ...remoteById.keys,
    }.toList()
      ..sort();

    for (final id in ids) {
      await _syncOne(
        recordId: id,
        account: account,
        identity: identity,
        crypto: crypto,
        local: localRecords[id],
        row: rows[id],
        remote: remoteById[id],
        now: now,
      );
    }

    var maxRevision = 0;
    for (final record in remoteRecords) {
      if (record.revision > maxRevision) maxRevision = record.revision;
    }
    for (final row in (await _local.readSyncRows()).values) {
      if (row.revision > maxRevision) maxRevision = row.revision;
    }
    await _remote.writeSyncMetadata(
      account.uid,
      identity.vaultId,
      identity.deviceId,
      lastRevision: maxRevision,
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
    final recordType = local?.recordType ?? row?.recordType ?? remote?.recordType;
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
      remoteFields = (await crypto.decryptRecord(
        vaultId: identity.vaultId,
        record: remote,
      ))
          .fields;
    }

    // 1. Firestore chưa có bản ghi này.
    if (remote == null || remoteFields == null) {
      if (localFields == null) {
        if (row != null) await _local.deleteSyncRow(recordId);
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
      final nextRevision =
          (rowRevision > activeRemote.revision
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
        FirebaseSyncRow(
          recordId: recordId,
          recordType: recordType,
          entityId: entityId,
          revision: revision,
          deviceId: identity.deviceId,
          schemaVersion: firebaseSyncSchemaVersion,
          cryptoVersion: firebaseSyncCryptoVersion,
          deletedAt: record.deletedAt,
          updatedAt: now,
          baseFields: fields,
        ),
      );
      await _local.addHistory(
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
    final identityKeyPair =
        await Ed25519().newKeyPairFromSeed(base64.decode(identitySeed));
    final exchangeKeyPair =
        await X25519().newKeyPairFromSeed(base64.decode(exchangeSeed));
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
    final vaultKeyBase64 = await _storage.read(key: _vaultKeyKey);
    return _DeviceIdentity(
      deviceId: deviceId,
      identityKeyPair: identityKeyPair,
      exchangeKeyPair: exchangeKeyPair,
      identityPublicKey: identityPublicKey,
      exchangePublicKey: exchangePublicKey,
      vaultId: vaultId,
      vaultKeyBase64:
          vaultKeyBase64 == null || vaultKeyBase64.isEmpty
              ? null
              : vaultKeyBase64,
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
      } else {
        vaultKey = base64.decode(stored);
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
      return vaultKey;
    }

    final stored = identity.vaultKeyBase64;
    if (stored == null) {
      throw const _SyncFailure(
        FirebaseSyncState.cryptoError,
        'Vault đã có trên Firestore nhưng thiết bị này chưa có khóa vault. Cần '
        'khóa khôi phục hoặc thiết bị đã liên kết để mở khóa trước khi đồng bộ.',
      );
    }
    final vaultKey = base64.decode(stored);
    if (vaultKey.length != 32) {
      throw const _SyncFailure(
        FirebaseSyncState.cryptoError,
        'Khóa vault trên thiết bị không hợp lệ.',
      );
    }

    final device =
        await _remote.readDevice(account.uid, identity.vaultId, identity.deviceId);
    if (device != null && device.revokedAt != null) {
      throw const _SyncFailure(
        FirebaseSyncState.permissionError,
        'Thiết bị này đã bị thu hồi. Cần xác minh lại thiết bị trước khi đồng bộ.',
      );
    }
    if (device == null) {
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
      return vaultKey;
    }

    final envelope = device.keyEnvelope;
    final wrappedBy = device.keyEnvelopeWrappedBy;
    if (envelope != null && (wrappedBy == null || wrappedBy == identity.deviceId)) {
      final codec = VaultKeyEnvelopeCodec(random: _random);
      final unwrapped = await codec.unwrap(
        envelope: envelope,
        ownExchangeKeyPair: identity.exchangeKeyPair,
        otherExchangePublicKey: identity.exchangePublicKey,
        info: _envelopeInfo(identity.vaultId, identity.deviceId),
      );
      if (!_bytesEqual(unwrapped, vaultKey)) {
        throw const _SyncFailure(
          FirebaseSyncState.cryptoError,
          'Khóa vault trên thiết bị không khớp với khóa đã bọc trên Firestore.',
        );
      }
    }
    await _remote.writeDevice(
      account.uid,
      identity.vaultId,
      _deviceInfo(
        identity,
        createdAt: device.createdAt,
        keyEnvelope: envelope,
        keyEnvelopeWrappedBy: device.keyEnvelopeWrappedBy,
      ),
    );
    return vaultKey;
  }

  Future<Map<String, Object?>> _wrapVaultKey(
    _DeviceIdentity identity,
    List<int> vaultKey,
  ) {
    final codec = VaultKeyEnvelopeCodec(random: _random);
    return codec.wrap(
      vaultKeyBytes: vaultKey,
      ownExchangeKeyPair: identity.exchangeKeyPair,
      otherExchangePublicKey: identity.exchangePublicKey,
      info: _envelopeInfo(identity.vaultId, identity.deviceId),
    );
  }

  String _envelopeInfo(String vaultId, String deviceId) =>
      '$_envelopeInfoPrefix|$vaultId|$deviceId';

  SyncDeviceInfo _deviceInfo(
    _DeviceIdentity identity, {
    required int createdAt,
    Map<String, Object?>? keyEnvelope,
    String? keyEnvelopeWrappedBy,
  }) {
    final deviceId = identity.deviceId;
    return SyncDeviceInfo(
      deviceId: deviceId,
      deviceName: 'Thiết bị ${deviceId.substring(0, 6)}',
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
          return _SyncFailure(
            FirebaseSyncState.error,
            'Lỗi Firebase: $code.',
          );
      }
    }
    return _SyncFailure(
      FirebaseSyncState.error,
      'Lỗi đồng bộ: $error',
    );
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

  int _nowMillis() => DateTime.now().millisecondsSinceEpoch;

  bool _bytesEqual(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (var index = 0; index < a.length; index++) {
      if (a[index] != b[index]) return false;
    }
    return true;
  }

  List<int> _randomBytes(int length) =>
      List<int>.generate(length, (_) => _random.nextInt(256));

  String _randomHex(int byteLength) => _randomBytes(byteLength)
      .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
      .join();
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
  });

  final String deviceId;
  final SimpleKeyPair identityKeyPair;
  final SimpleKeyPair exchangeKeyPair;
  final SimplePublicKey identityPublicKey;
  final SimplePublicKey exchangePublicKey;
  final String vaultId;
  final String? vaultKeyBase64;
}

class _PersistedState {
  const _PersistedState({required this.state, required this.message});

  final FirebaseSyncState state;
  final String? message;
}

class _SyncFailure implements Exception {
  const _SyncFailure(this.state, this.message);

  final FirebaseSyncState state;
  final String message;

  @override
  String toString() => message;
}
