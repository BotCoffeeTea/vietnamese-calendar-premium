# Đồng bộ Firestore E2EE

Trạng thái: Sync Engine + 58 test với Firestore giả (gồm bài văn khấn riêng,
xoay khóa vault, nhật ký hoạt động/chẩn đoán, nhiều vault, đồng bộ tăng dần,
mốc đồng bộ không phụ thuộc đồng hồ thiết bị, chống phát lại/sửa metadata, mã
liên kết an toàn hơn, xóa tài khoản cần xác thực lại và tự đồng bộ sau thay
đổi local)
+ smoke test Firebase Emulator + 29 test Security Rules qua workflow
`firebase-emulator.yml` + quản lý thiết bị, khóa khôi phục, mã liên kết, thu
hồi, xoay khóa vault, nhiều vault, nhật ký hoạt động, đồng bộ tăng dần, mốc
đồng bộ theo revision/đồng hồ, tự đồng bộ và xóa tài khoản; chưa deploy
Firestore thật và chưa kiểm thử hai thiết bị Android/iOS thật.

## Mô hình Firestore

```
users/{uid}
users/{uid}/vaults/{vaultId}
    schemaVersion, cryptoVersion, encryptedKeyEnvelope, keyEnvelopeVersion,
    createdAt, updatedAt, createdByDeviceId,
    recoveryKeyEnvelope, recoveryKeyVersion, recoveryKeyUpdatedAt
users/{uid}/vaults/{vaultId}/devices/{deviceId}
    deviceId, deviceName, identityPublicKey, exchangePublicKey,
    createdAt, lastSeenAt, revokedAt, encryptedKeyEnvelope, keyEnvelopeWrappedBy
users/{uid}/vaults/{vaultId}/records/{recordId}
    uuid, schemaVersion, recordType, ciphertext, nonce, cryptoVersion,
    revision, updatedAt, deletedAt, tombstone, deviceId
users/{uid}/vaults/{vaultId}/syncMetadata/{deviceId}
    lastRevision, schemaVersion, updatedAt
users/{uid}/vaults/{vaultId}/links/{linkId}
    linkId, codeHash, createdByDeviceId, createdAt, expiresAt, attemptsLeft,
    joinerDeviceId, joinerDeviceName, joinerIdentityPublicKey,
    joinerExchangePublicKey, challenge, approverDeviceId, signature,
    encryptedKeyEnvelope, approvedAt, usedAt
```

- `uid` là Firebase UID, không phải Gmail.
- Firestore chỉ nhận bản mã và metadata; không có plaintext sự kiện, ghi chú,
  bài văn khấn riêng, thiết lập hay khóa vault.
- Record ID có dạng `<loại>_<id thực thể>`: `event_<uuid>`, `reminder_<eventId>`,
  `note_<uuid>`, `favorite_<articleId>`, `history_<articleId>`,
  `prayer_<articleId>`, `settings_app`.
- Mỗi record có thêm `uuid` (UUID ổn định suy ra từ record ID, không dùng
  UID/Gmail), `revision`, `deviceId`, `tombstone` (0/1) và `schemaVersion`.
- Mã hóa bản ghi hỗ trợ AES-256-GCM và XChaCha20-Poly1305: bản mới dùng
  `aes-256-gcm-v2` (mặc định) hoặc `xchacha20-poly1305-v2`; bản cũ
  `aes-256-gcm-v1`/`xchacha20-poly1305-v1` vẫn giải mã được và được ghi lại
  bằng v2 ở lần cập nhật/xoay khóa. Bản mã ghi `cryptoVersion` để giải mã đúng
  thuật toán; AAD v2 ràng buộc `vaultId`, `recordType`, `recordId`,
  `schemaVersion`, `cryptoVersion`, `revision` và `deletedAt` (xem
  `docs/security/E2EE_DESIGN.md`), nên sửa metadata hoặc chuyển bản mã sang
  vault/record khác làm xác minh toàn vẹn thất bại. Khóa vault 256-bit sinh
  ngẫu nhiên (CSPRNG), không dẫn xuất từ Gmail, Firebase UID hay token Google.

## Các loại bản ghi được đồng bộ

| Loại | Dữ liệu | Ghi chú |
| --- | --- | --- |
| `event` | `calendar_events`, `personal_events` | Gồm cả lịch và sự kiện cá nhân (phân biệt bằng trường `source`), có `reminder_minutes_before` để thiết bị nhận tự đặt lại nhắc lịch theo giờ địa phương |
| `reminder` | `reminders` | Nhắc việc đã lập (event_id, event_source, minutes_before, scheduled_at, is_enabled); xóa hàng → tombstone của bản ghi |
| `note` | `notes` | Tombstone bằng `deleted_at` |
| `favorite` | `prayer_favorites` | Xóa hàng → tombstone của bản ghi |
| `history` | `prayer_history` | Xóa hàng → tombstone của bản ghi |
| `prayer` | `prayer_personal_articles` | Bài văn khấn riêng (schema v3); mã hóa cả tiêu đề/nội dung/trạng thái biên tập/quyền; xóa mềm bằng `deleted_at` lan tombstone; hợp nhất ba chiều như ghi chú |
| `settings` | SharedPreferences qua `AppSettings` | Một bản ghi `settings_app` |

Không đồng bộ dữ liệu tĩnh đóng gói trong ứng dụng (lịch âm, Can Chi, tiết khí,
100 bài văn khấn mặc định); chỉ đồng bộ bài văn khấn riêng của người dùng.

