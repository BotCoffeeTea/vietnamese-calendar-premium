# Thiết kế E2EE cho Firebase

Bổ sung cho `docs/security/SECURITY.md`. Trạng thái: đã triển khai + test đơn vị
với Firestore giả và smoke test Firebase Emulator; chưa kiểm thử trên thiết bị
thật, chưa có kiểm thử xâm nhập độc lập.

## Primitive (dùng package `cryptography`)

- AES-256-GCM (`aes-256-gcm-v1`) hoặc XChaCha20-Poly1305
  (`xchacha20-poly1305-v1`): mã hóa từng bản ghi và mã hóa khóa vault trong
  envelope (envelope dùng AES-256-GCM).
- X25519: thỏa thuận khóa khi bọc khóa vault.
- Ed25519: khóa danh tính thiết bị (lưu seed trong Secure Storage, công khai
  trong tài liệu thiết bị).
- HKDF-SHA-256: dẫn xuất khóa bọc từ shared secret.
- CSPRNG (`Random.secure()`): khóa vault, nonce, khóa thiết bị.

## Khóa

| Khóa | Nơi lưu | Ghi chú |
| --- | --- | --- |
| Vault key (256-bit) | Secure Storage (`sync_vault_key`) | Dùng chung với SyncService Cloudflare để giữ nguyên vault khi chuyển đổi |
| Vault ID | Secure Storage (`sync_vault_id`) | 128-bit ngẫu nhiên |
| Device key (Ed25519 + X25519) | Secure Storage (`sync_identity_seed`, `sync_exchange_seed`) | Cùng khóa với Cloudflare cũ; khóa Ed25519 ký challenge duyệt thiết bị mới |
| Device ID | `sha256(identity public key)` lấy 16 byte đầu | Không được dùng làm bằng chứng xác thực |
| Key envelope | Firestore `vaults/{vaultId}.encryptedKeyEnvelope` + `devices/{deviceId}.encryptedKeyEnvelope` | Bọc vault key cho từng thiết bị, không chứa plaintext; có thể được thiết bị khác bọc lại (`keyEnvelopeWrappedBy`) |
| Recovery key | **Không lưu plaintext**; envelope trên `vaults/{vaultId}.recoveryKeyEnvelope` | Khóa 160-bit CSPRNG, hiển thị một lần, có xác nhận đã lưu; bọc vault key bằng HKDF-SHA-256 + AES-256-GCM; đổi khóa thì tạo envelope mới |

Không dẫn xuất khóa từ Gmail, Firebase UID hay access token Google.

## Mã hóa bản ghi

- Plaintext: JSON `{uuid, recordId, recordType, entityId, fields}`; `uuid` là
  UUID ổn định suy ra từ `recordId` (không dùng UID/Gmail), `recordType` gồm
  `event`, `reminder`, `note`, `favorite`, `history`, `prayer`, `settings`.
- AAD: `lichviet-firebase-record-v1|<vaultId>|<recordId>|<recordType>|<schemaVersion>`
  → không thể chuyển bản mã sang record khác, đổi loại hay đổi schema.
- `nonce`: 12 byte ngẫu nhiên cho AES-256-GCM hoặc 24 byte cho
  XChaCha20-Poly1305; mỗi lần mã hóa một nonce mới.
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
- Khi đồng bộ, nếu envelope tồn tại, thiết bị giải bọc bằng khóa của thiết bị
  đã bọc (`keyEnvelopeWrappedBy`) và so với khóa local; không khớp → trạng thái
  “Lỗi mã hóa/giải mã”.
- Đổi khóa khôi phục hoặc thu hồi thiết bị: thiết bị đang dùng bọc lại envelope
  cho mọi thiết bị còn hoạt động (kể cả envelope tự bọc của mình).

## Khóa khôi phục và thêm thiết bị mới

- Khóa khôi phục 160-bit sinh từ CSPRNG (`Random.secure()`), hiển thị một lần
  dưới dạng nhóm ký tự; người dùng phải xác nhận đã lưu. Plaintext không gửi
  lên Firestore; Firestore chỉ có `recoveryKeyEnvelope` (HKDF-SHA-256 +
  AES-256-GCM của vault key).
- Thêm thiết bị mới bằng khóa khôi phục: thiết bị mới tìm vault theo UID, giải
  bọc vault key, tự sinh khóa riêng mới và ghi tài liệu thiết bị của mình; không
  cần thiết bị cũ online.
