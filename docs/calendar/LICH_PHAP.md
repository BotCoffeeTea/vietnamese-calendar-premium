# Kho lịch pháp (Trực, Nhị Thập Bát Tú, sao tốt/xấu)

Trạng thái: đã có kho dữ liệu + công thức cho một số quy tắc + test đơn vị và
golden tests; **chưa đối chiếu bản in** bất kỳ tài liệu nào, mọi nguồn truyền
thống đều để `verificationStatus: unverified` (chưa xác minh), nhiều công thức
còn để trạng thái chưa xác minh và **không tự bịa công thức**.

## Kho dữ liệu

Các tệp trong `assets/data/lich_phap/`:

| Tệp | Nội dung |
| --- | --- |
| `sources.json` | Danh mục nguồn tham khảo (Ngọc Hạp Thông Thư, Hiệp Kỷ Biện Phương Thư, Lý Thuần Phong, quy tắc lịch pháp Việt Nam truyền thống) + nguồn URL Wikipedia cho tên gọi/thứ tự 28 Tú |
| `truc.json` | 12 Trực (Kiến → Bế): tên, Hán Việt, ý nghĩa, việc nên làm/kiêng, phương pháp tính, công thức `truc_by_tiet_khi`, nguồn, độ tin cậy, dị bản |
| `nhi_thap_bat_tu.json` | 28 Tú: thứ tự, tên, Hán tự, phương vị (Đông/Bắc/Tây/Nam), ngũ hành, chu kỳ 28 ngày, trạng thái mốc khởi đầu `unverified` |
| `sao.json` | Cát tinh (22), hung tinh (20), 12 thần ngày hoàng đạo/hắc đạo, và các quy tắc tính đã triển khai |
| `xuat_hanh.json` | Bốn hệ thống xuất hành, sáu trạng thái giờ xuất hành, hướng Tài Thần/Hỷ Thần theo 10 thiên can, 7 mục đích tra cứu |

Mỗi bản ghi có: `id` ổn định, `name`, `hanViet`, `aliases`, `meaning`,
`classification`, `goodFor`, `avoid`, `formula` (null nếu chưa có công thức),
`calculationMethod` (luôn có, kể cả khi chưa có công thức), `sources`,
`confidence` (`needs_verification` — hiển thị “Chưa xác minh”), `variantNotes`,
`license`, `version`. Không dùng một website thương mại làm nguồn duy nhất; các
nguồn hiện ghi **tên tài liệu truyền thống**, chưa đối chiếu bản in cụ thể.

### Trường dẫn nguồn và trạng thái kiểm chứng

- Mỗi nguồn trong `sources.json` có `id`, `title`, `kind`, `note`, các trường
  dẫn nguồn tùy chọn `author`, `year`, `page`, `url` và `verificationStatus`:
  - `verified` — đã xác minh (đối chiếu nguồn in/nghiên cứu cụ thể).
  - `reference` — tham khảo (bảng/nguồn hiện có, chưa đối chiếu bản in).
  - `unverified` — chưa xác minh (chưa đối chiếu nguồn in cụ thể).
- Bốn nguồn truyền thống (`ngoc_hap`, `hiep_ky`, `ly_thuan_phong`,
  `lich_phap_vn`) đều để `verificationStatus: unverified`; `author`, `year`,
  `page`, `url` để trống vì chưa xác minh được — **không tự điền** tác giả,
  năm, trang hay URL bản in giả.
- Nguồn `wikipedia_nhi_thap_bat_tu` (`reference`) là trang bách khoa mở chỉ
  dùng để đối chiếu tên gọi, thứ tự, phương vị và Tứ tượng của 28 Tú; không
  phải nguồn cho ý nghĩa cát hung hay thuật toán lịch pháp.
- Mọi bản ghi đều có `sourceIds` không rỗng, `calculationMethod` không rỗng
  và `confidence`; hiện tất cả bản ghi để `confidence: needs_verification`
  (“Chưa xác minh”) vì chưa đối chiếu bản in.