## Quy tắc revision, xung đột và khôi phục

- Mỗi bản ghi có `revision` tăng đơn điệu; lần tạo đầu là 1.
- Bảng local `firebase_sync_records` giữ bản chụp `base` của lần đồng bộ gần
  nhất; bản ghi local khác `base` được coi là thay đổi cần đẩy.
- Không kiểm tra thay đổi chỉ dựa vào đồng hồ thiết bị; `updatedAt` chỉ là
  metadata.
- Hai phía cùng đổi một bản ghi → hợp nhất ba chiều theo từng trường:
  - Trường chỉ một phía đổi → lấy phía đó.
  - Cùng sửa một trường thành giá trị khác → ghi `conflict_records`
    (`entity_type = firebase_record`) và chọn bên thắng theo `(revision,
    deviceId)` lớn hơn (không phụ thuộc đồng hồ). Thắng/thua được hiển thị trong
    “Lịch sử xung đột”.
  - Trường hợp hai bản ghi cùng ID được tạo độc lập (không có `base`): hợp nhất
    theo cùng quy tắc, ghi lịch sử xung đột.
- Ghi lên Firestore dùng giao dịch so sánh `revision` kỳ vọng
  (`runTransaction`); nếu máy chủ vừa đổi, bản ghi hiện tại được trả về để hợp
  nhất lại một lần, không âm thầm ghi đè.
- Mọi phiên bản được ghi vào `firebase_sync_history` (giữ 20 phiên bản mới nhất
  mỗi bản ghi), kể cả phiên bản địa phương thua trong xung đột; người dùng có
  thể “Khôi phục” một phiên bản — thao tác này là chỉnh sửa địa phương và sẽ
  được hợp nhất/đẩy ở lần đồng bộ sau.
- Gửi lại an toàn (idempotent): nếu mất trạng thái local sau khi đã đẩy, lần
  đồng bộ sau thấy nội dung trùng với máy chủ nên không tăng revision, không
  tạo bản ghi lặp.
- Tombstone (`deleted_at`) được giữ lại trên Firestore và local; không xóa vĩnh
  viễn bản ghi chỉ vì một thiết bị chưa nhận được cập nhật.
- Chống phát lại và sửa metadata: trước khi giải mã/áp dụng, bản ghi Firestore
  được đối chiếu với bản đã biết trong `firebase_sync_records` cùng vault
  (revision, updatedAt, deletedAt, deviceId, schemaVersion, cryptoVersion).
  Bản ghi bị từ chối khi `revision` nhỏ hơn bản đã biết (phát lại bản cũ), cùng
  `revision` nhưng metadata/nội dung đã đổi, `revision` nhảy bậc mà `updatedAt`
  không tăng, `updatedAt` lùi, `deletedAt` lùi/không hợp lệ (`deletedAt <=
  updatedAt`, không trước lần cập nhật đã biết khi xóa mới), tombstone bị hồi
  sinh bằng bản cũ, hoặc giải mã AEAD/AAD v2 thất bại; lí do ghi bằng hằng số
  `SyncRejectionReasons` (chỉ metadata, không có khóa/plaintext).
- Bản ghi bị từ chối không được áp dụng lên dữ liệu local; bản đã biết vẫn giữ
  làm `base` và được bảo đảm có trong `firebase_sync_history` để “Khôi phục”;
  nếu local khác `base` (người dùng sửa tiếp hoặc khôi phục bản hợp lệ), lần
  đồng bộ kế tiếp đẩy bản local lên bằng `expectedRevision = revision`
  Firestore để tự sửa (bản Firestore hiện tại tăng lên revision kế tiếp).
- Lý do từ chối lưu trong `sync_metadata` khóa `firebase_sync_rejections` (tối
  đa 20 bản ghi gần nhất, trùng lặp được gộp), hiển thị trong màn hình nhật
  ký/chẩn đoán, phần sao chép chẩn đoán và ghi chú trạng thái đồng bộ thành
  công khi có bản ghi bị từ chối.
- Vault chưa có trên Firestore: thiết bị sinh khóa vault 256-bit (nếu chưa có)
  và tạo vault + thiết bị. Vault đã có nhưng thiết bị chưa có khóa vault:
  trạng thái “Lỗi mã hóa/giải mã” kèm hướng dẫn mở khóa bằng khóa khôi phục
  hoặc mã liên kết (xem mục quản lý thiết bị bên dưới).

## Quản lý thiết bị, khóa khôi phục, thêm thiết bị mới và thu hồi

Màn hình tài khoản (`FirebaseSyncScreen`) hiển thị tài khoản Google hiện tại
(UID/email), trạng thái và thời điểm đồng bộ gần nhất, danh sách thiết bị đã
liên kết (tên, public key Ed25519/X25519, thời điểm tạo/hoạt động, đã thu hồi
hay chưa), khóa khôi phục, mã liên kết, sao lưu/phục hồi (mở `BackupScreen`),
đăng xuất và xóa tài khoản cùng dữ liệu đồng bộ.

- **Khóa khôi phục**: sinh ngẫu nhiên 160-bit từ CSPRNG, hiển thị một lần trong
  hộp thoại bắt buộc xác nhận đã lưu, không gửi plaintext lên Firestore. Vault
  chỉ lưu `recoveryKeyEnvelope` (HKDF-SHA-256 + AES-256-GCM của vault key),
  `recoveryKeyVersion`, `recoveryKeyUpdatedAt`.
