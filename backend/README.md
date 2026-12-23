# Backend đồng bộ E2EE (mã cũ, chỉ để nhập vault Cloudflare cũ)

> **Mã cũ / chỉ nhập vault Cloudflare cũ.** Đồng bộ chính thức là Firebase
> Authentication + Cloud Firestore (gói Spark miễn phí, không bật billing/Blaze).
> Người dùng mới không cần tài khoản Cloudflare, không cần triển khai Worker/D1
> và không cần billing; Worker + D1 chỉ còn để đọc vault Cloudflare cũ. Xem
> `docs/migration/CLOUDFLARE_TO_FIREBASE.md` và `docs/setup/FIREBASE_SETUP.md`.

Cloudflare Worker + D1 Free tier. Không lưu plaintext dữ liệu cá nhân.

## Triển khai (chỉ khi cần nhập vault Cloudflare cũ)

```bash
cd backend
npm install
npx wrangler d1 create lichviet-sync
# Sao chép database_id vào wrangler.toml
npx wrangler d1 migrations apply lichviet-sync --remote
npx wrangler deploy
```

Sau khi deploy, nhập URL Worker (https://…workers.dev) vào màn hình
“Cài đặt → Đồng bộ E2EE” trong ứng dụng.

## Kiểm thử

```bash
cd backend
npm test        # node --test tests
npm run check   # node --check
```

- `tests/validation.test.mjs`: hàm xác thực đầu vào.
- `tests/worker_api.test.mjs`: chạy Worker thật (`worker/src/index.js`) với D1
  giả trong bộ nhớ; kiểm tra đẩy/tải vault, quyền thành viên, liên kết thiết
  bị, khóa khôi phục và thu hồi.
- Chưa có test nào chạy trên D1 thật hoặc qua mạng thật.

## Biến môi trường / bí mật

Không cần khóa API bên thứ ba. Không đưa token thiết bị hay khóa mã hóa vào
repository. Worker chỉ nhận bản mã AES-256-GCM và metadata.

## API (apiVersion = 1)

- `GET /health`
- `POST /sync/register`
- `POST /sync/device/link` với `action`: `create`, `join`, `status`, `complete`
- `POST /sync/push`
- `POST /sync/pull`
- `POST /sync/recovery` với `action`: `store`, `fetch`
- `POST /sync/revoke`

## Thành viên vault

Bảng `sync_vault_members` quyết định thiết bị nào được đọc/ghi vault. Worker
kiểm tra và ghi bảng này như sau:

| Thao tác | Cần là thành viên | Ghi thành viên |
| --- | --- | --- |
| `push` khi vault chưa có và `baseVersion = 0` | không | `owner` cho thiết bị đẩy |
| `push` khi vault đã có | có | không |
| `pull` khi vault đã có | có | không |
| `pull` khi vault chưa có | không | không, trả `exists: false` |
| `device/link` `create` | có | không |
| `device/link` `join` | không | không |
| `device/link` `complete` | thiết bị tạo mã phải là thành viên | `linked` cho thiết bị mới |
| `recovery` `store` | có | không |
| `recovery` `fetch` | không | `recovery` cho thiết bị tải |

- Thiết bị không phải thành viên nhận `403 forbidden` khi pull/push vault đã
  tồn tại, khi tạo mã liên kết hoặc khi lưu blob khôi phục.
- Vì vậy thiết bị cũ phải đẩy dữ liệu lên máy chủ (tạo vault, trở thành
  `owner`) trước khi tạo mã liên kết. Ứng dụng tự đẩy khi thiết bị chưa có
  phiên bản đồng bộ nào.
- `complete` ghi trạng thái `complete` của link và quyền của thiết bị mới trong
  cùng một `batch`; nếu một câu lệnh lỗi thì không có thay đổi nào được giữ.
  Việc tạo vault lần đầu cũng gộp `INSERT sync_vaults` với quyền `owner` trong
  một `batch`.
- Vai trò `owner`, `linked`, `recovery` chỉ để phân biệt nguồn gốc; quyền đọc/
  ghi như nhau. Thiết bị là thành viên có thể tạo mã liên kết mới.
- Thu hồi thiết bị (`/sync/revoke`) đánh dấu `revoked_at` và chặn token hiện
  tại; hàng thành viên vẫn còn, nên thiết bị đăng ký lại bằng cùng `deviceId`
  vẫn giữ quyền truy cập vault.

## Mô hình bảo mật

- Xác thực thiết bị bằng bearer token ngẫu nhiên 256-bit; máy chủ lưu SHA-256.
- Khóa vault 256-bit chỉ nằm trên thiết bị (Secure Storage).
- Liên kết thiết bị: X25519 → HKDF-SHA256 → AES-256-GCM bọc khóa vault.
- Mã liên kết 6 số, hạn 5 phút, lưu dưới dạng hash.
- Khóa khôi phục 160-bit (Crockford base32); máy chủ chỉ nhận blob khóa vault
  đã mã hóa, không nhận khóa khôi phục.
- Chống phát lại: mỗi vault có `version` tăng đơn điệu; push cũ bị từ chối 409.
- Giới hạn request đơn giản bằng bảng `sync_rate_limits`.
- Máy chủ vẫn thấy metadata: deviceId, vaultId, thời gian, kích thước, IP.

## Giới hạn đã biết

- Đăng ký không có bước chứng minh sở hữu khóa riêng: `/sync/register` tin
  `deviceId` và các khóa công khai do thiết bị gửi lên, upsert theo
  `device_id` rồi cấp token mới. Ai biết `deviceId` của một thiết bị có thể
  đăng ký lại và nhận token mới; cần bổ sung challenge/chữ ký để chặn.
- `recoveryId` (SHA-256 của khóa khôi phục) được coi là bằng chứng sở hữu khóa
  khôi phục khi gọi `fetch`: thiết bị có token hợp lệ và biết `recoveryId` sẽ
  được thêm làm thành viên `recovery`. Máy chủ lưu `recoveryId`, nên ai đọc
  được D1 cũng thêm được thiết bị của mình; người đó không giải mã được
  plaintext nhưng có thể ghi đè vault bằng ảnh chụp mã hóa bằng khóa khác, làm
  thiết bị khác không giải mã được.
- Việc triển khai thật cần tài khoản Cloudflare và D1; repo không chứa
  database_id hay credentials. Chỉ cần khi nhập vault Cloudflare cũ; người dùng
  mới dùng Firebase Spark (không billing), không cần Cloudflare.
- Chữ ký Ed25519 được lưu kèm bản push nhưng Worker hiện xác thực bằng token
  thiết bị; có thể bổ sung kiểm tra chữ ký khi Web Crypto trên Workers hỗ trợ
  Ed25519 ổn định.