- Thêm thiết bị mới bằng mã liên kết: mã 8 ký tự base32 CSPRNG, hạn 10 phút,
  tối đa 5 lượt thử; Firestore chỉ lưu băm `codeHash` cùng `linkId`. Thiết bị
  mới gửi public key + challenge; thiết bị cũ ký challenge bằng khóa riêng
  Ed25519, bọc vault key cho public key của thiết bị mới và ghi `approverDeviceId`,
  `signature`, `encryptedKeyEnvelope`. Thiết bị mới kiểm tra chữ ký bằng public
  key của thiết bị cũ (chưa bị thu hồi), giải bọc khóa rồi mới đăng ký; `deviceId`
  một mình không được dùng làm bằng chứng xác thực.
- Thiết bị bị thu hồi (`revokedAt`): không đồng bộ được nữa (kể cả offline rồi
  online lại); nếu thiếu tài liệu thiết bị mà local còn trạng thái đồng bộ thì
  không tự đăng ký lại, phải xác minh mới bằng khóa khôi phục hoặc mã liên kết.
- Xóa tài khoản: xóa dữ liệu Firestore theo Firebase UID (vault, thiết bị, bản
  ghi, metadata, liên kết), xóa tài khoản Firebase Auth (có thể cần đăng nhập
  gần đây), xóa dữ liệu đồng bộ local; dữ liệu ứng dụng trên máy vẫn còn.
- Cảnh báo rõ: mất hết thiết bị và khóa khôi phục thì dữ liệu E2EE có thể không
  phục hồi được.

## Firebase Emulator

- `FirebaseBootstrap` trỏ Firebase Auth và Firestore vào emulator khi
  `FIREBASE_USE_EMULATOR=true`; khi thiếu cấu hình thật, dùng project demo
  `demo-lichviet`.
- Workflow `firebase-emulator.yml` chạy smoke test với Auth + Firestore
  emulator và bộ test Firestore Security Rules (`tool/firestore_rules_test.mjs`);
  chưa thay thế kiểm thử trên thiết bị thật.

## Firestore Security Rules và App Check

- `firestore.rules` mặc định từ chối; chỉ người dùng đã xác thực được đọc/ghi
  dưới `users/{uid}` của chính mình; kiểm tra kiểu, kích thước, trường bắt buộc,
  trường bất biến, quan hệ vault → thiết bị → bản ghi/metadata/links, revision
  và vòng đời mã liên kết.
- Bộ test `tool/firestore_rules_test.mjs` chạy bằng Firebase Emulator Suite
  trong workflow `firebase-emulator.yml`; chi tiết quy tắc, cách chạy và giới hạn
  ở `docs/security/FIRESTORE_RULES.md`.
- Firebase App Check được bật trên client qua `FirebaseBootstrap` +
  `FirebaseClientConfig` (`FIREBASE_APP_CHECK_ENABLED`, `FIREBASE_APP_CHECK_DEBUG`);
  Play Integrity/DeviceCheck cho bản phát hành, debug provider cho thử nghiệm
  (debug token đăng ký trên Console, không commit). Cần bật Enforcement trên
  Firebase Console để có hiệu lực; chưa có bằng chứng đã bật/chạy thật.
- Mô hình mối đe dọa và rủi ro còn lại: `docs/security/THREAT_MODEL.md`.

## Giới hạn đã biết

- **Chưa có kiểm tra chữ ký phía máy chủ**: chữ ký Ed25519 của duyệt thiết bị
  mới được kiểm tra trên thiết bị mới; Firestore vẫn tin Firebase Auth UID;
  Security Rules không xác minh chữ ký và không biết request đến từ thiết bị
  nào (thiết bị bị thu hồi vẫn đọc/xóa được tài liệu của chính UID). App Check
  giúp giảm client giả mạo nhưng chưa được cưỡng chế trong repo.
- **Chưa xoay khóa vault** (chỉ xoay khóa khôi phục và bọc lại envelope); thiết
  bị bị thu hồi vẫn giữ khóa vault đã có trước đó, bị chặn đồng bộ bởi
  `revokedAt` do client kiểm tra; chưa có server code cưỡng chế.
- **Thiết bị bị thu hồi chưa được xóa khỏi danh sách**; chỉ đánh dấu
  `revokedAt`, vẫn hiển thị trong danh sách thiết bị.
- **Chống rollback**: nếu `revision` trên Firestore nhỏ hơn `base` local,
  engine giữ dữ liệu local và đẩy lên revision mới; chưa có minh chứng chống
  sửa máy chủ.
- **Xóa tài khoản Firebase Auth** có thể yêu cầu đăng nhập lại gần đây; dữ liệu
  Firestore theo UID và dữ liệu đồng bộ local được xóa trước, dữ liệu ứng dụng
  trên máy vẫn giữ.
- Metadata Firestore vẫn lộ: UID, vaultId, deviceId, recordId (chứa UUID thực
  thể), linkId, codeHash, public key thiết bị, thời gian, revision, kích thước
  bản mã.
