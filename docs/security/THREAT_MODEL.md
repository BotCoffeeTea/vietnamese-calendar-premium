# Threat model – Firebase Auth + Firestore E2EE

Tài liệu này mô tả mô hình mối đe dọa cho phần đồng bộ Firebase của **Lịch
Việt Nam Premium** sau khi bổ sung Firestore Security Rules, Firebase App Check
và bộ test Security Rules chạy bằng Firebase Emulator Suite. Đây là đánh giá của
nhóm phát triển, **chưa phải kiểm thử xâm nhập độc lập** và chưa thay thế việc
kiểm thử với một Firebase project thật.

Xem thêm:

- `docs/security/E2EE_DESIGN.md` – thiết kế mã hóa đầu cuối, khóa và envelope.
- `docs/security/FIRESTORE_RULES.md` – quy tắc Firestore, giới hạn dữ liệu và
  cách chạy emulator/Security Rules tests.
- `docs/security/SECURITY.md` – nguyên tắc bảo mật chung của Cloudflare/ứng
  dụng.
- `docs/sync/FIRESTORE_SYNC.md` – luồng đồng bộ và các đánh đổi đã biết.

## Tài sản cần bảo vệ

| Tài sản | Nơi lưu | Mức độ nhạy cảm |
| --- | --- | --- |
| Sự kiện, ghi chú, nhắc việc, yêu thích, lịch sử đọc, bài văn khấn riêng, cài đặt | Firestore (bản mã) + SQLite local (plaintext) | Cao – dữ liệu cá nhân |
| Khóa vault 256-bit | Secure Storage trên thiết bị; bọc trong envelope trên Firestore | Rất cao |
| Khóa riêng thiết bị (Ed25519/X25519) | Secure Storage trên thiết bị | Rất cao |
| Khóa khôi phục 160-bit | Người dùng giữ (hiển thị một lần); Firestore chỉ có envelope | Rất cao |
| Mã liên kết một lần | Hiển thị một lần; Firestore chỉ có `codeHash` (SHA-256) | Cao |
| Danh sách thiết bị, public key, thời điểm, trạng thái thu hồi | Firestore (metadata) | Trung bình |
| Firebase UID, email/tên Google (nếu có), token Google/Firebase | Firebase Auth + thiết bị | Trung bình |
| `firebase_config.json` (apiKey/appId/projectId) | Máy build (gitignore) | Công khai phía client |

Firestore **không nhận plaintext** sự kiện/ghi chú/nhắc việc/cài đặt và không
nhận khóa vault, khóa riêng thiết bị hay khóa khôi phục. Máy chủ Firestore và
người có quyền đọc Firestore nhìn thấy bản mã, metadata và kích thước bản ghi.

## Ranh giới tin cậy

```
Người dùng
   |
   v
Thiết bị Android/iOS (Flutter)
   |-- Secure Storage: khóa vault, khóa riêng thiết bị
   |-- SQLite: dữ liệu ứng dụng (plaintext)
   |
   | Google Sign-In -> Firebase Auth (UID)
   | App Check token (Play Integrity / DeviceCheck / debug trong thử nghiệm)
   v
Firestore (Security Rules + App Check enforcement nếu bật trên Console)
   |-- users/{uid}/vaults/{vaultId}/...
   |-- chỉ bản mã + metadata, không plaintext
   v
Google ID token -> Xác định UID; Firestore Security Rules tin UID này
```

- **Thiết bị** là ranh giới mã hóa: plaintext chỉ tồn tại trên thiết bị. Thiết
  bị bị chiếm quyền (root/jailbreak, malware, đọc Secure Storage khi đang mở
  khóa) có thể đọc/ghi dữ liệu của người dùng.
- **Firebase Auth** xác định UID; Security Rules chỉ tin `request.auth.uid` và
  không tự kiểm tra lại danh tính người dùng ngoài token Firebase hợp lệ.
- **Firestore Security Rules** kiểm tra ai được đọc/ghi đường dẫn nào, kiểu dữ
  liệu, trường bắt buộc, kích thước, trường bất biến và quan hệ cha/thiết bị.
  Rules **không đọc được plaintext** và không thể xác minh chữ ký Ed25519.
- **Firebase App Check** (Play Integrity trên Android, DeviceCheck trên
  iOS/macOS, debug provider trong thử nghiệm) giúp giảm client giả mạo, nhưng chỉ
  có hiệu lực cưỡng chế khi bật *Enforcement* cho Firestore trong Firebase
  Console (không nằm trong repo).
