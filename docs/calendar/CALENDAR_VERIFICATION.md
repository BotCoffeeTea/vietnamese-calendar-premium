# Đối chiếu độc lập lịch âm 1800–2199

Trạng thái: đã thêm bộ đối chiếu độc lập bằng bảng âm lịch công bố sẵn và các
công thức công bố; toàn bộ 1800–2199 được kiểm tra bằng test đơn vị trong CI,
không sửa test để bỏ qua sai lệch. Mọi khác biệt còn lại giữa Calendar Engine và
bảng công bố được ghi dưới đây kèm nguồn; các lỗi thuật toán phát hiện được đã
sửa ở gốc và cập nhật golden test.

## Nguồn đối chiếu

- Hồ Ngọc Đức, *Âm lịch Việt Nam* — bảng năm âm lịch tính sẵn cho 1800–2199
  (`amlich-hnd.js`, các mảng `TK19`–`TK22`), bản quyền 2004 Hồ Ngọc Đức:
  <https://raw.githubusercontent.com/hochanh/amlich/master/amlich-hnd.js>.
  Bảng được nhập nguyên trạng làm dữ liệu tham chiếu Tết, tháng nhuận, ngày đầu
  và số ngày từng tháng âm; không phải kết quả của Calendar Engine trong ứng
  dụng.
- Age Reckoner, *Tết Nguyên Đán dates, 1901–2099*:
  <https://agereckoner.com/reference/tet-dates/> (bảng ghi rõ đã nhập từ bộ dữ
  liệu Hồ Ngọc Đức, không tính lại; dùng đối chiếu chéo 1901–2099).
- Hồ Ngọc Đức, *Thuật toán tính âm lịch*:
  <https://www.xemamlich.uhm.vn/calrules.html> — công thức ngày Sóc, kinh độ mặt
  trời, Can Chi ngày/tháng/năm (cài đặt tham chiếu độc lập trong test).
- Hồ Ngọc Đức, *Âm lịch Việt Nam qua các thời kỳ lịch sử*:
  <https://www.xemamlich.uhm.vn/histcal.html> — 1645–1812 dùng lịch riêng
  (Đại Thống), miền Bắc dùng UTC+8 đến 1967 và UTC+7 từ 1968, miền Nam dùng
  UTC+8/thời điểm khác; dùng giải thích các khác biệt lịch sử bên dưới.

Ngày truy cập/tải dữ liệu: 23/12/2026.

## Phạm vi đã kiểm tra

Test `test/calendar_independent_verification_test.dart` kiểm tra:

- Tết Nguyên Đán, tháng nhuận và ngày đầu mọi tháng âm của cả 1800–2199 so
  với bảng tính sẵn; số ngày từng tháng nhất quán với ngày đầu tháng kế tiếp.
- Mọi ngày dương 01/01/1800 – 31/12/2199: chuyển dương → âm → dương khớp
  round-trip, ngày âm liên tục trong tháng và bắt đầu tháng đúng ngày 1.
- Can Chi ngày cho mọi ngày 1800–2199, Can Chi tháng cho mọi tháng âm, Can Chi
  năm cho mọi năm âm theo công thức công bố.
- 24 tiết khí mỗi năm 1800–2199 theo công thức kinh độ mặt trời công bố (cùng
  quy tắc múi giờ của sản phẩm), đúng thứ tự và đủ tiết khí.
- Biên 1800/2199: 01/01/1800 là 7/12/1799, Tết 1800 là 25/1/1800, ngày trước
  Tết là 30/12/1799, 31/12/2199 là 14/11/2199; tháng 11/12 âm 2199 so với
  bảng công bố (phần sang 2200 không nằm trong phạm vi ngày dương hỗ trợ).
- Mốc chuyển múi giờ 1967–1968: `timeZoneOffsetForYear(1967) = 8`,
  `timeZoneOffsetForYear(1968) = 7`, Tết 1967 (9/2/1967) và Tết 1968
  (29/1/1968) theo bảng công bố Bắc/UTC+7; mốc 1968 có khác biệt nguồn 29/1,
  30/1, 31/1 như ghi trong golden test.
- Năm 2033/2034 và 2128/2129 (tháng nhuận sát tháng 11): 2033 và 2128 có
  tháng 11 nhuận (2033: 22/12/2033 – 19/01/2034), 2034 và 2129 không có tháng
  nhuận; `lunarToSolar`, `solarToLunar`, `monthsInLunarYear`, `isLeapMonth` và
  `daysInLunarMonth` nhất quán; `lunarToSolar(LunarDate(1/11 nhuận, year: 2034))`
  và `year: 2129` được chấp nhận, quy về tháng nhuận 11 của năm âm 2033/2128, khớp
  `solarToLunar` (trả năm âm 2033/2128).
- Đối chiếu chéo các mốc công bố agereckoner (1925, 1968, 1969, 1985, 2007,
  2020, 2023, 2024, 2025, 2030, 2033, 2034, 2053).

