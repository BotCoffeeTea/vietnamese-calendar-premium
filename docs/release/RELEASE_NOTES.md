# Lịch Việt Nam Premium v1.0.0

## Điểm chính

- Lịch âm dương 1800–2199, tính offline bằng Calendar Engine nội bộ.
- Quy tắc múi giờ lịch sử theo đặc tả: UTC+8 trước 1968, UTC+7 từ 1968.
- Can Chi ngày/tháng/năm, 24 tiết khí, tháng nhuận.
- Lịch vạn niên: 12 Trực, giờ hoàng đạo, hướng Hỷ thần/Tài thần (tham khảo).
- Sự kiện: sinh nhật, ngày giỗ, kỷ niệm, lặp âm/dương, xử lý năm nhuận.
- Nhắc lịch cục bộ, thời tiết Open-Meteo miễn phí, cache offline.
- Thư viện văn khấn 36 bài đã biên tập (mục tiêu 100 bài).
- Sổ tay ghi chú, tiện ích đổi âm dương, Can Chi, tiết khí, tuổi.
- Sao lưu JSON, sao lưu mã hóa, kiểm tra toàn vẹn.
- Đồng bộ E2EE tùy chọn qua Cloudflare Worker + D1 (cần tự triển khai).
- Material 3, sáng/tối, bảng màu xanh ngọc – trắng ngà – champagne.

## Giới hạn

- 64 bài văn khấn còn lại chưa được biên tập.
- Sao tốt/xấu chi tiết chưa có bộ dữ liệu kiểm chứng.
- Backend cần tài khoản Cloudflare và cấu hình D1 database_id.
- Chữ ký Ed25519 được lưu nhưng Worker hiện xác thực bằng bearer token.
- iOS build trong CI là bản không mã hóa ký (chưa có certificate/provisioning).
- Integration test cần thiết bị/emulator; CI chạy unit/widget tests trên Linux.
- Chưa có người hiệu đính văn hóa/ngôn ngữ cho toàn bộ văn khấn.