- **Google Sign-In / Firebase Auth** là điều kiện để có UID; ứng dụng vẫn chạy
  offline khi chưa đăng nhập hoặc chưa cấu hình Firebase.

## Tác nhân và mối đe dọa

| # | Tác nhân / kịch bản | Hậu quả nếu không có biện pháp | Biện pháp hiện có |
| --- | --- | --- | --- |
| T1 | Client chưa đăng nhập đọc/ghi Firestore | Lộ metadata, ghi rác, sửa dữ liệu | Rules mặc định từ chối; chỉ chủ UID đã xác thực (`request.auth.uid == uid`) được đọc/ghi dưới `users/{uid}` |
| T2 | Người dùng đã đăng nhập (UID khác) đọc/ghi dữ liệu của UID khác | Lộ bản mã/metadata của người khác, sửa dữ liệu người khác | Mọi `match` nằm dưới `users/{uid}` và kiểm tra `isOwner(uid)`; không có `allow read, write: if request.auth != null` chung |
| T3 | Client bị sửa ghi lên Firestore trường giả mạo/rác | Dữ liệu sai kiểu làm hỏng đồng bộ, ghi đè quyền sở hữu, phình dữ liệu | Rules kiểm tra `hasOnly`/`hasAll`, kiểu, giới hạn kích thước, UUID v5, `recordType` khớp prefix `recordId`; bắt buộc trường bất biến |
| T4 | Client tự sửa trường quản trị/quyền sở hữu | Mạo nhận thiết bị tạo vault, sửa `createdAt`/`uuid`/`recordType`, làm sai lịch sử/khóa | Rules bắt buộc bất biến: vault `createdAt`, `createdByDeviceId`, `schemaVersion`, `cryptoVersion`; device `deviceId`, `createdAt`, `identityPublicKey`, `exchangePublicKey`; record `uuid`, `recordType`, `schemaVersion`; link `linkId`, `codeHash`, `createdByDeviceId`, `createdAt`, `expiresAt`; link không tăng `attemptsLeft`, không gỡ `usedAt`/xác nhận/thiết bị mới đã gắn; device chỉ bỏ thu hồi khi có envelope mới khác envelope cũ và thiết bị đang hoạt động khác ghi `restoredAt`/`restoredByDeviceId` (khi còn bị thu hồi thì envelope/khóa và `revokedAt` giữ nguyên) |
| T5 | Replay / hạ revision / tạo bản ghi không theo chuỗi / sửa metadata bản mã | Ghi đè bản mới bằng bản cũ, xung đột khó phát hiện, hiển thị sai/sửa metadata bản mã | Update record bắt buộc `revision == revision cũ + 1`; create có `revision >= 1`; update vault bắt buộc `updatedAt` không giảm; AAD v2 ràng buộc `vaultId`, `recordType`, `recordId`, `schemaVersion`, `cryptoVersion`, `revision` và `deletedAt` nên sửa metadata hoặc chuyển bản mã sang vault/record khác làm AEAD thất bại và báo lỗi rõ (bản ghi cũ AAD v1 chỉ ràng buộc `vaultId`/`recordId`/`recordType`/`schemaVersion` và được đối chiếu `deletedAt` với plaintext) |
| T6 | Client ghi bản ghi khi thiết bị chưa đăng ký hoặc đã bị thu hồi | Thiết bị bị thu hồi vẫn ghi đè dữ liệu; bản ghi không gắn thiết bị hợp lệ | Rules yêu cầu vault tồn tại, tài liệu thiết bị tồn tại và `revokedAt == null` cho `records`, `syncMetadata`, tạo link; yêu cầu thiết bị xác nhận còn hoạt động khi xác nhận link và thiết bị mới đã đăng ký khi dùng link |
| T7 | Mã liên kết bị dò/ghi đè/quay vòng | Mạo nhận thiết bị mới, mở khóa vault cho thiết bị lạ | Rules: `codeHash` SHA-256 64 hex; TTL tối đa 10 phút; tối đa 5 lượt thử, không tăng; `revision` bắt đầu 1, mỗi cập nhật tăng đúng 1; `joiner*`/`approver*`/`signature`/`envelope`/`approvedAt`/`approvalNonce`/`usedAt` gắn một lần; xác nhận lần đầu cần `approvalNonce`; phải có envelope + chữ ký + được duyệt trước khi dùng; client kiểm tra mã/hạn/lượt thử và tiêu mã trong giao dịch nguyên tử (claims/consume), mã 12 ký tự (56 bit) từ CSPRNG, mã cũ 8 ký tự còn hạn vẫn nhận |
| T8 | Client ghi quá kích thước/trường lạ để phình Firestore hoặc làm hỏng bộ giải mã | Tốn dung lượng, lỗi đồng bộ | Giới hạn `ciphertext` ≤ 200.000 ký tự, `nonce` ≤ 64, tên thiết bị ≤ 128, public key/chữ ký/envelope có giới hạn; `hasOnly` chặn trường lạ |
| T9 | Kẻ đọc dữ liệu Firestore | Thấy metadata, bản mã, kích thước, thời điểm | E2EE: không có plaintext/khóa vault/khóa khôi phục; xem giới hạn metadata bên dưới |
| T10 | Kẻ đoán/sửa mã liên kết hoặc challenge | Mạo nhận xác nhận thiết bị | Thiết bị cũ ký challenge v2 bằng Ed25519, ràng buộc approverDeviceId, joinerDeviceId, public key trao đổi, challenge, revision, băm envelope và nonce xác nhận một lần; thiết bị mới xác minh chữ ký bằng public key thiết bị cũ (chưa bị thu hồi), từ chối revision link nhỏ hơn lúc gửi yêu cầu hoặc nonce đã dùng; `codeHash` chỉ lưu băm, TTL 10 phút, 5 lượt thử, mã 12 ký tự (56 bit) từ CSPRNG |
| T11 | Thiết bị bị thu hồi vẫn dùng token Firebase còn hiệu lực | Có thể đọc/ghi/xóa tài liệu của chính UID, tự bỏ thu hồi | Rules chặn ghi `records`/`syncMetadata`/link mới từ thiết bị có `revokedAt != null`; thiết bị bị thu hồi không tự đặt lại `revokedAt: null` hay sửa envelope/khóa của chính nó, chỉ bỏ thu hồi được khi có envelope mới và thiết bị đang hoạt động khác ghi `restoredAt`/`restoredByDeviceId`; **còn hạn chế**: client cùng UID vẫn đọc/xóa được tài liệu và rules không xác minh chữ ký Ed25519 (xem rủi ro còn lại) |
| T12 | Client giả mạo không qua ứng dụng thật | Spam/DoS Firestore bằng request hợp lệ | Firebase App Check (Play Integrity/DeviceCheck) trên client; cần bật Enforcement trên Firebase Console để có hiệu lực |
| T13 | Rollback phía máy chủ/phát lại bản ghi cũ | Thiết bị nhận bản cũ, khó phát hiện | Engine đối chiếu revision/updatedAt/deletedAt với bản đã biết khi đọc/hợp nhất, từ chối bản cũ hoặc sửa metadata (revision giảm/nhảy bậc, updatedAt/deletedAt lùi, tombstone hồi sinh), ghi lý do vào chẩn đoán, giữ dữ liệu local và lịch sử để khôi phục; rules bắt `revision == cũ + 1`, `updatedAt` không giảm, `deletedAt` hợp lệ/không lùi; AAD v2 ràng buộc revision/deletedAt; chưa có minh chứng công khai chống rollback máy chủ |
| T14 | Xóa tài khoản nhưng còn dữ liệu Firestore / xóa khi chưa xác thực lại | Dữ liệu còn sót theo UID hoặc tài khoản bị xóa khi phiên không còn hợp lệ | `deleteAccountAndCloudData` yêu cầu xác thực lại bằng Google trước; nếu hủy/thất bại/cần đăng nhập gần đây/đăng xuất giữa chừng/mất mạng thì không xóa Firestore hay dữ liệu đồng bộ local, giữ trạng thái yêu cầu xác thực lại và cho thử lại; khi thành công mới xóa subcollection theo UID, gọi `User.delete()` rồi xóa dữ liệu đồng bộ local (giữ dữ liệu ứng dụng trên máy); rules cho phép chủ UID xóa tài liệu của mình |
| T15 | Secret bị commit (khóa ký, service account, `.env`, debug token) | Lộ bí mật | `.gitignore`, `tool/security_check.py` quét mẫu bí mật/tệp ký và workflow Security Audit; debug token App Check chỉ đăng ký trên Console, không commit |
| T16 | Phụ thuộc không khóa/không rõ nguồn hoặc thiếu giấy phép dữ liệu | Rủi ro chuỗi cung ứng, vi phạm quyền nội dung | `tool/security_check.py` kiểm tra ràng buộc phụ thuộc (pub.dev, không `git`/`path`/`dependency_overrides`), `package.json`, nguồn/quyền dữ liệu trong `docs/`; Security Audit quét secret + phụ thuộc + giấy phép và `npm audit` |

