# Thư viện văn khấn

## Trạng thái

- Tệp dữ liệu: `assets/data/prayers.json`,
  `assets/data/prayers_extra_1.json`, `assets/data/prayers_extra_2.json`.
- Số bài hiện có: **100** (36 + 35 + 29).
- Mục tiêu đặc tả: 100 bài. Ứng dụng kiểm tra ID duy nhất, tiêu đề duy nhất,
  metadata bắt buộc và hiển thị đúng số lượng thực tế khi tải.
- Ba tệp JSON vẫn giữ định dạng cũ 9 trường để không làm hỏng dữ liệu; khi tải,
  `PrayerLibrary.load()` chuyển sang cấu trúc mới bằng
  `PrayerArticle.fromLegacyJson` (không sửa nội dung trong asset).

## Cấu trúc dữ liệu mới

Mỗi bài có:

- `id`, `title`, `category`, `occasion`, `tradition`
- `intro` (giới thiệu), `offeringGuide` (hướng dẫn lễ vật),
  `prayerText` (nội dung bài khấn), `explanation` (giải thích/lưu ý)
- `sourceReferences`: danh sách `{title, note, author?, year?, page?, url?}`;
  `note` ghi rõ đã đối chiếu hay chưa; `author`/`year`/`page` chỉ điền khi có
  bằng chứng, không tự bịa nguồn
- `editorialStatus`: `verified` (đã xác minh), `reference` (tham khảo),
  `collected` (bản sưu tầm), `adapted` (bản biên soạn),
  `needsVerification` (chưa xác minh, cần đối chiếu thêm),
  `own` (bản tự soạn)
- `sourceStatus` (suy ra từ `editorialStatus` để hiển thị): `verified`,
  `reference`, `unverified`
- `licenseStatus`: `unverified` (chưa xác minh quyền sử dụng),
  `publicDomain`, `permissionGranted`, `ownContent` (nội dung tự soạn)
- `version`

Các getter tương thích `content`, `source`, `license`, `region` vẫn được giữ
để màn hình và test cũ biên dịch được.

## Kiểm chứng nguồn, trùng lặp và dị bản

- 100/100 bài có ID duy nhất và tiêu đề duy nhất sau khi chuẩn hóa chữ
  thường/khoảng trắng; `PrayerLibrary.load()` báo lỗi nếu trùng ID hoặc trùng
  tiêu đề.
- `findPrayerLibraryIssues()` báo cáo trùng ID, trùng tiêu đề, trùng nội dung
  và bài dị bản (tiêu đề có chữ “dị bản”), kèm các bài cùng danh mục + dịp;
  `PrayerLibrary.findIssues()` trả về kết quả cho thư viện hiện tại.
- Hiện có 3 bài dị bản giữ riêng, cùng dịp với bài gốc (không phải trùng lặp):
  `gia-tien-dip-gio-dong`, `gia-tien-dip-tet-dong`, `mung-mot-dong`; chưa xác
  định bản nào là chuẩn vì chưa đối chiếu bản in.
- Không có bài nào trùng hoàn toàn tiêu đề hay nội dung với bài khác.
- Chi tiết nguồn, trạng thái và danh sách dị bản ở
  [SOURCES.md](../content/SOURCES.md); quyền sử dụng ở
  [LICENSES.md](../content/LICENSES.md); chính sách biên tập ở
  [EDITORIAL_POLICY.md](../content/EDITORIAL_POLICY.md).

## Nguồn và quyền sử dụng

- 100 bài hiện có là văn khấn truyền thống được biên tập ngắn gọn theo lưu
  truyền dân gian, không sao chép nguyên văn từ một ấn phẩm có bản quyền cụ
  thể.
- `source` cũ của mỗi bài (“Văn khấn cổ truyền Việt Nam – biên tập theo lưu
  truyền dân gian”) được giữ thành một mục trong `sourceReferences`.
- Mọi bài có thêm mục `sourceReferences` trỏ tới
  <https://lichngaytot.com/van-khan-co-truyen.html> — nguồn tham khảo do người
  dùng cung cấp, trang tổng hợp/danh mục; **chưa tải hoặc đối chiếu nội dung
  từng bài**, không khẳng định là nguồn gốc của bài.
- Cả 100 bài đang ở `editorialStatus = needsVerification` (“Chưa xác minh”),
  `sourceStatus = unverified` và `licenseStatus = unverified`; chưa đối chiếu ấn
  phẩm in cụ thể, chưa điền `author`/`year`/`page` cho nguồn sách.
