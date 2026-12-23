# Lịch Việt Nam Premium

Ứng dụng lịch Việt Nam đầy đủ cho Android và iOS, viết bằng Flutter/Dart,
hoạt động offline-first, có lịch âm dương 1800–2199, lịch vạn niên, sự kiện,
nhắc lịch, văn khấn, thời tiết miễn phí và đồng bộ mã hóa đầu cuối.

> Trạng thái triển khai, kết quả kiểm thử và các phần còn dang dở được ghi
> trung thực trong [docs/release/STATUS.md](docs/release/STATUS.md).
>
> Đã xác minh trên GitHub Actions tại commit `a0791fc`: CI `#178` xanh (228
> test Flutter, gồm 6 test mới cho ghim/nhãn/lọc ghi chú, 6 test xuất/nhập .ics,
> 12 test trợ năng, 1 test khôi phục backup mã hóa trên DB trống và 13 test
> backend, Format check bắt buộc), Security Audit `#138` xanh (secret, phụ
> thuộc, giấy phép, `npm audit`), Firebase Emulator `#146` xanh (smoke test Auth
> + Firestore và 29 test Security Rules, gồm bài văn khấn riêng
> `recordType = prayer`). Báo cáo kiểm thử phát hành, APK/AAB và iOS không mã
> hóa ký ở Release Verification `#7` trên `7b8f00d`:
> <https://github.com/BotCoffeeTea/vietnamese-calendar-premium/actions/runs/51275998334>
> và [docs/release/RELEASE_REPORT.md](docs/release/RELEASE_REPORT.md). Cấu hình
> Firebase thật, `GIDClientID`/URL scheme iOS, package/bundle ID, chép
> `google-services.json`/`GoogleService-Info.plist`, đường chưa/có cấu hình và
> sinh `pubspec.lock` đã được kiểm tra trên CI bằng workflow tạm `#1` trên
> `aa4c728` (đã xóa sau khi xác minh; `pubspec.lock` commit ở `21daf39`).
> Android APK/AAB và iOS build không mã hóa ký là bản thử nghiệm, chưa có
> signing phát hành và chưa chạy với cấu hình Firebase thật.
> Xem [Trạng thái](docs/release/STATUS.md) để biết phần nào còn
> PARTIAL/BLOCKED.

## Đặc điểm chính

- Calendar Engine thuần Dart, không phụ thuộc bảng tra cứng, hỗ trợ 1800–2199.
- Quy tắc múi giờ lịch sử theo đặc tả dự án: UTC+8 trước 1968, UTC+7 từ 1968.
- Canonical lunar core, astronomy helpers, Can Chi, 24 tiết khí và lịch vạn niên.
- Offline-first: SQLite + SharedPreferences; mọi tính năng cốt lõi chạy không cần Internet.
- Xuất/nhập lịch .ics: xuất sự kiện, giỗ, sinh nhật, nhắc việc thành tệp
  iCalendar (VEVENT có UID, DTSTART/DTEND, RRULE lặp năm/năm nhuận, VALARM) và
  nhập .ics tạo sự kiện mới, bỏ qua trùng theo UID hoặc tiêu đề + ngày, báo số
  đã thêm/bỏ qua/lỗi, không ghi đè dữ liệu khi tệp lỗi; hoạt động offline,
  không thêm phụ thuộc.
- Giao diện Material 3 tùy biến, sáng/tối, tiếng Việt rõ ràng.
- Thư viện văn khấn 100 bài có metadata nguồn/quyền sử dụng rõ ràng.
- Ghim và nhãn màu cho ghi chú: ghim ghi chú lên đầu danh sách Sổ tay, dán
  nhãn màu (Quan trọng, Gia đình, Công việc, Khác), lọc theo nhãn kèm trạng
  thái rỗng khi lọc hết; lựa chọn lưu local cùng ghi chú, không đổi nội dung
  văn bản, không thêm phụ thuộc.
- Đếm ngược tới ngày quan trọng: thẻ trong Tổng quan hôm nay và tab Sự kiện
  hiển thị tên sự kiện, ngày sắp tới và số ngày còn lại (gồm hôm nay), sắp theo
  thời gian gần nhất và bỏ qua sự kiện đã qua; dữ liệu lấy từ sự kiện hiện có,
  không sửa dữ liệu hay đồng bộ, không thêm phụ thuộc.
- Widget màn hình chính: bốn kích thước 1×1, 2×2, 2×4, 4×4 bằng dữ liệu Calendar
  Engine, sự kiện SQLite, ngày lễ và lịch pháp hiện có; Android AppWidget
  (RemoteViews, resize, nhiều instance, cập nhật theo sự kiện/ngày/múi giờ, deep
  link) và iOS WidgetKit qua App Group; Preview Studio và trang quản lý cấu hình
  riêng cho từng kích thước/widget trong Cài đặt; hoạt động offline, không thêm
  phụ thuộc, tài liệu ở `docs/widget/WIDGET_SYSTEM.md`.
- Đồng bộ E2EE tùy chọn qua Firebase Authentication + Cloud Firestore (gói
  Spark miễn phí, không bật billing); Cloudflare Worker + D1 chỉ còn là mã cũ để
  nhập vault Cloudflare cũ.

## Cấu trúc

