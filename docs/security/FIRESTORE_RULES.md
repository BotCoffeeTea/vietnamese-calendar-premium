# Firestore Security Rules và Firebase App Check

Trạng thái: đã thêm `firestore.rules`, cấu hình App Check trên client, bộ test
Security Rules chạy bằng Firebase Emulator Suite trong CI và tài liệu này; chưa
deploy lên Firebase project thật, chưa bật Enforcement App Check trên Firebase
Console và chưa kiểm thử trên thiết bị thật. Xem mô hình mối đe dọa và rủi ro
còn lại trong `docs/security/THREAT_MODEL.md`. Cấu hình client, package/bundle
ID, SHA-1/SHA-256, OAuth client, mẫu `google-services.json`/
`GoogleService-Info.plist` và CI secrets xem `docs/setup/FIREBASE_SETUP.md`.

## Đường dẫn trên Firestore

| Đường dẫn | Nội dung | Ai được đọc/ghi |
| --- | --- | --- |
| `users/{uid}` | Tài liệu người dùng tùy chọn (không bắt buộc) | Chỉ `uid` đã xác thực; tối đa 10 trường; xóa được bởi chủ UID |
| `users/{uid}/vaults/{vaultId}` | Metadata vault + `encryptedKeyEnvelope` + envelope khóa khôi phục (nếu có) | Chỉ chủ UID; tạo/cập nhật kiểm tra kiểu, kích thước, trường bất biến |
| `users/{uid}/vaults/{vaultId}/devices/{deviceId}` | Thiết bị đã đăng ký, public key, envelope khóa vault, `revokedAt`, `restoredAt`/`restoredByDeviceId` | Chỉ chủ UID; thiết bị phải khớp `deviceId`, không sửa danh tính; bỏ thu hồi cần envelope mới và thiết bị đang hoạt động khác ghi trường đánh dấu |
| `users/{uid}/vaults/{vaultId}/records/{recordId}` | Bản ghi mã hóa (sự kiện, nhắc việc, ghi chú, yêu thích, lịch sử, cài đặt) | Chỉ chủ UID; vault và thiết bị ghi phải tồn tại, thiết bị chưa bị thu hồi |
| `users/{uid}/vaults/{vaultId}/syncMetadata/{deviceId}` | Revision lớn nhất đã đồng bộ của thiết bị | Chỉ chủ UID; thiết bị phải tồn tại và chưa bị thu hồi |
| `users/{uid}/vaults/{vaultId}/links/{linkId}` | Mã liên kết một lần (chỉ lưu `codeHash`), thiết bị mới/xác nhận/chữ ký/envelope | Chỉ chủ UID; thiết bị tạo và thiết bị xác nhận phải hợp lệ |

Quy tắc mặc định từ chối: mọi đường dẫn khác đi vào `match /{document=**} { allow
read, write: if false; }`; không có `allow read, write: if request.auth != null`
chung chung. Không đọc được dữ liệu của UID khác vì mọi `match` đều yêu cầu
`request.auth.uid == uid`.

## Trường bắt buộc, kiểu và giới hạn

### Vault (`vaults/{vaultId}`)

- Bắt buộc: `schemaVersion` (`int`, hiện `1`), `cryptoVersion`
  (`aes-256-gcm-v1`, `xchacha20-poly1305-v1`, `aes-256-gcm-v2` hoặc
  `xchacha20-poly1305-v2`), `encryptedKeyEnvelope`,
  `keyEnvelopeVersion` (`int` 1..1.000.000), `createdAt`, `updatedAt` (`int` ms
  trong khoảng 0..4.102.444.800.000), `createdByDeviceId`.
- `encryptedKeyEnvelope` chỉ gồm `algorithm`, `nonce`, `ciphertext`, `mac`;
  `algorithm = x25519-hkdf-sha256-aes-256-gcm-v1`; các giá trị base64 có giới
  hạn (`nonce` ≤ 64, `ciphertext` ≤ 256, `mac` ≤ 128 ký tự).
- Tùy chọn: `name` (chuỗi 1..80 ký tự, có thể bỏ trống với vault cũ);
  `recoveryKeyEnvelope` (cùng 4 khóa, `algorithm =
  hkdf-sha256-aes-256-gcm-recovery-v1`), `recoveryKeyVersion`,
  `recoveryKeyUpdatedAt`; nếu có envelope khôi phục thì phải có đủ phiên bản và
  thời điểm, `recoveryKeyUpdatedAt <= updatedAt`.