## Lỗi thuật toán đã phát hiện và sửa

1. **Tháng nhuận sát tháng 11 bị gán nhầm sang năm kế tiếp** — trước đây
   `monthsInLunarYear(2034)` và `monthsInLunarYear(2129)` liệt kê tháng 11
   nhuận, còn năm 2033/2128 thiếu tháng nhuận đó; `lunarToSolar` cho tháng 11
   nhuận năm 2034 báo “năm 2034 không có tháng nhuận”. Golden test cũ phải
   chấp nhận tối đa 2 khác biệt và có nhánh dò `solarToLunar` trong màn hình
   Lịch âm năm. Đã sửa gốc trong `VietnamCalendarEngine.monthsInLunarYear`:
   tháng nhuận 11/12 thuộc về cuối năm âm lịch trước, không thuộc năm sau;
   `LunarYearOverview` bỏ nhánh dò; golden test 1800–2199 không còn khác biệt
   tháng nhuận nội bộ. Sau khi sửa: 2033 và 2128 có tháng 11 nhuận; 2034 và
   2129 có 12 tháng. `lunarToSolar` và `daysInLunarMonth` chấp nhận tên năm
   dương kế tiếp (`LunarDate(1/11 nhuận, year: 2034/2129)`) và quy về tháng
   nhuận 11 của năm âm 2033/2128; `solarToLunar` trả đúng năm âm 2033/2128 trong
   toàn bộ khoảng tháng nhuận. Các tháng nhuận khác (2020 tháng 4, 2023 tháng 2, 2025
   tháng 6, 2090 tháng 8 nhuận…) không đổi.
2. **`solarToLunar` trả ngày 0 ở một số ngày sát điểm Sóc** — ngày 22/3/1947,
   22/2/1955 và 9/4/2062 (và các ngày tương tự) trước đây bị tính thành
   `00/02 nhuận/1947`, `00/02/1955`, `00/03/2062` do ước lượng chỉ số tháng
   Sóc lệch một tháng. Đã sửa gốc: giảm `k` cho tới khi ngày đầu tháng không
   lớn hơn ngày đang xét. Test liên tục từng ngày 1800–2199 hiện không còn
   ngày 0 và round-trip khớp mọi ngày.
3. **Số ngày tháng 12 âm năm 1967 dùng sai múi giờ của tháng kế tiếp** — tháng
   12/1967 kết thúc ở tháng Giêng 1968 (UTC+7) nhưng `daysInLunarMonth` tính
   ngày kết thúc bằng UTC+8, cho 30 ngày trong khi ngày đầu tháng 1/1968 cách
   29 ngày. Đã sửa gốc: tháng 12 âm lịch (kể cả nhuận) dùng múi giờ của năm
   kế tiếp khi tính ngày đầu tháng sau. `daysInLunarMonth(12/1967)` và ngày đầu
   tháng 1/1968 hiện nhất quán; round-trip quanh 1968 vẫn giữ.

Không có thay đổi công thức ngày Sóc/kinh độ mặt trời/Can Chi hay thay đổi múi
giờ sản phẩm (UTC+8 trước 1968, UTC+7 từ 1968) trong bước này.

## Sai lệch còn lại so với bảng công bố (kèm nguồn)

Tất cả sai lệch đều là ngày đầu tháng lệch 1 ngày (hoặc tháng nhuận khác ở
1800–1811); không có năm nào sai số tháng, không có ngày nào mất round-trip.
Danh sách này cũng được khóa trong test để sai lệch mới (không thuộc danh sách)
sẽ làm test thất bại.

### 1. Trước 1968: 5 năm có tháng nhuận khác bảng công bố

Lý do: bảng tính sẵn Hồ Ngọc Đức dùng lịch sử (1645–1812 là lịch riêng Đại
Thống theo nghiên cứu Hoàng Xuân Hãn) và tính theo múi giờ Việt Nam UTC+7,
trong khi sản phẩm khóa thuật toán thiên văn hiện đại với UTC+8 trước 1968.

| Năm âm | Tháng nhuận engine | Tháng nhuận bảng công bố |
| --- | --- | --- |
| 1800 | 4 | 3 |
| 1803 | 3 | 1 |
| 1805 | 7 | 8 |
| 1808 | 5 | 6 |
| 1811 | 3 | 2 |

Nguồn bảng: `amlich-hnd.js` (TK19, `0x30baa3`, `0x56ab50`, `0x422ba0`,
`0x2cab61`, `0x52a370` cho 1800–1804…); nguồn bối cảnh lịch sử: `histcal.html`
(1645–1812 lịch riêng, 1813–1945 theo lịch Hiệp Kỷ).

### 2. Trước 1968: 38 tháng có ngày đầu lệch bảng công bố

