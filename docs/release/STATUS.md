# Trạng thái triển khai

Cập nhật theo trạng thái mã nguồn tại commit `9051abf` trên nhánh `main`.
CI `#39` thành công trên commit đó: Flutter analyze + 74 test Flutter (70 test
cũ + 4 test mới cho khóa khôi phục, mã liên kết, thu hồi thiết bị và xóa tài
khoản) và 13 test backend. Firebase Emulator `#7` thành công trên commit đó.
Trước đó CI `#36` và Firebase Emulator `#4` xác nhận 70 test Flutter trên
`c0c8ab5`; CI `#31` xác nhận 68 test Flutter cho xuất hành; CI `#29` xác nhận
63 test Flutter cho văn khấn; CI `#27` xác nhận 59 test Flutter + 13 test backend
cho lịch pháp/golden.
Android Build `#5` trên `04f2301` đã thành công; chưa build lại APK/AAB kể từ
khi thêm plugin Firebase. iOS Build `#1` trên `0f0ac7b` là bản iOS đã xác minh;
iOS Build `#2` trên `04f2301` thất bại trước khi chạy do runner macOS không
nhận job (lỗi hạ tầng).

## Kết quả đã xác minh

| Hạng mục | Trạng thái | Bằng chứng |
| --- | --- | --- |
| Repository, nhánh, quyền truy cập | DONE | Repo công khai `BotCoffeeTea/vietnamese-calendar-premium`; nhánh `main`; mã nguồn kiểm chứng ở commit `2b01eda`. |
| Kiến trúc, tài liệu kỹ thuật | DONE | `docs/architecture/*`, `docs/calendar/*`, `docs/security/*`, `docs/sync/FIRESTORE_SYNC.md`, `docs/auth/GOOGLE_SIGN_IN.md`, `docs/migration/CLOUDFLARE_TO_FIREBASE.md`, `docs/testing/ANDROID_IOS_SYNC_TESTS.md`, `docs/database/DATABASE.md`. |
| Flutter analyze | DONE | CI `#22` thành công; chỉ còn info/warning không chặn. |
| Unit + widget tests | DONE | 74 test Flutter pass trong CI `#39` (trong đó 17 test đồng bộ Firebase trong `test/firebase_sync_test.dart`, gồm mã hóa AES-256-GCM/XChaCha20-Poly1305, UUID/tombstone, nhắc việc, xung đột/khôi phục, nhập vault Cloudflare cũ, cấu hình emulator, khóa khôi phục, mã liên kết, thu hồi thiết bị và xóa tài khoản) + 13 test backend. |
| Backend syntax + API tests | DONE | CI `#39` job `backend-test` thành công: 13 test (`node --test`) cho xác thực đầu vào và Worker API với D1 giả. Chưa chạy trên D1 thật. |
| Đăng nhập Google + Firebase Auth | PARTIAL | Mã nguồn + test với cổng đăng nhập giả (chưa đăng nhập, hủy đăng nhập, đăng xuất, lỗi xác thực, thiếu cấu hình), chế độ Firebase Emulator (Auth emulator tạo tài khoản/đăng nhập lại, kiểm tra UID ổn định trong Firebase Emulator `#7`) và màn hình tài khoản có xóa tài khoản Firebase Auth (`User.delete`, có thể yêu cầu đăng nhập gần đây). Cần Firebase project, OAuth client Android/iOS, SHA fingerprint và kiểm thử hộp thoại Google trên thiết bị thật. |
| Đồng bộ Firestore E2EE | DONE (mức lõi) | Sync Engine hai chiều cho sự kiện/lịch (`calendar_events` + `personal_events`), nhắc việc (`reminders`), ghi chú, yêu thích, lịch sử đọc và cài đặt; mã hóa từng bản ghi AES-256-GCM hoặc XChaCha20-Poly1305 (AAD gắn vault/record/loại/schema) + UUID/tombstone + bọc khóa vault X25519/HKDF + hợp nhất ba chiều theo trường + lịch sử xung đột/khôi phục + tombstone + nhập vault Cloudflare cũ; 17 test pass trong CI `#39` với Firestore giả. Firebase Emulator `#7` smoke test Auth + Firestore Emulator pass. Chưa deploy Firestore thật, chưa kiểm thử hộp thoại Google thật hay đồng bộ hai thiết bị Android/iOS thật. |
| Firebase Emulator (Auth + Firestore) | DONE (mức lõi) | `firebase.json`, cấu hình `FIREBASE_USE_EMULATOR`/host/port trong `FirebaseClientConfig`, `FirebaseBootstrap` gọi `useAuthEmulator` + `useFirestoreEmulator`; workflow `firebase-emulator.yml` chạy smoke test Auth (tạo/đăng nhập lại, UID ổn định) và Firestore (ghi/đọc/xóa bản ghi theo đường dẫn ứng dụng): chạy `#7` thành công. Chưa chạy Google Sign-In thật trên emulator/thiết bị. |
| Quản lý thiết bị, khóa khôi phục, mã liên kết, thu hồi | DONE (mức lõi) | Màn hình tài khoản hiển thị tài khoản Google hiện tại, trạng thái/thời điểm đồng bộ, danh sách thiết bị (tên, public key Ed25519/X25519, thời điểm, đã thu hồi), khóa khôi phục, mã liên kết, sao lưu/phục hồi, đăng xuất, xóa tài khoản. Khóa khôi phục 160-bit CSPRNG hiển thị một lần có xác nhận đã lưu, chỉ lưu envelope HKDF-SHA-256 + AES-256-GCM; đổi khóa hoặc thu hồi bọc lại envelope cho thiết bị còn lại. Mã liên kết 8 ký tự CSPRNG, hạn 10 phút, tối đa 5 lượt thử, Firestore chỉ lưu `codeHash`; thiết bị cũ ký challenge Ed25519; thiết bị mới kiểm tra chữ ký rồi mới đăng ký, `deviceId` không đủ xác thực. Thiết bị bị thu hồi không đồng bộ được kể cả offline rồi online và không tự đăng ký lại khi thiếu tài liệu thiết bị; xóa tài khoản xóa Firestore theo UID, Auth và dữ liệu đồng bộ local (giữ dữ liệu ứng dụng trên máy). 4 test mới pass trong CI `#39`. Chưa kiểm thử trên thiết bị thật; chưa có Security Rules/App Check cưỡng chế phía máy chủ. |
| Android APK + AAB | DONE (bản cũ) | Android Build `#5` thành công trên `04f2301`, artifact `lich-viet-apk` 25.7 MB (sha256 `f3a4b8d7bfa8e348ac663e6f4ce57bde3acc00fc9de4edeb6c67da6cd6aaaa1f`) và `lich-viet-aab` 26 MB (sha256 `42c51a5c17040a465ef42b9d3591b9f4ae7e662a4fece7699feb940a9a24c9ad`): <https://github.com/BotCoffeeTea/vietnamese-calendar-premium/actions/runs/50807724097> Chưa build lại sau khi thêm Firebase/Google Sign-In. |
| iOS build (không mã hóa ký) | PARTIAL | iOS Build `#1` trên `0f0ac7b` thành công, artifact `lich-viet-ios-app` 23.7 MB: <https://github.com/BotCoffeeTea/vietnamese-calendar-premium/actions/runs/50785296662>. iOS Build `#2` trên `04f2301` thất bại trước khi chạy: runner không nhận job / lỗi hạ tầng: <https://github.com/BotCoffeeTea/vietnamese-calendar-premium/actions/runs/50807853403> Chưa có build iOS nào trên mã từ `951d69b` trở về sau (gồm plugin Firebase). |
| Calendar Engine 1800–2199 | DONE (mức lõi) | Test các mốc Tết 2023–2026, 1968, 1800, 2199, tháng nhuận 2020/2023/2025, round-trip, tiết khí 2024. Chưa có golden test đầy đủ 400 năm. |
| Quy tắc múi giờ lịch sử | DONE theo đặc tả | UTC+8 trước 1968, UTC+7 từ 1968; có test đơn vị theo ngày dương. |
| Sự kiện, lặp năm nhuận, tombstone | DONE (mức lõi) | Test chính sách tháng thường/chỉ nhuận/cả hai; lưu/xóa mềm SQLite. |
| Sổ tay ghi chú | DONE (mức lõi) | Repository + màn hình + test lưu/xóa mềm; chưa có interaction test UI. |
| Sao lưu JSON/mã hóa | DONE (mức lõi) | Test xuất/nhập, kiểm tra toàn vẹn, sai mật khẩu, định dạng mới hơn. |
| Thư viện văn khấn | DONE (mức lõi) | 100 bài, ID duy nhất, metadata đầy đủ; test tải/tìm kiếm/danh mục pass; chưa có hiệu đính văn hóa/ngôn ngữ độc lập hoặc đối chiếu ấn phẩm cụ thể. |
| Nguồn/quyền văn khấn, nhóm tra cứu, bài riêng | DONE (mức lõi) | 100 bài chuyển sang cấu trúc mới khi tải (`id, title, category, occasion, tradition, intro, offeringGuide, prayerText, explanation, sourceReferences, editorialStatus, licenseStatus, version`), giữ ghi chú nguồn cũ; nguồn lichngaytot.com do người dùng cung cấp được ghi là chưa đối chiếu; 20 nhóm tra cứu; lưu/sửa/xóa mềm bài riêng trong SQLite schema v3 (`prayer_personal_articles`, có trong sao lưu); màn hình chi tiết hiển thị nguồn, trạng thái biên tập/quyền và ghi rõ tham khảo/không bắt buộc; `docs/content/SOURCES.md`, `LICENSES.md`, `EDITORIAL_POLICY.md`; 4 test mới pass trong CI `#29`. Chưa đối chiếu bản in, chưa tải/đối chiếu nội dung lichngaytot.com; nhóm Thanh Minh/Đoan Ngọ chưa có bài; bài riêng chưa đưa vào đồng bộ Firestore E2EE (chỉ nằm trong SQLite và bản sao lưu). |
| Lịch vạn niên | PARTIAL | Trực nay tính theo tháng lệnh **tiết khí** (dị bản tháng âm lịch được lưu và hiển thị khi khác); đã có 12 thần ngày hoàng đạo/hắc đạo, Nguyệt Phá, Tuế Phá, Tam Sát, Thiên Mã, 6 giờ hoàng đạo, Hỷ/Tài thần. Chưa có công thức cho phần lớn sao tốt/xấu, chưa xác minh mốc chu kỳ 28 Tú, chưa có Hạc thần; thuật toán giờ xuất hành Lý Thuần Phong chưa xác minh nên chỉ hiển thị ý nghĩa tham khảo, chưa gán giờ cụ thể. |
| Xuất hành và hướng Tài Thần, Hỷ Thần | DONE (mức lõi) | `assets/data/lich_phap/xuat_hanh.json` tách bốn hệ thống: giờ hoàng đạo/hắc đạo (bảng 12 giờ đã có), giờ xuất hành sáu trạng thái (Đại An, Lưu Niên, Tốc Hỷ, Xích Khẩu, Tiểu Cát, Không Vong; chỉ ý nghĩa tham khảo, `status = unverified`, ghi “Chưa xác minh thuật toán”, không gán giờ), hướng Tài Thần và hướng Hỷ Thần theo thiên can ngày (bảng 10 can khớp `AlmanacRules`); mỗi trạng thái/hướng có ý nghĩa, quan niệm tốt/xấu, cách tính, chu kỳ, việc phù hợp, nguồn; giao diện ghi can ngày, hệ quy chiếu hướng la bàn và không thay thế giờ tốt/an toàn giao thông, thời tiết, sức khỏe, lịch trình; tra cứu theo 7 mục đích kèm nguồn từng bảng; 5 test mới pass trong CI `#31`. Chưa đối chiếu bản in, thuật toán Lý Thuần Phong chưa xác minh. |
| Kho lịch pháp (Trực, 28 Tú, sao tốt/xấu) | PARTIAL | `assets/data/lich_phap/` (12 Trực, 28 Tú, 22 cát tinh, 20 hung tinh, 12 thần ngày, nguồn) + `docs/calendar/LICH_PHAP.md`; màn hình chi tiết ngày tách lớp và đánh giá 9 mục đích không cộng điểm; 7 test kho/quy tắc + 5 golden test (Tết 2000–2026, mốc 1967–1968 ghi 3 dị bản, vòng lặp 1800–2199, tiết khí) pass trong CI `#27`. Chưa đối chiếu bản in, mọi bản ghi để `needs_verification`; chỉ 4 sao + 12 thần ngày có công thức; 28 Tú chưa tính theo ngày; golden test ghi lại lỗi tháng nhuận sát tháng 11 của Calendar Engine (ví dụ 2034). |
| Nhắc lịch | PARTIAL | Notification scheduler + plugin biên dịch thành công trong APK/AAB/iOS; chưa kiểm thử giao thông báo thực tế trên thiết bị. |
| Thời tiết Open-Meteo | PARTIAL | Service/repository test bằng MockClient và cache SQLite pass trong CI `#22`; chưa gọi API thật trên thiết bị. |
| TTS tiếng Việt | PARTIAL | Plugin `flutter_tts` biên dịch trong Android/iOS build; chưa kiểm thử phát âm trên thiết bị. |
| Vị trí tự động | PARTIAL | `geolocator` + quyền manifest/Info.plist đã cấu hình; chưa kiểm thử permission flow trên thiết bị. |
| Đồng bộ Cloudflare cũ | PARTIAL | Giữ nguyên mã cũ; Worker kiểm tra thành viên vault + 13 test backend pass trong CI `#22`. Chưa deploy Worker/D1 thật; `fetchLegacyPayload()` mới chỉ kiểm tra gián tiếp qua luồng nhập với nguồn giả. |
| Cloudflare Worker/D1 | BLOCKED (triển khai) | Code + migration + test với D1 giả; cần tài khoản Cloudflare và `database_id` thật. Repo không chứa credentials. |
| Firebase Security Rules + App Check | NOT STARTED | Thuộc bước roadmap kế tiếp; chưa có `firestore.rules`; workflow `firebase-emulator.yml` đã sẵn sàng để bổ sung test Security Rules/App Check. |
| Android/iOS signing phát hành | BLOCKED | Chưa có keystore/certificate/provisioning; APK/AAB trước đây dùng debug signing; iOS build là bản không mã hóa ký. |
| GitHub Release | NOT STARTED | Workflow `release.yml` có sẵn nhưng chưa tạo tag `v1.0.0`/release vì chưa có phê duyệt phát hành. |
| Integration test trên thiết bị | NOT RUN | Đã viết `integration_test/app_test.dart`; CI hiện chạy unit/widget trên Linux. |
| Security audit workflow | NOT RUN | Workflow định kỳ có sẵn; mới chạy kiểm tra secret cục bộ qua script, chưa chạy workflow scheduled. |