- Giấy phép nội dung văn khấn/lịch pháp tách khỏi giấy phép MIT mã nguồn; xem
  `docs/content/LICENSES.md`.

## Trực theo tiết khí (đã sửa quy tắc)

- Tháng lệnh (月建) tính theo **tiết khí**: Lập Xuân → tháng Dần, Kinh Trập →
  Mão, Thanh Minh → Thìn, Lập Hạ → Tỵ, Mang Chủng → Ngọ, Tiểu Thử → Mùi, Lập
  Thu → Thân, Bạch Lộ → Dậu, Hàn Lộ → Tuất, Lập Đông → Hợi, Đại Tuyết → Tý,
  Tiểu Hàn → Sửu.
- Công thức: `Trực = (chi ngày − chi tháng lệnh + 12) mod 12` (0 = Kiến).
- `VietnamCalendarEngine.monthBranchByTietKhi` dùng cùng quy ước ngày với
  `solarTermsForYear` (kinh độ mặt trời tại nửa đêm giờ Việt Nam của ngày kế
  tiếp), nên ngày bắt đầu tiết khí thuộc tháng mới. Thuật toán thiên văn gần
  đúng của Calendar Engine có thể lệch một ngày sát nửa đêm (giới hạn đã biết).
- **Dị bản**: một số bảng lấy tháng âm lịch (mùng Một đổi tháng). Ứng dụng tính
  theo tiết khí làm nguồn chính, đồng thời lưu `trucByLunarMonth`; khi hai cách
  khác nhau (ví dụ 2024-02-04 Lập Xuân: tiết khí là Trực Thành, tháng âm lịch là
  Trực Thu), màn hình chi tiết ngày hiển thị cả hai và ghi rõ khác biệt.
- `AlmanacInfo.truc` (dùng ở lịch tháng/tuần và tiện ích tra cứu) nay theo tiết
  khí; `AlmanacInfo.monthBranchByTietKhi` và `trucByLunarMonth` cho biết thêm
  tháng lệnh và dị bản.

## Công thức đã triển khai (`LichPhapEngine.knownFormulas`)

| Mã công thức | Sao/thần | Quy tắc | Loại |
| --- | --- | --- | --- |
| `truc_by_tiet_khi` | 12 Trực | Tháng lệnh theo tiết khí; `Trực = (chi ngày − chi tháng lệnh + 12) mod 12` | Trực |
| `day_officer_by_month` | 12 thần ngày | Từ chi tháng lệnh: `start = (2 × (chi tháng mod 6) + 8) mod 12` là ngày Thanh Long; lần lượt Thanh Long, Minh Đường, Thiên Hình, Chu Tước, Kim Quỹ, Thiên Đức, Bạch Hổ, Ngọc Đường, Thiên Lao, Huyền Vũ, Tư Mệnh, Câu Trần. Hoàng đạo: Thanh Long, Minh Đường, Kim Quỹ, Thiên Đức, Ngọc Đường, Tư Mệnh | hoàng đạo/hắc đạo |
| `day_chi_chong_month` | Nguyệt Phá (月破) | `chi ngày = (chi tháng lệnh + 6) mod 12` | hung tinh |
| `day_chi_chong_year` | Tuế Phá (歲破) | `chi ngày = (chi năm + 6) mod 12` | hung tinh |
| `tam_sat_by_year` | Tam Sát (三煞) | Theo nhóm tam hợp của chi năm: Thân–Tý–Thìn → Tỵ–Ngọ–Mùi; Dần–Ngọ–Tuất → Hợi–Tý–Sửu; Hợi–Mão–Mùi → Thân–Dậu–Tuất; Tỵ–Dậu–Sửu → Dần–Mão–Thìn | hung tinh |
| `thien_ma_by_month_triad` | Thiên Mã (天馬) | Theo nhóm tam hợp của chi tháng: Thân–Tý–Thìn → ngày Dần; Dần–Ngọ–Tuất → ngày Thân; Tỵ–Dậu–Sửu → ngày Hợi; Hợi–Mão–Mùi → ngày Tỵ | cát tinh |