- **Đổi khóa khôi phục**: tạo khóa mới, ghi envelope mới, tăng
  `recoveryKeyVersion`, rồi bọc lại encrypted key envelope cho mọi thiết bị còn
  hoạt động.
- **Thêm thiết bị mới bằng khóa khôi phục**: thiết bị mới (cùng Firebase UID)
  tìm vault theo UID, giải bọc vault key bằng khóa khôi phục, tự sinh khóa riêng
  mới và ghi tài liệu thiết bị của mình; không phụ thuộc deviceId cũ.
- **Mã liên kết một lần**: thiết bị cũ tạo mã 12 ký tự base32 từ CSPRNG
  (56 bit, hiển thị dạng `XXXX-XXXX-XXXX`), hạn 10 phút, `attemptsLeft = 5`;
  màn hình hiển thị rõ thời hạn, số phút còn lại và số lượt thử; mã cũ 8 ký tự
  còn hạn vẫn được chấp nhận. Firestore chỉ lưu `codeHash` và `linkId`, không
  lưu plaintext mã. Thiết bị mới nhập mã → giao dịch nguyên tử kiểm tra mã,
  hạn, số lượt thử và trừ một lượt thử, ghi public key/challenge vào link và
  tăng `revision` đúng 1; hai yêu cầu đồng thời không thể cùng nhận một mã hoặc
  cùng trừ vượt số lượt thử. Thiết bị cũ ký challenge v2 bằng khóa riêng
  Ed25519 (ràng buộc approverDeviceId, joinerDeviceId, public key trao đổi,
  challenge, revision, băm envelope, nonce xác nhận một lần), bọc vault key cho
  public key trao đổi của thiết bị mới và ghi trong giao dịch
  `approverDeviceId`, `signature`, `encryptedKeyEnvelope`, `approvedAt`,
  `approvalNonce`, revision. Thiết bị mới kiểm tra chữ ký bằng public key của
  thiết bị cũ (chưa bị thu hồi), từ chối revision link nhỏ hơn lúc gửi yêu cầu
  hoặc nonce đã dùng (lưu local theo vault, tối đa 20), giải bọc khóa, đăng ký
  thiết bị rồi tiêu mã bằng giao dịch (`usedAt`, revision tăng 1); mã hết hạn
  hoặc đã dùng không dùng lại được; liên kết đã xác nhận cũ không có
  `approvalNonce` vẫn xác minh bằng chữ ký v1; `deviceId` một mình không đủ
  xác thực.
- **Thu hồi thiết bị**: đánh dấu `revokedAt` trên thiết bị khác rồi tự động xoay
  khóa vault (khóa 256-bit mới, mã hóa lại toàn bộ bản ghi, bọc envelope mới chỉ
  cho các thiết bị chưa bị thu hồi, tăng `keyEnvelopeVersion`, lưu lịch sử
  `source: 'rotation'`). Thiết bị bị thu hồi chỉ còn khóa cũ trong Secure
  Storage và envelope cũ trên Firestore nên không giải mã được các bản ghi mới;
  nó nhận `permissionError` khi đồng bộ (kể cả sau khi offline rồi online lại)
  và không ghi đè được khóa/envelope vì `_resolveVaultKey` chặn trước khi ghi;
  nếu thiếu tài liệu thiết bị mà local còn trạng thái đồng bộ thì không tự đăng
  ký lại, phải xác minh mới bằng khóa khôi phục hoặc mã liên kết (nhận khóa
  mới). Mất mạng giữa chừng giữ dữ liệu local, journal xoay khóa còn lại và lần
  đồng bộ sau tự hoàn tất. Thiết bị mới liên kết bằng mã liên kết nhận khóa mới
  trực tiếp; thiết bị mới khôi phục bằng khóa khôi phục nhận khóa mới nếu khóa
  khôi phục được tạo/đổi sau khi xoay (vì `recoveryKeyEnvelope` không tự bọc
  lại). Giới hạn: chữ ký Ed25519 chưa được Firestore Rules xác minh phía máy
  chủ. Rules không cho thiết bị bị thu hồi tự đặt lại `revokedAt: null` hay sửa
  envelope/khóa của chính nó: bỏ thu hồi cần envelope mới,
  `keyEnvelopeWrappedBy == restoredByDeviceId` và `restoredByDeviceId` là thiết
  bị đang hoạt động khác ghi `restoredAt`/`restoredByDeviceId`
  (`restoredAt == lastSeenAt >= revokedAt`); ứng dụng hiện chưa ghi hai trường
  đánh dấu này khi xác minh lại nên cần bổ sung trước khi deploy rules.
- **Đổi khóa khôi phục / thu hồi** dùng lại envelope có thể được thiết bị khác
  bọc (`keyEnvelopeWrappedBy`); khi đồng bộ, thiết bị giải bọc bằng public key
  của thiết bị đã bọc để kiểm tra khóa vault local.
- **Xóa tài khoản**: yêu cầu xác thực lại bằng Google trước; nếu hủy xác thực
  lại, xác thực lại thất bại/cần đăng nhập gần đây, phiên đăng xuất giữa chừng
  hoặc mất mạng thì không xóa dữ liệu Firestore (vault, thiết bị, bản ghi,
  syncMetadata, links) và dữ liệu đồng bộ local, trạng thái “Cần xác thực lại để
  xóa tài khoản”/“Chờ Internet” và cho thử lại; khi thành công mới xóa Firestore
  theo UID, xóa tài khoản Firebase Auth và dữ liệu đồng bộ local; dữ liệu ứng
  dụng trên máy vẫn còn. Chưa cấu hình Firebase hoặc chưa đăng nhập báo lỗi rõ,
  không xóa dữ liệu.