## Biện pháp đã triển khai

- **`firestore.rules`**: rules_version 2, mặc định từ chối; chỉ chủ UID đã xác
  thực; kiểm tra kiểu/kích thước/trường bắt buộc; trường bất biến; quan hệ
  vault → thiết bị → bản ghi/metadata/links; revision tăng đúng 1 khi cập nhật
  bản ghi; `tombstone` khớp `deletedAt`; liên kết một lần có TTL và lượt thử.
- **Xoay khóa vault**: sinh khóa vault 256-bit mới, mã hóa lại toàn bộ bản ghi
  bằng khóa mới, bọc lại envelope cho mọi thiết bị còn hoạt động, tăng
  `keyEnvelopeVersion` và giữ lịch sử `source: 'rotation'`; journal trong Secure
  Storage để hoàn tất khi mất mạng/đóng app; thiết bị bị thu hồi không được bọc
  lại và bị chặn bởi `revokedAt`.
- **Nhật ký và chẩn đoán đồng bộ**: lưu local trong `sync_metadata` (thời điểm,
  trạng thái, lỗi đã phân loại, không lưu token/khóa/plaintext), xóa khi xóa
  tài khoản; bản sao chép chẩn đoán chỉ gồm thời điểm, trạng thái, bộ đếm, App
  Check bật/debug, thiết bị hiện tại và lịch sử gần đây, không gồm mã App
  Check, khóa hay nội dung cá nhân.
