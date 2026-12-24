/// Mô hình dữ liệu cho đồng bộ Firebase (Auth + Firestore E2EE).
///
/// Firestore chỉ nhận bản mã; plaintext chỉ tồn tại trên thiết bị.
library;

import 'dart:convert';

import 'package:crypto/crypto.dart' as crypto;

const int firebaseSyncSchemaVersion = 1;
const String firebaseSyncCryptoVersionAesGcmV1 = 'aes-256-gcm-v1';
const String firebaseSyncCryptoVersionXChaCha20V1 = 'xchacha20-poly1305-v1';
const String firebaseSyncCryptoVersionAesGcmV2 = 'aes-256-gcm-v2';
const String firebaseSyncCryptoVersionXChaCha20V2 = 'xchacha20-poly1305-v2';

/// Phiên bản mã hóa mặc định khi mã hóa bản ghi mới (AAD v2 ràng buộc metadata).
const String firebaseSyncCryptoVersionAesGcm =
    firebaseSyncCryptoVersionAesGcmV2;
const String firebaseSyncCryptoVersionXChaCha20 =
    firebaseSyncCryptoVersionXChaCha20V2;
const String firebaseSyncCryptoVersion = firebaseSyncCryptoVersionAesGcm;
const List<String> firebaseSyncSupportedCryptoVersions = <String>[
  firebaseSyncCryptoVersionAesGcmV2,
  firebaseSyncCryptoVersionXChaCha20V2,
  firebaseSyncCryptoVersionAesGcmV1,
  firebaseSyncCryptoVersionXChaCha20V1,
];
const String firebaseVaultKeyAlgorithm = 'x25519-hkdf-sha256-aes-256-gcm-v1';

/// UUID ổn định cho một record, suy ra từ record ID (không dùng UID/Gmail).
///
/// Record ID vẫn là khóa tài liệu Firestore để tương thích; UUID này là định
/// danh UUID phiên bản 5 theo RFC 4122 cho mọi loại record.
String syncRecordUuid(String recordId) {
  final digest = crypto.sha256
      .convert(utf8.encode('lichviet-firebase-record-uuid-v1|$recordId'))
      .bytes;
  final bytes = List<int>.from(digest.sublist(0, 16));
  bytes[6] = (bytes[6] & 0x0f) | 0x50;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final hex =
      bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-'
      '${hex.substring(20)}';
}

class SyncRecordTypes {
  SyncRecordTypes._();

  static const String event = 'event';
  static const String reminder = 'reminder';
  static const String note = 'note';
  static const String favorite = 'favorite';
  static const String history = 'history';
  static const String prayer = 'prayer';
  static const String settings = 'settings';

  static const String settingsEntityId = 'app';
  static const String settingsRecordId = 'settings_app';

  static const List<String> all = <String>[
    event,
    reminder,
    note,
    favorite,
    history,
    prayer,
    settings,
  ];

  static bool isKnown(String type) => all.contains(type);

  static String recordIdFor(String type, String entityId) =>
      '${type}_$entityId';

  static String entityIdFromRecordId(String recordId, String type) {
    final prefix = '${type}_';
    if (recordId.startsWith(prefix)) {
      return recordId.substring(prefix.length);
    }
    return recordId;
  }
}

/// Lỗi nghiệp vụ hiển thị được cho người dùng.
class FirebaseSyncException implements Exception {
  const FirebaseSyncException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Lỗi cấu trúc dữ liệu Firestore (thiếu trường bắt buộc, sai kiểu).
class FirebaseSyncFormatException implements Exception {
  const FirebaseSyncFormatException(this.message);

  final String message;

  @override
  String toString() => message;
}

class FirebaseSyncAccount {
  const FirebaseSyncAccount({required this.uid, this.email, this.displayName});

  final String uid;
  final String? email;
  final String? displayName;
}

/// Bản ghi đã giải mã (plaintext) — đơn vị mã hóa trước khi ghi Firestore.
class SyncPlainRecord {
  const SyncPlainRecord({
    required this.recordId,
    required this.recordType,
    required this.entityId,
    required this.fields,
  });

  final String recordId;
  final String recordType;
  final String entityId;
  final Map<String, Object?> fields;

  /// UUID phiên bản 5 ổn định của record (suy ra từ [recordId]).
  String get uuid => syncRecordUuid(recordId);

  Map<String, Object?> toJson() => <String, Object?>{
        'uuid': uuid,
        'recordId': recordId,
        'recordType': recordType,
        'entityId': entityId,
        'fields': fields,
      };

  static SyncPlainRecord? fromJson(Object? raw) {
    if (raw is! Map<Object?, Object?>) return null;
    final recordId = raw['recordId'];
    final recordType = raw['recordType'];
    final entityId = raw['entityId'];
    final fields = raw['fields'];
    if (recordId is! String ||
        recordType is! String ||
        entityId is! String ||
        fields is! Map<Object?, Object?>) {
      return null;
    }
    return SyncPlainRecord(
      recordId: recordId,
      recordType: recordType,
      entityId: entityId,
      fields: _stringKeyed(fields),
    );
  }

  SyncPlainRecord withFields(Map<String, Object?> next) => SyncPlainRecord(
        recordId: recordId,
        recordType: recordType,
        entityId: entityId,
        fields: next,
      );
}

/// Bản ghi đã mã hóa được lưu trên Firestore.
class SyncRemoteRecord {
  SyncRemoteRecord({
    required this.recordId,
    required this.recordType,
    required this.revision,
    required this.updatedAt,
    required this.deviceId,
    required this.deletedAt,
    required this.schemaVersion,
    required this.cryptoVersion,
    required this.ciphertext,
    required this.nonce,
    String? uuid,
  }) : uuid = uuid ?? syncRecordUuid(recordId);