- Không có trường lạ (`hasOnly`). Mỗi UID có thể có nhiều vault độc lập dưới
  `users/{uid}/vaults/{vaultId}`; đổi tên vault chỉ cập nhật `name` và
  `updatedAt` (không đổi khóa/envelope); chủ UID được xóa vault cùng các
  subcollection của vault đó.
- Khi tạo: `createdAt == updatedAt`.
- Khi cập nhật: `createdAt`, `createdByDeviceId`, `schemaVersion`,
  `cryptoVersion` bất biến; `updatedAt` không giảm;
  `keyEnvelopeVersion` không giảm; không được bỏ `recoveryKeyEnvelope` đã có.
  Nếu `recoveryKeyEnvelope` giữ nguyên thì phiên bản và thời điểm khôi phục
  cũng giữ nguyên; nếu đổi envelope khôi phục thì `recoveryKeyVersion` tăng
  đúng 1 và `recoveryKeyUpdatedAt == updatedAt` (đúng luồng xoay khóa khôi
  phục). Khóa vault (`encryptedKeyEnvelope`) có thể được bọc lại khi thu hồi
  thiết bị hoặc xoay khóa vault (khi đó `keyEnvelopeVersion` tăng không giảm).

### Thiết bị (`devices/{deviceId}`)

- Bắt buộc: `deviceId` (khớp ID tài liệu), `deviceName` (chuỗi ≤ 128 ký tự),
  `identityPublicKey`, `exchangePublicKey` (base64 ≤ 128 ký tự), `createdAt`,
  `lastSeenAt` (`lastSeenAt >= createdAt`), `revokedAt` (null hoặc ms
  `>= createdAt`).
- Tùy chọn: `encryptedKeyEnvelope` (cùng ràng buộc vault key envelope),
  `keyEnvelopeWrappedBy` (bắt buộc nếu có envelope), `restoredAt` (ms
  `>= createdAt`) và `restoredByDeviceId` (safe ID); `restoredAt` và
  `restoredByDeviceId` phải cùng null hoặc cùng có giá trị.
- Không có trường lạ.
- Khi cập nhật: `deviceId`, `createdAt`, `identityPublicKey`,
  `exchangePublicKey` bất biến; `lastSeenAt` không giảm.
  - Thiết bị đang hoạt động (`revokedAt == null` → `revokedAt == null`):
    `restoredAt`/`restoredByDeviceId` giữ nguyên; nếu đổi
    `encryptedKeyEnvelope` thì `keyEnvelopeWrappedBy` phải là thiết bị đang
    hoạt động (bọc lại khi xoay khóa vault).
  - Đặt `revokedAt` (đang hoạt động → bị thu hồi): envelope và
    `keyEnvelopeWrappedBy` phải giữ nguyên (thiết bị bị thu hồi chỉ còn khóa cũ).
  - Thiết bị đang bị thu hồi (`revokedAt != null` → `revokedAt != null`):
    `revokedAt`, envelope, `keyEnvelopeWrappedBy` và trường đánh dấu phải giữ
    nguyên — thiết bị bị thu hồi không sửa được envelope/khóa của chính nó.
  - Bỏ thu hồi (`revokedAt != null` → `revokedAt == null`): chỉ được qua luồng
    xác minh lại: phải có `encryptedKeyEnvelope` mới khác envelope cũ (không
    rỗng), `keyEnvelopeWrappedBy == restoredByDeviceId`,
    `restoredByDeviceId != deviceId` là thiết bị đang tồn tại và chưa bị thu hồi,
    `restoredAt == lastSeenAt` và `restoredAt >= revokedAt` cũ.
- Tạo thiết bị yêu cầu vault cha tồn tại. Luồng thêm thiết bị mới bằng khóa
  khôi phục/mã liên kết tạo tài liệu thiết bị mới dưới cùng UID; rules không
  xác thực được chữ ký Ed25519 phía máy chủ và không biết request đến từ thiết
  bị nào (xem giới hạn).

### Bản ghi (`records/{recordId}`)

