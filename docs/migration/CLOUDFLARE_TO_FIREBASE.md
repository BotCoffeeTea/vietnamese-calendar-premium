# Chuyển Cloudflare sang Firebase

Trạng thái: đường nhập dữ liệu đã viết + test với nguồn giả; chưa chạy với
Cloudflare Worker/D1 thật và chưa chạy migration thật. Đồng bộ chính thức đã
là Firebase Authentication + Cloud Firestore (gói Spark miễn phí, không bật
billing/Blaze); Cloudflare Worker + D1 chỉ còn là mã cũ để nhập vault Cloudflare
cũ — người dùng mới không cần tài khoản Cloudflare, không cần triển khai
Worker/D1 và không cần billing.

## Nguyên tắc

- **Cloudflare chỉ là mã cũ để nhập vault cũ**, không bắt buộc và không phải
  dịch vụ đồng bộ chính. Không cần tạo Worker/D1 khi cấu hình Firebase; gói
  Firebase Spark miễn phí, không bật billing.
- **Giữ nguyên mã Cloudflare** (`lib/features/sync/`, `backend/`) cho tới khi xác
  nhận đồng bộ Firebase chạy đúng trên Android và iOS.
- Không xóa backend cũ trước khi chuyển xong dữ liệu, kiểm thử và xác nhận phục
  hồi được.
- Không bịa dữ liệu: nếu không đọc được vault cũ vì thiếu mã/khóa/quyền, báo lỗi
  rõ cho người dùng.
- Vault Firebase dùng lại `vaultId` và khóa vault trong Secure Storage của
  Cloudflare (`sync_vault_id`, `sync_vault_key`), nên dữ liệu nhập từ vault cũ
  được mã hóa lại bằng chính khóa vault đó.

## Vì sao có thể nhập được

SyncService Cloudflare lưu một ảnh chụp JSON đã mã hóa AES-256-GCM trên Worker
(`/sync/pull`), gồm sự kiện (kể cả tombstone), ghi chú, yêu thích, lịch sử đọc
và cài đặt. `SyncService.fetchLegacyPayload()` (thêm mới, hành vi cũ giữ nguyên)
tải và giải mã ảnh chụp mà không ghi đè dữ liệu local.

## Các bước người dùng

1. Thiết bị đã từng đăng ký với Cloudflare Worker và còn đủ thông tin trong
   Secure Storage (địa chỉ Worker, token, vault ID, khóa vault, khóa thiết bị).
   Nếu cần, mở đường cũ “Cài đặt → Đồng bộ E2EE” để đảm bảo đồng bộ lần cuối.
2. Cấu hình Firebase cho bản dựng (xem `docs/setup/FIREBASE_SETUP.md`, gói
   Spark không billing; không cần triển khai Cloudflare).
3. Mở “Cài đặt → Đồng bộ Firebase (Google)” → “Nhập vault Cloudflare cũ”, xác
   nhận cảnh báo dữ liệu hiện tại sẽ được thay thế.
4. Ứng dụng tải ảnh chụp cũ, giải mã, ghi vào SQLite, xóa trạng thái đồng bộ
   Firestore cũ và ghi `legacy_cloudflare_imported_at`.
5. Đăng nhập Google (nếu chưa) và bấm “Đồng bộ ngay”: toàn bộ bản ghi được mã
   hóa theo từng bản ghi và ghi lên Firestore.

Nên sao lưu (Sao lưu & khôi phục) trước khi nhập vì bước nhập thay thế dữ liệu
trên máy.

## Điều gì xảy ra với trạng thái đồng bộ Firestore

- Bảng `firebase_sync_records` bị xóa trong bước nhập để không biến các bản ghi
  chỉ có trên Firestore thành tombstone.
- Bản ghi trên Firestore chưa có trong vault cũ sẽ được nhập về local ở lần đồng
  bộ kế tiếp (hợp nhất, không xóa).
- Bản ghi trong vault cũ chưa có trên Firestore sẽ được đẩy lên Firestore.
- Nếu bản ghi cùng ID tồn tại ở cả hai phía với nội dung khác, hợp nhất theo
  trường và ghi lịch sử xung đột như `docs/sync/FIRESTORE_SYNC.md`.

## Giai đoạn tiếp theo (chưa thực hiện)

- Chạy thử với Worker/D1 thật (chỉ khi cần nhập vault Cloudflare cũ) và hai
  thiết bị.
- Công cụ export D1 hàng loạt (nếu cần chuyển nhiều tài khoản/thiết bị).
- Chỉ xóa mã Cloudflare sau khi có xác nhận chuyển đổi hoàn chỉnh.