- Cảnh báo rõ trên màn hình: mất hết thiết bị đã liên kết và mất khóa khôi phục
  thì dữ liệu E2EE có thể không phục hồi được.

## Xoay khóa vault

- Nút “Xoay khóa vault” trên màn hình tài khoản (có hộp thoại xác nhận) sinh
  khóa vault 256-bit mới từ CSPRNG (khác khóa cũ), để lại khóa cũ trong lịch
  sử bản ghi và trong envelope của thiết bị bị thu hồi.
- Trình tự: đọc vault/bản ghi → ghi journal xoay khóa vào Secure Storage
  (`sync_vault_key_rotation_pending`) → mã hóa lại từng bản ghi (sự kiện, ghi
  chú, nhắc việc, yêu thích, lịch sử, bài văn khấn riêng, cài đặt) bằng khóa
  mới với giao dịch `revision = revision cũ + 1`, thêm lịch sử `source:
  'rotation'` (mọi bản ghi mã hóa lại bằng AAD v2, kể cả bản ghi đã xoay khóa
  trước đó còn AAD v1) → bọc khóa mới cho mọi thiết bị còn hoạt động
  (`revokedAt == null`) → cập nhật `encryptedKeyEnvelope` của vault, tăng
  `keyEnvelopeVersion` (không giảm), cập nhật `updatedAt` → lưu khóa/phiên bản
  local và xóa journal.
- Thiết bị còn hoạt động khác khi đồng bộ thấy `keyEnvelopeVersion` lớn hơn thì
  giải bọc envelope mới để nhận khóa; thiết bị bị thu hồi không được bọc lại
  envelope, vẫn giữ khóa cũ nhưng bị chặn đồng bộ bởi `revokedAt` cho tới khi
  xác minh lại bằng khóa khôi phục hoặc mã liên kết.
- Mất mạng/đóng app giữa chừng: `sync()` kiểm tra journal trước và tự hoàn tất
  xoay khóa (bản ghi đã xoay được nhận ra bằng cách giải mã bằng khóa mới, bản
  ghi chưa xoay giải mã bằng khóa cũ); gọi xoay khóa lần nữa cũng tiếp tục
  journal đang có thay vì tạo khóa khác. Dữ liệu local không bị mất.
- Giới hạn: chỉ một luồng xoay khóa từ một thiết bị (không có khóa phân tán
  giữa nhiều thiết bị); `recoveryKeyEnvelope` không được bọc lại vì không có
  plaintext khóa khôi phục — nên tạo/đổi khóa khôi phục mới sau khi xoay/thu hồi
  (khóa khôi phục cũ chỉ mở được khóa vault trước đó và thiết bị mới dùng khóa
  khôi phục cũ sẽ nhận khóa cũ); trong lúc xoay khóa dở dang, thiết bị khác có
  thể gặp lỗi mã hóa tạm thời tới khi xoay xong; chữ ký Ed25519 chưa được
  Firestore Rules xác minh phía máy chủ; Security Rules hiện có đã cho phép
  (không đổi rules).

## Nhiều vault cho một tài khoản

- Mỗi Firebase UID có thể có nhiều vault độc lập dưới `users/{uid}/vaults/{vaultId}`:
  mỗi vault có khóa vault, `encryptedKeyEnvelope`, danh sách thiết bị, bản ghi,
  `syncMetadata` và mã liên kết riêng. Vault cũ chưa đặt tên vẫn dùng mặc định
  một vault và hiển thị “Vault chính”.
- Màn hình `FirebaseSyncVaultsScreen` mở từ Cài đặt → Đồng bộ Firebase → “Quản
  lý vault”: thẻ vault hiển thị tên, số thiết bị, thời gian cập nhật tương đối
  và dấu “Vault hiện tại”; có nút nổi tạo vault, hộp thoại đổi tên, hộp thoại
  xóa có checkbox xác nhận đã có khóa khôi phục/mã liên kết, cảnh báo mất khóa,
  trạng thái tải/lỗi/rỗng, tiếng Việt, sáng/tối.
- Tạo vault mới: sinh `vaultId` và khóa vault 256-bit mới từ CSPRNG, bọc
  envelope cho thiết bị này, ghi vault (kèm `name`) + thiết bị lên Firestore rồi
  chọn làm vault hiện tại; nếu ghi thiết bị lỗi thì dọn vault dở dang. Chọn vault
  chỉ đổi khóa/vault hiện tại local (không cần mạng) từ sổ vault lưu trong Secure
  Storage (`sync_vault_registry_<uid>`). Đổi tên cập nhật trường `name` trên
  vault, giữ nguyên khóa/envelope. Xóa vault xóa các subcollection
  (`devices`, `records`, `syncMetadata`, `links`) rồi xóa vault doc; nếu xóa
  vault hiện tại thì tự chọn vault còn lại hoặc để lần đồng bộ sau tạo vault
  mặc định mới; xóa dữ liệu đồng bộ local của vault đó.
