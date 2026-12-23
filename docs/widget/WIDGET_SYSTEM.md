# Hệ thống Widget màn hình chính

Tài liệu này mô tả lớp Widget bổ sung trên ứng dụng Lịch Việt Nam Premium hiện có.
Hệ thống widget chỉ đọc dữ liệu đã có từ Calendar Engine, SQLite và kho lịch pháp;
không tạo Calendar Engine thứ hai, không thêm bảng dữ liệu lịch mới và không cần
Internet để hiển thị.

## Kiến trúc

- `lib/features/widget/domain/widget_models.dart`: bốn kích thước (`1×1`, `2×2`,
  `2×4`, `4×4`), cỡ chữ Nhỏ/Vừa/Lớn, cấu hình widget, payload JSON dùng chung
  cho Flutter/native.
- `lib/features/widget/domain/widget_data_provider.dart`: tạo `WidgetPayload` từ
  `VietnamCalendarEngine`, `VietnamHolidays`, `LichPhapDayInfo` và danh sách sự
  kiện hiện có. Không thêm dữ liệu phong thủy chưa xác minh; trường nào chưa có
  trong kho lịch pháp thì để trống.
- `lib/features/widget/data/widget_config_store.dart`: lưu hồ sơ cấu hình theo
  từng kích thước/widget trong SharedPreferences riêng (`widget_configs_v1`),
  không nằm trong `AppSettings` hay dữ liệu đồng bộ E2EE.
- `lib/features/widget/data/widget_update_manager.dart`: tạo payload, ghi hồ sơ và
  payload qua cầu nối native, yêu cầu native làm mới.
- `lib/features/widget/data/widget_bridge.dart`: `MethodChannel`
  `vietnamese_calendar_premium/widget_bridge`; lỗi thiếu plugin không làm hỏng ứng
  dụng.
- `lib/features/widget/domain/widget_deep_link.dart`: phân tích
  `lichviet://widget/day/YYYY-MM-DD`, `lichviet://widget/events`,
  `lichviet://widget/month/YYYY-MM` và `lichviet://widget/preview`.
- `lib/features/widget/presentation/widget_preview.dart` và
  `widget_preview_studio_screen.dart`: Preview Studio trong ứng dụng, xem trước
  bốn kích thước, đổi màu/nền/cỡ chữ (Nhỏ/Vừa/Lớn)/tùy chọn, chọn số sự kiện,
  ẩn tên sự kiện, lưu cấu hình và ghi rõ “Dữ liệu mẫu” khi dùng dữ liệu minh
  họa; cỡ chữ được áp dụng cho text preview bằng `TextScaler`.
- `lib/app/app.dart`: nghe thay đổi dữ liệu local, thay đổi cấu hình/theme, quay
  lại foreground/đổi múi giờ và yêu cầu làm mới widget; định tuyến deep link vào
  ứng dụng.

## Chia sẻ dữ liệu Flutter ↔ native

- Android: `MainActivity` nhận `payload`, `profiles`, `requestUpdate`,
  `getInstances`, `getInstanceConfigs`, `setInstanceConfig`; ghi vào
  `SharedPreferences` riêng `vietnamese_calendar_widget` cùng process với widget.
- iOS: `WidgetBridgePlugin` ghi cùng dữ liệu vào App Group
  `group.vn.lichviet.vietnameseCalendarPremium`; WidgetKit đọc từ App Group.
- Dữ liệu không chứa khóa hay bí mật; widget không gọi mạng.
- Cấu hình Android lưu theo từng widget instance (`instance_<widgetId>_config`)
  nên mỗi widget đặt trên màn hình chính có cấu hình riêng, không ghi đè widget
  khác. Trên iOS 17 trở lên, `AppIntentConfiguration` cho phép mỗi widget đặt trên
  màn hình chính chọn hồ sơ riêng (`profileId` lưu theo instance trong App Group
  tại `instance_<id>_profile_id`); iOS 15–16 giữ `StaticConfiguration` và dùng hồ
  sơ theo họ kích thước Small/Medium/Large.

## Bốn kích thước

- `1×1`: giờ hệ thống, thứ, ngày dương, ngày âm rút gọn, dấu hiệu có sự kiện nếu
  bật và còn không gian.
- `2×2`: giờ, thứ, ngày dương, ngày âm, sự kiện gần nhất/trong ngày (không bỏ
  phần sự kiện), số sự kiện còn lại, tùy chọn Can Chi/dấu chấm sự kiện.
