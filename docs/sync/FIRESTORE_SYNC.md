# Đồng bộ Firestore E2EE

Trạng thái: Sync Engine + 13 test với Firestore giả + smoke test Firebase
Emulator qua workflow `firebase-emulator.yml`; chưa deploy Firestore thật và
chưa kiểm thử hai thiết bị Android/iOS thật.

## Mô hình Firestore

```
users/{uid}
users/{uid}/vaults/{vaultId}
    schemaVersion, cryptoVersion, encryptedKeyEnvelope, keyEnvelopeVersion,
    createdAt, updatedAt, createdByDeviceId
users/{uid}/vaults/{vaultId}/devices/{deviceId}
    deviceId, deviceName, identityPublicKey, exchangePublicKey,
    createdAt, lastSeenAt, revokedAt, encryptedKeyEnvelope, keyEnvelopeWrappedBy
users/{uid}/vaults/{vaultId}/records/{recordId}
    uuid, schemaVersion, recordType, ciphertext, nonce, cryptoVersion,
    revision, updatedAt, deletedAt, tombstone, deviceId
users/{uid}/vaults/{vaultId}/syncMetadata/{deviceId}
    lastRevision, schemaVersion, updatedAt
```

- `uid` là Firebase UID, không phải Gmail.
- Firestore chỉ nhận bản mã và metadata; không có plaintext sự kiện, ghi chú,
  thiết lập hay khóa vault.
- Record ID có dạng `<loại>_<id thực thể>`: `event_<uuid>`, `reminder_<eventId>`,
  `note_<uuid>`, `favorite_<articleId>`, `history_<articleId>`, `settings_app`.
- Mỗi record có thêm `uuid` (UUID ổn định suy ra từ record ID, không dùng
  UID/Gmail), `revision`, `deviceId`, `tombstone` (0/1) và `schemaVersion`.
- Mã hóa bản ghi hỗ trợ AES-256-GCM (`aes-256-gcm-v1`) hoặc XChaCha20-Poly1305
  (`xchacha20-poly1305-v1`); bản mã ghi `cryptoVersion` để giải mã đúng thuật
  toán. Khóa vault 256-bit sinh ngẫu nhiên (CSPRNG), không dẫn xuất từ Gmail,
  Firebase UID hay token Google.

## Các loại bản ghi được đồng bộ

| Loại | Dữ liệu | Ghi chú |
| --- | --- | --- |
| `event` | `calendar_events`, `personal_events` | Gồm cả lịch và sự kiện cá nhân (phân biệt bằng trường `source`), có `reminder_minutes_before` để thiết bị nhận tự đặt lại nhắc lịch theo giờ địa phương |
| `reminder` | `reminders` | Nhắc việc đã lập (event_id, event_source, minutes_before, scheduled_at, is_enabled); xóa hàng → tombstone của bản ghi |
| `note` | `notes` | Tombstone bằng `deleted_at` |
| `favorite` | `prayer_favorites` | Xóa hàng → tombstone của bản ghi |
| `history` | `prayer_history` | Xóa hàng → tombstone của bản ghi |
| `settings` | SharedPreferences qua `AppSettings` | Một bản ghi `settings_app` |

Không đồng bộ dữ liệu tĩnh đóng gói trong ứng dụng (lịch âm, Can Chi, tiết khí,
văn khấn mặc định).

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
- Vault chưa có trên Firestore: thiết bị sinh khóa vault 256-bit (nếu chưa có)
  và tạo vault + thiết bị. Vault đã có nhưng thiết bị chưa có khóa vault:
  trạng thái “Lỗi mã hóa/giải mã” kèm hướng dẫn mở khóa bằng khóa khôi phục
  (luồng khóa khôi phục/liên kết thiết bị thuộc bước roadmap kế tiếp).

## Trạng thái đồng bộ

`notConfigured`, `notSignedIn`, `signedIn`, `connecting`, `syncing`, `synced`,
`waitingForNetwork`, `authError`, `permissionError`, `cryptoError`, `conflict`,
`quotaExceeded`, `error`.

- Khi Firestore lỗi mạng/hết hạn mức, dữ liệu local vẫn dùng bình thường; trạng
  thái được lưu trong `sync_metadata`.
- `FirebaseSyncAutoSync` tự đồng bộ khi ứng dụng mở lại/trở lại foreground và
  thử lại khi đang “Chờ Internet” (15s → 30s → 60s → 120s → 300s).
- Thiết bị có `revokedAt` bị từ chối đồng bộ (trạng thái “Lỗi quyền truy cập”).
- Lỗi giải mã bản ghi (sai khóa, bản mã bị sửa, đổi vị trí) → “Lỗi mã hóa/giải
  mã”, dữ liệu local được giữ nguyên.

## Đánh đổi đã biết

- Mỗi lần đồng bộ đọc toàn bộ `records` của vault (không có truy vấn tăng dần
  theo thời điểm) để tránh phụ thuộc đồng hồ thiết bị; chỉ ghi các bản ghi thay
  đổi. Với vài trăm bản ghi, số lượt đọc mỗi lần đồng bộ tương ứng số bản ghi.
- `FirebaseSyncAutoSync` chỉ chạy khi đã cấu hình Firebase và đã đăng nhập.
- Chưa có App Check, chưa có Security Rules chặt (thuộc bước roadmap sau).

## Firebase Emulator (chạy được trước khi có cấu hình thật)

- Cấu hình emulator trong `firebase.json` (Auth 9099, Firestore 8080, UI 4000).
- Bật trong bản dựng bằng `FIREBASE_USE_EMULATOR=true`; khi thiếu project
  thật, ứng dụng dùng project demo `demo-lichviet`. Android emulator dùng host
  mặc định `10.0.2.2`, iOS simulator/desktop dùng `localhost`; đặt
  `FIREBASE_EMULATOR_HOST` khi chạy trên thiết bị thật.
- Workflow `firebase-emulator.yml` chạy smoke test Auth + Firestore Emulator:
  tạo tài khoản, đăng nhập lại kiểm tra UID ổn định, ghi/đọc đúng đường dẫn
  `users/{uid}/vaults/{vaultId}/records/{recordId}` với các trường bản mã rồi
  xóa bản ghi. Đây là phần chạy được với emulator trước khi cần Firebase thật;
  Google Sign-In thật vẫn cần OAuth client Android/iOS.

## Kiểm thử

`test/firebase_sync_test.dart` dùng Firestore giả trong bộ nhớ:

- mã hóa/giải mã AES-256-GCM và XChaCha20-Poly1305, sai khóa, bản mã bị sửa,
  đổi vị trí, sai vault, sai phiên bản;
- UUID/tombstone và metadata bản ghi trên Firestore;
- bọc/giải bọc khóa vault X25519 + HKDF + AES-GCM;
- hợp nhất theo trường và quy tắc thắng `(revision, deviceId)`;
- đồng bộ hai chiều sự kiện/lịch/ghi chú/nhắc việc/yêu thích/thiết lập, kiểm
  tra Firestore không chứa plaintext;
- mất mạng (giữ dữ liệu local, tự đồng bộ lại);
- chưa đăng nhập/hủy đăng nhập/đăng xuất/chưa cấu hình;
- phân loại lỗi xác thực/quyền/hạn mức/mã hóa/thiết bị bị thu hồi;
- xung đột cùng trường: lịch sử, quy tắc cố định, khôi phục phiên bản;
- gửi lại không lặp, tombstone được giữ;
- nhập vault Cloudflare cũ;
- cấu hình Firebase Emulator (project demo, host/port, `useEmulator`).