- Mọi công thức trên ghi `confidence: needs_verification` vì chưa đối chiếu bản
  in; ghi rõ trong UI là dữ liệu tham khảo.
- Các sao còn lại trong `sao.json` có `formula: null`: chỉ ghi tên, Hán tự,
  phân loại, nguồn và phương pháp tính dạng “Chưa có công thức được xác minh
  trong bản này; chỉ ghi nhận tên, phân loại, ý nghĩa tham khảo và nguồn”;
  **không được tính** cho từng ngày và không tự bịa công thức.
- Mọi bản ghi sao/thần ngày đều có `sources` (gồm `lich_phap_vn`) và
  `calculationMethod`; bản ghi có công thức dùng mô tả trong
  `calculationMethods`, bản ghi chưa có công thức dùng mô tả chưa xác minh.
- Không trộn trường phái: các sao trùng tên nhưng khác hệ thống được tách id và
  ghi chú (ví dụ `cat_thien_duc` của tháng khác `than_thien_duc` của 12 thần
  ngày; `hung_thien_hinh` khác `than_thien_hinh`).
- Nguồn và ý nghĩa của các sao tốt/xấu vẫn chưa được đối chiếu bản in; chỉ các
  trường đã có trong dữ liệu (tên, Hán tự, phân loại, ý nghĩa tham khảo, công
  thức nếu có) được dùng, không thêm công thức hay ý nghĩa khi chưa có căn cứ.

## Nhị Thập Bát Tú

- 28 bản ghi đủ tên, Hán tự, phương vị và ngũ hành: 7 Tú phương Đông (Thanh
  Long: Giác → Cơ), 7 Tú phương Bắc (Huyền Vũ: Đẩu → Bích), 7 Tú phương Tây
  (Bạch Hổ: Khuê → Sâm), 7 Tú phương Nam (Chu Tước: Tỉnh → Chẩn).
- Đã bổ sung nguồn `wikipedia_nhi_thap_bat_tu` cho cả 28 Tú để đối chiếu tên
  gọi, thứ tự, phương vị và Tứ tượng; ý nghĩa trong dữ liệu nói rõ nguồn này chỉ
  xác nhận tên/thứ tự/phương vị trong thiên văn học cổ, **chưa đối chiếu ý nghĩa
  cát hung và việc phù hợp trong lịch pháp**. Không tự bịa ý nghĩa tốt/xấu.
- Chu kỳ 28 ngày đã biết, nhưng **mốc khởi đầu** (ngày nào là Tú Giác) chưa
  được xác minh trong bản này (`anchorStatus: unverified`), nên ứng dụng chưa
  tính Tú cho từng ngày; màn hình chi tiết ngày hiển thị trạng thái mốc khởi
  đầu, danh mục 28 Tú kèm ý nghĩa và ghi rõ trạng thái này. Không nhầm với 28
  sao trong Tử Vi Đẩu Số.
- Test kiểm tra 28 Tú đều có nguồn Wikipedia, `confidence: needs_verification`,
  phương pháp tính không rỗng và chưa có công thức (`formula: null`).

## Giờ xuất hành và hướng Tài Thần, Hỷ Thần

- Dữ liệu: `assets/data/lich_phap/xuat_hanh.json` (nguồn trong
  `assets/data/lich_phap/sources.json`, đã thêm nguồn `ly_thuan_phong`).
