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
| Vault key (256-bit) | Secure Storage (`sync_vault_key`) | Dùng chung với SyncService Cloudflare để giữ nguyên vault khi chuyển đổi; xoay khóa vault thì thay bằng khóa mới |
| Vault key version | Secure Storage (`sync_vault_key_version`) | Phiên bản `keyEnvelopeVersion` khớp với khóa vault local |
| Journal xoay khóa vault | Secure Storage (`sync_vault_key_rotation_pending`) | JSON `{vaultId, oldKey, newKey, oldVersion, newVersion, startedAt}` để hoàn tất xoay khóa sau khi mất mạng/đóng app |
| Vault ID | Secure Storage (`sync_vault_id`) + sổ vault `sync_vault_registry_<uid>` | 128-bit ngẫu nhiên; mỗi UID có thể có nhiều vault, mỗi vault có khóa/envelope riêng |
| Vault name | Firestore `vaults/{vaultId}.name` (tùy chọn) | Tên hiển thị do người dùng đặt (1..80 ký tự); vault cũ chưa có tên hiển thị “Vault chính” |
| Device key (Ed25519 + X25519) | Secure Storage (`sync_identity_seed`, `sync_exchange_seed`) | Cùng khóa với Cloudflare cũ; khóa Ed25519 ký challenge duyệt thiết bị mới |
| Device ID | `sha256(identity public key)` lấy 16 byte đầu | Không được dùng làm bằng chứng xác thực |
| Key envelope | Firestore `vaults/{vaultId}.encryptedKeyEnvelope` + `devices/{deviceId}.encryptedKeyEnvelope` | Bọc vault key cho từng thiết bị, không chứa plaintext; có thể được thiết bị khác bọc lại (`keyEnvelopeWrappedBy`); khi xoay khóa vault được bọc lại bằng khóa mới cho mọi thiết bị còn hoạt động |
| Recovery key | **Không lưu plaintext**; envelope trên `vaults/{vaultId}.recoveryKeyEnvelope` | Khóa 160-bit CSPRNG, hiển thị một lần, có xác nhận đã lưu; bọc vault key bằng HKDF-SHA-256 + AES-256-GCM; đổi khóa thì tạo envelope mới |

Không dẫn xuất khóa từ Gmail, Firebase UID hay access token Google.

## Mã hóa bản ghi

- Plaintext: JSON `{uuid, recordId, recordType, entityId, fields}`; `uuid` là
  UUID ổn định suy ra từ `recordId` (không dùng UID/Gmail), `recordType` gồm
  `event`, `reminder`, `note`, `favorite`, `history`, `prayer`, `settings`.
- Phiên bản mã hóa: bản mới dùng AAD v2 và `cryptoVersion` v2
  (`aes-256-gcm-v2` mặc định hoặc `xchacha20-poly1305-v2`); bản ghi cũ
  `aes-256-gcm-v1`/`xchacha20-poly1305-v1` vẫn giải mã được bằng AAD v1 và
  được ghi lại bằng AAD v2 ở lần cập nhật hoặc xoay khóa vault kế tiếp.
- AAD v2:
  `lichviet-firebase-record-v2|<vaultId>|<recordType>|<recordId>|<schemaVersion>|<cryptoVersion>|<revision>|<deletedAt>`
  (deletedAt rỗng khi chưa xóa) → ràng buộc mọi metadata: chuyển bản mã sang
  vault/record khác, đổi loại, đổi schema/cryptoVersion, sửa revision hay sửa
  `deletedAt` đều làm xác minh toàn vẹn thất bại.
- AAD v1 (bản ghi cũ):
  `lichviet-firebase-record-v1|<vaultId>|<recordId>|<recordType>|<schemaVersion>`
  → không ràng buộc `revision`, `cryptoVersion`, `deletedAt`; khi giải mã vẫn
  đối chiếu `recordId/recordType/deletedAt` trả về với metadata Firestore.
- `nonce`: 12 byte ngẫu nhiên cho AES-256-GCM hoặc 24 byte cho
  XChaCha20-Poly1305; mỗi lần mã hóa một nonce mới.
