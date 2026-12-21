# Lịch Việt Nam Premium

Ứng dụng lịch Việt Nam đầy đủ cho Android và iOS, viết bằng Flutter/Dart,
hoạt động offline-first, có lịch âm dương 1800–2199, lịch vạn niên, sự kiện,
nhắc lịch, văn khấn, thời tiết miễn phí và đồng bộ mã hóa đầu cuối.

> Trạng thái triển khai, kết quả kiểm thử và các phần còn dang dở được ghi
> trung thực trong [docs/release/STATUS.md](docs/release/STATUS.md).
>
> Đã xác minh trên GitHub Actions: CI `#18` xanh (36 test Flutter và 13 test
> backend), Android APK/AAB build thành công, iOS build không mã hóa ký thành
> công. Xem [Trạng thái](docs/release/STATUS.md) để biết phần nào còn
> PARTIAL/BLOCKED.

## Đặc điểm chính

- Calendar Engine thuần Dart, không phụ thuộc bảng tra cứng, hỗ trợ 1800–2199.
- Quy tắc múi giờ lịch sử theo đặc tả dự án: UTC+8 trước 1968, UTC+7 từ 1968.
- Canonical lunar core, astronomy helpers, Can Chi, 24 tiết khí và lịch vạn niên.
- Offline-first: SQLite + SharedPreferences; mọi tính năng cốt lõi chạy không cần Internet.
- Giao diện Material 3 tùy biến, sáng/tối, tiếng Việt rõ ràng.
- Thư viện văn khấn 100 bài có metadata nguồn/quyền sử dụng rõ ràng.
- Backend Cloudflare Workers + D1 (Free tier) cho đồng bộ E2EE tùy chọn.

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
    sync/              # E2EE sync, thiết bị, khôi phục
backend/
  worker/              # Cloudflare Worker API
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

## Ghi chú về dữ liệu tín ngưỡng

Các thông tin ngày tốt/xấu, giờ hoàng đạo, hướng xuất hành, sao tốt/xấu và
văn khấn mang tính tham khảo theo truyền thống, không phải tư vấn khoa học
hay pháp lý. Xem [docs/calendar/ALMANAC.md](docs/calendar/ALMANAC.md).

## Giấy phép

MIT (xem [LICENSE](LICENSE)). Nội dung văn khấn truyền thống được biên tập và
ghi nguồn trong từng bài; xem [docs/calendar/PRAYER_LIBRARY.md](docs/calendar/PRAYER_LIBRARY.md).