- Bắt buộc và chỉ có các trường: `uuid` (UUID v5 regex
  `^[0-9a-f]{8}-[0-9a-f]{4}-5[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$`),
  `schemaVersion` (`1`), `recordType` (`event`, `reminder`, `note`, `favorite`,
  `history`, `prayer`, `settings`), `revision` (`int` 1..1.000.000.000),
  `updatedAt`, `deviceId`, `deletedAt` (null hoặc ms), `tombstone` (`0` hoặc
  `1`), `cryptoVersion` (`aes-256-gcm-v1`, `xchacha20-poly1305-v1`,
  `aes-256-gcm-v2` hoặc `xchacha20-poly1305-v2`), `ciphertext` (base64 ≤ 200.000 ký tự), `nonce` (base64
  ≤ 64 ký tự).
- `recordId` phải khớp prefix theo `recordType`: `event_...`, `reminder_...`,
  `note_...`, `favorite_...`, `history_...`, `prayer_...`, `settings_...` (phần
  sau 1..120 ký tự `[A-Za-z0-9_.-]`).
- `tombstone` phải khớp `deletedAt`: `deletedAt == null` → `0`, ngược lại `1`.
- Vault cha tồn tại; `deviceId` phải trỏ tới tài liệu thiết bị tồn tại và có
  `revokedAt == null` tại thời điểm ghi.
- Khi tạo: `revision >= 1`. Khi cập nhật: `uuid`, `recordType`, `schemaVersion`
  bất biến; `revision == revision cũ + 1` (chống hạ/ghi lại revision);
  `updatedAt` không giảm; `deletedAt` (nếu có) phải `<= updatedAt`; nếu bản cũ
  đã có `deletedAt` và bản mới vẫn xóa thì `deletedAt` không lùi.
- `deletedAt` có thể được đặt lại `null` khi cập nhật (phục vụ khôi phục phiên
  bản cũ từ lịch sử; engine tự kiểm tra chống phát lại/tombstone hồi sinh khi
  đọc); `tombstone` phải chuyển về `0` tương ứng.

### Metadata đồng bộ (`syncMetadata/{deviceId}`)

- Chỉ gồm `lastRevision` (`int` ≥ 0), `schemaVersion` (`1`), `updatedAt`.
- Vault tồn tại; thiết bị `{deviceId}` tồn tại và chưa bị thu hồi.

### Mã liên kết (`links/{linkId}`)

- Chỉ gồm 18 trường: 16 trường bắt buộc `linkId`, `codeHash`,
  `createdByDeviceId`, `createdAt`, `expiresAt`, `attemptsLeft`, `usedAt`,
  `joinerDeviceId`, `joinerDeviceName`, `joinerIdentityPublicKey`,
  `joinerExchangePublicKey`, `challenge`, `approverDeviceId`, `signature`,
  `encryptedKeyEnvelope`, `approvedAt`, và hai trường tùy chọn `revision`
  (`int` 1..1000) và `approvalNonce` (32..128 hex; liên kết cũ chưa có vẫn hợp
  lệ, được coi `revision = 0`).
- `linkId` (16..64 hex) khớp ID tài liệu; `codeHash` đúng 64 hex SHA-256;
  `createdAt`/`expiresAt` là ms; `createdAt < expiresAt <= createdAt + 600000`
  (hạn tối đa 10 phút); `attemptsLeft` là số nguyên 0..5.
- `joiner*`/`challenge` phải cùng null hoặc cùng có giá trị; `approverDeviceId`/
  `signature`/`encryptedKeyEnvelope`/`approvedAt` phải cùng null hoặc cùng có
  giá trị và khi có xác nhận thì phải có `joinerDeviceId`; `approvalNonce` phải
  null khi chưa xác nhận, đã đặt thì không đổi; `usedAt` chỉ được đặt khi đã có
  `approvedAt`.
- Tạo mã: vault tồn tại; thiết bị tạo tồn tại và chưa bị thu hồi;
  `attemptsLeft == 5`; `revision` là 1 (hoặc không có, coi là 1);
  `approvalNonce`, `usedAt`, `approvedAt`, `joinerDeviceId`,
  `approverDeviceId`, `signature`, `encryptedKeyEnvelope` đều null.
- Cập nhật: `codeHash`, `createdByDeviceId`, `createdAt`, `expiresAt` bất biến;
  `attemptsLeft` không tăng; `revision` phải bằng `revision` cũ + 1 (bản chưa có
  revision coi là 0), nên mỗi lần trừ lượt thử/nhận mã/xác nhận/dùng mã đều là
  một cập nhật riêng; `joiner*`/`challenge` đã đặt thì không đổi;
  `approverDeviceId`/`signature`/`encryptedKeyEnvelope`/`approvedAt`/
  `approvalNonce` đã đặt thì không đổi; `usedAt` đã đặt thì không đổi.