  final String recordId;
  final String recordType;
  final int revision;
  final int updatedAt;
  final String deviceId;
  final int? deletedAt;
  final int schemaVersion;
  final String cryptoVersion;

  /// UUID phiên bản 5 ổn định của record.
  final String uuid;

  /// Base64 của `cipherText || mac` (AEAD, MAC 16 byte ở cuối).
  final String ciphertext;
  final String nonce;

  int get tombstone => deletedAt == null ? 0 : 1;

  Map<String, Object?> toMap() => <String, Object?>{
        'uuid': uuid,
        'schemaVersion': schemaVersion,
        'recordType': recordType,
        'revision': revision,
        'updatedAt': updatedAt,
        'deviceId': deviceId,
        'deletedAt': deletedAt,
        'tombstone': tombstone,
        'cryptoVersion': cryptoVersion,
        'ciphertext': ciphertext,
        'nonce': nonce,
      };

  factory SyncRemoteRecord.fromMap(String recordId, Map<String, Object?> map) {
    final recordType = map['recordType'];
    final revision = map['revision'];
    final updatedAt = map['updatedAt'];
    final deviceId = map['deviceId'];
    final schemaVersion = map['schemaVersion'];
    final cryptoVersion = map['cryptoVersion'];
    final ciphertext = map['ciphertext'];
    final nonce = map['nonce'];
    if (recordType is! String ||
        revision is! num ||
        updatedAt is! num ||
        deviceId is! String ||
        schemaVersion is! num ||
        cryptoVersion is! String ||
        ciphertext is! String ||
        nonce is! String) {
      throw FirebaseSyncFormatException(
        'Bản ghi Firestore thiếu trường bắt buộc: $recordId.',
      );
    }
    final deletedAtRaw = map['deletedAt'];
    if (deletedAtRaw != null && deletedAtRaw is! num) {
      throw FirebaseSyncFormatException(
        'Bản ghi Firestore có deletedAt không hợp lệ: $recordId.',
      );
    }
    final uuidRaw = map['uuid'];
    return SyncRemoteRecord(
      recordId: recordId,
      recordType: recordType,
      revision: revision.toInt(),
      updatedAt: updatedAt.toInt(),
      deviceId: deviceId,
      deletedAt: (deletedAtRaw as num?)?.toInt(),
      schemaVersion: schemaVersion.toInt(),
      cryptoVersion: cryptoVersion,
      ciphertext: ciphertext,
      nonce: nonce,
      uuid: uuidRaw is String && uuidRaw.isNotEmpty ? uuidRaw : null,
    );
  }
}

/// Envelope khóa vault trên Firestore (`encryptedKeyEnvelope`).
class SyncVaultInfo {
  const SyncVaultInfo({
    required this.schemaVersion,
    required this.cryptoVersion,
    required this.keyEnvelope,
    required this.keyEnvelopeVersion,
    required this.createdAt,
    required this.updatedAt,
    required this.createdByDeviceId,
    this.name = '',
    this.recoveryKeyEnvelope,
    this.recoveryKeyVersion,
    this.recoveryKeyUpdatedAt,
  });

  final int schemaVersion;
  final String cryptoVersion;
  final Map<String, Object?> keyEnvelope;
  final int keyEnvelopeVersion;
  final int createdAt;
  final int updatedAt;
  final String createdByDeviceId;

  /// Tên vault do người dùng đặt; rỗng với vault cũ chưa đặt tên.
  final String name;

  /// Envelope khóa vault được mã hóa bằng khóa khôi phục (không chứa plaintext).
  final Map<String, Object?>? recoveryKeyEnvelope;
  final int? recoveryKeyVersion;
  final int? recoveryKeyUpdatedAt;

  bool get hasRecoveryKey => recoveryKeyEnvelope != null;

  String get displayName {
    final trimmed = name.trim();
    return trimmed.isEmpty ? 'Vault chính' : trimmed;
  }

  Map<String, Object?> toMap() => <String, Object?>{
        'schemaVersion': schemaVersion,
        'cryptoVersion': cryptoVersion,
        'encryptedKeyEnvelope': keyEnvelope,
        'keyEnvelopeVersion': keyEnvelopeVersion,
        'createdAt': createdAt,
        'updatedAt': updatedAt,
        'createdByDeviceId': createdByDeviceId,
        if (name.trim().isNotEmpty) 'name': name.trim(),
        if (recoveryKeyEnvelope != null)
          'recoveryKeyEnvelope': recoveryKeyEnvelope,
        if (recoveryKeyVersion != null)
          'recoveryKeyVersion': recoveryKeyVersion,
        if (recoveryKeyUpdatedAt != null)
          'recoveryKeyUpdatedAt': recoveryKeyUpdatedAt,
      };

