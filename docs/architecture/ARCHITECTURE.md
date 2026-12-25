# Kiến trúc

## Mục tiêu

- Offline-first: lịch, sự kiện, văn khấn, ghi chú, tiện ích chạy không cần mạng.
- Không yêu cầu tài khoản, email hay số điện thoại.
- Dữ liệu cá nhân tách khỏi dữ liệu tĩnh đi kèm ứng dụng.
- Có thể mở rộng đồng bộ E2EE tùy chọn mà không biến ứng dụng thành ứng dụng
  phụ thuộc backend.

## Phân lớp

```
lib/
  app/                    # MaterialApp, theme mode, shell 5 tab, app_navigation_bar
  core/
    database/             # Quản lý kết nối SQLite; app_database_schema.dart giữ schema/migration
    theme/                # Material 3, bảng màu xanh ngọc – trắng ngà – champagne
    widgets/              # Thẻ, trạng thái rỗng, lỗi, picker
    providers/            # Riverpod providers theo tính năng; providers.dart export ổn định
  features/
    calendar/             # Calendar Engine + giao diện lịch âm dương/vạn niên
    events/               # Sự kiện, lặp lịch, nhắc lịch, notification
    prayer_library/       # Thư viện văn khấn (asset JSON + yêu thích/lịch sử)
    notes/                # Sổ tay, ghi chú
    weather/              # Open-Meteo, cache, vị trí thủ công/tự động
    utilities/            # Đổi âm dương, Can Chi, tiết khí, tuổi
    settings/             # Cài đặt, sao lưu/khôi phục
    sync/                 # Cloudflare cũ: nhập vault cũ (X25519, Ed25519, HKDF, AES-GCM)
    firebase_sync/        # Google Sign-In tùy chọn + đồng bộ Firestore E2EE
    widget/               # Widget dữ liệu, cầu nối native, Preview Studio và deep link
  features/.../domain     # Mô hình thuần Dart, không phụ thuộc Flutter UI
  features/.../data       # Repository, SQLite, HTTP, secure storage
  features/.../presentation
backend/
  worker/                 # Cloudflare Worker API (mã cũ, chỉ nhập vault cũ)
  migrations/             # D1 schema
```

Xem thêm `docs/architecture/FIREBASE_ARCHITECTURE.md`,
`docs/sync/FIRESTORE_SYNC.md` và `docs/security/E2EE_DESIGN.md` cho luồng đồng bộ
Firebase.

## Nguyên tắc

- `calendar/domain` là lõi thuần Dart, có thể kiểm thử không cần thiết bị.
- Mọi tính toán lịch âm, Can Chi, tiết khí, Trực, giờ hoàng đạo và hướng xuất
  hành nằm trong domain, không nằm trong widget.
- Repository là nơi duy nhất đọc/ghi SQLite. Widget không gọi SQL trực tiếp.
- Lỗi mạng/thời tiết/đồng bộ không được chặn lịch, sự kiện hoặc văn khấn.
- Dữ liệu tín ngưỡng luôn có chú thích “tham khảo”.

## Luồng dữ liệu chính

1. Người dùng chọn ngày trong `CalendarScreen`.
2. `selectedDateProvider` cập nhật.
3. `MonthView`/`WeekView`/`YearView` tính lịch âm và hiển thị.
4. `DayDetailContent` gọi `VietnamCalendarEngine.almanacFor` và đọc sự kiện từ
   `occurrencesOnDateProvider`.
5. `EventEditorScreen` ghi vào `EventRepository`, sau đó:
   - invalidate provider sự kiện,
   - `ReminderScheduler.syncAll` đặt lại thông báo cho lần tới.
6. `BackupService` tạo ảnh chụp JSON có checksum SHA-256 hoặc ảnh chụp mã hóa
   AES-256-GCM bằng PBKDF2.
7. `firebase_sync` mã hóa từng bản ghi trước khi ghi Firestore (đồng bộ chính
   thức, gói Firebase Spark miễn phí, không billing); `SyncService` cũ và
   `backend/` chỉ còn cho việc nhập vault Cloudflare cũ.

## Giới hạn đã biết

- Calendar Engine dùng thuật toán thiên văn gần đúng của Hồ Ngọc Đức; tiết khí
  hiển thị theo ngày địa phương, có thể lệch trong trường hợp sát nửa đêm.
- Quy tắc múi giờ lịch sử theo đặc tả sản phẩm (UTC+8 trước 1968, UTC+7 từ
  1968), không phải một mô hình lịch sử chi tiết theo từng giai đoạn chính trị.
- Đồng bộ dùng mô hình snapshot có phiên bản; xung đột được hỏi người dùng, chưa
  có merge từng bản ghi.
- Đồng bộ chính thức là Firebase Authentication + Cloud Firestore (gói Spark,
  không billing); `SyncService`/Worker Cloudflare chỉ là mã cũ để nhập vault cũ.
- Cloudflare Worker/D1 cũ (nếu cần nhập vault) cần tài khoản Cloudflare/D1;
  repo không chứa credentials. Cấu hình Firebase thật xem
  `docs/setup/FIREBASE_SETUP.md`; repo không chứa `firebase_config.json` hay
  khóa bí mật.