- Khi xác nhận (đặt `approvedAt` lần đầu): thiết bị `approverDeviceId` phải tồn
  tại và chưa bị thu hồi, phải kèm `approvalNonce` khác null. Khi dùng mã (đặt
  `usedAt` lần đầu): phải đã có xác nhận và thiết bị `joinerDeviceId` đã đăng ký
  (chưa bị thu hồi).

### Tài liệu người dùng (`users/{uid}`)

- Chỉ chủ UID đọc/ghi/xóa; tối đa 10 trường. Ứng dụng hiện không ghi tài liệu
  này (chỉ xóa nếu tồn tại khi xóa tài khoản).

## Cấu hình Firebase và App Check

- `firebase.json` trỏ `"firestore": { "rules": "firestore.rules" }` bên cạnh
  cấu hình emulator (Auth 9099, Firestore 8080, UI 4000).
- Client: `FirebaseBootstrap` gọi `FirebaseAppCheck.instance.activate(...)` sau
  khi khởi tạo Firebase nếu `FirebaseClientConfig.appCheckEnabled`:
  - Android: `AndroidPlayIntegrityProvider` (mặc định) hoặc
    `AndroidDebugProvider` khi `appCheckDebug`.
  - iOS/macOS: `AppleDeviceCheckProvider` (mặc định) hoặc
    `AppleDebugProvider` khi `appCheckDebug`.
  - Lỗi kích hoạt App Check được bắt trong `FirebaseBootstrap` để không làm hỏng
    ứng dụng offline; request tới Firestore vẫn chạy khi máy chủ chưa bật
    Enforcement.
- Cấu hình trong `firebase_config.json` (sao chép từ
  `firebase_config.example.json`, tệp thật đã gitignore; không chứa khóa bí
  mật):
  - `FIREBASE_APP_CHECK_ENABLED`: `"true"` mặc định khi đã cấu hình Firebase;
    đặt `"false"` để tắt.
  - `FIREBASE_APP_CHECK_DEBUG`: `"true"` để dùng debug provider; để trống khi
    `FIREBASE_USE_EMULATOR=true` sẽ tự dùng debug provider cho emulator; đặt
    `"false"` để tắt rõ ràng.
- **Debug token**: khi dùng debug provider, Android logcat / Xcode console in
  token debug (hoặc lấy qua `FirebaseAppCheck.instance.getToken()`); đăng ký
  token đó trong Firebase Console → App Check → Apps → Manage debug tokens cho
  app Android/iOS tương ứng. **Không commit token**, không dùng token debug cho
  bản phát hành; bản phát hành dùng Play Integrity/DeviceCheck.
- Bật Enforcement cho Firestore (và các dịch vụ khác nếu cần) trên Firebase
  Console sau khi đã kiểm thử với project thật; repo không thể cấu hình thay.
- Bản emulator với `FirebaseClientConfig.demoForEmulator` tắt App Check
  (`appCheckEnabled = false`); test unit không gọi kênh native App Check.

## Chạy emulator và Security Rules tests

Yêu cầu: Node 24 (>= 24.12 do `firebase` 13/@firebase/firestore yêu cầu; bộ
test dùng `@firebase/rules-unit-testing` 6.0.0 + `firebase` ^13.5.1 vì bản 11
kéo `@grpc/grpc-js` cũ có khuyến nghị an ninh), Java 25 (firebase-tools hiện
yêu cầu JDK >= 25), Firebase CLI (`firebase-tools`) và đã chạy `npm install` ở
thư mục gốc repo (tạo `node_modules/`, đã gitignore).

```bash
# Chạy toàn bộ: smoke test Auth + Firestore rồi test Firestore Security Rules
firebase emulators:exec \
  --project demo-lichviet \
  --only auth,firestore \
  "node tool/firebase_emulator_smoke.mjs && node --test tool/firestore_rules_test.mjs"
```

Hoặc chạy emulator riêng rồi chạy test:

```bash
firebase emulators:start --project demo-lichviet --only auth,firestore
# cửa sổ khác:
node --test tool/firestore_rules_test.mjs
```

Workflow `.github/workflows/firebase-emulator.yml` chạy đúng lệnh trên trong
CI (push/PR lên `main` và `workflow_dispatch`).