  factory SyncVaultInfo.fromMap(Map<String, Object?> map) {
    final schemaVersion = map['schemaVersion'];
    final cryptoVersion = map['cryptoVersion'];
    final envelope = map['encryptedKeyEnvelope'];
    final envelopeVersion = map['keyEnvelopeVersion'];
    final createdAt = map['createdAt'];
    final updatedAt = map['updatedAt'];
    final createdBy = map['createdByDeviceId'];
    if (schemaVersion is! num ||
        cryptoVersion is! String ||
        envelope is! Map<Object?, Object?> ||
        createdAt is! num ||
        updatedAt is! num) {
      throw const FirebaseSyncFormatException(
        'Tài liệu vault trên Firestore không hợp lệ.',
      );
    }
    final recoveryEnvelope = map['recoveryKeyEnvelope'];
    final nameRaw = map['name'];
    return SyncVaultInfo(
      schemaVersion: schemaVersion.toInt(),
      cryptoVersion: cryptoVersion,
      keyEnvelope: _stringKeyed(envelope),
      keyEnvelopeVersion: (envelopeVersion as num?)?.toInt() ?? 1,
      createdAt: createdAt.toInt(),
      updatedAt: updatedAt.toInt(),
      createdByDeviceId: createdBy is String ? createdBy : '',
      name: nameRaw is String ? nameRaw.trim() : '',
      recoveryKeyEnvelope: recoveryEnvelope is Map<Object?, Object?>
          ? _stringKeyed(recoveryEnvelope)
          : null,
      recoveryKeyVersion: (map['recoveryKeyVersion'] as num?)?.toInt(),
      recoveryKeyUpdatedAt: (map['recoveryKeyUpdatedAt'] as num?)?.toInt(),
    );
  }
}

/// Thông tin rút gọn của một vault để hiển thị trong danh sách vault.
class SyncVaultSummary {
  const SyncVaultSummary({
    required this.vaultId,
    required this.name,
    required this.deviceCount,
    required this.updatedAt,
    required this.isCurrent,
    required this.hasLocalKey,
    required this.keyEnvelopeVersion,
  });

  final String vaultId;
  final String name;
  final int deviceCount;
  final int updatedAt;
  final bool isCurrent;
  final bool hasLocalKey;
  final int keyEnvelopeVersion;

  String get displayName {
    final trimmed = name.trim();
    return trimmed.isEmpty ? 'Vault chính' : trimmed;
  }
}

class SyncDeviceInfo {
  const SyncDeviceInfo({
    required this.deviceId,
    required this.deviceName,
    required this.identityPublicKey,
    required this.exchangePublicKey,
    required this.createdAt,
    required this.lastSeenAt,
    required this.revokedAt,
    this.keyEnvelope,
    this.keyEnvelopeWrappedBy,
  });

  final String deviceId;
  final String deviceName;
  final String identityPublicKey;
  final String exchangePublicKey;
  final int createdAt;
  final int lastSeenAt;
  final int? revokedAt;
  final Map<String, Object?>? keyEnvelope;
  final String? keyEnvelopeWrappedBy;

  Map<String, Object?> toMap() {
    final result = <String, Object?>{
      'deviceId': deviceId,
      'deviceName': deviceName,
      'identityPublicKey': identityPublicKey,
      'exchangePublicKey': exchangePublicKey,
      'createdAt': createdAt,
      'lastSeenAt': lastSeenAt,
      'revokedAt': revokedAt,
    };
    final envelope = keyEnvelope;
    if (envelope != null) {
      result['encryptedKeyEnvelope'] = envelope;
      result['keyEnvelopeWrappedBy'] = keyEnvelopeWrappedBy ?? deviceId;
    }
    return result;
  }

  factory SyncDeviceInfo.fromMap(Map<String, Object?> map) {
    final deviceId = map['deviceId'];
    final deviceName = map['deviceName'];
    final identityKey = map['identityPublicKey'];
    final exchangeKey = map['exchangePublicKey'];
    final createdAt = map['createdAt'];
    final lastSeenAt = map['lastSeenAt'];
    if (deviceId is! String ||
        identityKey is! String ||
        exchangeKey is! String ||
        createdAt is! num) {
      throw const FirebaseSyncFormatException(
        'Tài liệu thiết bị trên Firestore không hợp lệ.',
      );
    }
    final envelopeRaw = map['encryptedKeyEnvelope'];
    final wrappedBy = map['keyEnvelopeWrappedBy'];
    return SyncDeviceInfo(
      deviceId: deviceId,
      deviceName: deviceName is String ? deviceName : '',
      identityPublicKey: identityKey,
      exchangePublicKey: exchangeKey,
      createdAt: createdAt.toInt(),
      lastSeenAt: (lastSeenAt as num?)?.toInt() ?? createdAt.toInt(),
      revokedAt: (map['revokedAt'] as num?)?.toInt(),
      keyEnvelope: envelopeRaw is Map<Object?, Object?>
          ? _stringKeyed(envelopeRaw)
          : null,
      keyEnvelopeWrappedBy: wrappedBy is String ? wrappedBy : null,
    );
  }
}

/// Yêu cầu liên kết thiết bị mới lưu trên Firestore (`links/{linkId}`).
///
/// Mã liên kết chỉ lưu dạng băm `codeHash`; plaintext mã chỉ hiển thị một lần
/// trên thiết bị cũ. Thiết bị mới ghi public key + challenge, thiết bị cũ ký
/// challenge bằng khóa riêng Ed25519 và bọc khóa vault cho thiết bị mới.
class SyncLinkInfo {
  const SyncLinkInfo({
    required this.linkId,
    required this.codeHash,
    required this.createdByDeviceId,
    required this.createdAt,
    required this.expiresAt,
    required this.attemptsLeft,
    this.revision = 0,
    this.usedAt,
    this.joinerDeviceId,
    this.joinerDeviceName,
    this.joinerIdentityPublicKey,
    this.joinerExchangePublicKey,
    this.challenge,
    this.approverDeviceId,
    this.signature,
    this.encryptedKeyEnvelope,
    this.approvedAt,
    this.approvalNonce,
  });

