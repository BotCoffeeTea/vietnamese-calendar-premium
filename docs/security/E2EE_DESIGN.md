# Thiết kế E2EE cho Firebase

Bổ sung cho `docs/security/SECURITY.md`. Trạng thái: đã triển khai + test đơn vị;
chưa kiểm thử trên thiết bị thật, chưa có kiểm thử xâm nhập độc lập.

## Primitive (dùng package `cryptography`)

- AES-256-GCM: mã hóa từng bản ghi và mã hóa khóa vault trong envelope.
- X25519: thỏa thuận khóa khi bọc khóa vault.
- HKDF-SHA-256: dẫn xuất khóa bọc từ shared secret.
- CSPRNG (`Random.secure()`): khóa vault, nonce, khóa thiết bị.

## Khóa

| Khóa | Nơi lưu | Ghi chú |
| --- | --- | --- |
| Vault key (256-bit) | Secure Storage (`sync_vault_key`) | Dùng chung với SyncService Cloudflare để giữ nguyên vault khi chuyển đổi |
| Vault ID | Secure Storage (`sync_vault_id`) | 128-bit ngẫu nhiên |
| Device key (Ed25519 + X25519) | Secure Storage (`sync_identity_seed`, `sync_exchange_seed`) | Cùng khóa với Cloudflare cũ |
| Device ID | `sha256(identity public key)` lấy 16 byte đầu | Không được dùng làm bằng chứng xác thực |
| Key envelope | Firestore `vaults/{vaultId}.encryptedKeyEnvelope` | Bọc vault key cho thiết bị, không chứa plaintext |
| Recovery key | **Chưa triển khai** (bước roadmap kế tiếp) | Chưa có luồng hiển thị/khôi phục |

Không dẫn xuất khóa từ Gmail, Firebase UID hay access token Google.

## Mã hóa bản ghi

- Plaintext: JSON `{recordId, recordType, entityId, fields}`.
- AAD: `lichviet-firebase-record-v1|<vaultId>|<recordId>|<recordType>|<schemaVersion>`
  → không thể chuyển bản mã sang record khác, đổi loại hay đổi schema.
- `nonce`: 12 byte ngẫu nhiên cho mỗi lần mã hóa.
- `ciphertext` trên Firestore = base64(`cipherText || mac(16 byte)`).
- Khi giải mã: kiểm tra `schemaVersion`, `cryptoVersion`, `recordId/recordType`
  trả về khớp với metadata; sai khóa/bản mã bị sửa → lỗi mã hóa, không áp dụng
  dữ liệu sai.

## Bọc khóa vault

- Shared secret = X25519(khóa riêng giao tiếp của thiết bị, khóa công khai của
  thiết bị nhận).
- Khóa bọc = HKDF-SHA-256(shared, info `lichviet-firebase-key-v1|<vaultId>|<deviceId>`).
- Envelope: `{algorithm, nonce, ciphertext, mac}`; Firestore chỉ thấy envelope.
- Thiết bị tạo vault tự bọc khóa cho mình (`keyEnvelopeWrappedBy = deviceId`).
- Khi đồng bộ, nếu envelope tự bọc tồn tại, thiết bị giải bọc và so với khóa
  local; không khớp → trạng thái “Lỗi mã hóa/giải mã”.

## Firestore Security Rules (dự kiến cho bước roadmap kế tiếp)

- Mặc định từ chối; chỉ người dùng đã xác thực được đọc/ghi dưới
  `users/{uid}` của chính mình; kiểm tra kiểu, kích thước và trường bắt buộc.
- App Check và bộ test Emulator thuộc bước roadmap kế tiếp; hiện repo chưa có
  `firestore.rules`.

## Giới hạn đã biết

- **Chưa có chứng minh sở hữu khóa riêng**: Firestore tin `uid` do Firebase
  Auth cấp; bất kỳ ai đăng nhập được vào cùng tài khoản Google đều đọc/ghi được
  tài liệu của UID (dữ liệu vẫn là bản mã).
- **Khóa khôi phục/đăng ký thiết bị mới chưa có**: thiết bị cài lại trên cùng
  tài khoản nhưng không có Secure Storage cũ sẽ thấy “Vault đã có trên Firestore
  nhưng thiết bị này chưa có khóa vault” cho tới khi có luồng khóa khôi phục.
- **Chưa có thu hồi từ UI**: `SyncEngine` tôn trọng `revokedAt` của tài liệu
  thiết bị, nhưng chưa có nút thu hồi thiết bị khác; thiết bị tự ghi lại
  `lastSeenAt` và `revokedAt: null` khi đồng bộ nên cơ chế thu hồi hoàn chỉnh
  thuộc bước tiếp theo.
- **Chưa xoay khóa vault** và chưa tái bọc envelope khi đổi khóa.
- **Chống rollback**: nếu `revision` trên Firestore nhỏ hơn `base` local,
  engine giữ dữ liệu local và đẩy lên revision mới; chưa có minh chứng chống
  sửa máy chủ.
- Chữ ký Ed25519 chưa được kiểm tra phía máy chủ (Firestore không có server
  code của ứng dụng trong bước này).
- Metadata Firestore vẫn lộ: UID, vaultId, deviceId, recordId (chứa UUID thực
  thể), thời gian, revision, kích thước bản mã.