Ký hiệu `n` = tháng nhuận; hậu tố `L` = bảng công bố có tháng nhuận mà engine
không có (5 năm trên). Các mục còn lại lệch 1 ngày do sản phẩm dùng UTC+8 trước
1968 còn bảng tính sẵn dùng UTC+7/lịch sử; riêng 1967-11 phản ánh miền Bắc
chuyển sang UTC+7 từ 8/8/1967 còn sản phẩm dùng UTC+8 cả năm 1967.

`1800-3nL`, `1800-4`, `1801-2`, `1803-1nL`, `1803-2`, `1803-3`, `1804-7`,
`1805-8`, `1805-8nL`, `1808-6`, `1808-6nL`, `1809-12`, `1811-2nL`,
`1811-3`, `1817-9`, `1821-6`, `1828-12`, `1831-3`, `1841-12`, `1842-10`,
`1843-4`, `1847-8`, `1857-10`, `1861-10`, `1869-4`, `1880-10`, `1887-3`,
`1890-7`, `1916-1`, `1920-10`, `1925-1`, `1928-9`, `1933-6`, `1954-1`,
`1955-2`, `1957-2`, `1957-10`, `1967-11`.

Nguồn bảng: `amlich-hnd.js` (TK19–TK20); nguồn quy tắc múi giờ lịch sử:
`histcal.html` (miền Bắc UTC+8 đến 1967, UTC+7 từ 1968; miền Nam UTC+8), và
quyết định sản phẩm trong `docs/calendar/CALENDAR.md` (UTC+8 trước 1968, UTC+7
từ 1968).

### 3. Từ 1968: 35 tháng có ngày đầu lệch 1 ngày so với bảng tính sẵn

Lý do: Calendar Engine dùng công thức ngày Sóc/kinh độ mặt trời rút gọn từ
`calrules.html` (độ chính xác thấp hơn), còn bảng tính sẵn của Hồ Ngọc Đức
được tính bằng chương trình chính xác hơn; khi điểm Sóc rơi sát nửa đêm, ngày
đầu tháng lệch 1 ngày. Mọi mục dưới đây đều lệch đúng 1 ngày (test kiểm tra
`|Δ| = 1`), không có tháng nhuận nào khác bảng.

`1976-3`, `1994-4`, `1996-11`, `1997-9`, `1997-12`, `2008-11`, `2037-5`,
`2051-2`, `2059-12`, `2065-6`, `2070-11`, `2073-7`, `2077-10`, `2078-10`,
`2085-9`, `2086-3`, `2090-6`, `2090-8n`, `2105-6`, `2117-1`, `2122-5`,
`2130-4`, `2131-11`, `2141-5`, `2145-2`, `2150-5`, `2153-9`, `2159-4`,
`2164-12`, `2166-6`, `2175-1`, `2179-1`, `2188-4`, `2189-3`, `2192-8`.

Nguồn bảng: `amlich-hnd.js` (TK20–TK22); nguồn công thức: `calrules.html`.
Không có sai lệch nào trong 1968–1975, 1977–1993, 1995, 1998–2007, 2009–2036,
2038–2050, 2052–2058, 2060–2064, 2066–2069, 2071–2072, 2074–2076, 2079–2084,
2087–2089, 2091–2104, 2106–2116, 2118–2121, 2123–2129, 2132–2140, 2142–2144,
2146–2149, 2151–2152, 2154–2158, 2160–2163, 2165, 2167–2174, 2176–2178,
2180–2187, 2190–2191, 2193–2199.

## Giới hạn còn lại

- Mới đối chiếu với bảng tính sẵn điện tử của Hồ Ngọc Đức (và bảng agereckoner
  dẫn lại cho 1901–2099), chưa đối chiếu từng trang lịch in chính thức từng
  năm; dùng cho mốc pháp lý vẫn nên đối chiếu lịch công bố chính thức.
- Bảng công bố trước 1968 phản ánh lịch sử khác quy tắc sản phẩm (UTC+8 trước
  1968) nên có 38 mốc lệch và 5 năm khác tháng nhuận; sản phẩm chưa hỗ trợ
  quy tắc múi giờ theo ngày 8/8/1967 hay lịch Đại Thống 1800–1812.
- Công thức tiết khí của sản phẩm và công thức tham chiếu trong test cùng dùng
  thuật toán gần đúng công bố tại `calrules.html`; chưa đối chiếu tiết khí
  1800–2199 với bảng thiên văn độ chính xác cao (JPL/NASA) hay bảng in.
- Các sai lệch 1 ngày sau 1968 là do thuật toán rút gọn; chưa thay bằng tính
  toán độ chính xác cao vì sẽ đổi nhiều ngày và cần cập nhật golden/lịch sử.
- Toàn bộ kiểm tra chạy trên Linux/CI bằng test đơn vị; chưa cần và chưa có
  kiểm thử trên thiết bị thật (phép tính thuần Dart, không phụ thuộc nền tảng).