- **Nhiều vault cho một UID**: mỗi vault dưới `users/{uid}/vaults/{vaultId}` có
  khóa/envelope/thiết bị/bản ghi riêng; tên vault tùy chọn 1..80 ký tự; tạo
  vault mới sinh khóa riêng và bọc envelope cho thiết bị; đổi tên giữ nguyên
  khóa; xóa vault (sau xác nhận đã có khóa khôi phục/mã liên kết) xóa toàn bộ
  subcollection và dữ liệu sync local của vault đó; bản ghi sync/lịch sử/xung
  đột local tách theo `vault_id` (schema v4), dữ liệu ứng dụng trên máy vẫn
  dùng chung.
- **Đồng bộ tăng dần**: mốc đồng bộ lưu local theo vault kèm bản đồ
  `revisions` (recordId → revision) lấy từ Firestore/bản đã đẩy; sau lần đọc đầy
  đủ, chỉ đọc bản ghi có `updatedAt >= mốc` và đẩy sửa local bằng
  `expectedRevision` đã biết; phát hiện lệch đồng hồ qua `syncMetadata` của thiết
  bị khác (dung sai 5 phút), mốc tương lai hoặc bản ghi có `updatedAt` vượt giờ
  máy để đọc đầy đủ, vẫn đọc đầy đủ định kỳ sau 10 lần/sau 24 giờ để phát hiện
  lệch đồng hồ, tombstone hoặc bản ghi bị xóa cứng; không đổi schema công khai
  và không nới quyền Security Rules (đọc `syncMetadata` dùng quyền chủ UID hiện
  có).
- **`firebase.json`**: trỏ `firestore.rules` cho Firestore Emulator và deploy.
- **`tool/firestore_rules_test.mjs`**: bộ test Security Rules với
  `@firebase/rules-unit-testing` chạy trong Firebase Emulator Suite, kiểm tra
  trường hợp được phép/từ chối, sai kiểu, thiếu trường, thừa trường, sửa trường
  quản trị, vượt kích thước, thiết bị chưa đăng ký/bị thu hồi và vòng đời mã
  liên kết.
- **`FirebaseBootstrap` + `FirebaseClientConfig`**: bật Firebase App Check
  (`FIREBASE_APP_CHECK_ENABLED`, mặc định bật khi đã cấu hình Firebase) với
  Play Integrity/DeviceCheck hoặc debug provider
  (`FIREBASE_APP_CHECK_DEBUG`); lỗi App Check không làm hỏng ứng dụng offline.
