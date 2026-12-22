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
/// AAD gắn bản mã với `vaultId`, `recordId`, `recordType` và `schemaVersion`
/// để không thể chuyển bản mã sang vị trí khác hoặc đổi loại bản ghi.
class SyncRecordCrypto {
  SyncRecordCrypto({
    required List<int> vaultKeyBytes,
    Random? random,
    String cryptoVersion = firebaseSyncCryptoVersion,
  })  : _vaultKey = SecretKey(vaultKeyBytes),
        _random = random ?? Random.secure(),
        _cryptoVersion = cryptoVersion;

  static const String aadPrefix = 'lichviet-firebase-record-v1';

  final SecretKey _vaultKey;
  final Random _random;
  final String _cryptoVersion;

  String get cryptoVersion => _cryptoVersion;

  List<int> _aad(
    String vaultId,
    String recordId,
    String recordType,
    int schemaVersion,
  ) {
    return utf8.encode(
      '$aadPrefix|$vaultId|$recordId|$recordType|$schemaVersion',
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
    final plain = utf8.encode(jsonEncode(record.toJson()));
    final nonceLength =
        version == firebaseSyncCryptoVersionXChaCha20
            ? _xchachaNonceLength
            : _gcmNonceLength;
    final nonce = List<int>.generate(
      nonceLength,
      (_) => _random.nextInt(256),
    );
    final aad = _aad(
      vaultId,
      record.recordId,
      record.recordType,
      firebaseSyncSchemaVersion,
    );
    final box = await _encrypt(plain, nonce, aad, version);
    final combined = <int>[
      ...box.cipherText,
      ...box.mac.bytes,
    ];
    return SyncRemoteRecord(
      recordId: record.recordId,
      recordType: record.recordType,
      revision: revision,
      updatedAt: updatedAt,
      deviceId: deviceId,
      deletedAt: record.fields['deleted_at'] as int?,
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
      throw SyncCryptoException(
        'Bản ghi mã hóa quá ngắn: ${record.recordId}.',
      );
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
          vaultId,
          record.recordId,
          record.recordType,
          record.schemaVersion,
        ),
        record.cryptoVersion,
      );
    } catch (_) {
      throw SyncCryptoException(
        'Không giải mã được bản ghi ${record.recordId}. Sai khóa hoặc bản mã '
        'đã bị sửa.',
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
    return plain;
  }

  Future<SecretBox> _encrypt(
    List<int> clear,
    List<int> nonce,
    List<int> aad,
    String version,
  ) {
    if (version == firebaseSyncCryptoVersionXChaCha20) {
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
    final box = SecretBox(
      cipherText,
      nonce: nonce,
      mac: Mac(macBytes),
    );
    if (version == firebaseSyncCryptoVersionXChaCha20) {
      return Xchacha20.poly1305Aead().decrypt(
        box,
        secretKey: _vaultKey,
        aad: aad,
      );
    }
    return AesGcm.with256bits().decrypt(
      box,
      secretKey: _vaultKey,
      aad: aad,
    );
  }
}

/// Bọc/giải bọc khóa vault bằng X25519 + HKDF-SHA-256 + AES-256-GCM.
class VaultKeyEnvelopeCodec {
  VaultKeyEnvelopeCodec({Random? random})
      : _random = random ?? Random.secure();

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