```
lib/
  app/                 # Điểm vào, theme, shell điều hướng
  core/                # Tiện ích dùng chung, theme, database
  features/
    calendar/          # Calendar Engine + UI lịch
    events/            # Sự kiện, nhắc lịch, lặp âm/dương
    prayer_library/    # Thư viện văn khấn
    almanac/           # Lịch vạn niên, hoàng đạo
    weather/           # Thời tiết Open-Meteo (miễn phí)
    utilities/         # Tiện ích tra cứu
    notes/             # Sổ tay, ghi chú
    settings/          # Cài đặt, sao lưu, quyền riêng tư
    sync/              # Cloudflare cũ: nhập vault cũ, giữ tương thích
    firebase_sync/     # Google Sign-In + Firestore E2EE (tùy chọn)
backend/
  worker/              # Cloudflare Worker API (mã cũ, chỉ nhập vault cũ)
  migrations/          # D1 schema
test/                  # Unit tests
integration_test/      # Integration tests
docs/                  # Kiến trúc, lịch, bảo mật, phát hành
tool/                  # Script bootstrap nền tảng cho CI
```

## Phát triển

Yêu cầu: Flutter 3.29.x (xem `.github/workflows`).

```bash
flutter pub get
flutter analyze
flutter test
```

Build Android:

```bash
flutter build apk --release --dart-define=APP_ENV=production
flutter build appbundle --release --dart-define=APP_ENV=production
```

Build iOS (macOS):

```bash
flutter build ios --release --no-codesign
```

## Đồng bộ Firebase (tùy chọn)

Ứng dụng không cần đăng nhập để chạy offline. Đăng nhập bằng Google là tùy chọn
để đồng bộ hai chiều Android ↔ iOS qua Firebase Authentication + Cloud
Firestore với mã hóa đầu cuối (AES-256-GCM theo bản ghi, khóa vault chỉ nằm
trong envelope; Firestore chỉ nhận bản mã).

Bản dựng cần cấu hình client Firebase truyền qua `--dart-define`:

```bash
cp firebase_config.example.json firebase_config.json   # điền từ Firebase Console
flutter build apk --release --dart-define=APP_ENV=production \
  --dart-define-from-file=firebase_config.json
```

Không commit `firebase_config.json`, `google-services.json` hay
`GoogleService-Info.plist` (đã gitignore); các mẫu nằm ở
`firebase_config.example.json` và `docs/setup/examples/`. Thiếu cấu hình, ứng
dụng hiển thị “Chưa cấu hình Firebase” và vẫn dùng bình thường offline.
Hướng dẫn đầy đủ (package Android
`vn.lichviet.vietnamese_calendar_premium`, bundle iOS
`vn.lichviet.vietnameseCalendarPremium`, SHA-1/SHA-256, OAuth client, App
Check/Enforcement, CI secrets `FIREBASE_CONFIG_JSON`/`GOOGLE_SERVICES_JSON`/
`GOOGLE_SERVICE_INFO_PLIST`) ở
[hướng dẫn cấu hình Firebase](docs/setup/FIREBASE_SETUP.md).
`pubspec.lock` được giữ và commit theo hướng dẫn đó. Repo có `firestore.rules`
(mặc định từ chối, chỉ chủ UID, kiểm tra kiểu/kích thước/trường bất biến), bộ
test Security Rules chạy bằng Firebase Emulator Suite trong CI và Firebase App
Check trên client (`FIREBASE_APP_CHECK_ENABLED`/`FIREBASE_APP_CHECK_DEBUG`);
chưa deploy Rules/App Check lên project thật và chưa bật Enforcement App Check.
Cloudflare Worker + D1 là mã cũ chỉ để nhập vault Cloudflare cũ, không bắt buộc
với người dùng mới và không cần billing (chỉ dùng gói Firebase Spark).

Tài liệu: [cấu hình Firebase thật & CI secrets](docs/setup/FIREBASE_SETUP.md),
[kiến trúc Firebase](docs/architecture/FIREBASE_ARCHITECTURE.md),
[đăng nhập Google](docs/auth/GOOGLE_SIGN_IN.md),
[đồng bộ Firestore](docs/sync/FIRESTORE_SYNC.md),
[thiết kế E2EE](docs/security/E2EE_DESIGN.md),
[Firestore Security Rules & App Check](docs/security/FIRESTORE_RULES.md),
[mô hình mối đe dọa](docs/security/THREAT_MODEL.md),
[chuyển từ Cloudflare](docs/migration/CLOUDFLARE_TO_FIREBASE.md),
[kiểm thử Android ↔ iOS](docs/testing/ANDROID_IOS_SYNC_TESTS.md).

## Ghi chú về dữ liệu tín ngưỡng

Các thông tin ngày tốt/xấu, giờ hoàng đạo, hướng xuất hành, sao tốt/xấu và
văn khấn mang tính tham khảo theo truyền thống, không phải tư vấn khoa học
hay pháp lý. Xem [docs/calendar/ALMANAC.md](docs/calendar/ALMANAC.md).

## Giấy phép

MIT (xem [LICENSE](LICENSE)). Nội dung văn khấn truyền thống được biên tập và
ghi nguồn trong từng bài; xem [docs/calendar/PRAYER_LIBRARY.md](docs/calendar/PRAYER_LIBRARY.md).