## Ghi chú từ build

- Android build trước đây thành công với `minSdk 24`, `compileSdk 36`, Kotlin plugin `2.2.20`.
- Đã thêm `firebase_core ^4.15.2`, `firebase_auth ^6.7.1`, `cloud_firestore ^6.10.2`, `google_sign_in ^6.3.0`; CI `#39` đã chạy `flutter pub get`, `flutter analyze` và 74 test trên các phiên bản này; Firebase Emulator `#6`/`#7` đã chạy smoke test Auth + Firestore. Chưa build APK/AAB/iOS lại kể từ đó.
- Android/iOS không dùng Gradle plugin `google-services`; Firebase khởi tạo từ Dart bằng `--dart-define-from-file=firebase_config.json` (xem `firebase_config.example.json`); có thể chạy với Firebase Emulator bằng `FIREBASE_USE_EMULATOR=true` (xem `firebase.json` và `docs/architecture/FIREBASE_ARCHITECTURE.md`).
- Android có cảnh báo NDK 26.3 trong khi một số plugin khuyến nghị NDK 27.0.12077973; build vẫn thành công. Có thể nâng `ndkVersion` lên 27.0.12077973 trong bước bootstrap nếu muốn hết cảnh báo.
- Format check trong CI đang ở chế độ báo cáo (`continue-on-error`), không chặn build; CI `#22` có annotation lỗi không chặn ở bước `Format check (report only)` (exit code 1). Nên chạy `dart format lib test integration_test` trước khi phát hành chính thức.
- iOS build không có mã hóa ký; chưa thể phát hành App Store nếu chưa có certificate/provisioning. Nếu dùng App Store và giữ Google Sign-In, cần kiểm tra Guideline 4.8 về “Sign in with Apple”.

