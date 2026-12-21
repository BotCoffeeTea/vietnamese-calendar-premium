# Thư viện văn khấn

## Trạng thái

- Tệp dữ liệu: `assets/data/prayers.json`.
- Số bài hiện có: **36**.
- Mục tiêu đặc tả: 100 bài. 64 bài còn lại chưa được biên tập trong phiên bản
  này; ứng dụng hiển thị số lượng thực tế và không tạo bài giả để đủ chỉ tiêu.

## Metadata

Mỗi bài có:

- `id`, `title`, `category`, `region`, `occasion`, `content`,
  `source`, `license`, `version`.

## Nguồn và quyền sử dụng

Các bài hiện có là văn khấn truyền thống được biên tập ngắn gọn theo lưu truyền
dân gian, không sao chép nguyên văn từ một ấn phẩm có bản quyền cụ thể. Trường
`source` ghi rõ “biên tập theo lưu truyền dân gian”; `license` ghi rõ nội dung
truyền thống biên tập mới, dùng cá nhân, phi thương mại, có thể có dị bản vùng
miền.

Trước khi phát hành thương mại hoặc bổ sung 64 bài còn lại, nên có người hiệu
đính văn hóa/ngôn ngữ và đối chiếu nguồn cho từng bài.

## Danh mục hiện có

Gia tiên, Ngày giỗ, Mùng 1, Rằm, Tết, Giao thừa, Thần Tài, Thổ Công, Táo Quân,
Vu Lan, Nhập trạch, Động thổ, Khai trương, Cưới hỏi, Tang lễ, Nghi lễ khác.

## Tính năng

- Tìm kiếm theo tiêu đề, dịp, nội dung.
- Lọc theo danh mục.
- Yêu thích, lịch sử đọc.
- Tăng/giảm cỡ chữ, chế độ đọc, tự cuộn.
- Đọc to bằng TTS hệ thống (tiếng Việt nếu thiết bị hỗ trợ).
- Sao chép nội dung.
