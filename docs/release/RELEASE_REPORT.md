# Báo cáo kiểm thử phát hành

- Ngày kiểm thử: 23/12/2026 (UTC).
- Nhánh: `main`.
- Commit mã nguồn: `7b8f00d` (nền tảng: `8c43513`).
- Workflow kiểm thử phát hành:
  <https://github.com/BotCoffeeTea/vietnamese-calendar-premium/actions/runs/51275998334>
- CI: <https://github.com/BotCoffeeTea/vietnamese-calendar-premium/actions/runs/51275998406>
- Security Audit: <https://github.com/BotCoffeeTea/vietnamese-calendar-premium/actions/runs/51275998233>
- Firebase Emulator: <https://github.com/BotCoffeeTea/vietnamese-calendar-premium/actions/runs/51275998259>

Báo cáo này ghi lại kết quả đợt kiểm thử phát hành trên GitHub Actions cho
bản Android APK/AAB thử nghiệm và bản iOS không mã hóa ký. Các kiểm thử chạy
trên mã nguồn `7b8f00d`, không dùng cấu hình Firebase project thật và không có
billing. Workflow `release-verification.yml` hiện chạy thủ công
(`workflow_dispatch`) để tránh build iOS trên mỗi lần push; iOS build dùng
`macos-15-intel` và Flutter 3.38.10 cho UIScene API.

## Kết quả từng nhóm kiểm thử

| Nhóm kiểm thử | Kết quả | Bằng chứng |
| --- | --- | --- |
| Phân tích và định dạng (`flutter analyze`, `dart format --set-exit-if-changed`) | PASS | Job `analyze`; không có lỗi phân tích, 120 info/warning không chặn; định dạng bắt buộc pass. |
| Unit/widget tests | PASS | Job `unit-widget`: 216 test Flutter pass, gồm 12 test trợ năng (`test/accessibility_test.dart`) và các test đơn vị/widget hiện có. |
| Integration tests | PASS | Job `integration` trên Android emulator API 34: `integration_test/app_test.dart` mở ứng dụng và điều hướng 5 mục chính. Không BLOCKED. |
| Firebase Emulator + Security Rules | PASS | Job `firebase-emulator` và Firebase Emulator `#135`: smoke test Auth + Firestore và 29 test Security Rules pass. |
| E2EE security tests | PASS | Job `e2ee`: 58 test trong `test/firebase_sync_test.dart` pass (AAD v1/v2, xoay khóa, hợp nhất, chống phát lại, mã liên kết, xóa tài khoản, tự đồng bộ và widget test liên quan). |
| Calendar golden tests | PASS | Job `calendar-golden`: 6 test trong `test/calendar_golden_test.dart` pass (Tết 2000–2026, tháng 11 nhuận 2033/2034 và 2128/2129, mốc 1967–1968, vòng lặp 1800–2199, 24 tiết khí, tiết khí 2024). |
| Backup mã hóa trên DB trống | PASS | Job `backup-restore`: 4 test trong `test/backup_service_test.dart` pass, gồm test mới `khôi phục sao lưu mã hóa trên DB trống như thiết bị mới` (xuất mã hóa từ thiết bị A, tạo DB mới rỗng, giải mã và khôi phục sự kiện/ghi chú). |
| Backend tests | PASS | Job `backend / backend-test`: 13 test (`node --test`) pass, gồm syntax check và kiểm tra cấu hình Wrangler/D1. |
| Security source audit | PASS | Job `source-audit` và Security Audit `#127`: quét secret, ràng buộc phụ thuộc, giấy phép và nguồn/quyền dữ liệu trong docs. |
| Dependency audit | PASS | Job `dependency-audit`: `npm audit --audit-level=high` không còn khuyến nghị mức high. |
| Android build | PASS | Job `android-build`: APK release và AAB build thành công, artifact `release-verification-android`. |
| iOS build (không mã hóa ký) | PASS | Job `ios-build`: `flutter build ios --release --no-codesign` thành công với Flutter 3.38.10 (có UIScene API cho `firebase_auth`) và deployment target iOS 15.0 cho `cloud_firestore`; `intl` cho phép 0.19–0.20; artifact `release-verification-ios`. |