  final String linkId;
  final String codeHash;
  final String createdByDeviceId;
  final int createdAt;
  final int expiresAt;
  final int attemptsLeft;

  /// Revision của tài liệu liên kết, tăng 1 mỗi lần cập nhật (giao dịch).
  /// Bản ghi cũ chưa có trường này đọc là 0.
  final int revision;
  final int? usedAt;
  final String? joinerDeviceId;
  final String? joinerDeviceName;
  final String? joinerIdentityPublicKey;
  final String? joinerExchangePublicKey;
  final String? challenge;
  final String? approverDeviceId;
  final String? signature;
  final Map<String, Object?>? encryptedKeyEnvelope;
  final int? approvedAt;

  /// Nonce xác nhận một lần do thiết bị cũ sinh, gắn với chữ ký v2.
  final String? approvalNonce;

  SyncLinkInfo copyWith({
    int? attemptsLeft,
    int? revision,
    int? usedAt,
    String? joinerDeviceId,
    String? joinerDeviceName,
    String? joinerIdentityPublicKey,
    String? joinerExchangePublicKey,
    String? challenge,
    String? approverDeviceId,
    String? signature,
    Map<String, Object?>? encryptedKeyEnvelope,
    int? approvedAt,
    String? approvalNonce,
  }) {
    return SyncLinkInfo(
      linkId: linkId,
      codeHash: codeHash,
      createdByDeviceId: createdByDeviceId,
      createdAt: createdAt,
      expiresAt: expiresAt,
      attemptsLeft: attemptsLeft ?? this.attemptsLeft,
      revision: revision ?? this.revision,
      usedAt: usedAt ?? this.usedAt,
      joinerDeviceId: joinerDeviceId ?? this.joinerDeviceId,
      joinerDeviceName: joinerDeviceName ?? this.joinerDeviceName,
      joinerIdentityPublicKey:
          joinerIdentityPublicKey ?? this.joinerIdentityPublicKey,
      joinerExchangePublicKey:
          joinerExchangePublicKey ?? this.joinerExchangePublicKey,
      challenge: challenge ?? this.challenge,
      approverDeviceId: approverDeviceId ?? this.approverDeviceId,
      signature: signature ?? this.signature,
      encryptedKeyEnvelope: encryptedKeyEnvelope ?? this.encryptedKeyEnvelope,
      approvedAt: approvedAt ?? this.approvedAt,
      approvalNonce: approvalNonce ?? this.approvalNonce,
    );
  }

  Map<String, Object?> toMap() => <String, Object?>{
        'linkId': linkId,
        'codeHash': codeHash,
        'createdByDeviceId': createdByDeviceId,
        'createdAt': createdAt,
        'expiresAt': expiresAt,
        'attemptsLeft': attemptsLeft,
        'revision': revision,
        'usedAt': usedAt,
        'joinerDeviceId': joinerDeviceId,
        'joinerDeviceName': joinerDeviceName,
        'joinerIdentityPublicKey': joinerIdentityPublicKey,
        'joinerExchangePublicKey': joinerExchangePublicKey,
        'challenge': challenge,
        'approverDeviceId': approverDeviceId,
        'signature': signature,
        'encryptedKeyEnvelope': encryptedKeyEnvelope,
        'approvedAt': approvedAt,
        'approvalNonce': approvalNonce,
      };

  factory SyncLinkInfo.fromMap(String linkId, Map<String, Object?> map) {
    final codeHash = map['codeHash'];
    final createdByDeviceId = map['createdByDeviceId'];
    final createdAt = map['createdAt'];
    final expiresAt = map['expiresAt'];
    final attemptsLeft = map['attemptsLeft'];
    if (codeHash is! String ||
        createdByDeviceId is! String ||
        createdAt is! num ||
        expiresAt is! num ||
        attemptsLeft is! num) {
      throw FirebaseSyncFormatException(
        'Yêu cầu liên kết thiết bị không hợp lệ: $linkId.',
      );
    }
    final envelope = map['encryptedKeyEnvelope'];
    return SyncLinkInfo(
      linkId: linkId,
      codeHash: codeHash,
      createdByDeviceId: createdByDeviceId,
      createdAt: createdAt.toInt(),
      expiresAt: expiresAt.toInt(),
      attemptsLeft: attemptsLeft.toInt(),
      revision: (map['revision'] as num?)?.toInt() ?? 0,
      usedAt: (map['usedAt'] as num?)?.toInt(),
      joinerDeviceId: map['joinerDeviceId'] is String
          ? map['joinerDeviceId']! as String
          : null,
      joinerDeviceName: map['joinerDeviceName'] is String
          ? map['joinerDeviceName']! as String
          : null,
      joinerIdentityPublicKey: map['joinerIdentityPublicKey'] is String
          ? map['joinerIdentityPublicKey']! as String
          : null,
      joinerExchangePublicKey: map['joinerExchangePublicKey'] is String
          ? map['joinerExchangePublicKey']! as String
          : null,
      challenge:
          map['challenge'] is String ? map['challenge']! as String : null,
      approverDeviceId: map['approverDeviceId'] is String
          ? map['approverDeviceId']! as String
          : null,
      signature:
          map['signature'] is String ? map['signature']! as String : null,
      encryptedKeyEnvelope:
          envelope is Map<Object?, Object?> ? _stringKeyed(envelope) : null,
      approvedAt: (map['approvedAt'] as num?)?.toInt(),
      approvalNonce: map['approvalNonce'] is String
          ? map['approvalNonce']! as String
          : null,
    );
  }
}

/// Mã liên kết một lần trả về cho thiết bị cũ (plaintext chỉ hiện một lần).
class FirebaseLinkCode {
  const FirebaseLinkCode({
    required this.linkId,
    required this.code,
    required this.expiresAt,
    required this.attemptsLeft,
  });