- Bốn hệ thống được tách riêng trong dữ liệu và trong thẻ “Xuất hành” của màn
  hình chi tiết ngày:
  1. **Giờ hoàng đạo / hắc đạo**: bảng 12 giờ theo địa chi ngày đã có (6 giờ
     hoàng đạo, 6 giờ hắc đạo); giao diện hiển thị đủ 12 giờ và ghi tên hệ
     thống.
  2. **Giờ xuất hành sáu trạng thái**: Đại An (大安), Lưu Niên (流連), Tốc Hỷ
     (速喜), Xích Khẩu (赤口), Tiểu Cát (小吉), Không Vong (空亡). Mỗi trạng
     thái có ý nghĩa, quan niệm tốt/xấu, cách tính, chu kỳ, việc phù hợp, nguồn,
     độ tin cậy và ghi chú dị bản. **Chưa xác minh thuật toán Lý Thuần Phong**:
     `status = unverified`, giao diện ghi “Chưa xác minh thuật toán”; không gán
     trạng thái cho giờ cụ thể và không tự tạo công thức.
  3. **Hướng Tài Thần theo thiên can ngày**: bảng 10 can (Giáp → Quý), mỗi
     hướng có ý nghĩa, quan niệm, cách tính, chu kỳ, việc phù hợp, nguồn.
  4. **Hướng Hỷ Thần theo thiên can ngày**: bảng 10 can, cùng đủ trường như
     hướng Tài Thần.
- Bảng hướng trong `xuat_hanh.json` khớp với bảng `AlmanacRules` hiện có; test
  kiểm tra cho đủ 10 can.
- Mọi nguồn trong `sources.json` (gồm nguồn dùng cho xuất hành) có trạng thái
  kiểm chứng; bốn nguồn truyền thống là `unverified`, nguồn Wikipedia là
  `reference`; chưa có nguồn nào `verified`.
- Hệ quy chiếu: hướng la bàn truyền thống theo 8 phương, tra theo thiên can
  ngày; không phải hướng theo bản đồ hay GPS. Giao diện ghi rõ can ngày và hệ
  quy chiếu.
- Giao diện hiển thị tên hệ thống, trạng thái dữ liệu, ghi chú tham khảo; ghi
  rõ hướng Tài Thần/Hỷ Thần không thay cho giờ tốt và không thay thế an toàn
  giao thông, thời tiết, sức khỏe hay lịch trình thực tế.
- Tra cứu xuất hành theo 7 mục đích: Cầu tài, Cầu hỷ, Công việc, Gặp đối tác,
  Đi xa, Khai trương, Nhập trạch; kết quả hiển thị giờ hoàng đạo hôm nay,
  hướng phù hợp (nếu có), ghi chú tham khảo và nguồn theo từng bảng.
- Test: `test/xuat_hanh_test.dart` kiểm tra 4 hệ thống, 6 trạng thái, 20 hướng
  khớp `AlmanacRules`, 7 mục đích, nguồn/trạng thái kiểm chứng và việc không
  tự tạo công thức.

## Màn hình chi tiết ngày

`lib/features/calendar/presentation/day_detail_content.dart` có thẻ “Lớp lịch
pháp” tách từng lớp:

1. Tháng lệnh (tiết khí).
2. Trực (tiết khí) kèm dị bản tháng âm lịch khi khác, nguồn và trạng thái.
3. 12 thần ngày (hoàng đạo/hắc đạo), nguồn và trạng thái.
4. Nhị Thập Bát Tú (trạng thái chưa xác minh mốc + danh mục 28 Tú kèm ý nghĩa).
5. Cát tinh đã xác minh công thức (kèm nguồn/trạng thái).
6. Hung tinh đã xác minh công thức (kèm nguồn/trạng thái).
7. (Các lớp âm dương, Can Chi, tiết khí, giờ hoàng đạo, Hướng Tài/Hỷ Thần nằm ở
   các thẻ khác của cùng màn hình.)
8. Theo 9 mục đích: cưới hỏi, khai trương, động thổ, nhập trạch, xuất hành, an
   táng, cầu an, ký kết, giao dịch.