- **Workflow**: `firebase-emulator.yml` chạy smoke test Auth + Firestore và
  Security Rules tests; `security-audit.yml` chạy kiểm tra secret, phụ thuộc,
  giấy phép và `npm audit`, kèm Flutter/backend tests; `flutter-test.yml` kiểm
  tra định dạng Dart (không còn bước báo lỗi tạm) và test.
- **Tài liệu**: `docs/security/FIRESTORE_RULES.md`, tài liệu này và cập nhật
  `E2EE_DESIGN.md`, `FIREBASE_ARCHITECTURE.md`, `FIRESTORE_SYNC.md`,
  `ANDROID_IOS_SYNC_TESTS.md`, `docs/release/STATUS.md`,
  `docs/release/RELEASE_NOTES.md`.

## Bằng chứng kiểm thử đã có

Trên commit `51fa7cf`:

- Firebase Emulator `#89`:
  <https://github.com/BotCoffeeTea/vietnamese-calendar-premium/actions/runs/51221178532>
  — smoke test Auth + Firestore và 29/29 test Firestore Security Rules pass
  (0 fail, gồm `recordType = prayer`, tên vault, nhiều vault, truy vấn
  `updatedAt`, `updatedAt` không giảm/`deletedAt` hợp lệ/không lùi khi xóa tiếp,
  thiết bị bị thu hồi không tự bỏ thu hồi hay sửa envelope/khóa, không sửa được
  thiết bị khác, `cryptoVersion` v2 cho AAD ràng buộc metadata và kiểm tra
  revision liên kết tăng đúng 1/xác nhận lần đầu cần `approvalNonce`) với `firebase`
  ^13.5.1, `@firebase/rules-unit-testing` 6.0.0, Node 24, Java 25.
- CI `#121`:
  <https://github.com/BotCoffeeTea/vietnamese-calendar-premium/actions/runs/51221178372>
  — `flutter analyze` (120 info/warning không chặn), bước `Format check` bắt buộc,
  191 test Flutter (gồm 5 test mốc đồng bộ mới — A có đồng hồ nhanh hơn B và A
  có đồng hồ chậm hơn B vẫn nhận bản ghi B sửa nhờ phát hiện lệch đồng hồ qua
  `syncMetadata` rồi đọc đầy đủ, bản ghi sửa đúng bằng mốc vẫn được đọc tăng
  dần, tắt mạng rồi bật lại không mất mốc/không bỏ sót cập nhật, lệch đồng hồ
  không hồi sinh tombstone; 8 test tự đồng bộ mới — tín hiệu sau khi ghi local,
  debounce/gộp thay đổi, tắt mạng rồi bật lại, foreground, token hết hạn thử lại
  có backoff giới hạn, đăng xuất/đăng nhập lại, chưa cấu hình Firebase và không
  chạy đồng bộ trùng; 5 test xóa tài khoản với xác thực lại; 4 test mã liên kết
  an toàn hơn; 4 test chống phát lại/sửa revision/metadata; 3 test AAD v2, 11 test
  sự kiện trong năm, 2 test thu hồi thiết bị tự xoay khóa vault, 9 test lịch âm
  năm, 6 test tìm ngày tốt theo việc, 58 test đồng bộ Firebase, 4 test Tổng quan
  hôm nay, 13 test bộ lọc sự kiện trong tab Lịch, 19 test nhắc lịch theo múi giờ,
  13 test lọc/sắp xếp sự kiện trong tab Sự kiện) và 13 test backend pass.
- Security Audit `#81`:
  <https://github.com/BotCoffeeTea/vietnamese-calendar-premium/actions/runs/51221178403>
  — `tool/security_check.py` (secret, phụ thuộc, giấy phép/nguồn dữ liệu) pass,
  `npm audit` pass, Flutter và backend tests pass.