- `2×4`: thêm lịch tháng, ngày âm từng ô, đánh dấu hôm nay, dấu chấm sự kiện,
  sự kiện gần nhất; Android hỗ trợ chạm ngày, chạm sự kiện và chuyển tháng trong
  phạm vi dữ liệu tháng đã chuẩn bị (tháng trước/hiện tại/tháng sau).
- `4×4`: kết hợp lịch tháng, danh sách nhiều sự kiện, ngày lễ/kỷ niệm, Can Chi,
  tiết khí, Trực, sao tốt/xấu, giờ hoàng đạo, Tài Thần/Hỷ Thần, Thần ngày và
  trạng thái Hoàng đạo/Hắc đạo khi bật thông tin phong thủy; chỉ hiển thị Thần
  ngày khi `LichPhapDayInfo` có dữ liệu thật.

## Cấu hình và Preview Studio

Trang **Cài đặt → Widget màn hình chính → Widget & Preview Studio** cho phép
chọn kích thước, chủ đề màu (Xanh ngọc/Trắng ngà/Vàng champagne), nền (Theo
máy/Sáng/Tối), cỡ chữ (Nhỏ/Vừa/Lớn, mặc định Vừa), bật/tắt giờ hệ thống, ngày
dương, ngày âm, thứ, lịch tháng, sự kiện, dấu chấm sự kiện, Can Chi, tiết khí,
thông tin phong thủy, định dạng 12h/24h, số sự kiện hiển thị (1–10) và ẩn tên sự
kiện. Mỗi hồ sơ được lưu độc lập (cỡ chữ nằm trong trường `textSize` của cấu
hình JSON, không ghi đè hồ sơ khác); Preview Studio dùng dữ liệu thật từ hệ
thống, và nếu bật dữ liệu mẫu thì có nhãn “Dữ liệu mẫu” rõ ràng.

Preview Studio hiển thị các widget iOS đang đặt trên màn hình chính kèm hồ sơ
đang chọn (`profileId` do AppIntent cung cấp) và cho sửa hồ sơ đó; khi lưu, cấu
hình instance được ghi vào App Group và cập nhật lại hồ sơ được chọn, không ghi
đè widget khác. Trên iOS 15–16, Preview Studio giữ hồ sơ theo từng instance như
trước.

## Cập nhật

- Ứng dụng yêu cầu làm mới khi thêm/sửa/xóa sự kiện (qua
  `LocalDataChangeNotifier`), đổi cấu hình, đổi theme, trở lại foreground hoặc đổi
  múi giờ.
- Android dùng `AlarmManager.setInexactRepeating` 15 phút/lần khi có widget, kèm
  receiver cho `BOOT_COMPLETED`, `DATE_CHANGED`, `TIME_SET`, `TIMEZONE_CHANGED`,
  `MY_PACKAGE_REPLACED`; không chạy nền liên tục.
- iOS dùng WidgetKit timeline theo giới hạn của hệ điều hành; ứng dụng gọi
  `WidgetCenter.shared.reloadAllTimelines()` khi dữ liệu/cấu hình đổi.
- Giờ lấy từ đồng hồ hệ thống thiết bị, hỗ trợ 12h/24h; không phụ thuộc giờ
  server và không cam kết cập nhật từng giây.

## Deep link

- Widget chạm ngày mở `DayDetailScreen` của ngày đó.
- Widget chạm sự kiện mở tab Sự kiện.
- Widget chạm phần tháng mở tab Lịch ở chế độ tháng.
- Android dùng `PendingIntent` với URI `lichviet://widget/...`; iOS dùng
  `widgetURL`/`Link` cùng URI. Flutter bật deep linking (`flutter_deeplinking_enabled`
  trên Android, `FlutterDeepLinkingEnabled` trên iOS) và xử lý trong
  `LichVietApp`.

## Android

