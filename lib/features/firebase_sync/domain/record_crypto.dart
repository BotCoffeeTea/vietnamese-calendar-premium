import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';

import 'firebase_sync_models.dart';

class SyncCryptoException implements Exception {
  const SyncCryptoException(this.message);

  final String message;

  @override
  String toString() => message;
}

const int _gcmNonceLength = 12;
const int _xchachaNonceLength = 24;
const int _aeadMacLength = 16;

/// Mã hóa/giải mã từng bản ghi bằng khóa vault (AES-256-GCM hoặc
/// XChaCha20-Poly1305).
///
/// AAD ràng buộc bản mã với `vaultId`, `recordType`, `recordId`,
/// `schemaVersion`, `cryptoVersion`, `revision` và `deletedAt` (khi có) để không
/// thể chuyển bản mã sang vault/record khác, đổi loại, hạ/sửa revision hay sửa
/// `deletedAt`. Bản ghi `cryptoVersion` v1 cũ vẫn giải mã được bằng AAD v1.
class SyncRecordCrypto {
  SyncRecordCrypto({
    required List<int> vaultKeyBytes,
    Random? random,
    String cryptoVersion = firebaseSyncCryptoVersion,
  })  : _vaultKey = SecretKey(vaultKeyBytes),
        _random = random ?? Random.secure(),
        _cryptoVersion = cryptoVersion;

  static const String aadPrefix = 'lichviet-firebase-record-v1';
  static const String aadPrefixV2 = 'lichviet-firebase-record-v2';

  static bool isLegacyCryptoVersion(String version) =>
      version == firebaseSyncCryptoVersionAesGcmV1 ||
      version == firebaseSyncCryptoVersionXChaCha20V1;

  static bool isCurrentCryptoVersion(String version) =>
      version == firebaseSyncCryptoVersionAesGcmV2 ||
      version == firebaseSyncCryptoVersionXChaCha20V2;

  static bool _isXChaCha20(String version) =>
      version == firebaseSyncCryptoVersionXChaCha20V1 ||
      version == firebaseSyncCryptoVersionXChaCha20V2;

  final SecretKey _vaultKey;
  final Random _random;
  final String _cryptoVersion;

  String get cryptoVersion => _cryptoVersion;

  List<int> _aad({
    required String vaultId,
    required String recordId,
    required String recordType,
    required int schemaVersion,
    required String cryptoVersion,
    required int revision,
    required int? deletedAt,
  }) {
    if (isLegacyCryptoVersion(cryptoVersion)) {
      return utf8.encode(
        '$aadPrefix|$vaultId|$recordId|$recordType|$schemaVersion',
      );
    }
    return utf8.encode(
      '$aadPrefixV2|$vaultId|$recordType|$recordId|$schemaVersion|'
      '$cryptoVersion|$revision|${deletedAt ?? ''}',
    );
  }

  static int? _deletedAtFromFields(
    Map<String, Object?> fields,
    String recordId,
  ) {
    final raw = fields['deleted_at'];
    if (raw == null) return null;
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    throw SyncCryptoException(
      'Trường deleted_at của bản ghi không hợp lệ: $recordId.',
    );
  }