Trước đó trên commit `33d4d3b`: CI `#117` (186 test Flutter), Security Audit `#77`
và Firebase Emulator `#85` (29/29 test rules) đã pass; trên `1ef7a69`: CI `#113` (178 test Flutter), Security Audit `#73`
và Firebase Emulator `#81` (29/29 test rules) đã pass; trên `d1e5df6`: CI `#110` (173 test Flutter), Security Audit `#70`
và Firebase Emulator `#78` (29/29 test rules) đã pass; trên `3c06479`: CI `#106` (169 test Flutter), Security Audit `#66`
và Firebase Emulator `#74` (28/28 test rules) đã pass; trên `465cec9`: CI `#101` (165 test Flutter), Security Audit `#61`
và Firebase Emulator `#69` đã pass; trên commit `e039da3`: CI `#98` (162 test Flutter), Security Audit `#58`
và Firebase Emulator `#66` đã pass; trên commit `3008f8d`: CI `#92` (151 test
Flutter), Security Audit `#52`
và Firebase Emulator `#60` đã pass; trên commit `283278e`: CI `#89` (149 test
Flutter), Security Audit `#49`
và Firebase Emulator `#57` đã pass; trên commit `b757d5a`: CI `#85` (140 test
Flutter), Security Audit `#45`
và Firebase Emulator `#53` đã pass; trên commit `86af6a9`: CI `#79` (134 test
Flutter), Security Audit `#39` và Firebase Emulator `#47`; trên `2c3ef40`:
CI `#75` (121 test Flutter), Security Audit `#35`
và Firebase Emulator `#43` đã pass; trên `b7cd2cf`: CI `#70` (102 test Flutter),
Security Audit `#30` và Firebase Emulator `#38`; trên `36eded4`: CI `#66`
(89 test Flutter), Security Audit `#26` và Firebase Emulator `#34`; trên
`4b3f149`: CI `#62` (85 test Flutter), Security Audit `#22` và Firebase
Emulator `#30`.

Các bằng chứng này chứng minh rules biên dịch và hoạt động đúng trên emulator
với các kịch bản kiểm thử trong `tool/firestore_rules_test.mjs`; chúng **không**
chứng minh App Check token thật, Enforcement trên Firebase Console, hộp thoại
Google Sign-In thật hay đồng bộ trên hai thiết bị thật.

## Rủi ro còn lại (chưa được giải quyết bởi bước này)

1. **Chưa chạy với Firebase project thật, chưa kiểm thử trên thiết bị thật**:
   các kiểm tra mới dùng Firebase Emulator Suite và Firestore giả trong test
   Flutter. Chưa có bằng chứng về App Check token thật (Play Integrity,
   DeviceCheck) hay hộp thoại Google Sign-In trên thiết bị.
2. **App Check chưa được cưỡng chế trong repo**: Enforcement là cấu hình trên
   Firebase Console cho từng dịch vụ (Firestore). Chưa có bằng chứng đã bật
   Enforcement; nếu chưa bật, client không có token App Check vẫn gọi được.
3. **Rules không xác minh chữ ký Ed25519 của thiết bị**: chữ ký duyệt liên kết
   được kiểm tra trên thiết bị mới; Firestore chỉ kiểm tra cấu trúc/tồn tại. Một
   client bị sửa trong cùng UID có thể ghi chữ ký giả nếu có quyền ghi.
4. **Thiết bị bị thu hồi vẫn còn token Firebase Auth**: rules chặn ghi bản
   ghi/metadata/link mới khi tài liệu thiết bị có `revokedAt != null`, nhưng
   không xác thực được request đến từ thiết bị nào; client cùng UID vẫn đọc/xóa
   được tài liệu (quy tắc `allow delete` cho chủ UID). Rules không cho thiết bị
   bị thu hồi tự đặt lại `revokedAt: null` hay sửa envelope/khóa của chính nó:
   bỏ thu hồi cần `encryptedKeyEnvelope` mới khác envelope cũ,
   `keyEnvelopeWrappedBy == restoredByDeviceId`, `restoredByDeviceId` là thiết
   bị đang hoạt động khác (`restoredAt == lastSeenAt >= revokedAt` cũ). Vì
   rules không xác minh chữ ký Ed25519 và không biết request đến từ thiết bị
   nào, client cùng UID vẫn có thể tự ghi các trường đánh dấu đó khi biết
   `deviceId` của thiết bị đang hoạt động, và rules không kiểm tra được
   envelope mới chứa khóa vault thật; ứng dụng hiện chưa ghi
   `restoredAt`/`restoredByDeviceId` khi xác minh lại nên cần bổ sung trước
   khi deploy rules. Muốn chặn hoàn toàn cần backend xác thực hoặc thu hồi token
   Firebase Auth (cần quản trị/Admin SDK).