Quy tắc hiển thị và ưu tiên (không cộng điểm):

- Mỗi mục đích liệt kê từng yếu tố thuận/kỵ kèm lớp, bản ghi, công thức và
  nguồn; không có điểm tổng hợp.
- Thứ tự xem xét: (1) yếu tố kỵ đã có công thức theo tháng/năm (Nguyệt Phá, Tuế
  Phá, Tam Sát) và điều kiện kiêng của Trực; (2) 12 thần ngày hoàng đạo/hắc
  đạo; (3) cát tinh đã có công thức (Thiên Mã).
- Khi cát tinh và hung tinh cùng xuất hiện, nhãn là “Có xung đột” và cả hai
  nhóm yếu tố đều được hiển thị (ví dụ 2024-02-14: Thiên Mã và Nguyệt Phá cùng
  ngày).

## Golden tests

- `test/calendar_golden_test.dart`:
  - 27 mốc Tết Nguyên Đán 2000–2026 (nguồn: lịch Tết công bố phổ biến) — khớp
    chính xác và round-trip.
  - Mốc 1967–1968: kiểm tra quy tắc múi giờ (UTC+8 trước 1968, UTC+7 từ 1968),
    round-trip các ngày quanh mốc, và **ghi lại khác biệt nguồn** về mùng 1 Tết
    Mậu Thân: lichviet.app ghi 29/1/1968; Báo Quân đội nhân dân và Wikipedia
    tiếng Việt ghi 30/1/1968 (ngày 29/1 là 30 tháng Chạp); một bài viết ghi
    31/1/1968. Golden test ghi cả ba mốc và chỉ yêu cầu Calendar Engine chọn
    đúng một mốc nằm trong danh sách đó, kèm kiểm tra ngày liền trước (tháng
    Chạp 1967) và ngày liền sau (mùng 2 Tết 1968).
  - 1800–2199: round-trip dương ↔ âm cho ngày đầu/cuối mỗi năm và mọi tháng âm
    (ngày 1, kể cả tháng nhuận), tháng đủ 12 tháng, tối đa một tháng nhuận/năm;
    mỗi năm có 24 tiết khí đúng thứ tự (Tiểu Hàn đầu năm, Đông Chí cuối năm);
    không còn khác biệt tháng nhuận nội bộ sau khi sửa `monthsInLunarYear`.
  - Tiết khí 2024: kiểm tra Lập Xuân, Xuân Phân, Hạ Chí, Thu Phân, Đông Chí
    với sai số một ngày.
- `test/lich_phap_test.dart`: kiểm tra kho dữ liệu (đủ 12/28/22/20/12 bản ghi,
  ID duy nhất, đủ trường, nguồn tồn tại, công thức đã khai báo, phương pháp
  tính và trạng thái kiểm chứng), tháng lệnh theo tiết khí, dị bản Trực, 12
  thần ngày, các sao đã triển khai, 9 mục đích và nhãn xung đột, trạng thái
  chưa xác minh của 28 Tú, nguồn Wikipedia cho 28 Tú và việc không tự điền
  sách/tác giả/năm/trang hay công thức khi chưa có căn cứ.

## Giới hạn đã biết

- Chưa đối chiếu bản in Ngọc Hạp Thông Thư / Hiệp Kỷ Biện Phương Thư; mọi bản
  ghi để `confidence: needs_verification`, mọi nguồn truyền thống để
  `verificationStatus: unverified`, chưa có bản ghi/nguồn nào `verified`.
- Chưa có công thức cho phần lớn sao tốt/xấu; chỉ 4 sao và 12 thần ngày được
  tính (ngoài Trực); các sao còn lại có `formula: null` và phương pháp tính ghi
  rõ chưa có công thức.
- Chưa xác minh mốc khởi đầu chu kỳ 28 Tú nên chưa tính Tú theo ngày; nguồn
  Wikipedia chỉ xác nhận tên gọi/thứ tự/phương vị, chưa có ý nghĩa cát hung hay
  việc phù hợp đã đối chiếu.