- `ciphertext` trên Firestore = base64(`cipherText || mac(16 byte)`).
- Khi giải mã: kiểm tra `schemaVersion`, `cryptoVersion` được hỗ trợ, giải mã
  AEAD với AAD theo `cryptoVersion`, rồi kiểm tra `recordId/recordType` và
  `deletedAt` (so với `deleted_at` trong plaintext) khớp metadata; sai khóa,
  bản mã hoặc metadata bị sửa → lỗi “Không giải mã hoặc xác minh toàn vẹn
  được bản ghi…”, không áp dụng dữ liệu sai.

## Chống phát lại và sửa metadata

- Khi đọc/hợp nhất, mỗi bản ghi Firestore được đối chiếu với bản đã biết gần
  nhất trong `firebase_sync_records` (revision, updatedAt, deletedAt, deviceId,
  schemaVersion, cryptoVersion) trước khi giải mã và áp dụng.
- Từ chối và ghi lý do (chỉ metadata, không có khóa/plaintext) khi:
  `revision` Firestore nhỏ hơn bản đã biết (phát lại bản cũ); cùng revision
  nhưng metadata/nội dung đã đổi; `revision` nhảy bậc mà `updatedAt` không
  tăng; `updatedAt` lùi; `deletedAt` lùi/không hợp lệ (`deletedAt <=
  updatedAt`, không trước lần cập nhật đã biết khi xóa mới); hoặc tombstone bị
  hồi sinh bằng bản cũ (bản đã biết đã xóa nhưng Firestore trả bản chưa xóa
  với revision <= đã biết).
- Giải mã AEAD/AAD v2 thất bại (sửa revision/metadata/bản mã) cũng được ghi
  lý do “Không giải mã hoặc xác minh toàn vẹn được” (trạng thái lỗi mã hóa);
  với bản ghi AAD v1 cũ, kiểm tra trước khi giải mã vẫn phát hiện revision
  giảm/nhảy bậc, updatedAt/deletedAt lùi và tombstone hồi sinh.
- Bản ghi bị từ chối không được áp dụng lên dữ liệu local; bản đã biết vẫn
  giữ trong `base` và được bảo đảm có trong lịch sử để “Khôi phục”; nếu người
  dùng khôi phục một phiên bản hợp lệ (local khác `base`), lần đồng bộ kế tiếp
  đẩy bản local lên revision kế tiếp của bản ghi Firestore để tự sửa.
- Lý do được lưu trong `firebase_sync_rejections` (tối đa 20, chỉ metadata:
  recordId, recordType, lý do, revision/updatedAt/deletedAt hai phía, thời điểm
  phát hiện), hiển thị trong màn hình nhật ký/chẩn đoán và phần sao chép chẩn
  đoán; trạng thái đồng bộ thành công kèm ghi chú số bản ghi bị từ chối.
- Security Rules bổ sung: cập nhật bản ghi phải có `updatedAt` không giảm,
  `deletedAt <= updatedAt`, `deletedAt` không lùi khi tiếp tục tombstone, bên
  cạnh `revision == revision cũ + 1` và các trường bất biến hiện có.

## Bọc khóa vault

- Shared secret = X25519(khóa riêng giao tiếp của thiết bị, khóa công khai của
  thiết bị nhận).
- Khóa bọc = HKDF-SHA-256(shared, info `lichviet-firebase-key-v1|<vaultId>|<deviceId>`).
- Envelope: `{algorithm, nonce, ciphertext, mac}`; Firestore chỉ thấy envelope.
- Thiết bị tạo vault tự bọc khóa cho mình (`keyEnvelopeWrappedBy = deviceId`).
- Khi đồng bộ, nếu envelope tồn tại, thiết bị giải bọc bằng khóa của thiết bị
  đã bọc (`keyEnvelopeWrappedBy`) và so với khóa local; không khớp → trạng thái
  “Lỗi mã hóa/giải mã” (trừ khi vault đã tăng `keyEnvelopeVersion` và khóa giải
  bọc khác khóa local — khi đó thiết bị nhận khóa mới sau xoay khóa vault).
- Thu hồi thiết bị tự động xoay khóa vault (xem mục dưới) nên thiết bị bị thu
  hồi không nhận envelope mới và chỉ còn khóa cũ. Đổi khóa khôi phục bọc lại
  envelope cho mọi thiết bị còn hoạt động (kể cả envelope tự bọc của mình).

## Xoay khóa vault

