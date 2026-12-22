import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart' as crypto;
import 'package:cryptography/cryptography.dart';

import 'firebase_sync_models.dart';
import 'record_crypto.dart';

const String firebaseRecoveryKeyAlgorithm =
    'hkdf-sha256-aes-256-gcm-recovery-v1';
const int firebaseRecoveryKeyRandomBytes = 20;
const int firebaseRecoveryKeyLength = 32;
const int firebaseLinkCodeRandomBytes = 7;
const int firebaseLinkCodeLength = 12;

/// Mã liên kết cũ (8 ký tự base32 = 40 bit) vẫn được chấp nhận nếu còn hạn.
const int firebaseLinkCodeLegacyRandomBytes = 5;
const int firebaseLinkCodeLegacyLength = 8;
const String _base32Alphabet = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';

String _encodeBase32(List<int> bytes) {
  final buffer = StringBuffer();
  var bits = 0;
  var value = 0;
  for (final byte in bytes) {
    value = (value << 8) | byte;
    bits += 8;
    while (bits >= 5) {
      bits -= 5;
      buffer.write(_base32Alphabet[(value >> bits) & 31]);
    }
  }
  if (bits > 0) {
    buffer.write(_base32Alphabet[(value << (5 - bits)) & 31]);
  }
  return buffer.toString();
}

List<int> _randomBytes(Random random, int length) {
  return List<int>.generate(length, (_) => random.nextInt(256));
}

/// Sinh khóa khôi phục 160-bit ngẫu nhiên từ CSPRNG (32 ký tự base32).
String generateFirebaseRecoveryKey(Random random) {
  return _encodeBase32(_randomBytes(random, firebaseRecoveryKeyRandomBytes));
}

/// Hiển thị khóa khôi phục thành từng nhóm 4 ký tự, ngăn cách bằng dấu `-`.
String formatFirebaseRecoveryKey(String code) {
  final groups = <String>[];
  for (var index = 0; index < code.length; index += 4) {
    groups.add(
      code.substring(index, index + 4 > code.length ? code.length : index + 4),
    );
  }
  return groups.join('-');
}

String normalizeFirebaseRecoveryKey(String code) {
  return code
      .toUpperCase()
      .replaceAll(RegExp(r'[^0-9A-Z]'), '')
      .replaceAll('O', '0')
      .replaceAll('I', '1')
      .replaceAll('L', '1');
}

/// Sinh mã liên kết một lần 12 ký tự base32 (56 bit) từ CSPRNG.
String generateFirebaseLinkCode(Random random) {
  return _encodeBase32(_randomBytes(random, firebaseLinkCodeRandomBytes));
}

String formatFirebaseLinkCode(String code) {
  final groups = <String>[];
  for (var index = 0; index < code.length; index += 4) {
    groups.add(
      code.substring(index, index + 4 > code.length ? code.length : index + 4),
    );
  }
  return groups.join('-');
}

String normalizeFirebaseLinkCode(String code) {
  return code
      .toUpperCase()
      .replaceAll(RegExp(r'[^0-9A-Z]'), '')
      .replaceAll('O', '0')
      .replaceAll('I', '1')
      .replaceAll('L', '1');
}

/// Băm mã liên kết cùng linkId để không lưu plaintext mã trên Firestore.
String hashFirebaseLinkCode(String linkId, String normalizedCode) {
  return crypto.sha256
      .convert(utf8.encode('lichviet-firebase-link-v1|$linkId|$normalizedCode'))
      .toString();
}

Object? _canonicalJsonValue(Object? value) {
  if (value is Map) {
    final entries = value.entries.toList()
      ..sort(
        (a, b) => a.key.toString().compareTo(b.key.toString()),
      );
    return <String, Object?>{
      for (final entry in entries)
        entry.key.toString(): _canonicalJsonValue(entry.value),
    };
  }
  if (value is List) return value.map(_canonicalJsonValue).toList();
  return value;
}

/// Băm envelope đã mã hóa để chữ ký xác nhận gắn với đúng envelope.
String hashFirebaseLinkEnvelope(Map<String, Object?> envelope) {
  final canonical = jsonEncode(_canonicalJsonValue(envelope));
  return crypto.sha256
      .convert(utf8.encode('lichviet-firebase-link-envelope-v1|$canonical'))
      .toString();
}