  final String linkId;
  final String code;
  final int expiresAt;
  final int attemptsLeft;
}

/// Yêu cầu đang chờ thiết bị cũ xác nhận trên thiết bị mới.
class FirebaseLinkJoinRequest {
  const FirebaseLinkJoinRequest({
    required this.linkId,
    required this.vaultId,
    required this.expiresAt,
    required this.attemptsLeft,
    required this.challenge,
    required this.revision,
  });

  final String linkId;
  final String vaultId;
  final int expiresAt;
  final int attemptsLeft;

  /// Challenge một lần của thiết bị mới, kiểm tra lại khi hoàn tất.
  final String challenge;

  /// Revision liên kết tại lúc gửi yêu cầu, kiểm tra lại khi hoàn tất.
  final int revision;
}

/// Kết quả ghi một bản ghi lên Firestore.
class SyncWriteOutcome {
  const SyncWriteOutcome.written(this.revision)
      : written = true,
        conflict = null;

  const SyncWriteOutcome.conflict(this.conflict)
      : written = false,
        revision = 0;

  final bool written;
  final int revision;

  /// Bản ghi hiện tại trên Firestore khi xung đột (null nếu không còn).
  final SyncRemoteRecord? conflict;
}

enum FirebaseSyncState {
  notConfigured,
  notSignedIn,
  signedIn,
  connecting,
  syncing,
  synced,
  waitingForNetwork,
  authError,
  reauthRequired,
  permissionError,
  cryptoError,
  conflict,
  quotaExceeded,
  error,
}

extension FirebaseSyncStateLabels on FirebaseSyncState {
  String get label {
    switch (this) {
      case FirebaseSyncState.notConfigured:
        return 'Chưa cấu hình Firebase';
      case FirebaseSyncState.notSignedIn:
        return 'Chưa đăng nhập';
      case FirebaseSyncState.signedIn:
        return 'Đã đăng nhập, chưa đồng bộ';
      case FirebaseSyncState.connecting:
        return 'Đang kết nối…';
      case FirebaseSyncState.syncing:
        return 'Đang đồng bộ…';
      case FirebaseSyncState.synced:
        return 'Đã đồng bộ';
      case FirebaseSyncState.waitingForNetwork:
        return 'Chờ Internet';
      case FirebaseSyncState.authError:
        return 'Lỗi xác thực';
      case FirebaseSyncState.reauthRequired:
        return 'Cần xác thực lại để xóa tài khoản';
      case FirebaseSyncState.permissionError:
        return 'Lỗi quyền truy cập';
      case FirebaseSyncState.cryptoError:
        return 'Lỗi mã hóa/giải mã';
      case FirebaseSyncState.conflict:
        return 'Có xung đột dữ liệu';
      case FirebaseSyncState.quotaExceeded:
        return 'Vượt hạn mức Firebase';
      case FirebaseSyncState.error:
        return 'Lỗi đồng bộ';
    }
  }
}

/// Một lần đồng bộ hoặc lỗi đồng bộ đã được phân loại trong nhật ký local.
class SyncActivityEntry {
  const SyncActivityEntry({
    required this.timestamp,
    required this.state,
    this.message,
  });

  final int timestamp;
  final FirebaseSyncState state;
  final String? message;

  bool get isError =>
      state == FirebaseSyncState.authError ||
      state == FirebaseSyncState.permissionError ||
      state == FirebaseSyncState.cryptoError ||
      state == FirebaseSyncState.quotaExceeded ||
      state == FirebaseSyncState.error;

  bool get isWarning =>
      state == FirebaseSyncState.waitingForNetwork ||
      state == FirebaseSyncState.conflict ||
      state == FirebaseSyncState.notConfigured ||
      state == FirebaseSyncState.reauthRequired;

  bool get isSuccess => state == FirebaseSyncState.synced;

  String get category {
    switch (state) {
      case FirebaseSyncState.synced:
        return 'success';
      case FirebaseSyncState.waitingForNetwork:
        return 'network';
      case FirebaseSyncState.authError:
      case FirebaseSyncState.reauthRequired:
        return 'auth';
      case FirebaseSyncState.permissionError:
        return 'permission';
      case FirebaseSyncState.cryptoError:
        return 'crypto';
      case FirebaseSyncState.conflict:
        return 'conflict';
      case FirebaseSyncState.quotaExceeded:
        return 'quota';
      case FirebaseSyncState.notConfigured:
        return 'config';
      case FirebaseSyncState.notSignedIn:
      case FirebaseSyncState.signedIn:
      case FirebaseSyncState.connecting:
      case FirebaseSyncState.syncing:
        return 'info';
      case FirebaseSyncState.error:
        return 'other';
    }
  }