- Người dùng bấm “Xoay khóa vault” trên màn hình tài khoản (có hộp thoại xác
  nhận), hoặc thu hồi một thiết bị khác (ứng dụng tự động xoay khóa ngay sau khi
  đánh dấu `revokedAt`; thiết bị bị thu hồi được đánh dấu trước nên không nhận
  envelope mới). Engine sinh khóa vault 256-bit mới từ CSPRNG (khác khóa cũ), ghi journal
  xoay khóa vào Secure Storage trước khi ghi Firestore.
- Toàn bộ bản ghi hiện có (sự kiện, nhắc việc, ghi chú, yêu thích, lịch sử, bài
  văn khấn riêng, cài đặt) được giải mã bằng khóa cũ, mã hóa lại bằng khóa mới
  và ghi bằng giao dịch với `revision = revision cũ + 1`; giữ nguyên UUID,
  `recordType`, `tombstone`, `deletedAt`; mỗi bản ghi cũ được lưu vào lịch sử
  với `source = 'rotation'` để khôi phục được. Bản ghi được mã hóa lại luôn
  dùng AAD v2 (kể cả bản ghi đã được xoay khóa trước đó nhưng còn AAD v1);
  xung đột khi hợp nhất và khôi phục lịch sử đẩy revision mới cũng dùng AAD v2.
- Sau khi mã hóa lại bản ghi, engine bọc khóa mới cho mọi thiết bị còn hoạt
  động (`revokedAt == null`) và ghi envelope thiết bị (`keyEnvelopeWrappedBy =
  deviceId` đang xoay); thiết bị bị thu hồi không được bọc lại.
- Cuối cùng engine cập nhật `encryptedKeyEnvelope` của vault bằng khóa mới, tăng
  `keyEnvelopeVersion`, cập nhật `updatedAt` (không giảm) và giữ nguyên các
  trường bất biến (`createdAt`, `createdByDeviceId`, `schemaVersion`,
  `cryptoVersion`, trường khôi phục).
- Thiết bị còn hoạt động khác khi đồng bộ sẽ thấy `keyEnvelopeVersion` trên
  Firestore lớn hơn phiên bản local, giải bọc khóa mới và thay khóa/phiên bản
  local; nếu envelope chưa kịp bọc lại trong lúc đang xoay khóa thì tiếp tục
  dùng khóa cũ cho tới khi xoay xong.
- Mất mạng hoặc đóng app giữa chừng: journal trong Secure Storage cho phép lần
  đồng bộ sau (hoặc bấm xoay khóa lại) hoàn tất các bản ghi còn lại, bọc lại
  envelope thiết bị và cập nhật vault; dữ liệu local không bị mất.
- Thiết bị bị thu hồi vẫn giữ khóa cũ trong Secure Storage và envelope cũ trên
  Firestore nhưng không nhận envelope mới, không giải mã được các bản ghi mới và
  bị chặn đồng bộ bởi `revokedAt` (gồm cả không ghi đè khóa/envelope); muốn
  xác minh lại phải dùng khóa khôi phục mới hoặc mã liên kết (nhận khóa hiện
  tại).
- Giới hạn: lần xoay khóa vault không bọc lại `recoveryKeyEnvelope` vì không có
  plaintext khóa khôi phục; người dùng nên tạo/đổi khóa khôi phục mới sau khi
  xoay khóa vault hoặc thu hồi thiết bị (khóa khôi phục cũ chỉ mở được khóa
  vault trước đó). Chữ ký Ed25519 chưa được Firestore Rules xác minh phía máy
  chủ. Không có khóa phân tán giữa nhiều thiết bị; hai thiết bị xoay khóa cùng
  lúc có thể gây lỗi mã hóa tạm thời.

## Nhiều vault trên một UID

- Mỗi vault dưới `users/{uid}/vaults/{vaultId}` có khóa vault 256-bit, envelope,
  danh sách thiết bị, bản ghi và metadata riêng; không dùng chung khóa vault
  giữa các vault. Tạo vault mới sinh `vaultId` + khóa ngẫu nhiên mới và bọc
  envelope cho thiết bị hiện tại.
- Thiết bị lưu khóa/phiên bản/tên gần đúng của từng vault đã biết trong Secure
  Storage (`sync_vault_registry_<uid>`); khóa vault hiện tại vẫn nằm ở
  `sync_vault_key`/`sync_vault_id` để tương thích. Chọn vault chỉ đổi khóa hiện
  tại local; không cần gửi plaintext khóa lên Firestore.
