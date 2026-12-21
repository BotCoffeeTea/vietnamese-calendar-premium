# Cơ sở dữ liệu

## SQLite trên thiết bị

- Tệp: `lich_viet_premium.db`.
- Phiên bản schema: 1.
- Bảng `schema_migrations` ghi phiên bản đã áp dụng.
- Migration tương lai đi qua `AppDatabase.migrateTo`; không xóa dữ liệu người
  dùng khi nâng cấp.

## Bảng

- `calendar_metadata`: metadata lịch, có thể dùng cho cache/tính toán sau này.
- `calendar_events`: sự kiện thường (kỷ niệm, sự kiện âm/dương lịch, nhắc việc).
- `personal_events`: sinh nhật, ngày giỗ (dữ liệu cá nhân nhạy cảm hơn).
- `reminders`: lịch nhắc đã lập; ánh xạ notification id.
- `notes`: sổ tay, ghi chú.
- `prayer_articles`: metadata bài văn khấn (dữ liệu tĩnh/nhập thêm).
- `prayer_favorites`: bài yêu thích.
- `prayer_history`: lịch sử đọc.
- `weather_cache`: cache Open-Meteo theo vị trí, có thời hạn.
- `sync_devices`: thiết bị đồng bộ (local metadata).
- `sync_metadata`: metadata đồng bộ (mở rộng).
- `conflict_records`: xung đột đồng bộ.
- `app_settings`: cài đặt dạng key/value (mở rộng; hiện tại SharedPreferences
  là nguồn chính cho cài đặt UI).

## Phân biệt dữ liệu

- Dữ liệu tĩnh đi kèm: `assets/data/prayers.json`.
- Dữ liệu cá nhân: sự kiện, ghi chú, yêu thích, lịch sử đọc, cài đặt.
- Bảng thư viện văn khấn chỉ giữ metadata; nội dung bài nằm trong asset.

## Tombstone

- `calendar_events`, `personal_events`, `notes` có `deleted_at`.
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
- Sao lưu mã hóa: PBKDF2-HMAC-SHA-256 + AES-256-GCM.
- Khôi phục sẽ thay thế dữ liệu hiện tại; UI hỏi xác nhận trước khi thay.
- Không tự động tải bản sao lưu không mã hóa lên Internet.