Ghi chú: bản Android dùng debug signing vì repo chưa có keystore phát hành;
bản iOS là bản không mã hóa ký (chưa có certificate/provisioning). Đây là bản
dùng để kiểm thử, chưa phải bản ký phát hành App Store/Play Store.

## Artifact build

| Artifact | Kích thước | SHA-256 |
| --- | --- | --- |
| `app-release.apk` | 61 MB | `883dbcfc959ad63c4141eb374fd16160a52748a664f5225f70fba4057b772ecc` |
| `app-release.aab` | 31 MB | `2df9005c91dcfffa38c16cf5df5c167d2fea34ce00aa01586c95a076778ad904` |
| `Runner.app.zip` | 17 MB | `ebd2f9d1b48354d319dd23215ba6296da80ad7272020efe09f595c09d5efbc9a` |

Artifact tải từ trang run ở trên: `release-verification-android` (APK + AAB) và
`release-verification-ios` (`Runner.app.zip`).

## Lỗi còn tồn P0/P1

### P0

- Không ghi nhận lỗi P0 nào trong đợt kiểm thử này.

### P1

- **iOS chưa có signing/provisioning:** bản build thành công ở dạng không mã
  hóa ký; chưa có certificate/provisioning profile nên chưa thể phát hành App
  Store. Giảm thiểu: dùng bản `Runner.app.zip` để kiểm thử nội bộ; cần cấu hình
  signing trước khi phát hành.
- **Chưa chạy với Firebase project thật:** đã kiểm thử bằng Firebase Emulator
  và Firestore giả; chưa có project Firebase thật, OAuth client/SHA thật, chưa
  deploy Security Rules, chưa bật Enforcement App Check và chưa đồng bộ hai
  thiết bị thật. Giảm thiểu: ứng dụng vẫn hoạt động đầy đủ offline và hiển thị
  “Chưa cấu hình Firebase”; cần cung cấp `firebase_config.json`/secrets và
  chạy kiểm thử end-to-end trước khi phát hành bản có đồng bộ.
- **Chưa kiểm thử trên thiết bị thật cho các tính năng phụ thuộc hệ điều hành:**
  thông báo nhắc lịch thật, TTS, quyền vị trí, thời tiết Open-Meteo thật và
  luồng khôi phục/xoay khóa vault trên thiết bị thật mới chạy ở mức đơn vị/
  widget/emulator. Giảm thiểu: các chức năng cốt lõi offline và backup/restore
  đã có test tự động; cần kiểm thử thủ công trước khi phát hành.
- **Phiên bản Flutter chưa đồng nhất giữa iOS build và CI/Android:** CI, unit/
  widget, integration và Android build dùng Flutter 3.29.3; riêng job iOS dùng
  Flutter 3.38.10 vì `firebase_auth` 6.7.1 dùng UIScene API
  (`FlutterSceneLifeCycleDelegate`) có từ Flutter 3.38, và `intl` được nới
  `>=0.19.0 <0.21.0` để tương thích cả hai. Giảm thiểu: đã xác nhận iOS build
  thành công trên 3.38.10; trước phát hành chính thức cần thống nhất Flutter
  hoặc pin bộ Firebase tương thích Flutter 3.29.3.

## Tính năng chưa xong

- Google Sign-In/Firebase Auth: đã có mã nguồn, cổng đăng nhập giả và emulator;
  chưa kiểm thử hộp thoại Google thật, xác thực lại khi xóa tài khoản trên
  thiết bị thật.
- Đồng bộ Firestore E2EE: mức lõi, test với Firestore giả/emulator; chưa chạy
  với Firebase project thật hay đồng bộ hai thiết bị thật.
- Nhật ký đồng bộ/chẩn đoán và nhiều vault: đã có test đơn vị; chưa có widget
  test UI hoặc kiểm thử thiết bị thật.
- Firebase Security Rules/App Check: đã có rules + test emulator; chưa deploy
  Rules, chưa bật Enforcement App Check trên Firebase Console.
