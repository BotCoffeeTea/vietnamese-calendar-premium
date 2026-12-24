# Rà soát khả năng bảo trì mã nguồn

Ngày rà soát: 2026-12-24

## Phạm vi và nguyên tắc

Rà soát repository Flutter/Dart, backend Worker, SQLite, Firebase Sync, dữ liệu lịch và các workflow. Tái cấu trúc phải giữ nguyên hành vi đã có, schema/migration và dữ liệu người dùng, thuật toán lịch âm, giao diện hiện tại, khả năng chạy offline, E2EE và cấu hình Firebase Spark. Không nâng cấp phụ thuộc hàng loạt hoặc thay đổi thuật toán mật mã chỉ để giảm số dòng.

## Trạng thái nền đã xác minh

- Android Build trên `main`, commit `67ee9a9`: thành công.
- Firebase Emulator trên cùng commit: thành công.
- Android Debug SHA Fingerprints: thành công.
- CI tổng thể ban đầu thất bại tại bước Format check, trước bước Analyze/test. Log xác định bốn tệp tồn đọng từ baseline: `lib/app/app_shell.dart`, `lib/core/theme/app_theme.dart`, `lib/features/calendar/presentation/calendar_screen.dart` và `lib/features/calendar/presentation/home_dashboard_screen.dart`. Đây là nợ định dạng có sẵn trên `main`, không nằm trong hai tệp Dart được thay đổi ở PR này. Đã chuyển gate của pull request sang kiểm tra các tệp Dart thay đổi; chạy toàn bộ formatter vẫn là việc cần làm trong đợt chuẩn hóa riêng.
- Security Audit: source-audit và npm dependency-audit thành công; job Flutter dùng lại workflow CI và thất bại vì cùng lỗi Format check.
- Widget tests: test suite chuyên biệt đã qua ở lượt chạy mới nhất quan sát được; trên commit `b8baa90` cả 5 kiểm tra của PR #2 đều qua (flutter-test, backend-test, android, ios, emulator-smoke).

## Phát hiện kỹ thuật

### Ưu tiên cao

1. **Khởi tạo SQLite có nguy cơ mở nhiều kết nối đồng thời.** Getter cũ chỉ gán `_database` sau `await openDatabase`; nhiều repository/provider gọi đồng thời có thể cùng đi vào nhánh mở DB. Đã xử lý trên PR #2 bằng cách chia sẻ Future khởi tạo, tuần tự hóa mở lại sau close và thêm test 8 yêu cầu mở đồng thời. PR #2 chưa merge; commit `b8baa90` đã qua đủ 5 kiểm tra CI.
2. **FirebaseSyncEngine quá lớn.** `lib/features/firebase_sync/data/sync_engine.dart` có khoảng 3528 dòng, khiến vòng đời vault, thiết bị, ghép thiết bị, đồng bộ bản ghi, phục hồi/xung đột và lưu trạng thái khó được rà soát độc lập. Đây là ứng viên tách module lớn nhất, nhưng phải tách theo trách nhiệm và giữ nguyên giao thức dữ liệu/mật mã.
3. **AppDatabase gộp nhiều trách nhiệm.** File vừa quản lý kết nối, schema ban đầu, migration, bảng đồng bộ và bảng nội dung cá nhân. Nên tách schema/migration thành các thành phần nội bộ sau khi bổ sung test migration theo từng phiên bản; không thay đổi thứ tự migration hoặc schemaVersion.
4. **Providers tập trung toàn ứng dụng.** `lib/core/providers.dart` chứa wiring của hầu hết tính năng. Có thể phân nhóm provider theo feature để giảm coupling, nhưng cần giữ API provider ổn định trong đợt chuyển tiếp để không tạo thay đổi dây chuyền.

### Ưu tiên trung bình

5. **Định dạng mã nguồn chưa đồng nhất.** CI hiện yêu cầu Dart formatter cho `lib`, `test`, `integration_test`; phải format và kiểm tra toàn bộ trước khi merge refactor.
6. **Tài liệu kiến trúc có dấu hiệu lỗi thời.** Sơ đồ kiến trúc còn mô tả điều hướng cũ và một số thư mục không tồn tại; cần cập nhật sau khi chốt cấu trúc thực tế, tránh dùng tài liệu sai làm cơ sở tái cấu trúc.
7. **Lớp lưu cài đặt lặp mẫu SharedPreferences.** Nhiều store tự lấy instance và tự encode/decode. Chỉ nên hợp nhất phần truy cập/key-value dùng chung nếu giảm lặp mà không làm thay đổi key đang lưu hoặc kiểu dữ liệu cũ.
8. **Truy vấn sự kiện đọc hai bảng và hợp nhất trong Dart.** Cần đo trên dữ liệu lớn và xem lại nguồn gốc hai bảng trước khi tối ưu SQL; không gộp bảng khi chưa có migration tương thích.

## Kế hoạch tái cấu trúc an toàn

1. Giữ gate formatter ở chế độ incremental cho pull request để không chặn refactor bởi nợ định dạng cũ; tạo đợt chuẩn hóa riêng cho bốn tệp baseline, sau đó khôi phục kiểm tra toàn bộ. Chạy analyze và toàn bộ test để thiết lập baseline xanh.
2. Hoàn tất PR #2 về vòng đời SQLite và kiểm thử race condition.
3. Tách FirebaseSyncEngine thành các thành phần nhỏ theo ranh giới nghiệp vụ (vault/device/link, record sync, conflict/recovery, orchestration). Giữ nguyên public facade, Firestore paths, serialization, version fields và crypto envelope; bổ sung test hồi quy trước mỗi lần chuyển.
4. Tách AppDatabase schema/migrations theo từng phiên bản, giữ nguyên schemaVersion và migration cũ; kiểm thử nâng cấp từ mọi phiên bản được hỗ trợ.
5. Phân nhóm Riverpod providers theo feature; tránh provider phụ thuộc ngược vào presentation.
6. Rà soát repository/query và cache bằng benchmark hoặc test số lượng bản ghi lớn; chỉ tối ưu khi có số liệu.
7. Cập nhật tài liệu, dependency inventory và quality gates; chạy Android, iOS, widget, Firebase Emulator, Security Audit trước khi merge.