  String get categoryLabel {
    switch (category) {
      case 'success':
        return 'Thành công';
      case 'network':
        return 'Mạng';
      case 'auth':
        return 'Xác thực';
      case 'permission':
        return 'Quyền truy cập';
      case 'crypto':
        return 'Mã hóa';
      case 'conflict':
        return 'Xung đột';
      case 'quota':
        return 'Hạn mức';
      case 'config':
        return 'Cấu hình';
      case 'info':
        return 'Thông tin';
      default:
        return 'Khác';
    }
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'timestamp': timestamp,
        'state': state.name,
        if (message != null && message!.isNotEmpty) 'message': message,
      };

  static SyncActivityEntry? fromJson(Object? raw) {
    if (raw is! Map<Object?, Object?>) return null;
    final timestamp = raw['timestamp'];
    final stateName = raw['state'];
    if (timestamp is! num || stateName is! String) return null;
    FirebaseSyncState? state;
    for (final value in FirebaseSyncState.values) {
      if (value.name == stateName) {
        state = value;
        break;
      }
    }
    if (state == null) return null;
    final messageRaw = raw['message'];
    return SyncActivityEntry(
      timestamp: timestamp.toInt(),
      state: state,
      message:
          messageRaw is String && messageRaw.isNotEmpty ? messageRaw : null,
    );
  }
}

/// Lý do một bản ghi Firestore bị từ chối khi đọc/hợp nhất (chống phát lại).
class SyncRejectionReasons {
  SyncRejectionReasons._();

  static const String revisionRegression = 'revision_regression';
  static const String revisionReused = 'revision_reused';
  static const String revisionJump = 'revision_jump';
  static const String updatedAtRegressed = 'updated_at_regressed';
  static const String deletedAtInvalid = 'deleted_at_invalid';
  static const String tombstoneResurrected = 'tombstone_resurrected';
  static const String integrityFailed = 'integrity_failed';

  static String label(String reason) {
    switch (reason) {
      case revisionRegression:
        return 'Phát lại bản cũ: revision nhỏ hơn bản đã biết';
      case revisionReused:
        return 'Revision không tăng nhưng metadata/nội dung đã đổi';
      case revisionJump:
        return 'Revision nhảy bậc không hợp lệ';
      case updatedAtRegressed:
        return 'updatedAt lùi lại so với bản đã biết';
      case deletedAtInvalid:
        return 'deletedAt bị sửa trái quy tắc';
      case tombstoneResurrected:
        return 'Bản ghi đã xóa bị hồi sinh bằng bản cũ';
      case integrityFailed:
        return 'Không giải mã hoặc xác minh toàn vẹn được';
      default:
        return 'Bản ghi bị từ chối';
    }
  }
}

/// Bản ghi bị từ chối khi đọc/hợp nhất; chỉ chứa metadata, không có khóa hay
/// plaintext.
class SyncRejectedRecord {
  const SyncRejectedRecord({
    required this.recordId,
    required this.recordType,
    required this.reason,
    required this.remoteRevision,
    required this.remoteUpdatedAt,
    required this.detectedAt,
    this.remoteDeletedAt,
    this.knownRevision,
    this.knownUpdatedAt,
    this.knownDeletedAt,
  });

  final String recordId;
  final String recordType;
  final String reason;
  final int remoteRevision;
  final int remoteUpdatedAt;
  final int? remoteDeletedAt;
  final int? knownRevision;
  final int? knownUpdatedAt;
  final int? knownDeletedAt;
  final int detectedAt;

  String get reasonLabel => SyncRejectionReasons.label(reason);

  Map<String, Object?> toJson() => <String, Object?>{
        'recordId': recordId,
        'recordType': recordType,
        'reason': reason,
        'remoteRevision': remoteRevision,
        'remoteUpdatedAt': remoteUpdatedAt,
        'remoteDeletedAt': remoteDeletedAt,
        'knownRevision': knownRevision,
        'knownUpdatedAt': knownUpdatedAt,
        'knownDeletedAt': knownDeletedAt,
        'detectedAt': detectedAt,
      };

  static SyncRejectedRecord? fromJson(Object? raw) {
    if (raw is! Map<Object?, Object?>) return null;
    final recordId = raw['recordId'];
    final recordType = raw['recordType'];
    final reason = raw['reason'];
    final remoteRevision = raw['remoteRevision'];
    final remoteUpdatedAt = raw['remoteUpdatedAt'];
    final detectedAt = raw['detectedAt'];
    if (recordId is! String ||
        recordType is! String ||
        reason is! String ||
        remoteRevision is! num ||
        remoteUpdatedAt is! num ||
        detectedAt is! num) {
      return null;
    }
    int? optionalInt(Object? value) => value is num ? value.toInt() : null;
    return SyncRejectedRecord(
      recordId: recordId,
      recordType: recordType,
      reason: reason,
      remoteRevision: remoteRevision.toInt(),
      remoteUpdatedAt: remoteUpdatedAt.toInt(),
      remoteDeletedAt: optionalInt(raw['remoteDeletedAt']),
      knownRevision: optionalInt(raw['knownRevision']),
      knownUpdatedAt: optionalInt(raw['knownUpdatedAt']),
      knownDeletedAt: optionalInt(raw['knownDeletedAt']),
      detectedAt: detectedAt.toInt(),
    );
  }
}

/// Dữ liệu chẩn đoán đồng bộ đã tổng hợp, không chứa token hay khóa bí mật.
class FirebaseSyncDiagnostics {
  const FirebaseSyncDiagnostics({
    required this.status,
    required this.activity,
    required this.vaultCount,
    required this.deviceCount,
    required this.currentDeviceId,
    required this.currentDeviceName,
    required this.appCheckEnabled,
    required this.appCheckDebug,
    required this.generatedAt,
    this.rejections = const <SyncRejectedRecord>[],
  });

