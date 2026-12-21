# Calendar Engine

## Phạm vi

- Ngày dương: 01/01/1800 – 31/12/2199.
- Ngày âm có thể rơi vào năm 1799 (ví dụ đầu năm 1800) hoặc năm 2199.
- Không dùng bảng tra cứng; tính từ điểm Sóc và kinh độ mặt trời.

## Nguồn thuật toán

Phương pháp dựa trên thuật toán âm lịch Việt Nam của Hồ Ngọc Đức:

- Ngày đầu tháng âm là ngày chứa điểm Sóc.
- Tháng 11 âm lịch luôn chứa Đông chí.
- Năm nhuận có 13 tháng; tháng nhuận là tháng đầu tiên sau Đông chí không có
  Trung khí.
- Can Chi ngày theo chu kỳ 60 ngày; Can Chi tháng/năm theo quy tắc truyền thống.
- Tham khảo: <https://www.xemamlich.uhm.vn/calrules.html>.

## Múi giờ lịch sử

Theo quyết định sản phẩm đã khóa:

- Trước năm 1968: UTC+8.
- Từ năm 1968: UTC+7.

Hệ quả: các mốc lịch sử quanh 1967–1968 có thể khác một số bản lịch dùng một
múi giờ cố định. Ứng dụng ghi rõ quy tắc này và khuyến nghị đối chiếu lịch
công bố chính thức cho mốc pháp lý.

## Tiết khí

- 24 tiết khí được xác định bằng ngày địa phương chứa thời điểm kinh độ mặt trời
  đi qua bội số 15°.
- `isMajor` đánh dấu 12 Trung khí (bội số 30°).
- Thuật toán kinh độ mặt trời là bản gần đúng; sai số có thể làm lệch ngày khi
  tiết khí rơi sát nửa đêm. Ứng dụng không dùng cho thiên văn chuyên nghiệp.

## Dữ liệu kiểm thử

Các mốc đã đối chiếu:

- 10/02/2024 = 1/1/2024 (Giáp Thìn).
- 29/01/2025 = 1/1/2025 (Ất Tỵ).
- 17/02/2026 = 1/1/2026 (Bính Ngọ).
- 22/01/2023 = 1/1/2023 (Quý Mão).
- 23/05/2020 = 1/4 nhuận năm 2020.
- 22/03/2023 = 1/2 nhuận năm 2023.
- 29/01/1968 = 1/1/1968 (Mậu Thân) theo quy tắc UTC+7 từ 1968.
- 23/05/2020, 22/03/2023, 2025 tháng 6 nhuận, 2024 không nhuận.
- Tiết khí 2024: Lập Xuân 04/02, Xuân Phân 20/03, Hạ Chí 21/06,
  Thu Phân 22/09, Đông Chí 21/12.

## Quyết định chưa được xác minh

- Chưa đối chiếu toàn bộ 400 năm với một bộ lịch chuẩn in sẵn; mới kiểm thử các
  mốc đại diện và round-trip âm ↔ dương.
- Chưa có bảng đối chiếu chính thức cho các năm trước 1968 dưới múi giờ UTC+8.
- Nếu cần dùng cho mục đích pháp lý, nên bổ sung bộ golden test từ nguồn chính
  thức.