  Future<SyncRemoteRecord> encryptRecord({
    required String vaultId,
    required SyncPlainRecord record,
    required int revision,
    required int updatedAt,
    required String deviceId,
  }) async {
    final version = _cryptoVersion;
    if (!firebaseSyncSupportedCryptoVersions.contains(version)) {
      throw SyncCryptoException(
        'Phiên bản mã hóa bản ghi không được hỗ trợ: $version.',
      );
    }
    final deletedAt = _deletedAtFromFields(record.fields, record.recordId);
    final plain = utf8.encode(jsonEncode(record.toJson()));
    final nonceLength = _isXChaCha20(version)
        ? _xchachaNonceLength
        : _gcmNonceLength;
    final nonce = List<int>.generate(nonceLength, (_) => _random.nextInt(256));
    final aad = _aad(
      vaultId: vaultId,
      recordId: record.recordId,
      recordType: record.recordType,
      schemaVersion: firebaseSyncSchemaVersion,
      cryptoVersion: version,
      revision: revision,
      deletedAt: deletedAt,
    );
    final box = await _encrypt(plain, nonce, aad, version);
    final combined = <int>[...box.cipherText, ...box.mac.bytes];
    return SyncRemoteRecord(
      recordId: record.recordId,
      recordType: record.recordType,
      revision: revision,
      updatedAt: updatedAt,
      deviceId: deviceId,
      deletedAt: deletedAt,
      schemaVersion: firebaseSyncSchemaVersion,
      cryptoVersion: version,
      ciphertext: base64.encode(combined),
      nonce: base64.encode(box.nonce),
    );
  }

  Future<SyncPlainRecord> decryptRecord({
    required String vaultId,
    required SyncRemoteRecord record,
  }) async {
    if (record.schemaVersion != firebaseSyncSchemaVersion) {
      throw SyncCryptoException(
        'Phiên bản schema bản ghi không hỗ trợ: ${record.schemaVersion}.',
      );
    }
    if (!firebaseSyncSupportedCryptoVersions.contains(record.cryptoVersion)) {
      throw SyncCryptoException(
        'Phiên bản mã hóa bản ghi không hỗ trợ: ${record.cryptoVersion}.',
      );
    }
    List<int> combined;
    List<int> nonce;
    try {
      combined = base64.decode(record.ciphertext);
      nonce = base64.decode(record.nonce);
    } catch (_) {
      throw SyncCryptoException(
        'Bản ghi mã hóa không đúng định dạng: ${record.recordId}.',
      );
    }
    if (combined.length <= _aeadMacLength) {
      throw SyncCryptoException('Bản ghi mã hóa quá ngắn: ${record.recordId}.');
    }
    final cipherBytes = combined.sublist(0, combined.length - _aeadMacLength);
    final macBytes = combined.sublist(combined.length - _aeadMacLength);
    List<int> clear;
    try {
      clear = await _decrypt(
        cipherBytes,
        nonce,
        macBytes,
        _aad(
          vaultId: vaultId,
          recordId: record.recordId,
          recordType: record.recordType,
          schemaVersion: record.schemaVersion,
          cryptoVersion: record.cryptoVersion,
          revision: record.revision,
          deletedAt: record.deletedAt,
        ),
        record.cryptoVersion,
      );
    } catch (_) {
      throw SyncCryptoException(
        'Không giải mã hoặc xác minh toàn vẹn được bản ghi '
        '${record.recordId}. Sai khóa hoặc bản mã/metadata (vault, loại, '
        'record, schema, revision, deletedAt) đã bị sửa.',
      );
    }

    SyncPlainRecord? plain;
    try {
      plain = SyncPlainRecord.fromJson(jsonDecode(utf8.decode(clear)));
    } catch (_) {
      plain = null;
    }
    if (plain == null) {
      throw SyncCryptoException(
        'Bản ghi giải mã không hợp lệ: ${record.recordId}.',
      );
    }
    if (plain.recordId != record.recordId ||
        plain.recordType != record.recordType) {
      throw SyncCryptoException(
        'Bản ghi mã hóa không khớp vị trí: ${record.recordId}.',
      );
    }
    final plainDeletedAt = _deletedAtFromFields(plain.fields, record.recordId);
    if (plainDeletedAt != record.deletedAt) {
      throw SyncCryptoException(
        'Bản ghi giải mã không khớp deletedAt trên Firestore: '
        '${record.recordId}.',
      );
    }
    return plain;
  }

  Future<SecretBox> _encrypt(
    List<int> clear,
    List<int> nonce,
    List<int> aad,
    String version,
  ) {
    if (_isXChaCha20(version)) {
      return Xchacha20.poly1305Aead().encrypt(
        clear,
        secretKey: _vaultKey,
        nonce: nonce,
        aad: aad,
      );
    }
    return AesGcm.with256bits().encrypt(
      clear,
      secretKey: _vaultKey,
      nonce: nonce,
      aad: aad,
    );
  }