## Việc còn lại

1. Triển khai Worker + D1 thật (Cloudflare) và Firebase project thật; chạy end-to-end trên hai thiết bị thật; kiểm thử hộp thoại Google Sign-In thật, phục hồi bằng khóa khôi phục, thu hồi và xóa tài khoản trên thiết bị; xác nhận đồng bộ Android/iOS trước khi xóa mã Cloudflare.
2. Bước roadmap kế tiếp: `firestore.rules`, Firebase App Check và test Security Rules bằng Firebase Emulator Suite trong CI (đã có workflow `firebase-emulator.yml`).
3. Build lại Android APK/AAB và iOS trên mã có plugin Firebase để xác nhận biên dịch.
4. Bổ sung chứng minh sở hữu khóa riêng khi đăng ký/đăng nhập và chữ ký cho thao tác đồng bộ phía máy chủ (nếu cần).
5. Hiệu đính văn hóa/ngôn ngữ 100 bài văn khấn và đối chiếu nguồn in cụ thể (đã có `docs/content/*`, nguồn người dùng cung cấp chưa đối chiếu); bổ sung bài cho nhóm Thanh Minh/Đoan Ngọ nếu có nguồn; đưa bài riêng vào đồng bộ Firestore E2EE nếu muốn dùng đa thiết bị; bổ sung sao tốt/xấu, 28 Tú và xác minh thuật toán giờ xuất hành Lý Thuần Phong nếu có nguồn đã kiểm chứng.
6. Kiểm thử trên thiết bị: thông báo, TTS, quyền vị trí, thời tiết thật, sao lưu/khôi phục, khôi phục thiết bị mới và thu hồi/xóa tài khoản.
7. Cấu hình ký phát hành Android/iOS, chạy `release.yml` với tag được duyệt.
8. Chạy integration tests và security-audit workflow.