- Giấy phép mã nguồn MIT (tệp `LICENSE`) tách bạch với giấy phép nội dung văn
  khấn; nội dung văn khấn không tự động thuộc MIT.

## Danh mục hiện có

Gia tiên, Ngày giỗ, Mùng 1, Rằm, Tết, Giao thừa, Thần Tài, Thổ Công, Táo Quân,
Vu Lan, Nhập trạch, Động thổ, Khai trương, Cưới hỏi, Tang lễ, Nghi lễ khác.

## Nhóm tra cứu

20 nhóm theo từ khóa, xét tiêu đề, danh mục, dịp và truyền thống (không xét
toàn bộ nội dung để bài nào cũng khớp vì nhắc Thổ Công hay Gia tiên):

1. Gia tiên
2. Thổ Công
3. Mùng Một
4. Rằm
5. Giao thừa
6. Tết
7. Táo Quân
8. Rằm tháng Giêng
9. Thanh Minh
10. Đoan Ngọ
11. Rằm tháng Bảy
12. Trung Thu
13. Giỗ
14. Nhập trạch
15. Động thổ
16. Khai trương
17. Cưới hỏi
18. Cầu an
19. Chùa
20. Đình đền miếu phủ

Lưu ý hiện trạng: trong 100 bài có sẵn chưa có bài riêng cho **Thanh Minh** và
**Đoan Ngọ**; hai nhóm này hiện trống và giao diện ghi rõ “chưa có bài trong
nhóm này”, người dùng có thể viết bài riêng cho nhóm. Không thêm bài giả để
lấp đầy nhóm.

## Bài riêng của người dùng

- Viết bài riêng mới (nút “Viết bài riêng”) hoặc mở một bài và chọn “Lưu bản
  chỉnh sửa riêng”; bài gốc không bị ghi đè.
- Lưu trong SQLite bảng `prayer_personal_articles` (schema v3), xóa mềm bằng
  `deleted_at`.
- Bài riêng từ bài gốc giữ `sourceReferences`, `editorialStatus`,
  `licenseStatus` và `basedOnId`; bài tự soạn mới có `own`/`ownContent`.
- Bài riêng có thể tìm kiếm, lọc theo nhóm, danh mục và đánh dấu yêu thích.
- Bài riêng nằm trong bản sao lưu cá nhân (`prayerPersonalArticles`); khôi
  phục bản sao lưu cũ không có khóa này sẽ giữ nguyên bài riêng hiện có.
- Khi người dùng chọn đồng bộ Firebase (tùy chọn, không bắt buộc đăng nhập),
  bài riêng được mã hóa E2EE theo từng bản ghi (`recordType = prayer`,
  `recordId = prayer_<id>`) với khóa vault và đồng bộ giữa Android/iOS; Firestore
  chỉ nhận bản mã. Xóa mềm (`deleted_at`) lan tombstone sang thiết bị khác; hợp
  nhất ba chiều và xung đột có lịch sử/khôi phục như ghi chú. Khi offline, chưa
  cấu hình Firebase hoặc đăng xuất, bài riêng vẫn nằm nguyên trên thiết bị; xem
  `docs/sync/FIRESTORE_SYNC.md`.

## Màn hình chi tiết

- Hiển thị giới thiệu, hướng dẫn lễ vật, nội dung bài khấn, giải thích/lưu ý,
  nguồn tham khảo (tiêu đề, ghi chú, tác giả/năm/trang nếu có, URL), trạng thái
  nguồn, trạng thái biên tập và trạng thái quyền của từng bài.
- Ghi rõ mọi bài khấn là tham khảo, không bắt buộc, có thể có dị bản vùng
  miền và gia đình.
- Tăng/giảm cỡ chữ, chế độ đọc, tự cuộn, đọc to bằng TTS hệ thống, sao chép.

## Tính năng danh sách

- Tìm kiếm theo tiêu đề, danh mục, dịp, truyền thống, nội dung, phần giới
  thiệu/hướng dẫn/giải thích và nguồn tham khảo (gồm cả URL/tác giả/năm/trang
  nếu có).
- Lọc theo nhóm (20 nhóm), theo danh mục (16 danh mục hiện có).
- Yêu thích, lịch sử đọc, “Của tôi” (bài riêng).