- SQLite schema v4 thêm `vault_id` vào `firebase_sync_records` (khóa chính
  ghép `vault_id, record_id`), `firebase_sync_history`, `conflict_records` để
  mỗi vault có bản chụp đồng bộ/lịch sử/xung đột riêng; bản ghi cũ được giữ
  với `vault_id = ''` và gán vào vault hiện tại ở lần dùng đầu tiên. Dữ liệu ứng
  dụng trên máy (sự kiện, ghi chú, văn khấn…) vẫn là một thư viện chung của
  thiết bị; khi chọn vault khác, lần đồng bộ sau sẽ mã hóa và đẩy dữ liệu đó
  vào vault đang chọn.
- Giới hạn: tạo/đổi tên/xóa vault cần mạng (báo lỗi và giữ nguyên dữ liệu local
  khi offline); danh sách vault offline chỉ gồm các vault đã biết trên thiết bị;
  vault do thiết bị khác tạo mà thiết bị này chưa có khóa sẽ hiện “chưa có khóa”
  và cần khóa khôi phục/mã liên kết để mở; journal xoay khóa vault hiện vẫn chỉ
  một vault đang chờ; chưa có widget test UI hay kiểm thử trên thiết bị thật.

## Đồng bộ tăng dần theo revision và mốc không phụ thuộc đồng hồ

- Mỗi vault lưu mốc đồng bộ trên thiết bị trong `sync_metadata` với khóa
  `firebase_sync_checkpoint_<vaultId>`: `updatedAt` (mốc `updatedAt` lớn nhất
  đã thấy trên máy chủ/hàng local đã đồng bộ), `lastRevision` (revision lớn
  nhất đã biết, khớp `syncMetadata/{deviceId}.lastRevision` trên Firestore),
  `fullSyncAt` và `syncCount` (số lần đồng bộ tăng dần kể từ lần đọc đầy đủ gần
  nhất) và `revisions` (bản đồ `recordId → revision` của từng bản ghi đã biết
  lấy từ Firestore hoặc bản đã đẩy lên).
- Sau lần đồng bộ đầu tiên (hoặc khi chưa có mốc, chưa có bản ghi sync local,
  mốc cũ chưa có `revisions`, sau khi nhập vault Cloudflare cũ), engine đọc
  đầy đủ `records` để dựng mốc và bản đồ revision. Các lần đồng bộ sau chỉ gọi
  truy vấn `where('updatedAt', '>=', mốc)` để lấy bản ghi mới/đổi trên Firestore
  (gồm cả tombstone vì xóa mềm tăng `updatedAt`) thay vì đọc toàn bộ vault.
- Trước khi tin mốc `updatedAt`, engine phát hiện lệch đồng hồ: đọc
  `syncMetadata/{deviceId}` của các thiết bị khác trong vault (không đọc bản
  ghi/dữ liệu), so `updatedAt` do thiết bị ghi với giờ máy hiện tại; lệch quá 5
  phút, mốc/`fullSyncAt` nằm tương lai, hoặc không đọc được metadata đều chuyển
  sang đọc đầy đủ `records`. Nếu kết quả đọc tăng dần có bản ghi mang `updatedAt`
  vượt giờ máy quá 5 phút thì cũng đọc đầy đủ lại. `syncMetadata` vẫn ghi
  `lastRevision` và `updatedAt` do thiết bị ghi (không đổi schema, không đổi
  Security Rules); mốc `updatedAt`/`lastRevision` vẫn lưu local như trước.
- Với bản ghi local không có trong kết quả tăng dần: nếu không đổi so với bản
  chụp `base` thì bỏ qua (không đọc/ghi); nếu đã đổi thì đẩy lên bằng `putRecord`
  với `expectedRevision = revision` đã biết (revision tăng 1); nếu xung đột
  revision thì dùng bản ghi xung đột trả về để hợp nhất ba chiều như bình thường;
  bản ghi mới hoàn toàn thì đọc riêng một bản ghi để tránh tạo đè. Bản ghi local
  biến mất vẫn được gửi tombstone; bản ghi trên máy chủ đổi vẫn đi qua hợp
  nhất/xung đột/lịch sử như bình thường.
- Đọc đầy đủ định kỳ bảo đảm phát hiện lệch đồng hồ giữa thiết bị hoặc bản ghi
  bị xóa cứng ngoài luồng: tự động sau 10 lần đồng bộ tăng dần hoặc sau 24 giờ
  kể từ lần đọc đầy đủ gần nhất. Xóa vault/xóa tài khoản/nhập vault cũ xóa mốc
  tương ứng. Khi offline, lỗi mạng không cập nhật mốc và dữ liệu local được giữ
  nguyên; lần sau tự đồng bộ lại.
- Không đổi schema bản ghi công khai; Security Rules vẫn kiểm tra `updatedAt`
  không giảm, `deletedAt <= updatedAt` và `deletedAt` không lùi khi tiếp tục xóa
  (cùng `revision == cũ + 1` hiện có); truy vấn chỉ đọc dữ liệu của chính UID,
  dùng chỉ mục một trường `updatedAt` mặc định của Firestore; đọc `syncMetadata`
  dùng quyền chủ UID hiện có nên không cần index hay test rules mới.
- Chi phí đọc: lần đồng bộ tăng dần đọc các bản ghi có `updatedAt >= mốc` (chỉ
  bản ghi đổi/tombstone) cộng một lượt đọc metadata mỗi thiết bị trong
  `syncMetadata`; lần đọc đầy đủ đọc toàn bộ `records` của vault (và giải mã/hợp
  nhất từng bản ghi), xảy ra khi chưa có mốc/`revisions`, khi phát hiện lệch
  đồng hồ (metadata thiết bị khác lệch quá 5 phút, không đọc được metadata, mốc
  ở tương lai, hoặc bản ghi trả về có `updatedAt` vượt giờ máy), và định kỳ sau
  10 lần hoặc 24 giờ.
