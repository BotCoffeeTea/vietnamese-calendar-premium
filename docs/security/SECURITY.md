# Bảo mật và E2EE

## Nguyên tắc

- Không tự viết thuật toán mật mã; dùng package `cryptography` và `crypto`.
- Không gửi plaintext dữ liệu cá nhân lên máy chủ đồng bộ.
- Không lưu khóa giải mã trên máy chủ.
- Không log plaintext hoặc secret trong ứng dụng/Worker.
- Không tuyên bố “an toàn tuyệt đối”.

## Primitive

- AES-256-GCM: mã hóa vault và khóa vault khi liên kết/khôi phục.
- HKDF-SHA-256: dẫn xuất khóa wrapping và khóa khôi phục.
- X25519: thỏa thuận khóa khi liên kết thiết bị.
- Ed25519: khóa danh tính thiết bị; chữ ký được tạo cho push và hoàn tất liên
  kết.
- PBKDF2-HMAC-SHA-256, 120.000 vòng: dẫn xuất khóa từ mật khẩu sao lưu mã hóa.
- CSPRNG: `Random.secure()` cho salt, nonce, khóa vault, token, mã khôi phục và
  mã thiết bị.
- Secure Storage: lưu khóa riêng, khóa vault, token và cấu hình máy chủ.

## Khóa và luồng

### Vault

- Mỗi thiết bị tạo `vaultId` ngẫu nhiên 128-bit và khóa vault 256-bit.
- Trước khi push, `BackupService.buildPayload()` tạo ảnh chụp JSON gồm sự kiện
  (kể cả tombstone), ghi chú (kể cả tombstone), yêu thích, lịch sử đọc và cài
  đặt.
- Ảnh chụp được mã hóa AES-256-GCM bằng khóa vault. Server chỉ nhận nonce,
  ciphertext, MAC và chữ ký.
- Phiên bản vault tăng đơn điệu. `baseVersion` cũ bị từ chối với HTTP 409.

### Liên kết thiết bị (Phương án A)

1. Thiết bị cũ tạo mã 6 số, hạn 5 phút. Server lưu hash của mã, khóa công khai
   X25519/Ed25519 của thiết bị cũ và `vaultId`.
2. Thiết bị mới nhập mã, gửi khóa công khai X25519/Ed25519 của mình.
3. Thiết bị cũ lấy khóa công khai X25519 của thiết bị mới, tính shared secret
   X25519, dẫn xuất khóa wrapping bằng HKDF-SHA-256 với `info` chứa `linkId`,
   mã hóa khóa vault bằng AES-256-GCM, ký bằng Ed25519 và gửi lên server.
4. Thiết bị mới tính cùng shared secret, giải mã khóa vault.
5. Thiết bị cũ phải đẩy vault lên máy chủ trước (trở thành thành viên `owner`)
   mới tạo được mã liên kết. Server kiểm tra thiết bị tạo mã là thành viên
   vault, rồi thêm thiết bị mới vào `sync_vault_members` (vai trò `linked`)
   trong cùng batch với việc đánh dấu link `complete`.

Mã liên kết được giới hạn thử (12 lần/phút/thiết bị) và hết hạn sau 5 phút.

### Quyền thành viên vault

- `sync_vault_members` là danh sách thiết bị được đọc/ghi vault; server kiểm
  tra ở `push`, `pull`, `device/link create`, `device/link complete` và
  `recovery store`.
- `pull` vault chưa tồn tại trả `exists:false` cho thiết bị đã đăng ký; vault
  đã tồn tại thì chỉ thành viên mới pull được.
- Lần đẩy đầu tiên (`baseVersion = 0`) tạo vault và ghi thiết bị là `owner`
  trong cùng một batch.
- `recovery fetch` thêm thiết bị tải vào vault với vai trò `recovery`.
- Vai trò `owner`, `linked`, `recovery` chỉ để phân biệt nguồn gốc; quyền đọc/
  ghi như nhau, thành viên có thể tạo mã liên kết mới.