- Tên vault là trường `name` tùy chọn trên vault doc (1..80 ký tự); vault cũ
  không có `name` vẫn hợp lệ và hiển thị “Vault chính”. Xóa vault xóa toàn bộ
  subcollection (thiết bị, bản ghi, metadata, mã liên kết) rồi xóa vault doc,
  sau khi người dùng xác nhận đã có khóa khôi phục hoặc mã liên kết.
- Mỗi vault có bản chụp sync/lịch sử/xung đột local riêng (schema SQLite v4,
  cột `vault_id`); dữ liệu ứng dụng trên thiết bị vẫn dùng chung.
- Giới hạn: thiết bị chưa có khóa của vault do thiết bị khác tạo phải nhận khóa
  bằng khóa khôi phục/mã liên kết trước khi giải mã; tạo/đổi tên/xóa vault cần
  mạng; journal xoay khóa vault hiện chỉ một vault đang chờ.

## Khóa khôi phục và thêm thiết bị mới

- Khóa khôi phục 160-bit sinh từ CSPRNG (`Random.secure()`), hiển thị một lần
  dưới dạng nhóm ký tự; người dùng phải xác nhận đã lưu. Plaintext không gửi
  lên Firestore; Firestore chỉ có `recoveryKeyEnvelope` (HKDF-SHA-256 +
  AES-256-GCM của vault key).
- Thêm thiết bị mới bằng khóa khôi phục: thiết bị mới tìm vault theo UID, giải
  bọc vault key, tự sinh khóa riêng mới và ghi tài liệu thiết bị của mình; không
  cần thiết bị cũ online.
- Thêm thiết bị mới bằng mã liên kết: mã 12 ký tự base32 CSPRNG (56 bit), hạn
  10 phút, tối đa 5 lượt thử; màn hình hiển thị rõ thời hạn và số phút còn lại;
  mã cũ 8 ký tự còn hạn vẫn được chấp nhận. Firestore chỉ lưu băm `codeHash`
  cùng `linkId`, không lưu plaintext. Việc kiểm tra mã/hạn/số lượt thử và trừ
  một lượt thử diễn ra trong giao dịch nguyên tử (`claimLinkJoin`) nên hai yêu
  cầu đồng thời không thể cùng nhận một mã hoặc cùng trừ vượt số lượt thử; mỗi
  lần cập nhật link tăng `revision` đúng 1. Thiết bị mới ghi public key +
  challenge (lưu trong yêu cầu local); thiết bị cũ ký challenge v2 bằng khóa
  riêng Ed25519, ràng buộc `approverDeviceId`, `joinerDeviceId`, public key trao
  đổi, `challenge`, revision của link, băm envelope và nonce xác nhận một lần
  (`approvalNonce`, ghi trong giao dịch), rồi bọc vault key cho public key của
  thiết bị mới và ghi `approverDeviceId`, `signature`, `encryptedKeyEnvelope`,
  `approvedAt`, `approvalNonce`, `revision`. Thiết bị mới kiểm tra chữ ký bằng
  public key của thiết bị cũ (chưa bị thu hồi), từ chối nếu revision link nhỏ
  hơn lúc gửi yêu cầu hoặc nonce đã dùng (danh sách nonce đã dùng lưu local
  theo vault, tối đa 20), rồi mới giải bọc khóa, đăng ký thiết bị và tiêu mã
  bằng giao dịch (`consumeLink`) để mã đã dùng không dùng lại lần thứ hai;
  `deviceId` một mình không được dùng làm bằng chứng xác thực. Liên kết đã xác
  nhận từ phiên bản trước (không có `approvalNonce`) vẫn xác minh bằng chữ ký
  v1; giới hạn: nonce một lần chỉ chống phát lại trên thiết bị mới đã tiêu mã
  (tối đa 20 nonce gần nhất), rules chỉ kiểm tra kiểu/revision/nonce chứ không
  xác minh chữ ký Ed25519 hay giữ lịch sử nonce trên máy chủ.
- Thiết bị bị thu hồi (`revokedAt`): không đồng bộ được nữa (kể cả offline rồi
  online lại); nếu thiếu tài liệu thiết bị mà local còn trạng thái đồng bộ thì
  không tự đăng ký lại, phải xác minh mới bằng khóa khôi phục hoặc mã liên kết.