- Giới hạn: truy vấn vẫn dựa trên `updatedAt` do thiết bị ghi nên bản ghi có
  đồng hồ thiết bị chậm hơn mốc có thể bị bỏ sót cho tới khi phát hiện lệch
  đồng hồ hoặc lần đọc đầy đủ định kỳ; dung sai lệch đồng hồ là 5 phút nên lệch
  nhỏ hơn 5 phút không kích hoạt đọc đầy đủ; bản ghi có `updatedAt` đúng bằng
  mốc được đọc lại ở ranh giới; metadata thiết bị khác cũ hoặc lệch xa có thể
  gây đọc đầy đủ thường xuyên (tốn đọc hơn); kiểm tra chống phát lại vẫn chỉ ở
  phía client, Rules vẫn dựa trên `updatedAt` do thiết bị ghi nên sửa cùng bản
  ghi từ thiết bị có đồng hồ nhanh có thể bị từ chối bởi kiểm tra `updatedAt`
  không giảm hiện có; không có lịch sử revision do máy chủ ký và người có quyền
  ghi Firestore (chủ project) vẫn có thể sửa dữ liệu ngoài luồng rule; chưa đo
  chi phí/độ trễ trên Firestore thật và chưa kiểm thử trên thiết bị thật.

## Nhật ký hoạt động và chẩn đoán

- Màn hình `FirebaseSyncDiagnosticsScreen` mở từ mục “Nhật ký hoạt động” trong
  Cài đặt → Đồng bộ Firebase. Hiển thị: thời điểm đồng bộ gần nhất, trạng thái
  hiện tại, số bản ghi chờ đẩy, số xung đột đã ghi, số vault, thiết bị hiện
  tại (và số thiết bị), App Check đang bật/tắt và có dùng debug provider
  không, lỗi gần đây đã phân loại theo nguyên nhân (mạng, xác thực, quyền truy
  cập, mã hóa, xung đột, hạn mức, cấu hình, khác) và lịch sử các lần đồng bộ
  gần đây (tối đa 20, mới nhất trước).
- Mỗi lần đồng bộ (kể cả tự động) hoặc lỗi đồng bộ được ghi vào
  `sync_metadata` với khóa `firebase_sync_activity_log` (JSON gồm thời điểm,
  trạng thái, lỗi đã phân loại và thông báo an toàn đã cắt ngắn); xóa tài khoản
  và nhập vault Cloudflare cũ xóa nhật ký này. Ghi nhật ký lỗi không làm hỏng
  đồng bộ.
- Có trạng thái tải, lỗi (có nút thử lại), rỗng (“Chưa có lần đồng bộ nào.”),
  nút làm mới và nút sao chép chẩn đoán. Bản chép chẩn đoán chỉ gồm thời điểm,
  trạng thái, bộ đếm, App Check (bật/debug), thiết bị hiện tại và lịch sử gần
  đây; không gồm mã App Check, khóa vault/khóa thiết bị, token hay nội dung sự
  kiện/ghi chú/văn khấn. Mục “Bản ghi Firestore bị từ chối” liệt kê bản ghi bị
  từ chối (loại, lý do, revision Firestore/đã biết, thời điểm) — chỉ metadata,
  không có khóa/plaintext.
- Giới hạn: nhật ký chỉ lưu trên thiết bị (không đồng bộ lên Firestore); khi
  offline, số vault/thiết bị dùng giá trị local (1 vault, thiết bị này) và
  không đọc được danh sách từ máy chủ; không hiển thị token App Check thật.

## Trạng thái đồng bộ

`notConfigured`, `notSignedIn`, `signedIn`, `connecting`, `syncing`, `synced`,
`waitingForNetwork`, `authError`, `permissionError`, `cryptoError`, `conflict`,
`quotaExceeded`, `error`.

- Khi Firestore lỗi mạng/hết hạn mức, dữ liệu local vẫn dùng bình thường; trạng
  thái được lưu trong `sync_metadata`.
- `FirebaseSyncAutoSync` tự đồng bộ khi ứng dụng mở, khi trở lại foreground,
  khi có tín hiệu thay đổi dữ liệu local và khi thử lại lỗi tạm thời.
- Thiết bị có `revokedAt` bị từ chối đồng bộ (trạng thái “Lỗi quyền truy cập”).
- Lỗi giải mã bản ghi (sai khóa, bản mã bị sửa, đổi vị trí) → “Lỗi mã hóa/giải
  mã”, dữ liệu local được giữ nguyên.

## Tự đồng bộ sau khi dữ liệu local thay đổi

- Sau khi lưu/sửa/xóa sự kiện, ghi chú, nhắc, bài văn khấn riêng, yêu thích,
  lịch sử hoặc cài đặt thành công, kho dữ liệu phát tín hiệu trong bộ nhớ
  (`LocalDataChangeNotifier`); tín hiệu không lưu và không gửi lên mạng.
  Repository sự kiện (lưu/xóa mềm/khôi phục), ghi chú (lưu/xóa mềm), văn khấn
  (yêu thích/đã đọc/bài riêng lưu/xóa), `SettingsController` và bộ lập lịch nhắc
  đều phát tín hiệu sau khi ghi thành công.