  Future<List<int>> _decrypt(
    List<int> cipherText,
    List<int> nonce,
    List<int> macBytes,
    List<int> aad,
    String version,
  ) {
    final box = SecretBox(cipherText, nonce: nonce, mac: Mac(macBytes));
    if (_isXChaCha20(version)) {
      return Xchacha20.poly1305Aead().decrypt(
        box,
        secretKey: _vaultKey,
        aad: aad,
      );
    }
    return AesGcm.with256bits().decrypt(box, secretKey: _vaultKey, aad: aad);
  }
}

/// Bọc/giải bọc khóa vault bằng X25519 + HKDF-SHA-256 + AES-256-GCM.
class VaultKeyEnvelopeCodec {
  VaultKeyEnvelopeCodec({Random? random}) : _random = random ?? Random.secure();

  final Random _random;

  Future<Map<String, Object?>> wrap({
    required List<int> vaultKeyBytes,
    required SimpleKeyPair ownExchangeKeyPair,
    required SimplePublicKey otherExchangePublicKey,
    required String info,
  }) async {
    final shared = await X25519().sharedSecretKey(
      keyPair: ownExchangeKeyPair,
      remotePublicKey: otherExchangePublicKey,
    );
    final wrappingKey = await _deriveWrappingKey(shared, info);
    final nonce = List<int>.generate(
      _gcmNonceLength,
      (_) => _random.nextInt(256),
    );
    final box = await AesGcm.with256bits().encrypt(
      vaultKeyBytes,
      secretKey: SecretKey(wrappingKey),
      nonce: nonce,
    );
    return <String, Object?>{
      'algorithm': firebaseVaultKeyAlgorithm,
      'nonce': base64.encode(box.nonce),
      'ciphertext': base64.encode(box.cipherText),
      'mac': base64.encode(box.mac.bytes),
    };
  }

  Future<List<int>> unwrap({
    required Map<String, Object?> envelope,
    required SimpleKeyPair ownExchangeKeyPair,
    required SimplePublicKey otherExchangePublicKey,
    required String info,
  }) async {
    if (envelope['algorithm'] != firebaseVaultKeyAlgorithm) {
      throw const SyncCryptoException(
        'Thuật toán bọc khóa vault trên Firestore không được hỗ trợ.',
      );
    }
    final nonce = envelope['nonce'];
    final ciphertext = envelope['ciphertext'];
    final mac = envelope['mac'];
    if (nonce is! String || ciphertext is! String || mac is! String) {
      throw const SyncCryptoException(
        'Envelope khóa vault trên Firestore không hợp lệ.',
      );
    }
    final shared = await X25519().sharedSecretKey(
      keyPair: ownExchangeKeyPair,
      remotePublicKey: otherExchangePublicKey,
    );
    final wrappingKey = await _deriveWrappingKey(shared, info);
    try {
      return await AesGcm.with256bits().decrypt(
        SecretBox(
          base64.decode(ciphertext),
          nonce: base64.decode(nonce),
          mac: Mac(base64.decode(mac)),
        ),
        secretKey: SecretKey(wrappingKey),
      );
    } catch (_) {
      throw const SyncCryptoException(
        'Không giải bọc được khóa vault từ Firestore. Sai khóa thiết bị hoặc '
        'envelope đã bị sửa.',
      );
    }
  }

  Future<List<int>> _deriveWrappingKey(SecretKey shared, String info) async {
    final bytes = await shared.extractBytes();
    final hkdf = Hkdf(hmac: Hmac.sha256(), outputLength: 32);
    final key = await hkdf.deriveKey(
      secretKey: SecretKey(bytes),
      info: utf8.encode(info),
    );
    return key.extractBytes();
  }
}