/// Nội dung challenge phiên bản cũ mà thiết bị cũ ký bằng khóa riêng Ed25519.
String firebaseLinkApprovalMessage({
  required String linkId,
  required String joinerDeviceId,
  required String joinerIdentityPublicKey,
  required String joinerExchangePublicKey,
  required String challenge,
}) {
  return 'lichviet-firebase-link-approve-v1|$linkId|$joinerDeviceId|'
      '$joinerIdentityPublicKey|$joinerExchangePublicKey|$challenge';
}

/// Nội dung challenge phiên bản v2: ràng buộc deviceId của hai thiết bị,
/// envelope, revision của liên kết và nonce xác nhận một lần để chống phát lại.
String firebaseLinkApprovalMessageV2({
  required String linkId,
  required int revision,
  required String approverDeviceId,
  required String joinerDeviceId,
  required String joinerIdentityPublicKey,
  required String joinerExchangePublicKey,
  required String challenge,
  required String envelopeHash,
  required String approvalNonce,
}) {
  return 'lichviet-firebase-link-approve-v2|$linkId|$revision|'
      '$approverDeviceId|$joinerDeviceId|$joinerIdentityPublicKey|'
      '$joinerExchangePublicKey|$challenge|$envelopeHash|$approvalNonce';
}

/// Bọc/giải bọc khóa vault bằng khóa khôi phục (HKDF-SHA-256 + AES-256-GCM).
///
/// Khóa khôi phục không được gửi lên Firestore; chỉ envelope đã mã hóa của
/// khóa vault nằm trong tài liệu vault.
class RecoveryKeyEnvelopeCodec {
  RecoveryKeyEnvelopeCodec({Random? random})
      : _random = random ?? Random.secure();

  final Random _random;

  Future<Map<String, Object?>> wrap({
    required List<int> vaultKeyBytes,
    required String recoveryKey,
  }) async {
    final normalized = normalizeFirebaseRecoveryKey(recoveryKey);
    if (normalized.length != firebaseRecoveryKeyLength) {
      throw const SyncCryptoException('Khóa khôi phục không hợp lệ.');
    }
    final wrappingKey = await _deriveWrappingKey(normalized);
    final nonce = List<int>.generate(12, (_) => _random.nextInt(256));
    final box = await AesGcm.with256bits().encrypt(
      vaultKeyBytes,
      secretKey: SecretKey(wrappingKey),
      nonce: nonce,
    );
    return <String, Object?>{
      'algorithm': firebaseRecoveryKeyAlgorithm,
      'nonce': base64.encode(box.nonce),
      'ciphertext': base64.encode(box.cipherText),
      'mac': base64.encode(box.mac.bytes),
    };
  }

  Future<List<int>> unwrap({
    required Map<String, Object?> envelope,
    required String recoveryKey,
  }) async {
    if (envelope['algorithm'] != firebaseRecoveryKeyAlgorithm) {
      throw const SyncCryptoException(
        'Thuật toán bọc khóa khôi phục không được hỗ trợ.',
      );
    }
    final normalized = normalizeFirebaseRecoveryKey(recoveryKey);
    if (normalized.length != firebaseRecoveryKeyLength) {
      throw const SyncCryptoException('Khóa khôi phục không hợp lệ.');
    }
    final nonce = envelope['nonce'];
    final ciphertext = envelope['ciphertext'];
    final mac = envelope['mac'];
    if (nonce is! String || ciphertext is! String || mac is! String) {
      throw const SyncCryptoException(
        'Envelope khóa khôi phục trên Firestore không hợp lệ.',
      );
    }
    final wrappingKey = await _deriveWrappingKey(normalized);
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
        'Không giải bọc được khóa vault bằng khóa khôi phục. Sai khóa hoặc '
        'envelope đã bị sửa.',
      );
    }
  }

  Future<List<int>> _deriveWrappingKey(String normalizedCode) async {
    final hkdf = Hkdf(hmac: Hmac.sha256(), outputLength: 32);
    final key = await hkdf.deriveKey(
      secretKey: SecretKey(utf8.encode(normalizedCode)),
      info: utf8.encode('lichviet-firebase-recovery-v1'),
    );
    return key.extractBytes();
  }
}