- `FirebaseSyncAutoSync` gộp các thay đổi liên tiếp bằng debounce 1,5 giây rồi
  mới đồng bộ; nếu đang đồng bộ thì không chạy trùng mà hẹn một lượt sau khi
  xong. Mở ứng dụng/trở lại foreground đồng bộ ngay và hủy debounce đang chờ.
- Lỗi mạng/timeout/lỗi tạm thời (`waitingForNetwork`), token hết hạn
  (`authError`), vượt hạn mức do thử lại (`quotaExceeded`) hoặc lỗi chung
  (`error`) được thử lại tối đa 5 lần với backoff 15s → 30s → 60s → 120s → 300s;
  hết 5 lần thì dừng cho tới khi có thay đổi local, mở/trở lại ứng dụng hoặc
  người dùng đồng bộ lại. Thành công thì đặt lại số lần thử.
- Khi chưa cấu hình Firebase hoặc chưa đăng nhập, auto sync không đồng bộ và
  không báo lỗi; lỗi bất ngờ cũng không hiện lỗi và không chặn dữ liệu local.
  Đăng xuất giữ dữ liệu local; đăng nhập lại hoặc thay đổi local tiếp theo sẽ
  đồng bộ lại.

## Đánh đổi đã biết

- Mỗi lần đồng bộ tăng dần chỉ đọc bản ghi có `updatedAt >= mốc` (bản ghi
  đổi/tombstone) cộng một lượt đọc `syncMetadata` mỗi thiết bị; lần đọc đầy đủ
  đọc toàn bộ `records` của vault và đọc lại toàn bộ khi phát hiện lệch đồng hồ,
  mốc cũ thiếu `revisions` hoặc định kỳ (10 lần/24 giờ). Chỉ ghi các bản ghi
  thay đổi.
- `FirebaseSyncAutoSync` chỉ chạy khi đã cấu hình Firebase và đã đăng nhập;
  không có plugin lắng nghe trạng thái mạng nên “mạng có lại” được xử lý bằng
  thử lại có backoff/foreground/thay đổi local; backoff dừng sau 5 lần thử; tín
  hiệu thay đổi local chỉ ở bộ nhớ và mới kiểm thử bằng widget test với Sync
  Engine giả (chưa kiểm thử app lifecycle/mạng thật trên thiết bị). Backup/sync
  nhập từ Cloudflare, xác nhận thiết bị mới và tự khôi phục cài đặt từ xa không
  phát tín hiệu thay đổi local (có thể đồng bộ ở lần kế tiếp hoặc thao tác tay).
- Security Rules (`firestore.rules`) giới hạn quyền/kiểu/kích thước/trường bất
  biến và chặn bản ghi từ thiết bị bị thu hồi; App Check giúp giảm client giả
  mạo nhưng cần bật Enforcement trên Firebase Console. Rules không xác minh chữ
  ký Ed25519 phía máy chủ và thiết bị bị thu hồi vẫn đọc/xóa được tài liệu của
  chính UID; xem `docs/security/FIRESTORE_RULES.md` và
  `docs/security/THREAT_MODEL.md`.

## Firebase Emulator (chạy được trước khi có cấu hình thật)

- Cấu hình emulator trong `firebase.json` (Auth 9099, Firestore 8080, UI 4000).
- Bật trong bản dựng bằng `FIREBASE_USE_EMULATOR=true`; khi thiếu project
  thật, ứng dụng dùng project demo `demo-lichviet`. Android emulator dùng host
  mặc định `10.0.2.2`, iOS simulator/desktop dùng `localhost`; đặt
  `FIREBASE_EMULATOR_HOST` khi chạy trên thiết bị thật.
- Workflow `firebase-emulator.yml` chạy smoke test Auth + Firestore Emulator:
  tạo tài khoản, đăng nhập lại kiểm tra UID ổn định, ghi/đọc đúng đường dẫn
  `users/{uid}/vaults/{vaultId}/records/{recordId}` với các trường bản mã rồi
  xóa bản ghi; sau đó chạy bộ test Security Rules
  (`tool/firestore_rules_test.mjs`) với `@firebase/rules-unit-testing` nạp chính
  `firestore.rules` (xem `docs/security/FIRESTORE_RULES.md` để biết cách chạy
  và các trường hợp kiểm thử). Đây là phần chạy được với emulator trước khi cần
  Firebase thật; Google Sign-In thật vẫn cần OAuth client Android/iOS.

## Kiểm thử

`test/firebase_sync_test.dart` dùng Firestore giả trong bộ nhớ:

- mã hóa/giải mã AES-256-GCM và XChaCha20-Poly1305, sai khóa, bản mã bị sửa,
  đổi vị trí, sai vault, sai phiên bản;
- UUID/tombstone và metadata bản ghi trên Firestore;
- bọc/giải bọc khóa vault X25519 + HKDF + AES-GCM;
- hợp nhất theo trường và quy tắc thắng `(revision, deviceId)`;
- đồng bộ hai chiều sự kiện/lịch/ghi chú/nhắc việc/yêu thích/bài văn khấn
  riêng/thiết lập, kiểm tra Firestore không chứa plaintext;
- bài văn khấn riêng: mã hóa tiêu đề/nội dung/nguồn theo bản ghi, giữ nguyên
  khi offline/chưa cấu hình/đăng xuất, xóa mềm lan tombstone, hợp nhất ba chiều
  và xung đột cùng trường có lịch sử/khôi phục như sự kiện/ghi chú;