  final FirebaseSyncStatus status;
  final List<SyncActivityEntry> activity;
  final List<SyncRejectedRecord> rejections;
  final int vaultCount;
  final int deviceCount;
  final String? currentDeviceId;
  final String? currentDeviceName;
  final bool appCheckEnabled;
  final bool appCheckDebug;
  final int generatedAt;

  List<SyncActivityEntry> get recentErrors =>
      activity.where((entry) => entry.isError).take(5).toList(growable: false);

  String get appCheckLabel {
    if (!appCheckEnabled) return 'Đang tắt';
    if (appCheckDebug) return 'Đang bật (debug provider)';
    return 'Đang bật (Play Integrity/DeviceCheck)';
  }

  String get currentDeviceLabel {
    final name = currentDeviceName;
    if (name != null && name.trim().isNotEmpty) return name.trim();
    final id = currentDeviceId;
    if (id == null || id.isEmpty) return 'Chưa có';
    final short = id.length > 6 ? id.substring(0, 6) : id;
    return 'Thiết bị $short';
  }

  String toDiagnosticText() {
    final buffer = StringBuffer()
      ..writeln('Chẩn đoán đồng bộ Firebase - Lịch Việt Nam Premium')
      ..writeln('Tạo lúc: ${_formatDiagnosticDate(generatedAt)}')
      ..writeln('Trạng thái: ${status.label}')
      ..writeln('Cấu hình Firebase: ${status.configured ? 'có' : 'chưa'}')
      ..writeln('Đăng nhập: ${status.signedIn ? 'có' : 'chưa'}')
      ..writeln(
        'Đồng bộ gần nhất: ${status.lastSyncAt == null ? 'chưa đồng bộ' : _formatDiagnosticDate(status.lastSyncAt!.millisecondsSinceEpoch)}',
      )
      ..writeln('Bản ghi chờ đẩy: ${status.pendingRecords}')
      ..writeln('Xung đột đã ghi: ${status.conflictCount}')
      ..writeln('Số vault: $vaultCount')
      ..writeln('Thiết bị hiện tại: $currentDeviceLabel')
      ..writeln('Số thiết bị: $deviceCount')
      ..writeln('App Check: $appCheckLabel');
    final statusMessage = status.message;
    if (statusMessage != null && statusMessage.isNotEmpty) {
      buffer.writeln('Ghi chú trạng thái: $statusMessage');
    }
    buffer
      ..writeln('Không gồm mã App Check, khóa, token hay dữ liệu cá nhân.')
      ..writeln('Lịch sử đồng bộ gần đây:');
    if (activity.isEmpty) {
      buffer.writeln('- Chưa có lần đồng bộ nào.');
    } else {
      for (final entry in activity) {
        final message = entry.message;
        buffer.writeln(
          '- ${_formatDiagnosticDate(entry.timestamp)} | '
          '${entry.state.label} | ${entry.categoryLabel}'
          '${message == null || message.isEmpty ? '' : ' | $message'}',
        );
      }
    }
    buffer.writeln('Bản ghi Firestore bị từ chối (phát lại/sai metadata):');
    if (rejections.isEmpty) {
      buffer.writeln('- Chưa có bản ghi nào bị từ chối.');
    } else {
      for (final entry in rejections) {
        final known = entry.knownRevision == null
            ? 'chưa biết'
            : '${entry.knownRevision}';
        buffer.writeln(
          '- ${_formatDiagnosticDate(entry.detectedAt)} | '
          '${entry.recordId} | ${entry.recordType} | '
          '${entry.reasonLabel} | revision Firestore: '
          '${entry.remoteRevision} (đã biết: $known)',
        );
      }
    }
    return buffer.toString();
  }
}

String _formatDiagnosticDate(int millis) {
  final value = DateTime.fromMillisecondsSinceEpoch(millis);
  final hour = value.hour.toString().padLeft(2, '0');
  final minute = value.minute.toString().padLeft(2, '0');
  final day = value.day.toString().padLeft(2, '0');
  final month = value.month.toString().padLeft(2, '0');
  return '$hour:$minute $day/$month/${value.year}';
}

class FirebaseSyncStatus {
  const FirebaseSyncStatus({
    required this.state,
    this.message,
    required this.configured,
    this.uid,
    this.email,
    this.displayName,
    this.lastSyncAt,
    this.pendingRecords = 0,
    this.conflictCount = 0,
  });

  final FirebaseSyncState state;
  final String? message;
  final bool configured;
  final String? uid;
  final String? email;
  final String? displayName;
  final DateTime? lastSyncAt;
  final int pendingRecords;
  final int conflictCount;

  bool get isBusy =>
      state == FirebaseSyncState.connecting ||
      state == FirebaseSyncState.syncing;

  bool get signedIn => uid != null;

  String get label => state.label;
}

/// Dòng trạng thái đồng bộ địa phương của một bản ghi.
class FirebaseSyncRow {
  const FirebaseSyncRow({
    required this.recordId,
    required this.recordType,
    required this.entityId,
    required this.revision,
    required this.deviceId,
    required this.schemaVersion,
    required this.cryptoVersion,
    required this.deletedAt,
    required this.updatedAt,
    required this.baseFields,
  });