5. **`deviceId` không đủ xác thực**: `deviceId = SHA-256(public key)[0..16]` và
   nằm trên Firestore; bảo vệ dựa vào Firebase Auth UID, App Check và các khóa
   riêng trong Secure Storage. Thiết bị mới có thể yêu cầu tham gia vault bằng
   mã liên kết (12 ký tự/56 bit, hạn 10 phút, tối đa 5 lượt thử, nhận mã/trừ
   lượt thử/tiêu mã trong giao dịch nguyên tử, trừ chữ ký v2 ràng buộc
   deviceId/envelope/revision và nonce một lần); chưa có chứng minh sở hữu khóa
   riêng phía máy chủ. Rules chỉ kiểm tra kiểu/revision/nonce không đổi chứ
   không xác minh chữ ký hay giữ lịch sử nonce; danh sách nonce đã dùng lưu local
   theo vault (tối đa 20) nên thiết bị mới cài lại không còn danh sách cũ, và
   liên kết đã xác nhận từ phiên bản trước (không có `approvalNonce`) vẫn xác
   minh bằng chữ ký v1.
6. **Revocation và xoay khóa vault**: thu hồi thiết bị tự động xoay khóa vault
   (khóa mới, mã hóa lại bản ghi, bọc lại envelope cho thiết bị còn hoạt động,
   tăng `keyEnvelopeVersion`, lưu lịch sử) nên thiết bị bị thu hồi chỉ còn khóa
   cũ (đã có trước đó) và envelope cũ; nó không giải mã được bản ghi mới, chỉ
   đọc được lịch sử cũ nếu đã từng có khóa đó, và bị chặn đồng bộ bởi
   `revokedAt` do client kiểm tra (không ghi đè được khóa/envelope). Chữ ký
   Ed25519 của phê duyệt thiết bị mới không được Firestore Rules xác minh phía
   máy chủ. `recoveryKeyEnvelope` không được bọc lại khi xoay khóa vault (không
   có plaintext khóa khôi phục) nên khóa khôi phục cũ chỉ mở được khóa trước đó,
   người dùng cần tạo/đổi khóa khôi phục mới sau khi thu hồi/xoay. Trong lúc
   xoay khóa dở dang, thiết bị khác có thể gặp lỗi mã hóa tạm thời; chưa có khóa
   phân tán nên hai thiết bị xoay khóa cùng lúc có thể xung đột. Rules chỉ cho
   bỏ thu hồi khi có envelope mới và thiết bị đang hoạt động khác ghi
   `restoredAt`/`restoredByDeviceId` (và chặn sửa envelope/khóa khi còn bị thu
   hồi), nhưng không xác minh chữ ký Ed25519 hay biết request đến từ thiết bị
   nào; ứng dụng chưa ghi các trường đánh dấu này.
7. **Không chống rollback máy chủ / phát lại hoàn toàn**: rules ngăn hạ
   `revision` qua đường client hợp lệ và engine từ chối bản phát lại/sai
   metadata khi đọc/hợp nhất (revision nhỏ hơn hoặc bằng bản đã biết, nhảy bậc
   mà `updatedAt` không tăng, `updatedAt`/`deletedAt` lùi, tombstone bị hồi
   sinh), ghi lý do trong chẩn đoán và giữ bản local/lịch sử để khôi phục.
   Giới hạn: đọc tăng dần không thấy bản phát lại có `updatedAt` cũ hơn mốc cho
   tới lần đọc đầy đủ định kỳ; người có quyền ghi Firestore (ví dụ chủ project)
   vẫn có thể khôi phục ảnh chụp cũ hoặc sửa dữ liệu ngoài luồng rule; chưa có
   bằng chứng công khai hay timestamping do máy chủ ký.
8. **Metadata còn lộ**: UID, số vault, thời điểm tạo/cập nhật, kích thước bản
   mã, tên thiết bị, public key, trạng thái thu hồi, thời điểm hết hạn mã liên
   kết, lịch sử bản ghi (revision) vẫn thấy được trên Firestore.
9. **`deletedAt` có thể được đặt lại `null` khi cập nhật bản ghi** (để hỗ trợ
   khôi phục phiên bản cũ từ lịch sử): tombstone không vĩnh viễn; rules chỉ
   kiểm tra `tombstone` khớp `deletedAt` và revision tăng đúng 1.
10. **Create bản ghi cho phép `revision >= 1`** (không bắt buộc đúng 1) để
    đồng bộ tiếp tục được nếu bản trên Firestore bị xóa ngoài luồng trong khi
    bản local còn lịch sử; đây là đánh đổi có chủ đích, update vẫn bắt buộc
    tăng đúng 1.