- Chưa xác minh thuật toán Lý Thuần Phong; chỉ hiển thị ý nghĩa tham khảo của
  sáu trạng thái, không gán cho giờ cụ thể.
- Quy tắc múi giờ lịch sử theo đặc tả sản phẩm (UTC+8/UTC+7), không phải mô
  hình lịch sử chi tiết; nguồn lịch trước 1968 có thể ghi khác một ngày.
- Thuật toán thiên văn gần đúng có thể lệch ngày sát nửa đêm; golden tests tiết
  khí 2024 cho sai số một ngày.
- Dữ liệu tín ngưỡng/ngày tốt xấu luôn là tham khảo, không phải tư vấn khoa học
  hay pháp lý.
- Giấy phép nội dung lịch pháp là tự biên soạn chưa đối chiếu và tách khỏi
  giấy phép MIT mã nguồn; xem `docs/content/LICENSES.md`.

## Nguồn còn thiếu cần nghiên cứu thêm

1. **Ngọc Hạp Thông Thư** — chưa xác định bản in, tác giả, năm xuất bản, trang
   hoặc URL; cần bổ sung vào `sources.json` (`author`, `year`, `page`, `url`)
   sau khi đối chiếu bản in.
2. **Hiệp Kỷ Biện Phương Thư** — chưa xác định bản dịch/bản in, tác giả, năm,
   trang; cần người đối chiếu chữ Hán/Nôm trước khi nâng trạng thái.
3. **Lý Thuần Phong** — chưa xác minh mốc khởi đầu và cách gán sáu trạng thái
   cho 12 giờ; cần nguồn văn bản cụ thể trước khi tính giờ xuất hành.
4. **Nghĩa cát hung và việc phù hợp của 28 Tú** — đã có nguồn Wikipedia cho
   tên/thứ tự/phương vị nhưng chưa có nguồn đối chiếu ý nghĩa cát hung; cần bản
   in hoặc nghiên cứu cụ thể và ghi rõ dị bản.
5. **Mốc khởi đầu chu kỳ 28 ngày** (ngày nào là Tú Giác) — chưa xác minh;
   không tự bịa mốc.
6. **Ý nghĩa và công thức của các sao tốt/xấu chưa triển khai** — cần nguồn lịch
   pháp đối chiếu trước khi thêm `formula`, `goodFor`, `avoid`.
7. **Bảng hướng Tài Thần/Hỷ Thần và 12 thần ngày/Trực theo bản in** — bảng hiện
   dùng khớp `AlmanacRules` nhưng chưa đối chiếu bản in; cần nguồn cụ thể và ghi
   rõ dị bản trường phái.

## Khác biệt đã ghi lại

- Tên Trực thứ 10: kho dữ liệu và ứng dụng dùng “Thu” (chữ Hán 收) và ghi “Thâu”
  là tên dị bản.
- Đã sửa lỗi gán tháng nhuận sát tháng 11/12 sang năm kế tiếp: 2033 và 2128 có
  tháng 11 nhuận, 2034 và 2129 không có; golden test 1800–2199 không còn khác
  biệt tháng nhuận nội bộ. Các sai lệch còn lại so với bảng công bố Hồ Ngọc Đức
  (5 năm tháng nhuận lịch sử 1800–1811, 38 mốc ngày đầu tháng trước 1968 và 35
  mốc sau 1968 lệch 1 ngày) được ghi đầy đủ kèm nguồn tại
  `docs/calendar/CALENDAR_VERIFICATION.md`.
- Tết Mậu Thân 1968: các nguồn ghi 29/1, 30/1 và 31/1/1968; golden test lưu cả
  ba mốc và chỉ yêu cầu Calendar Engine chọn một trong các mốc đó (hiện 29/1 theo
  quy tắc UTC+7 từ 1968).