- Lịch vạn niên: còn thiếu công thức cho phần lớn sao tốt/xấu, 28 Tú, Hạc thần
  và thuật toán giờ xuất hành Lý Thuần Phong chưa xác minh.
- Thời tiết Open-Meteo, TTS tiếng Việt, vị trí tự động: mới kiểm thử ở mức
  service/widget/emulator, chưa kiểm thử trên thiết bị thật.
- Cloudflare Worker/D1: mã cũ tùy chọn chỉ để nhập vault Cloudflare cũ, chưa
  triển khai thật.
- Ký phát hành Android/iOS: chưa có keystore/certificate/provisioning.
- GitHub Release: workflow `release.yml` đã có nhưng chưa tạo tag/release
  `v1.0.0` vì chưa có phê duyệt phát hành.

## Chi phí và dịch vụ đã bật

- **Firebase Spark (miễn phí):** Firebase Authentication (Google Sign-In),
  Cloud Firestore, Firebase App Check và Firebase Security Rules; không bật
  billing/Blaze, không dùng Functions/Storage/Hosting.
- **Cloudflare Worker + D1:** không bật/không deploy; chỉ là mã cũ nhập vault
  Cloudflare, không cần tài khoản Cloudflare cho người dùng mới.
- **Open-Meteo:** API thời tiết miễn phí, không cần khóa/billing.
- **GitHub Actions:** chạy trên repo công khai; không có chi phí dịch vụ trả
  phí bổ sung.
- **Google Sign-In/Firestore thật:** chưa cấu hình project thật nên chưa phát
  sinh chi phí ngoài gói Spark.

## Cài đặt và cấu hình Firebase

1. Cài đặt bản thử nghiệm Android: tải `release-verification-android` từ run ở
   trên, cài `app-release.apk` bằng `adb install app-release.apk` hoặc chuyển
   tệp APK vào thiết bị Android và cài thủ công.
2. AAB dùng để phát hành/kiểm thử trên Play Console (`app-release.aab`).
3. iOS: tải `Runner.app.zip`, giải nén `Runner.app`; bản này chưa mã hóa ký nên
   dùng cho kiểm thử trên simulator/thiết bị đã cấu hình, chưa thể đưa lên App
   Store.
4. Cấu hình Firebase thật: làm theo `docs/setup/FIREBASE_SETUP.md` (gói Spark,
   không billing); tạo `firebase_config.json`, `google-services.json` (Android)
   và `GoogleService-Info.plist` (iOS), thêm OAuth client Android/Web/iOS và
   SHA-1/SHA-256, bật App Check (Play Integrity/DeviceCheck) và deploy
   `firestore.rules`. Không commit các tệp cấu hình/bí mật; repo có mẫu
   `firebase_config.example.json` và `docs/setup/examples/`.
5. Build lại với cấu hình Firebase:
   `flutter pub get` rồi `flutter build apk --release --dart-define=APP_ENV=production --dart-define-from-file=firebase_config.json`
   (và `flutter build appbundle ...`, `flutter build ios --release --no-codesign ...`).
   Thiếu cấu hình, ứng dụng vẫn chạy bình thường offline và hiển thị “Chưa cấu
   hình Firebase”.

## Kết luận

Bản thử nghiệm Android APK/AAB và bản iOS không mã hóa ký đã vượt qua toàn bộ
nhóm kiểm thử tự động, integration test trên Android emulator, Firebase
Emulator/Security Rules, build Android và build iOS trên CI; không có lỗi P0.

Chưa kết luận sẵn sàng phát hành chính thức lên Play Store/App Store vì còn
các lỗi P1 chưa xử lý hoặc chưa có giảm thiểu được kiểm chứng: iOS chưa có
signing/provisioning, chưa chạy với Firebase project thật, chưa kiểm thử thủ
công trên thiết bị thật cho thông báo/TTS/vị trí/thời tiết và phiên bản Flutter
chưa đồng nhất giữa iOS build với CI/Android. Đủ điều kiện phát hành bản thử
nghiệm (APK/AAB/iOS không mã hóa ký) để kiểm thử nội bộ và tiếp tục hoàn tất
các mục P1 trước khi phát hành chính thức.