11. **Chưa kiểm thử xâm nhập độc lập**, chưa đo hiệu năng/chi phí Firestore,
    chưa kiểm tra giới hạn dung lượng/ghi đồng thời trên project thật.
12. **Debug token App Check** phải tự đăng ký trên Firebase Console và không
    được dùng cho bản phát hành; tài liệu chỉ hướng dẫn quy trình, repo không
    chứa token thật.
13. **Kiểm tra phụ thuộc/giấy phép trong `tool/security_check.py`** là kiểm tra
    tĩnh theo chính sách (khóa phiên bản, nguồn pub.dev, trường license/nguồn
    tài liệu), không thay thế tư vấn pháp lý hay quét CVE đầy đủ; `npm audit`
    chỉ quét phụ thuộc Node của bộ test Security Rules.
14. **Nhiều vault**: mỗi vault có khóa/envelope/thiết bị/bản ghi riêng, nhưng
    thiết bị chưa có khóa của vault do thiết bị khác tạo phải nhận khóa bằng
    khóa khôi phục/mã liên kết trước khi giải mã; tạo/đổi tên/xóa vault cần
    mạng; dữ liệu ứng dụng trên máy dùng chung giữa các vault; journal xoay
    khóa vault hiện chỉ một vault đang chờ; chưa kiểm thử trên thiết bị thật.
15. **Đồng bộ tăng dần dựa trên `updatedAt` của thiết bị ghi**: mốc đồng bộ lưu
    thêm bản đồ `revisions` lấy từ Firestore/bản đã đẩy và engine phát hiện lệch
    đồng hồ qua `syncMetadata` của thiết bị khác (dung sai 5 phút), mốc tương lai
    hoặc bản ghi có `updatedAt` vượt giờ máy để đọc đầy đủ; lệch nhỏ hơn 5 phút
    không kích hoạt đọc đầy đủ nên bản ghi có đồng hồ chậm hơn mốc vẫn có thể bị
    bỏ sót cho tới lần phát hiện lệch đồng hồ hoặc lần đọc đầy đủ định kỳ (10 lần
    hoặc 24 giờ); bản ghi đúng bằng mốc được đọc lại ở ranh giới; metadata thiết
    bị khác cũ hoặc lệch xa có thể gây đọc đầy đủ thường xuyên (tốn đọc hơn); chi
    phí đọc tăng dần gồm các bản ghi đổi/tombstone cộng một lượt đọc metadata mỗi
    thiết bị, còn đọc đầy đủ đọc toàn bộ `records` của vault; kiểm tra chống phát
    lại và Rules `updatedAt` vẫn dựa trên đồng hồ thiết bị ghi nên sửa cùng bản
    ghi từ thiết bị đồng hồ nhanh có thể bị từ chối; chưa đo chi phí/độ trễ hay
    kiểm thử trên project/thiết bị thật.
16. **Bản ghi cũ dùng AAD v1**: bản ghi chưa được cập nhật hoặc xoay khóa vẫn
    dùng AAD v1 nên `revision`, `cryptoVersion` không nằm trong AAD (riêng
    `deletedAt` vẫn được đối chiếu với plaintext); bản ghi được cập nhật hoặc
    xoay khóa (kể cả bản ghi đã xoay khóa dở dang bằng AAD v1) sẽ chuyển sang
    AAD v2. Bản sao lưu cục bộ là plaintext không chứa bản mã Firestore; sau
    khi khôi phục hoặc nhập vault Cloudflare cũ, lần đồng bộ kế tiếp mã hóa bản
    ghi bằng AAD v2.
17. **Xóa tài khoản cần xác thực lại**: luồng xóa yêu cầu xác thực lại bằng
    Google trước và giữ nguyên dữ liệu Firestore/local khi hủy, thất bại, cần
    đăng nhập gần đây, đăng xuất giữa chừng hoặc mất mạng. Giới hạn: xác thực
    lại mới kiểm thử với cổng xác thực giả (chưa chạy hộp thoại Google thật hay
    trên thiết bị); nếu `User.delete()` vẫn báo cần đăng nhập gần đây sau khi dữ
    liệu Firestore đã bị xóa thì dữ liệu trên máy vẫn được giữ để thử lại (cần
    xóa tài khoản Auth ở lần sau).
