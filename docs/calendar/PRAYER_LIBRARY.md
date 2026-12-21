# Thư viện văn khấn

## Trạng thái

- Tệp dữ liệu: `assets/data/prayers.json`,
  `assets/data/prayers_extra_1.json`, `assets/data/prayers_extra_2.json`.
- Số bài hiện có: **100**.
- Mục tiêu đặc tả: 100 bài. Ứng dụng kiểm tra ID duy nhất, metadata bắt buộc
  và hiển thị đúng số lượng thực tế khi tải.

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

Trước khi phát hành thương mại, nên có người hiệu đính văn hóa/ngôn ngữ và đối
chiếu nguồn cụ thể cho từng bài; hiện metadata ghi nguồn biên tập theo lưu
truyền dân gian, chưa viện dẫn một ấn phẩm cụ thể.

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
