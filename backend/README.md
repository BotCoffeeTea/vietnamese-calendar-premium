# Backend đồng bộ E2EE

Cloudflare Worker + D1 Free tier. Không lưu plaintext dữ liệu cá nhân.

## Triển khai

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

## Chưa được xác minh

- Việc triển khai thật cần tài khoản Cloudflare và D1; repo không chứa
  database_id hay credentials.
- Chữ ký Ed25519 được lưu kèm bản push nhưng Worker hiện xác thực bằng token
  thiết bị; có thể bổ sung kiểm tra chữ ký khi Web Crypto trên Workers hỗ trợ
  Ed25519 ổn định.