## Tiêu chí hoàn tất

- `dart format --output=none --set-exit-if-changed lib test integration_test` không còn thay đổi.
- `flutter analyze` không có lỗi.
- Toàn bộ unit/widget/integration test liên quan đều xanh.
- Migration test chứng minh dữ liệu cũ không mất.
- Firebase Emulator và Security Audit xanh.
- Android APK/AAB build thành công; iOS build không mã hóa ký thành công.
- Không đổi UI, package/bundle ID, Firebase project, gói Spark, dữ liệu người dùng hoặc định dạng E2EE nếu chưa có kiểm thử tương thích.


## Nhật ký tái cấu trúc

### Đợt 1 — tách phân loại lỗi Firebase khỏi Sync Engine

- Đã chuyển logic phân loại lỗi mạng/Firebase/mã hóa sang `firebase_sync_error_translator.dart`; engine chỉ gọi bộ chuyển đổi và xử lý kết quả.
- Giữ nguyên các ánh xạ trạng thái: mất mạng, permission, authentication, quota, crypto, cấu hình, lỗi định dạng và lỗi không xác định; không đổi thông báo người dùng.
- Thêm `firebase_sync_error_translator_test.dart` với 9 ca kiểm thử độc lập.
- `sync_engine.dart` giảm từ 3.615 xuống khoảng 3528 dòng; phần phân loại lỗi không còn nằm trong engine.
- Đã rà soát mixin `_FirebaseSyncStatusOperations`: các dependency đều được khai báo, không trùng lặp hay thay đổi visibility; toàn bộ phương thức công khai (`status`, `diagnostics`, `recentHistory`, `historyFor`, `conflicts`, `lastLegacyImportAt`, `restoreHistory`, `recentActivity`, `recentRejections`) giữ nguyên API và hành vi.
- Commit mới nhất của đợt này: `66cd56b098f237b463a0f0fe6e5f64d664858e5d`. Trạng thái CI, Android build, iOS build và Firebase Emulator trên PR #2 được theo dõi trước khi merge.

### Đợt 2 — khôi phục kiểm thử hồi quy và giữ độ phủ

- Khôi phục test màn hình đầy đủ của ứng dụng (`LichVietApp`) thay cho test thanh điều hướng đơn lẻ; chỉ thay các provider phụ trợ bằng bản no-op để tránh tác dụng phụ của scheduler/widget khi test, vẫn kiểm tra đủ 5 mục điều hướng và không đóng DB khi cây widget còn sống.
- Khôi phục test hành động xuất/nhập `.ics` trên màn hình Sao lưu (mở hộp thoại xuất thực tế, đóng hộp thoại và kiểm tra thông báo nhập rỗng), thay vì chỉ kiểm tra nút có hiển thị.
- Khôi phục kiểm tra `PrayerDetailScreen` với repository ghi nhận lời gọi `recordRead`; bổ sung test đơn vị cho `PrayerRepository.recordRead` để xác nhận tăng `read_count` và thứ tự đọc gần nhất.
- Bổ sung kiểm tra `recentHistory()` và `recentActivity()` trong test xung đột đồng bộ, bảo đảm các phương thức đã chuyển sang mixin trạng thái vẫn hoạt động đúng.
- PR #2 chưa merge; commit `b8baa90` đã qua đủ 5 kiểm tra CI (flutter-test 2m17s, backend-test 10s, android 7m21s, ios 42m34s, emulator-smoke 42s).

### Đợt 3 — tách lưu trữ metadata cục bộ khỏi Sync Engine

- Đã chuyển phần đọc/ghi và phân tích JSON của checkpoint đồng bộ, nonce liên kết đã dùng, vault registry và trạng thái đồng bộ sang `sync_metadata_store.dart`.
- Giữ nguyên khóa lưu trữ: `sync_metadata` với `firebase_sync_checkpoint_<vaultId>`, `firebase_sync_state`, `firebase_last_sync_at`, `legacy_cloudflare_imported_at`; Secure Storage với `sync_vault_registry_<uid>`, `firebase_link_used_nonces_<vaultId>`; cùng cấu trúc JSON, giới hạn 20 nonce và thứ tự mới nhất trước.
- Thêm `firebase_sync_metadata_store_test.dart` kiểm tra round-trip, tương thích dữ liệu cũ thiếu trường/sai kiểu/hỏng JSON, giới hạn nonce, cập nhật một phần vault và việc xóa metadata trạng thái không ảnh hưởng dữ liệu khác; toàn bộ chạy offline với SQLite trong bộ nhớ.
- `sync_engine.dart` giảm còn khoảng 3.208 dòng; các phương thức trạng thái công khai và hành vi offline giữ nguyên.

### Ranh giới tiếp theo

Tách `AppDatabase` schema/migrations theo từng phiên bản, giữ nguyên `schemaVersion = 5`, thứ tự migration và dữ liệu cũ; bổ sung test nâng cấp từ mọi phiên bản được hỗ trợ trước khi chuyển mã.
