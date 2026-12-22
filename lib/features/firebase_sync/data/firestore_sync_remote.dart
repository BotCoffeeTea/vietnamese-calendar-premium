import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/firebase_sync_models.dart';
import '../domain/firebase_sync_remote.dart';
import 'firebase_bootstrap.dart';
import 'firebase_client_config.dart';

/// Hiện thực [FirebaseSyncRemote] bằng Cloud Firestore.
///
/// Chỉ đọc/ghi bản mã và metadata; không ghi plaintext dữ liệu cá nhân.
class FirestoreSyncRemote implements FirebaseSyncRemote {
  FirestoreSyncRemote(this._config);

  final FirebaseClientConfig _config;

  Future<FirebaseFirestore> _db() async {
    final ready = await FirebaseBootstrap.ensureInitialized(_config);
    if (!ready) {
      throw const FirebaseSyncException(
        'Chưa cấu hình Firebase cho bản dựng này.',
      );
    }
    return FirebaseFirestore.instance;
  }

  DocumentReference<Map<String, dynamic>> _vaultRef(
    FirebaseFirestore db,
    String uid,
    String vaultId,
  ) {
    return db.collection('users').doc(uid).collection('vaults').doc(vaultId);
  }

  Map<String, Object?> _plain(Map<String, dynamic> raw) {
    final decoded = jsonDecode(jsonEncode(raw));
    if (decoded is Map) {
      return decoded.map((key, value) => MapEntry(key.toString(), value));
    }
    return <String, Object?>{};
  }

  @override
  Future<SyncVaultInfo?> readVault(String uid, String vaultId) async {
    final db = await _db();
    final snapshot = await _vaultRef(db, uid, vaultId).get();
    final data = snapshot.data();
    if (!snapshot.exists || data == null) return null;
    return SyncVaultInfo.fromMap(_plain(data));
  }

  @override
  Future<void> writeVault(
    String uid,
    String vaultId,
    SyncVaultInfo vault,
  ) async {
    final db = await _db();
    await _vaultRef(db, uid, vaultId).set(vault.toMap());
  }

  @override
  Future<SyncDeviceInfo?> readDevice(
    String uid,
    String vaultId,
    String deviceId,
  ) async {
    final db = await _db();
    final snapshot = await _vaultRef(db, uid, vaultId)
        .collection('devices')
        .doc(deviceId)
        .get();
    final data = snapshot.data();
    if (!snapshot.exists || data == null) return null;
    return SyncDeviceInfo.fromMap(_plain(data));
  }

  @override
  Future<void> writeDevice(
    String uid,
    String vaultId,
    SyncDeviceInfo device,
  ) async {
    final db = await _db();
    await _vaultRef(db, uid, vaultId)
        .collection('devices')
        .doc(device.deviceId)
        .set(device.toMap(), SetOptions(merge: true));
  }

  @override
  Future<List<SyncRemoteRecord>> readRecords(String uid, String vaultId) async {
    final db = await _db();
    final snapshot =
        await _vaultRef(db, uid, vaultId).collection('records').get();
    final records = <SyncRemoteRecord>[];
    for (final doc in snapshot.docs) {
      records.add(SyncRemoteRecord.fromMap(doc.id, _plain(doc.data())));
    }
    return records;
  }

  @override
  Future<SyncWriteOutcome> putRecord(
    String uid,
    String vaultId,
    SyncRemoteRecord record, {
    required int expectedRevision,
  }) async {
    final db = await _db();
    final ref = _vaultRef(db, uid, vaultId)
        .collection('records')
        .doc(record.recordId);
    return db.runTransaction<SyncWriteOutcome>((transaction) async {
      final snapshot = await transaction.get(ref);
      final data = snapshot.data();
      final existing = snapshot.exists && data != null
          ? SyncRemoteRecord.fromMap(record.recordId, _plain(data))
          : null;
      if (expectedRevision == 0) {
        if (existing != null) return SyncWriteOutcome.conflict(existing);
      } else if (existing == null || existing.revision != expectedRevision) {
        return SyncWriteOutcome.conflict(existing);
      }
      transaction.set(ref, record.toMap());
      return SyncWriteOutcome.written(record.revision);
    });
  }

  @override
  Future<void> writeSyncMetadata(
    String uid,
    String vaultId,
    String deviceId, {
    required int lastRevision,
  }) async {
    final db = await _db();
    await _vaultRef(db, uid, vaultId)
        .collection('syncMetadata')
        .doc(deviceId)
        .set(
      <String, Object?>{
        'lastRevision': lastRevision,
        'schemaVersion': firebaseSyncSchemaVersion,
        'updatedAt': DateTime.now().millisecondsSinceEpoch,
      },
      SetOptions(merge: true),
    );
  }
}
