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
  Thu Phân 22/09, Đông Chí 21/12 (đối chiếu công bố, sai số một ngày).

Đối chiếu độc lập toàn bộ 1800–2199 nằm trong
`test/calendar_independent_verification_test.dart`, dùng bảng năm âm lịch tính
sẵn của Hồ Ngọc Đức (`amlich-hnd.js`) làm nguồn công bố độc lập, đối chiếu chéo
agereckoner 1901–2099; chi tiết nguồn, lỗi thuật toán đã sửa và danh sách sai
lệch còn lại (kèm nguồn) ở `docs/calendar/CALENDAR_VERIFICATION.md`.

## Đã sửa trong bước đối chiếu độc lập

- `monthsInLunarYear`: tháng nhuận sát tháng 11/12 (2033, 2128) bị gán nhầm
  sang năm kế tiếp (2034, 2129); đã sửa để 2033/2128 có tháng 11 nhuận và
  2034/2129 có 12 tháng; bỏ nhánh dò trong `LunarYearOverview`.
- `lunarToSolar`/`daysInLunarMonth`: chấp nhận tên năm dương kế tiếp cho tháng
  nhuận sát cuối năm (`LunarDate(1/11 nhuận, year: 2034/2129)`) và quy về tháng
  nhuận 11 của năm âm 2033/2128; `solarToLunar` trả đúng năm âm 2033/2128 trong
  toàn bộ khoảng tháng nhuận; golden test có mốc 2033/2034 và kiểm tra 2128/2129.
- `solarToLunar`: ước lượng tháng Sóc có thể lệch một tháng ở sát điểm Sóc
  (22/3/1947, 22/2/1955, 9/4/2062…), trả ngày 0; đã sửa để lùi tới ngày đầu
  tháng không lớn hơn ngày đang xét.
- `daysInLunarMonth`: tháng 12 âm 1967 dùng UTC+8 cho ngày đầu tháng 1/1968
  (phải UTC+7), lệch 1 ngày; đã sửa múi giờ cho tháng kế tiếp tại mốc 1968.

## Sai lệch còn lại so với bảng công bố

- Trước 1968: 5 năm (1800, 1803, 1805, 1808, 1811) có tháng nhuận khác lịch sử
  và 38 mốc ngày đầu tháng lệch 1 ngày do sản phẩm dùng UTC+8 theo đặc tả còn
  bảng công bố dùng UTC+7/lịch sử.
- Từ 1968: 35 mốc ngày đầu tháng lệch 1 ngày do thuật toán Sóc/kinh độ mặt trời
  rút gọn so với bảng tính sẵn chính xác hơn.
- Danh sách đầy đủ từng mốc và nguồn ở
  `docs/calendar/CALENDAR_VERIFICATION.md`.

## Quyết định chưa được xác minh

- Chưa đối chiếu từng trang lịch in chính thức; dùng cho mốc pháp lý vẫn nên
  đối chiếu lịch công bố chính thức.
- Chưa đối chiếu tiết khí 1800–2199 với bảng thiên văn độ chính xác cao
  (JPL/NASA) hoặc bảng in; test hiện so với công thức công bố trong
  `calrules.html` và giữ sai số một ngày cho mốc 2024.