  final String recordId;
  final String recordType;
  final String entityId;
  final int revision;
  final String deviceId;
  final int schemaVersion;
  final String cryptoVersion;
  final int? deletedAt;
  final int updatedAt;

  /// Bản chụp plaintext của lần đồng bộ gần nhất (cơ sở hợp nhất ba chiều).
  final Map<String, Object?> baseFields;

  Map<String, Object?> toDbMap() => <String, Object?>{
        'record_id': recordId,
        'record_type': recordType,
        'entity_id': entityId,
        'revision': revision,
        'device_id': deviceId,
        'schema_version': schemaVersion,
        'crypto_version': cryptoVersion,
        'deleted_at': deletedAt,
        'updated_at': updatedAt,
        'base_json': encodeSyncFields(baseFields),
      };

  factory FirebaseSyncRow.fromDbMap(Map<String, Object?> row) {
    final base = decodeSyncFields(row['base_json'] as String?);
    return FirebaseSyncRow(
      recordId: row['record_id']! as String,
      recordType: row['record_type']! as String,
      entityId: row['entity_id']! as String,
      revision: (row['revision'] as num?)?.toInt() ?? 0,
      deviceId: (row['device_id'] ?? '') as String,
      schemaVersion: (row['schema_version'] as num?)?.toInt() ?? 1,
      cryptoVersion:
          (row['crypto_version'] ?? firebaseSyncCryptoVersion) as String,
      deletedAt: (row['deleted_at'] as num?)?.toInt(),
      updatedAt: (row['updated_at'] as num?)?.toInt() ?? 0,
      baseFields: base,
    );
  }
}

class SyncHistoryEntry {
  const SyncHistoryEntry({
    required this.id,
    required this.recordId,
    required this.recordType,
    required this.entityId,
    required this.revision,
    required this.deviceId,
    required this.source,
    required this.fields,
    required this.savedAt,
  });

  final String id;
  final String recordId;
  final String recordType;
  final String entityId;
  final int revision;
  final String deviceId;

  /// `local`, `remote` hoặc `merge`.
  final String source;
  final Map<String, Object?> fields;
  final int savedAt;

  Map<String, Object?> toDbMap() => <String, Object?>{
        'id': id,
        'record_id': recordId,
        'record_type': recordType,
        'entity_id': entityId,
        'revision': revision,
        'device_id': deviceId,
        'source': source,
        'fields_json': encodeSyncFields(fields),
        'saved_at': savedAt,
      };

  factory SyncHistoryEntry.fromDbMap(Map<String, Object?> row) {
    return SyncHistoryEntry(
      id: row['id']! as String,
      recordId: row['record_id']! as String,
      recordType: row['record_type']! as String,
      entityId: row['entity_id']! as String,
      revision: (row['revision'] as num?)?.toInt() ?? 0,
      deviceId: (row['device_id'] ?? '') as String,
      source: (row['source'] ?? '') as String,
      fields: decodeSyncFields(row['fields_json'] as String?),
      savedAt: (row['saved_at'] as num?)?.toInt() ?? 0,
    );
  }
}

class SyncConflictEntry {
  const SyncConflictEntry({
    required this.id,
    required this.recordId,
    required this.localFields,
    required this.localRevision,
    required this.remoteFields,
    required this.remoteRevision,
    required this.remoteDeviceId,
    required this.conflictingFields,
    required this.resolution,
    required this.createdAt,
  });

  final String id;
  final String recordId;
  final Map<String, Object?> localFields;
  final int localRevision;
  final Map<String, Object?> remoteFields;
  final int remoteRevision;
  final String remoteDeviceId;
  final List<String> conflictingFields;
  final String resolution;
  final int createdAt;
}

Map<String, Object?> _stringKeyed(Map<Object?, Object?> raw) {
  return raw.map((key, value) => MapEntry(key.toString(), value));
}

String encodeSyncFields(Map<String, Object?> fields) =>
    _encodeSyncValue(fields);

String _encodeSyncValue(Object? value) {
  if (value is Map) {
    final entries = value.entries
        .map(
          (entry) => '${_encodeSyncValue(entry.key.toString())}:'
              '${_encodeSyncValue(entry.value)}',
        )
        .toList()
      ..sort();
    return '{${entries.join(',')}}';
  }
  if (value is List) {
    return '[${value.map(_encodeSyncValue).join(',')}]';
  }
  return _encodeSyncScalar(value);
}

String _encodeSyncScalar(Object? value) {
  if (value == null) return 'null';
  if (value is num) {
    if (value.isNaN || value.isInfinite) return 'null';
    if (value == value.roundToDouble()) return value.toInt().toString();
    return value.toString();
  }
  if (value is bool) return value ? 'true' : 'false';
  return jsonEncode(value.toString());
}

/// Giải mã JSON đã lưu trong SQLite thành map trường bản ghi.
Map<String, Object?> decodeSyncFields(String? raw) {
  if (raw == null || raw.isEmpty) return <String, Object?>{};
  try {
    final decoded = jsonDecode(raw);
    if (decoded is Map) {
      return decoded.map((key, value) => MapEntry(key.toString(), value));
    }
  } catch (_) {
    // Bản ghi hỏng: coi như rỗng, không làm sập ứng dụng.
  }
  return <String, Object?>{};
}