- mất mạng (giữ dữ liệu local, tự đồng bộ lại);
- chưa đăng nhập/hủy đăng nhập/đăng xuất/chưa cấu hình;
- phân loại lỗi xác thực/quyền/hạn mức/mã hóa/thiết bị bị thu hồi;
- xung đột cùng trường: lịch sử, quy tắc cố định, khôi phục phiên bản;
- gửi lại không lặp, tombstone được giữ;
- nhập vault Cloudflare cũ;
- cấu hình Firebase Emulator (project demo, host/port, `useEmulator`) và cấu
  hình App Check (`appCheckEnabled`, `appCheckDebug`, mặc định/tắt);
- khóa khôi phục: hiển thị một lần, không plaintext trên Firestore, sai khóa bị
  từ chối, khôi phục thực tế trên thiết bị mới và kéo được dữ liệu;
- mã liên kết: giới hạn lượt thử, hạn ngắn, mã 12 ký tự/56 bit và mã cũ 8 ký
  tự còn hạn, mã hết hạn không dùng lại được, hai yêu cầu đồng thời không cùng
  nhận mã hoặc vượt lượt thử, thiết bị cũ ký challenge Ed25519 v2 (nonce một
  lần/envelope/revision), chống phát lại nonce/chữ ký/revision, sửa challenge
  làm chữ ký sai, `deviceId` không đủ xác thực;
- thu hồi thiết bị: chặn đồng bộ sau offline rồi online, bọc lại envelope cho
  thiết bị còn lại, thiết bị còn lại vẫn đồng bộ, không tự đăng ký lại khi thiếu
  tài liệu thiết bị mà còn trạng thái local;
- xoay khóa vault: mã hóa lại mọi bản ghi (kể cả bài văn khấn riêng) bằng khóa
  mới, tăng revision, giữ UUID/tombstone/metadata, envelope thiết bị còn hoạt
  động được bọc lại, `keyEnvelopeVersion` tăng, lịch sử `source: 'rotation'` và
  khôi phục được; thiết bị bị thu hồi giữ envelope cũ và bị chặn; mất mạng giữa
  chừng tự hoàn tất khi đồng bộ lại, giữ dữ liệu local;
- nhật ký hoạt động/chẩn đoán: lưu lần đồng bộ thành công và lỗi phân loại,
  chẩn đoán có thời điểm/trạng thái/bộ đếm/vault/thiết bị/App Check, báo cáo
  sao chép không chứa khóa hay nội dung, xóa khi xóa tài khoản;
- nhiều vault: tạo vault mới có khóa/bản ghi riêng, chọn vault kể cả offline,
  đổi tên giữ nguyên khóa/envelope, xóa vault sau xác nhận, xóa vault hiện tại
  tự chọn vault còn lại, bản ghi sync local theo `vault_id`; migration schema v4
  giữ dữ liệu cũ và gán vào vault hiện tại;
- đồng bộ tăng dần: lần đầu đọc đầy đủ rồi lưu mốc, lần sau chỉ đọc bản ghi có
  `updatedAt >= mốc`, đẩy sửa local bằng `expectedRevision` đã biết, nhận thay
  đổi/tombstone, xử lý xung đột và tự đọc đầy đủ định kỳ; offline không cập
  nhật mốc và giữ dữ liệu local;
- mốc đồng bộ không phụ thuộc đồng hồ thiết bị: A có đồng hồ nhanh hơn B và A
  có đồng hồ chậm hơn B vẫn nhận bản ghi B sửa (phát hiện lệch đồng hồ qua
  `syncMetadata`, đọc đầy đủ), bản ghi sửa đúng bằng mốc vẫn được đọc tăng dần,
  tắt mạng rồi bật lại không mất mốc/không bỏ sót cập nhật, lệch đồng hồ không
  hồi sinh tombstone;
- chống phát lại/sửa revision/metadata: bản cũ sau bản mới bị từ chối và giữ dữ
  liệu local, `updatedAt`/`deletedAt` lùi, revision nhảy bậc, tombstone hồi sinh
  bị từ chối, sửa revision/metadata làm sai toàn vẹn bị từ chối; nhiều thiết bị
  gửi lệch thứ tự hợp nhất đúng và không từ chối nhầm;
- xóa tài khoản: yêu cầu xác thực lại bằng Google trước; chưa xác thực lại,
  xác thực lại lỗi/cần đăng nhập gần đây, đăng xuất giữa chừng hoặc mất mạng thì
  giữ nguyên dữ liệu Firestore và local; thành công xóa Firestore theo UID và dữ
  liệu đồng bộ local, giữ dữ liệu ứng dụng trên máy; chưa cấu hình Firebase báo
  lỗi rõ;
- tự đồng bộ sau thay đổi local: repository sự kiện/ghi chú/văn khấn, cài đặt và
  bộ lập lịch nhắc phát tín hiệu khi ghi thành công; debounce gộp nhiều thay đổi
  liên tiếp thành một lần đồng bộ; đồng bộ khi trở lại foreground; tắt mạng giữa
  chừng rồi bật lại thì thử lại sau backoff; token hết hạn thử lại tối đa 5 lần;
  đăng xuất rồi đăng nhập lại không báo lỗi và đồng bộ lại; chưa cấu hình
  Firebase không đồng bộ/không lỗi; không chạy đồng bộ trùng khi đang đồng bộ.