Mã nguồn được sinh từ `tool/widget_platforms.py` trong quá trình bootstrap nền
tảng, gồm `WidgetStorage`, `WidgetRenderer`, bốn provider
`CalendarWidgetSmallProvider/Medium/Wide/Large`, `WidgetActionReceiver`,
`WidgetSystemReceiver`, bốn layout XML và bốn `appwidget-provider` XML. Provider
hỗ trợ resize bằng `onAppWidgetOptionsChanged`, nhiều instance, cập nhật khi dữ
liệu/ngày/múi giờ thay đổi, deep link và cỡ chữ Nhỏ/Vừa/Lớn từ cấu hình
(`textSize`: 0.85/1.0/1.15) được áp dụng cho các `TextView` bằng
`setTextViewTextSize`, gồm lưới tháng và ô ngày. Chưa kiểm thử runtime trên
launcher thiết bị/emulator thật trong đợt này; bằng chứng hiện có là build
APK/AAB thành công cùng kiểm tra mã nguồn/manifest/layout.

## iOS

Mã nguồn `ios/WidgetExtension/LichVietWidget.swift` dùng WidgetKit + SwiftUI,
đọc dữ liệu từ App Group; `tool/add_ios_widget_target.rb` thêm target extension
vào `Runner.xcodeproj` trong quá trình bootstrap trên macOS. Thiết kế được ánh xạ
sang Small/Medium/Large của WidgetKit (Small gần với 2×2 thu gọn, Medium gần với
2×4, Large gần với 4×4); không giả định iOS có đúng các kích thước Android. Cỡ
chữ Nhỏ/Vừa/Lớn trong cấu hình được áp dụng bằng `widgetTextScale`
(0.85/1.0/1.15) cho font các view SwiftUI, gồm lưới tháng. Trên iOS 17 trở lên,
widget dùng `AppIntentConfiguration` với `WidgetProfileIntent`
(`WidgetProfileIntent.swift` được chia sẻ cho cả Runner và extension) để mỗi
widget chọn hồ sơ riêng trong App Group; `WidgetCenter` đọc cấu hình đã chọn qua
`widgetConfigurationIntent(of:)` và lưu `profileId` theo instance trong App
Group. iOS 15–16 vẫn dùng `StaticConfiguration` với hồ sơ theo họ kích thước.
Giới hạn: chưa kiểm thử runtime trên thiết bị/máy mô phỏng iOS; trên iOS 15–16
nhiều widget cùng họ vẫn dùng chung hồ sơ họ đó.

## Kiểm thử và bằng chứng

- `test/widget_data_test.dart`: 16 test (4 test đơn vị dữ liệu widget gồm
  `thanNgayName`/`isHoangDao`, 3 test cấu hình/update manager gồm lưu/đọc cỡ chữ
  riêng cho từng hồ sơ và mặc định Vừa, 1 test deep link, 1 test hợp đồng
  `WidgetInstanceInfo.profileId`, 7 widget test Preview Studio/deep link gồm 4×4
  Thần ngày/Hoàng đạo bật/tắt phong thủy, chọn cỡ chữ Lớn cho 4×4 không tràn/áp
  dụng tỉ lệ, hiển thị/sửa hồ sơ theo instance và dùng `profileId` widget chọn).
- `widget-verification.yml`: kiểm tra cú pháp Python/Ruby, analyze, chạy test
  widget, build Android APK/AAB, build iOS không mã hóa ký kèm kiểm tra
  `Runner.app/PlugIns/LichVietWidgetExtension.appex` và upload artifact.
- Widget Verification `#11` trên commit `3b40331` đã pass (widget-tests 52s,
  Android 8m28s, iOS 45m32s); trước đó `#9` trên `670e858` pass (widget-tests 49s,
  Android 8m39s, iOS 29m52s) và `#6` trên `48d99d2` pass (widget-tests 54s,
  Android 6m27s, iOS 40m0s) với artifact `widget-verification-android` 59 MB
  (sha256 `b011c65094fbda6b604d83d88c76219ff354787ba6357dce9eab629471c068db`)
  và `widget-verification-ios` 17.4 MB (sha256
  `7d435a2e79ca96336c1eb85133f23bf119f4a90439fc0e2c171b619a0c26a3c9`).
- CI `#200` pass toàn bộ 252 test Flutter và 13 test backend; Security Audit
  `#160` và Firebase Emulator `#168` pass.
- Việc Flutter build thành công chỉ xác nhận mã nguồn biên dịch (và iOS đã chứa
  `.appex`); không thay thế kiểm thử runtime widget native trên launcher/WidgetKit.
  Các mục resize, khởi động lại thiết bị, nhiều instance và deep link thực tế vẫn
  cần kiểm thử trên thiết bị/emulator; iOS 15–16 chưa có cấu hình riêng cho từng
  instance cùng họ kích thước.
