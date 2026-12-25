# Cơ sở dữ liệu

## SQLite trên thiết bị

- Tệp: `lich_viet_premium.db`.
- Phiên bản schema: 5 (v2 thêm bảng đồng bộ Firestore; v3 thêm bảng bài văn
  khấn riêng của người dùng; v4 thêm `vault_id` vào bảng đồng bộ Firestore để
  mỗi vault có bản ghi sync/lịch sử/xung đột riêng, dữ liệu cũ giữ với
  `vault_id = ''` và được gán vào vault hiện tại; v5 thêm `pinned`/`label` cho
  ghi chú).
- Bảng `schema_migrations` ghi phiên bản đã áp dụng.
- Schema và migration nằm trong `AppDatabaseSchema`; migration tương lai đi qua
  `AppDatabase.migrateTo` và không xóa dữ liệu người dùng khi nâng cấp.

## Bảng

- `calendar_metadata`: metadata lịch, có thể dùng cho cache/tính toán sau này.
- `calendar_events`: sự kiện thường (kỷ niệm, sự kiện âm/dương lịch, nhắc việc).
- `personal_events`: sinh nhật, ngày giỗ (dữ liệu cá nhân nhạy cảm hơn).
- `reminders`: lịch nhắc đã lập; ánh xạ notification id.
- `notes`: sổ tay, ghi chú.
- `prayer_articles`: metadata bài văn khấn (dữ liệu tĩnh/nhập thêm).
- `prayer_favorites`: bài yêu thích.
- `prayer_history`: lịch sử đọc.
- `prayer_personal_articles`: bài văn khấn riêng của người dùng (v3), gồm cả
  `based_on_id`, trạng thái biên tập/quyền, `source_refs_json` và `deleted_at`
  (xóa mềm); ánh xạ sang Firestore E2EE `recordType = prayer`,
  `recordId = prayer_<id>` khi người dùng bật đồng bộ Firebase.
- `weather_cache`: cache Open-Meteo theo vị trí, có thời hạn.
- `sync_devices`: thiết bị đồng bộ (local metadata).
- `sync_metadata`: metadata đồng bộ (mở rộng), gồm nhật ký hoạt động và mốc đồng
  bộ tăng dần `firebase_sync_checkpoint_<vaultId>` theo từng vault.
- `conflict_records`: xung đột đồng bộ (có `vault_id` từ schema v4).
- `firebase_sync_records`: bản chụp gốc đồng bộ Firebase theo `(vault_id,
  record_id)` (schema v4); `firebase_sync_history` cũng có `vault_id`.
- `app_settings`: cài đặt dạng key/value (mở rộng; hiện tại SharedPreferences
  là nguồn chính cho cài đặt UI).

## Phân biệt dữ liệu

- Dữ liệu tĩnh đi kèm: `assets/data/prayers.json`,
  `assets/data/prayers_extra_1.json`, `assets/data/prayers_extra_2.json`.
- Dữ liệu cá nhân: sự kiện, ghi chú, yêu thích, lịch sử đọc, bài văn khấn
  riêng, cài đặt.
- Bảng thư viện văn khấn chỉ giữ metadata; nội dung bài nằm trong asset.
- Bài văn khấn riêng được lưu trong `prayer_personal_articles`, không ghi đè
  dữ liệu tĩnh.

## Tombstone

- `calendar_events`, `personal_events`, `notes`, `prayer_personal_articles` có
  `deleted_at`.
- Xóa mềm thay vì xóa cứng để đồng bộ và khôi phục không làm mất dấu.
- `BackupService.buildPayload()` đọc cả bản ghi đã xóa để giữ tombstone.

## Nhắc lịch

- `ReminderScheduler.syncAll` xóa và tạo lại các nhắc đã lập.
- Mỗi sự kiện chỉ lập nhắc cho lần xuất hiện kế tiếp để tránh vượt giới hạn
  64 thông báo của iOS.
- Khi mở ứng dụng lại, lịch nhắc được lập lại theo dữ liệu hiện tại.

## Sao lưu

- JSON thường có `format`, `formatVersion`, `appVersion`, `exportedAt`,
  `payload`, `integrity` (SHA-256 của payload chuẩn hóa).
- `payload` gồm sự kiện, ghi chú, yêu thích, lịch sử đọc, `prayerPersonalArticles`
  (bài văn khấn riêng) và cài đặt.
- Khôi phục bản sao lưu cũ không có `prayerPersonalArticles` (hoặc khôi phục
  vault Cloudflare cũ) không xóa bài văn khấn riêng đang có trên thiết bị.
- Sao lưu mã hóa: PBKDF2-HMAC-SHA-256 + AES-256-GCM.
- Khôi phục sẽ thay thế dữ liệu hiện tại; UI hỏi xác nhận trước khi thay.
- Không tự động tải bản sao lưu không mã hóa lên Internet.