- Thu hồi thiết bị chỉ chặn token hiện tại; hàng thành viên vẫn còn, nên thiết
  bị đăng ký lại bằng cùng `deviceId` vẫn giữ quyền.

### Khóa khôi phục

- Khóa khôi phục gồm 160-bit ngẫu nhiên, mã hóa Crockford base32 (32 ký tự).
- `recoveryId = SHA-256(khóa đã chuẩn hóa)`.
- Khóa wrapping khôi phục = HKDF-SHA-256(khóa khôi phục,
  info `lichviet-recovery-v1`).
- Server lưu blob khóa vault đã mã hóa theo `recoveryId`; không lưu khóa khôi
  phục.
- Thiết bị mới nhập khóa khôi phục, tải blob, giải mã khóa vault. Server thêm
  thiết bị vào vault (vai trò `recovery`) ngay khi `fetch` thành công; `fetch`
  chỉ cần token thiết bị hợp lệ và `recoveryId`, chưa chứng minh thiết bị biết
  khóa khôi phục.
- Người dùng phải tự lưu khóa; ứng dụng không thể khôi phục nếu mất khóa.

### Xác thực thiết bị

- Server tạo bearer token 256-bit khi đăng ký; lưu SHA-256 của token.
- Token nằm trong Secure Storage.
- Thu hồi thiết bị: đánh dấu `revoked_at`, token không còn dùng được.
- Chưa có refresh token; token sống cùng thiết bị cho đến khi thu hồi.

## Chống phát lại và xung đột

- Push kiểm tra `baseVersion`; cập nhật có điều kiện `WHERE version = ?`.
- Nếu server đã đổi, trả 409 kèm `currentVersion`.
- Ứng dụng ghi xung đột vào `conflict_records`, hỏi người dùng tải bản mới hoặc
  ghi đè.
- Link code có thời hạn; link đã dùng không join lại được.
- Pull có thể bị server phục vụ phiên bản cũ; đây là rủi ro còn lại (chưa có
  kiểm tra rollback chặt chẽ).

## Metadata máy chủ vẫn thấy được

- `deviceId`, `vaultId`, tên thiết bị, khóa công khai.
- Thời điểm đăng ký, đồng bộ, liên kết, thu hồi.
- Kích thước ciphertext, số phiên bản.
- Địa chỉ IP và thông tin kết nối do Cloudflare ghi nhận.
- Không thấy plaintext sự kiện/ghi chú/cài đặt, không thấy khóa vault.

## Giới hạn đã biết

- Worker xác thực thiết bị bằng bearer token; chữ ký Ed25519 được lưu nhưng
  chưa được kiểm tra phía server.
- Đăng ký không chứng minh sở hữu khóa riêng: `/sync/register` tin `deviceId`
  và khóa công khai do thiết bị gửi lên nên ai biết `deviceId` có thể đăng ký
  lại và nhận token mới, kể cả sau khi thiết bị đã bị thu hồi.
- `recoveryId` (SHA-256 của khóa khôi phục) là bằng chứng duy nhất khi gọi
  `recovery fetch`; người đọc được D1 cũng biết `recoveryId` và có thể thêm
  thiết bị làm thành viên `recovery`, rồi ghi đè vault bằng ảnh chụp mã hóa
  bằng khóa khác (không đọc được plaintext nhưng làm thiết bị khác không giải
  mã được).
- Khóa vault là khóa tĩnh, chưa có ratchet/forward secrecy.
- Nếu thiết bị bị chiếm quyền, Secure Storage và token có thể bị lộ.
- Server có thể từ chối phục vụ hoặc phục vụ dữ liệu cũ; chưa có minh chứng
  công khai.
- Chưa có kiểm thử xâm nhập độc lập.
- Chưa có đồng bộ từng bản ghi; xung đột là theo ảnh chụp (snapshot).
- Không hứa hẹn “an toàn tuyệt đối” hay chịu được mọi kiểu tấn công.