Đã chạy và pass trên commit `51fa7cf`: Firebase Emulator `#89`
(<https://github.com/BotCoffeeTea/vietnamese-calendar-premium/actions/runs/51221178532>)
— smoke test Auth + Firestore và 29/29 test Security Rules pass (0 fail, gồm
`recordType = prayer`, tên vault, nhiều vault, truy vấn `updatedAt`, thiết bị
bị thu hồi không tự bỏ thu hồi hay sửa envelope/khóa, không sửa được thiết bị
khác, `cryptoVersion` v2 cho AAD ràng buộc metadata, `updatedAt`
không giảm/`deletedAt` hợp lệ/không lùi khi xóa tiếp và kiểm tra revision liên
kết tăng đúng 1/xác nhận lần đầu cần `approvalNonce`/nonce đã đặt không đổi) với
`firebase` ^13.5.1, `@firebase/rules-unit-testing` 6.0.0, Node 24, Java 25;
CI `#121` và Security Audit `#81` cũng pass trên cùng commit. Bước mốc đồng bộ
không phụ thuộc đồng hồ thiết bị không đổi schema và không đổi Security Rules:
`syncMetadata` vẫn gồm `lastRevision`, `schemaVersion`, `updatedAt` (nay do
engine truyền giờ thiết bị), engine đọc `syncMetadata` bằng quyền chủ UID hiện
có (bộ test rules đã có trường hợp chủ UID đọc `syncMetadata` thành công, UID
khác bị từ chối), truy vấn bản ghi vẫn là `where('updatedAt', '>=', mốc)` một
trường nên không cần index hay test rules mới. Trước đó Firebase Emulator `#85`,
CI `#117` và Security Audit `#77` pass trên `33d4d3b`; `#81`, CI `#113` và
Security Audit `#73` pass trên `1ef7a69`; `#78`, `#110`, `#70` trên `d1e5df6`;
`#74`, `#106` và Security Audit `#66` trên `3c06479`; `#69`,
`#101`, `#61` trên `465cec9`; `#66`
trên `e039da3`, `#60` trên `3008f8d`, `#57` trên `283278e`, `#53` trên
`b757d5a`, `#47` trên `86af6a9`, `#43` trên `2c3ef40`, `#38` trên `b7cd2cf`,
`#34` trên `36eded4`, `#30` trên `4b3f149`. Xoay khóa vault dùng lại rules hiện có
(không thêm luật riêng): đổi `encryptedKeyEnvelope` + `keyEnvelopeVersion`
không giảm, cập nhật envelope thiết bị và revision bản ghi tăng đúng 1 đều đã
được cho phép; chưa có test emulator riêng cho luồng xoay khóa. Đây vẫn là môi
trường emulator, chưa phải Firebase project thật hay thiết bị thật.

`tool/firestore_rules_test.mjs` dùng `@firebase/rules-unit-testing` (6.0.0) với
`firebase` (^13.5.1), nạp chính `firestore.rules`, tạo context:
`testEnv.authenticatedContext('alice')`, `'bob'`, `testEnv.unauthenticatedContext()`;
dùng `withSecurityRulesDisabled` để gieo tài liệu mẫu hợp lệ; `clearFirestore()`
giữa các test; `assertSucceeds`/`assertFails` kiểm tra các trường hợp:

- Chưa đăng nhập bị từ chối đọc/ghi; chủ UID đọc/ghi được; UID khác không đọc/
  ghi được dữ liệu của người kia.
- Vault/device/record/syncMetadata sai kiểu, thiếu trường, thừa trường, sai
  `cryptoVersion`, sai envelope, sai UUID/prefix, vượt kích thước, `tombstone`
  lệch `deletedAt`; vault và record chấp nhận `cryptoVersion` v2 (`aes-256-gcm-v2`
  và `xchacha20-poly1305-v2`) cho AAD ràng buộc metadata.
- Không sửa được trường quản trị/quyền sở hữu (vault, device, record); thiết bị
  bị thu hồi không tự đặt lại `revokedAt: null` được (thiếu envelope mới, thiếu
  trường đánh dấu hoặc tự nhận mình là thiết bị xác minh lại đều bị từ chối),
  không sửa được envelope/khóa của chính nó khi vẫn bị thu hồi, không sửa được
  envelope của thiết bị khác bằng thiết bị đã bị thu hồi; thiết bị đang hoạt
  động khác bọc envelope mới và ghi `restoredAt`/`restoredByDeviceId` thì bỏ thu
  hồi được; revision cập nhật phải tăng đúng 1; `updatedAt` lùi bị từ chối;
  `deletedAt` sau `updatedAt` hoặc lùi khi vẫn bị xóa bị từ chối; khóa khôi
  phục chỉ đổi qua xoay khóa có tăng phiên bản.
- Bản ghi/metadata cần vault, thiết bị tồn tại và chưa bị thu hồi; device/link
  cần vault và thiết bị tạo hợp lệ.
- Vòng đời mã liên kết: TTL tối đa 10 phút, `attemptsLeft` ban đầu 5, không
  tăng lượt thử, không giảm dưới 0, `revision` tạo = 1 và mỗi cập nhật tăng đúng
  1, joiner/approver/signature/envelope/approvedAt/approvalNonce/usedAt gắn một
  lần, xác nhận lần đầu cần `approvalNonce` và thiết bị xác nhận đang hoạt động,
  dùng mã cần đã xác nhận và thiết bị mới đã đăng ký.
- Tài liệu người dùng của chính mình tối đa 10 trường; xóa tài liệu của mình
  được phép, UID khác thì không.
- Truy vấn tăng dần `where('updatedAt', '>=', mốc)` trong `records` của chính
  UID đọc được theo rules hiện có (chỉ chủ UID), không cần nới quyền; dùng chỉ
  mục một trường `updatedAt` mặc định của Firestore, không cần composite index.

## Giới hạn còn lại

- Rules không đọc plaintext, không xác minh chữ ký Ed25519 của thiết bị xác nhận
  và không biết request đến từ thiết bị nào (chỉ tin `request.auth.uid`); quy tắc
  nonce/revision mới chỉ kiểm tra kiểu, thứ tự revision và nonce không đổi sau
  khi đặt — rules không giữ lịch sử nonce hay biết nonce đã dùng trước đó, nên
  chống phát lại nonce dựa vào danh sách local của thiết bị mới (tối đa 20 nonce
  gần nhất) và chữ ký v2 ràng buộc deviceId/envelope/revision; liên kết cũ
  chưa có `revision`/`approvalNonce` vẫn được chấp nhận. Thiết
  bị bị thu hồi vẫn đọc/xóa được tài liệu của chính UID cho tới khi token
  Firebase Auth bị thu hồi/đăng xuất (không có Admin SDK trong repo). Thu hồi
  thiết bị tự xoay khóa vault phía client và chặn đồng bộ thiết bị bị thu hồi
  bằng `revokedAt`, nhưng rules không xác minh chữ ký Ed25519 phía máy chủ nên
  không thể phân biệt yêu cầu ghi đến từ thiết bị bị thu hồi hay thiết bị mới.
  Rules chặn việc thiết bị bị thu hồi tự đặt lại `revokedAt: null` hoặc sửa
  envelope/khóa của chính nó (khi vẫn bị thu hồi) và chỉ cho bỏ thu hồi khi có
  envelope mới khác envelope cũ, `keyEnvelopeWrappedBy == restoredByDeviceId` và
  `restoredByDeviceId` là thiết bị đang hoạt động khác, `restoredAt ==
  lastSeenAt`, nhưng một client cùng UID vẫn có thể tự ghi các trường này khi
  biết `deviceId` của thiết bị đang hoạt động và biết khóa cũ; rules không
  kiểm tra được envelope chứa khóa vault thật. Ứng dụng hiện chưa ghi
  `restoredAt`/`restoredByDeviceId` khi xác minh lại (luồng khôi phục bằng khóa
  khôi phục/mã liên kết), nên cần bổ sung trước khi deploy rules lên project
  thật.
- Chưa deploy `firestore.rules` lên project thật và chưa bật Enforcement App
  Check; chưa kiểm thử App Check token thật trên Android/iOS/thiết bị thật.
- Bộ test Security Rules chạy với emulator, không thay thế kiểm thử xâm nhập và
  không kiểm tra giới hạn Firestore thật (quota, kích thước tài liệu tối đa của
  Firestore, đồng thời nhiều thiết bị).
- `deletedAt` có thể được đặt lại `null` để hỗ trợ khôi phục lịch sử; create bản
  ghi cho phép `revision >= 1` để không chặn đồng bộ nếu bản Firestore bị xóa
  ngoài luồng.
- Chưa có backend kiểm tra chữ ký/áp quyền server-side; xem
  `docs/security/THREAT_MODEL.md`.
