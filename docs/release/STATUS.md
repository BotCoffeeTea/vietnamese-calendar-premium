# Trạng thái triển khai

Cập nhật theo trạng thái mã nguồn tại commit `04f2301` trên nhánh `main`.
CI `#12` thành công trên commit đó (29 test trước đó ở CI `#11`, 33 test sau khi thêm test thời tiết).

## Kết quả đã xác minh

| Hạng mục | Trạng thái | Bằng chứng |
| --- | --- | --- |
| Repository, nhánh, quyền truy cập | DONE | Repo công khai `BotCoffeeTea/vietnamese-calendar-premium`; nhánh `main`; mã nguồn kiểm chứng ở commit `04f2301`. |
| Kiến trúc, tài liệu kỹ thuật | DONE | `docs/architecture/ARCHITECTURE.md`, `docs/calendar/*`, `docs/security/SECURITY.md`, `docs/database/DATABASE.md`. |
| Flutter analyze | DONE | CI `#12` thành công; chỉ còn info/warning không chặn. |
| Unit + widget tests | DONE | 33 test pass trong CI `#12`: Calendar Engine, Can Chi, tiết khí, lịch vạn niên, ngày lễ, lặp sự kiện năm nhuần, SQLite, sao lưu thường/mã hóa, 100 bài văn khấn, thời tiết với MockClient/cache, smoke test giao diện. |
| Backend syntax + validation tests | DONE | CI `#12` job `backend-test` thành công; `node --check` và `node --test` pass. |
| Android APK + AAB | DONE | Android Build `#4` thành công, đã upload artifact `lich-viet-apk` và `lich-viet-aab`: <https://github.com/BotCoffeeTea/vietnamese-calendar-premium/actions/runs/50786490550> |
| iOS build (không mã hóa ký) | DONE | iOS Build `#1` thành công, artifact `lich-viet-ios-app` 23.7 MB: <https://github.com/BotCoffeeTea/vietnamese-calendar-premium/actions/runs/50785296662> |
| Calendar Engine 1800–2199 | DONE (mức lõi) | Test các mốc Tết 2023–2026, 1968, 1800, 2199, tháng nhuận 2020/2023/2025, round-trip, tiết khí 2024. Chưa có golden test đầy đủ 400 năm. |
| Quy tắc múi giờ lịch sử | DONE theo đặc tả | UTC+8 trước 1968, UTC+7 từ 1968; có test đơn vị. |
| Sự kiện, lặp năm nhuận, tombstone | DONE (mức lõi) | Test chính sách tháng thường/chỉ nhuận/cả hai; lưu/xóa mềm SQLite. |
| Sổ tay ghi chú | DONE (mức lõi) | Repository + màn hình + test lưu/xóa mềm; chưa có interaction test UI. |
| Sao lưu JSON/mã hóa | DONE (mức lõi) | Test xuất/nhập, kiểm tra toàn vẹn, sai mật khẩu, định dạng mới hơn. |
| Thư viện văn khấn | DONE (100/100) | 100 bài, ID duy nhất, metadata đầy đủ; test tải/tìm kiếm/danh mục pass; chưa có hiệu đính văn hóa/ngôn ngữ độc lập hoặc đối chiếu ấn phẩm cụ thể. |
| Lịch vạn niên | PARTIAL | Đã có Trực, 6 giờ hoàng đạo, Hỷ/Tài thần; chưa có sao tốt/xấu chi tiết và Hạc thần. |
| Nhắc lịch | PARTIAL | Notification scheduler + plugin biên dịch thành công trong APK/AAB/iOS; chưa kiểm thử giao thông báo thực tế trên thiết bị. |
| Thời tiết Open-Meteo | PARTIAL | Service/repository test bằng MockClient và cache SQLite pass trong CI `#12`; chưa gọi API thật trên thiết bị. |
| TTS tiếng Việt | PARTIAL | Plugin `flutter_tts` biên dịch trong Android/iOS build; chưa kiểm thử phát âm trên thiết bị. |
| Vị trí tự động | PARTIAL | `geolocator` + quyền manifest/Info.plist đã cấu hình; chưa kiểm thử permission flow trên thiết bị. |
| Đồng bộ E2EE | PARTIAL | Client X25519/Ed25519/HKDF/AES-GCM và Worker API đã viết; backend unit test pass; chưa chạy end-to-end giữa hai thiết bị. |
| Cloudflare Worker/D1 | BLOCKED (triển khai) | Code + migration có sẵn; cần tài khoản Cloudflare và `database_id` thật. Repo không chứa credentials. |
| Android/iOS signing phát hành | BLOCKED | Chưa có keystore/certificate/provisioning; APK/AAB dùng debug signing; iOS build là bản không mã hóa ký. |
| GitHub Release | NOT STARTED | Workflow `release.yml` có sẵn nhưng chưa tạo tag `v1.0.0`/release vì chưa có phê duyệt phát hành. |
| Integration test trên thiết bị | NOT RUN | Đã viết `integration_test/app_test.dart`; CI hiện chạy unit/widget trên Linux. |
| Security audit workflow | NOT RUN | Workflow định kỳ có sẵn; mới chạy kiểm tra secret cục bộ qua script, chưa chạy workflow scheduled. |

## Ghi chú từ build

- Android build thành công với `minSdk 24`, `compileSdk 36`, Kotlin plugin `2.2.20`.
- Android có cảnh báo NDK 26.3 trong khi một số plugin khuyến nghị NDK 27.0.12077973; build vẫn thành công. Có thể nâng `ndkVersion` lên 27.0.12077973 trong bước bootstrap nếu muốn hết cảnh báo.
- `flutter_tts` 4.2.5 cần Kotlin plugin mới; đã xử lý trong `tool/prepare_platforms.py`.
- Format check trong CI đang ở chế độ báo cáo (`continue-on-error`), không chặn build; nên chạy `dart format lib test integration_test` trước khi phát hành chính thức.
- iOS build không có mã hóa ký; chưa thể phát hành App Store nếu chưa có certificate/provisioning.

## Việc còn lại

1. Hiệu đính văn hóa/ngôn ngữ 100 bài văn khấn và đối chiếu nguồn cụ thể.
2. Bổ sung sao tốt/xấu và Hạc thần nếu có nguồn đã kiểm chứng.
3. Triển khai Worker + D1 thật, cấu hình `database_id`, chạy end-to-end sync hai thiết bị.
4. Kiểm thử trên thiết bị: thông báo, TTS, quyền vị trí, thời tiết thật, sao lưu/khôi phục.
5. Cấu hình ký phát hành Android/iOS, chạy `release.yml` với tag được duyệt.
6. Chạy integration tests và security-audit workflow.
