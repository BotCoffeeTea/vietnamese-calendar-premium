# Lịch vạn niên

## Thông tin đã triển khai

- 12 Trực ngày: Kiến, Trừ, Mãn, Bình, Định, Chấp, Phá, Nguy, Thành, Thu, Khai,
  Bế. Trực được tính từ địa chi ngày so với địa chi tháng âm.
- Phân loại ngày tốt/xấu theo Trực (tham khảo).
- 6 giờ hoàng đạo theo bảng 12 giờ phụ thuộc địa chi ngày.
- Hướng Hỷ thần và Tài thần theo thiên can ngày.
- Bốn hệ thống xuất hành được tách riêng trong thẻ “Xuất hành” của màn hình
  chi tiết ngày: giờ hoàng đạo/hắc đạo (bảng 12 giờ), giờ xuất hành sáu trạng
  thái (chỉ ý nghĩa tham khảo, chưa xác minh thuật toán Lý Thuần Phong, chưa
  gán cho giờ cụ thể), hướng Tài Thần và hướng Hỷ Thần theo thiên can ngày;
  kèm tra cứu theo 7 mục đích và nguồn theo từng bảng. Xem
  `docs/calendar/LICH_PHAP.md`.
- Can Chi ngày, tháng, năm.

## Thông tin chưa triển khai

- Sao tốt/xấu chi tiết theo từng ngày: chưa có bộ dữ liệu đã kiểm chứng, nên
  ứng dụng không hiển thị để tránh tạo cảm giác chính xác giả.
- Hướng Hạc thần: chưa đưa vào vì bảng nguồn không thống nhất.
- Thuật toán giờ xuất hành sáu trạng thái Lý Thuần Phong: chưa xác minh nên
  chỉ hiển thị tên, ý nghĩa và ghi rõ “chưa xác minh”; không gán trạng thái
  cho giờ cụ thể.
- Các bảng theo tuổi, theo việc chuyên sâu: chưa triển khai.

## Ghi chú tín ngưỡng

Mọi thông tin ngày tốt/xấu, giờ hoàng đạo, hướng xuất hành là thông tin tham
khảo theo lệ truyền thống, không phải tư vấn khoa học, pháp lý, tài chính hay
y tế. Người dùng nên ưu tiên an toàn, thời tiết và sự chuẩn bị thực tế.



## Trực theo tiết khí và kho lịch pháp

Từ khi có kho lịch pháp (`assets/data/lich_phap/`), Trực được tính theo tháng
lệnh **tiết khí** (tháng Dần bắt đầu từ Lập Xuân) thay vì mặc định theo tháng
âm lịch; dị bản tháng âm lịch vẫn được lưu và hiển thị khi khác nhau. Màn hình
chi tiết ngày tách từng lớp (tháng lệnh, Trực, 12 thần ngày hoàng đạo/hắc đạo,
Nhị Thập Bát Tú, cát tinh, hung tinh) và đánh giá theo 9 mục đích mà không cộng
điểm. Chi tiết, nguồn, công thức đã triển khai và giới hạn: xem
`docs/calendar/LICH_PHAP.md`.
