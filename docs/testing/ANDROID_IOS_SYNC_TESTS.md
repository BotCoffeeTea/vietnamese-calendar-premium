# Kiểm thử đồng bộ Android ↔ iOS

Trạng thái: test đơn vị đã có; đã có smoke test Firebase Emulator (Auth +
Firestore) trong CI; **chưa** kiểm thử trên thiết bị thật hay Android/iOS
emulator.

## Đã kiểm thử (test đơn vị)

`test/firebase_sync_test.dart` chạy Sync Engine thật với:

- SQLite thật (`sqflite_common_ffi`, hai thiết bị mô phỏng bằng hai database
  `:memory:`);
- Firestore giả trong bộ nhớ (cùng ngữ nghĩa `expectedRevision` như giao dịch
  Firestore);
- cổng đăng nhập Google giả, kho thiết lập giả, nguồn vault Cloudflare giả.

Các tình huống đã có bằng chứng trong CI:

1. Mã hóa/giải mã bản ghi; sai khóa, bản mã bị sửa, đổi vị trí, sai vault, sai
   phiên bản.
2. Bọc/giải bọc khóa vault X25519 + HKDF + AES-GCM; sai thiết bị không giải
   được.
3. Hợp nhất khác trường; cùng trường chọn theo `(revision, deviceId)`.
4. Android tạo sự kiện/ghi chú/thiết lập → iOS nhận; iOS sửa ghi chú → Android
   nhận.
5. Yêu thích được thêm rồi xóa → tombstone lan sang thiết bị kia.
6. Mất mạng: dữ liệu local vẫn đọc được, trạng thái “Chờ Internet”, đồng bộ lại
   khi có mạng.
7. Chưa đăng nhập, hủy đăng nhập, đăng xuất, chưa cấu hình Firebase.
8. Lỗi xác thực, quyền, hạn mức, mã hóa, thiết bị bị thu hồi.
9. Xung đột cùng trường: lịch sử xung đột, quy tắc cố định, khôi phục phiên bản.
10. Gửi lại không lặp dữ liệu; tombstone được giữ lại.
11. Nhập vault Cloudflare cũ rồi đẩy lên Firestore.
12. Mã hóa XChaCha20-Poly1305; UUID/tombstone của bản ghi.
13. Nhắc việc được mã hóa, đồng bộ hai chiều và xóa lan tombstone.
14. Cấu hình Firebase Emulator (project demo, host/port).

Ngoài ra workflow `firebase-emulator.yml` chạy smoke test với Firebase Emulator
thật (Auth + Firestore): tạo tài khoản, đăng nhập lại kiểm tra UID ổn định,
ghi/đọc/xóa bản ghi theo đúng đường dẫn `users/{uid}/vaults/{vaultId}/records`
và các trường bản mã.

## Chưa kiểm thử (cần thiết bị thật)

Các tình huống bắt buộc theo đặc tả nhưng chưa có bằng chứng trên thiết bị:

- Đăng nhập Google trên Android và iOS; đổi tài khoản Google; token hết hạn;
  tài khoản bị vô hiệu hóa; mất mạng khi đang đăng nhập.
- Hai thiết bị Android/iOS thật dùng cùng Firebase UID, đồng bộ hai chiều.
- Cả hai thiết bị offline rồi online lại; một thiết bị offline, một online.
- Cài lại ứng dụng; phục hồi bằng khóa khôi phục/chuyển khóa thiết bị (chưa có
  luồng khóa khôi phục trong bước này).
- Thu hồi thiết bị khác từ giao diện (chưa có trong bước này).
- Firebase tạm ngừng/vượt hạn mức trên project thật.
- Kích thước payload lớn, ghi đồng thời từ hai thiết bị.

Không đánh dấu các tình huống trên là PASS cho tới khi chạy trên thiết bị thật.