- Xóa tài khoản: yêu cầu xác thực lại bằng Google trước; nếu hủy xác thực
  lại, xác thực lại thất bại/cần đăng nhập gần đây, phiên đăng xuất giữa chừng
  hoặc mất mạng thì không xóa dữ liệu Firestore và dữ liệu đồng bộ local, giữ
  trạng thái yêu cầu xác thực lại cho thử lại; khi thành công mới xóa dữ liệu
  Firestore theo Firebase UID (vault, thiết bị, bản ghi, metadata, liên kết), xóa
  tài khoản Firebase Auth và dữ liệu đồng bộ local; dữ liệu ứng dụng trên máy
  vẫn còn.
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
- **Thu hồi thiết bị tự xoay khóa vault**: thu hồi thiết bị tự động xoay khóa
  vault (sinh khóa mới, mã hóa lại toàn bộ bản ghi, bọc lại envelope cho thiết
  bị còn hoạt động, tăng `keyEnvelopeVersion`, lưu lịch sử và journal hoàn tất
  khi mất mạng). Thiết bị bị thu hồi vẫn giữ envelope cũ và khóa cũ nên không
  giải mã được bản ghi mới; nó bị chặn đồng bộ bởi `revokedAt` do client kiểm
  tra và không ghi đè được khóa/envelope, nhưng chưa có server code cưỡng chế
  (rules chưa xác minh chữ ký Ed25519). `recoveryKeyEnvelope` không được bọc
  lại khi xoay khóa vault nên cần tạo/đổi khóa khôi phục mới sau khi xoay/thu
  hồi (khóa khôi phục cũ chỉ mở được khóa vault trước đó).
- **Thiết bị bị thu hồi chưa được xóa khỏi danh sách**; chỉ đánh dấu
  `revokedAt`, vẫn hiển thị trong danh sách thiết bị.
- **Chống rollback**: nếu `revision` trên Firestore nhỏ hơn `base` local,
  engine giữ dữ liệu local và đẩy lên revision mới; chưa có minh chứng chống
  sửa máy chủ.
- **Bản ghi cũ AAD v1**: bản ghi chưa được cập nhật hoặc xoay khóa vẫn dùng
  AAD v1 nên `revision`, `cryptoVersion` không nằm trong AAD; sửa các trường
  này trên Firestore có thể không bị phát hiện bởi AEAD (riêng `deletedAt` vẫn
  được đối chiếu với plaintext và engine vẫn kiểm tra trước khi giải mã
  revision/updatedAt/deletedAt/tombstone so với bản đã biết). Bản ghi được cập
  nhật hoặc xoay khóa (kể cả xoay khóa dở dang với bản ghi đã xoay bằng AAD v1)
  sẽ chuyển sang AAD v2. Bản sao lưu
  JSON/mã hóa của ứng dụng là plaintext cục bộ không chứa bản mã Firestore; sau
  khi khôi phục, lần đồng bộ kế tiếp mã hóa các bản ghi bằng AAD v2.
- **Chống phát lại phía client**: kiểm tra dựa trên bản `base` local và
  `updatedAt` của bản ghi; đọc tăng dần chỉ thấy bản ghi có `updatedAt` từ mốc
  trở đi nên bản phát lại cũ hơn mốc chỉ bị phát hiện ở lần đọc đầy đủ định
  kỳ (10 lần hoặc 24 giờ). Không có bằng chứng công khai/lịch revision do máy
  chủ ký nên không phân biệt được ảnh chụp cũ có revision lớn hơn; người có
  quyền ghi Firestore (chủ project) vẫn có thể sửa dữ liệu ngoài luồng rule.
- **Xóa tài khoản Firebase Auth** yêu cầu xác thực lại bằng Google trước; nếu
  xác thực lại thất bại/cần đăng nhập gần đây/bị hủy/đăng xuất giữa chừng/mất
  mạng thì dữ liệu Firestore theo UID và dữ liệu đồng bộ local vẫn giữ nguyên để
  thử lại; khi thành công mới xóa Firestore, xóa Auth và dữ liệu đồng bộ local,
  dữ liệu ứng dụng trên máy vẫn giữ. Xác thực lại mới chỉ kiểm thử với cổng xác
  thực giả (chưa có hộp thoại Google thật/thiết bị thật).
- Metadata Firestore vẫn lộ: UID, vaultId, deviceId, recordId (chứa UUID thực
  thể), linkId, codeHash, public key thiết bị, thời gian, revision, kích thước
  bản mã.
