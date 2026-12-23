# Lịch Việt Nam Premium v1.0.0

## Điểm chính

- Lịch âm dương 1800–2199, tính offline bằng Calendar Engine nội bộ.
- Quy tắc múi giờ lịch sử theo đặc tả: UTC+8 trước 1968, UTC+7 từ 1968.
- Can Chi ngày/tháng/năm, 24 tiết khí, tháng nhuận.
- Lịch vạn niên: 12 Trực, giờ hoàng đạo/hắc đạo, giờ xuất hành sáu trạng thái
  (chỉ ý nghĩa tham khảo, chưa xác minh thuật toán Lý Thuần Phong nên chưa gán
  giờ cụ thể), hướng Hỷ Thần/Tài Thần theo thiên can ngày, tra cứu theo 7 mục
  đích xuất hành (tham khảo).
- Kiểm chứng nguồn lịch pháp và công thức: mọi nguồn có `verificationStatus`
  (`verified`/`reference`/`unverified`) và trường dẫn nguồn tùy chọn
  `author/year/page/url`; các nguồn truyền thống để `unverified`, không tự điền
  tác giả/năm/trang/URL; thêm nguồn Wikipedia tiếng Việt (`reference`) cho 28
  Tú về tên gọi/thứ tự/phương vị/Tứ tượng; mọi bản ghi Trực/Tú/cát tinh/hung
  tinh/thần ngày/xuất hành có nguồn, phương pháp tính và trạng thái; thêm công
  thức `truc_by_tiet_khi`; chỉ bản ghi có công thức mới được gắn vào ngày, còn
  28 Tú (mốc khởi đầu chưa xác minh) và Lý Thuần Phong (thuật toán chưa xác
  minh) chỉ hiển thị tham khảo kèm nhãn chưa xác minh; màn hình chi tiết ngày
  hiển thị nguồn/trạng thái từng lớp; tách giấy phép nội dung lịch pháp khỏi MIT;
  cập nhật `docs/calendar/LICH_PHAP.md` kèm danh sách nguồn còn thiếu.
- Sự kiện: sinh nhật, ngày giỗ, kỷ niệm, lặp âm/dương, xử lý năm nhuận.
- Nhắc lịch cục bộ, thời tiết Open-Meteo miễn phí, cache offline.
- Nhắc giỗ/sinh nhật theo múi giờ khi du lịch: chọn giữ giờ nhắc theo giờ Việt
  Nam (UTC+7, mặc định) hoặc theo giờ hiện tại của thiết bị trong Cài đặt →
  Thông báo & nhắc lịch; khi đổi múi giờ hoặc đi du lịch, nhắc được lập lại
  theo lựa chọn (lúc mở lại ứng dụng hoặc quay lại từ nền); có tùy chọn đặt
  trước 3 ngày và 5 ngày cho giỗ, sinh nhật (ngoài 15 phút/1 giờ/3 giờ/1–2
  ngày/1 tuần), nếu nhắc của lần sắp tới đã qua thì sự kiện lặp năm được dời
  sang lần kế tiếp. Chi tiết nhắc hiển thị rõ múi giờ đang dùng, thông báo
  cũng ghi múi giờ và có ghi chú giải thích; lựa chọn múi giờ chỉ lưu trên
  thiết bị, không thêm/sửa dữ liệu sự kiện/nhắc, bản ghi đồng bộ Firestore
  hay lịch âm đã tính.
- Lọc và sắp xếp sự kiện trong tab Sự kiện: lọc theo loại (giỗ, sinh nhật, kỷ
  niệm, việc cần làm), theo nguồn (lịch âm, lịch dương, cá nhân) và theo nhóm
  bằng mô hình bộ lọc của tab Lịch; sắp xếp theo lần xuất hiện gần nhất, ngày
  tạo hoặc tiêu đề (so tiêu đề tiếng Việt bỏ dấu, đ→d, không phân biệt hoa
  thường); hiển thị số sự kiện khớp và nút xóa lọc; giữ lựa chọn lọc khi
  chuyển giữa “Sắp tới” và “Tất cả”; lựa chọn lọc/sắp xếp chỉ lưu trên thiết
  bị (khóa SharedPreferences riêng), không nằm trong bản ghi cài đặt đồng bộ
  E2EE và không đổi dữ liệu sự kiện/nhắc.
- Tìm ngày tốt theo việc trong tab Tiện ích: chọn mục đích (cưới hỏi, khai
  trương, động thổ, nhập trạch, xuất hành, an táng, cầu an, ký kết, giao dịch)
  và khoảng 30/60/90 ngày kể từ hôm nay hoặc ngày bắt đầu tùy chọn; quét từng
  ngày bằng kho lịch pháp và xếp ngày thuận lên trước, mỗi thẻ hiển thị ngày
  dương, ngày âm, Can Chi, Trực, trạng thái và các yếu tố kèm nguồn; chạm để mở
  chi tiết ngày; có trạng thái rỗng, không cộng điểm hay thêm công thức và
  hoạt động offline.
- Xem lịch âm cả năm: màn hình “Lịch âm năm” mở từ màn hình Năm của tab Lịch
  hoặc tab Tiện ích, duyệt năm âm 1800–2199 bằng nút năm trước/sau; liệt kê đủ
  các tháng âm (gồm tháng nhuận), mỗi thẻ có số tháng lớn, tên tháng, khoảng
  ngày dương bắt đầu–kết thúc, số ngày và các chip ngày đặc biệt (mùng 1, rằm
  và ngày lễ hiện có trong tháng như Tết Nguyên Đán, Tết Nguyên tiêu, Vu Lan,
  Trung thu, Giao thừa); chạm vào tháng đưa về tab Lịch ở chế độ tháng tại
  ngày mùng 1; không đổi lịch âm đã tính, không sửa dữ liệu hay đồng bộ và
  hoạt động offline.
- Xem sự kiện theo năm: màn hình “Sự kiện trong năm” mở từ thẻ trong tab Tiện
  ích hoặc nút trên thanh ứng dụng của tab Sự kiện, duyệt năm dương 1800–2199
  bằng nút năm trước/sau; lấy sự kiện hiện có và tính lần xuất hiện trong năm
  bằng quy tắc lặp lại (gồm ngày âm và năm nhuận), liệt kê theo tháng dương
  (Tháng 1…Tháng 12, bỏ tháng trống) đã sắp theo ngày; mỗi dòng hiển thị ô ngày
  màu xanh ngọc, tiêu đề, ngày dương kèm thứ, ngày âm và loại/nhóm sự kiện;
  hiển thị tổng số sự kiện trong năm, trạng thái rỗng khi năm không có sự kiện
  và chạm vào dòng mở trình sửa sự kiện; không đổi lịch âm, không sửa dữ liệu
  hay đồng bộ và hoạt động offline.
- Thư viện văn khấn 100 bài đã biên tập, có metadata nguồn/quyền sử dụng;
  cấu trúc dữ liệu mới (giới thiệu, hướng dẫn lễ vật, nội dung, giải thích,
  nguồn tham khảo, trạng thái biên tập/quyền), 20 nhóm tra cứu, bài văn khấn
  riêng lưu trên thiết bị (có trong sao lưu).
- Kiểm chứng nguồn và quyền văn khấn: `sourceReferences` hỗ trợ trường
  `title, note, author?, year?, page?, url?`; `editorialStatus` bổ sung
  `verified`/`reference` và `needsVerification` hiển thị “Chưa xác minh”;
  `sourceStatus` suy ra `verified`/`reference`/`unverified`; cả 100 bài giữ
  `unverified` (chưa đối chiếu bản in), không tự điền sách/tác giả/năm/trang,
  không trích nguyên văn sách còn bản quyền, chưa dùng `publicDomain`/
  `permissionGranted`; phát hiện trùng lặp/dị bản bằng
  `findPrayerLibraryIssues()`/`findIssues()` với 3 bài dị bản giữ riêng
  (`gia-tien-dip-gio-dong`, `gia-tien-dip-tet-dong`, `mung-mot-dong`), không
  có trùng ID/tiêu đề/nội dung; màn hình chi tiết hiển thị trạng thái nguồn/
  biên tập/quyền và ghi rõ tham khảo/không bắt buộc/dị bản vùng miền; tách bạch
  giấy phép MIT mã nguồn với quyền nội dung văn khấn trong
  `docs/content/LICENSES.md`; cập nhật `SOURCES.md`, `EDITORIAL_POLICY.md` và
  `docs/calendar/PRAYER_LIBRARY.md`; nguồn lichngaytot.com là trang tổng hợp
  do người dùng cung cấp, đã mở xác nhận trang tồn tại nhưng chưa đối chiếu
  từng bài.
- Sổ tay ghi chú, tiện ích đổi âm dương, Can Chi, tiết khí, tuổi.
- Sao lưu JSON, sao lưu mã hóa, kiểm tra toàn vẹn.
- Đồng bộ E2EE tùy chọn qua Cloudflare Worker + D1 (cần tự triển khai).
- Đăng nhập bằng Google tùy chọn + đồng bộ Firestore E2EE theo từng bản ghi
  (không cần đăng nhập vẫn dùng đủ offline): sự kiện/lịch, ghi chú, nhắc việc,
  yêu thích, lịch sử đọc, bài văn khấn riêng và cài đặt được mã hóa AES-256-GCM
  hoặc XChaCha20-Poly1305 bằng khóa vault (X25519/Ed25519/HKDF-SHA-256), khóa
  vault chỉ nằm trong encrypted key envelope, mỗi record có
  UUID/revision/deviceId/tombstone/schemaVersion; AAD v2 ràng buộc vault, loại,
  record, schema, cryptoVersion, revision và deletedAt nên sửa metadata hay
  chuyển bản mã sang vault/record khác đều báo lỗi toàn vẹn; bản ghi AAD v1 cũ
  vẫn đọc được và được ghi lại bằng AAD v2 khi cập nhật/xoay khóa; có hợp nhất
  xung đột và lịch sử khôi phục; nhập được vault Cloudflare cũ; có smoke test
  Firebase Emulator (Auth + Firestore).
- Chống phát lại và sửa revision/metadata khi đồng bộ: engine đối chiếu
  `revision`/`updatedAt`/`deletedAt` Firestore với bản đã biết trước khi giải
  mã/áp dụng, từ chối bản cũ sau bản mới, revision nhảy bậc, `updatedAt`/
  `deletedAt` lùi hoặc tombstone bị hồi sinh và bản ghi giải mã sai toàn vẹn;
  bản ghi bị từ chối được ghi lý do trong chẩn đoán/đồng bộ (không có khóa/
  plaintext), dữ liệu local và lịch sử vẫn giữ để khôi phục, lần đồng bộ sau tự
  đẩy bản local để sửa; Security Rules bổ sung `updatedAt` không giảm,
  `deletedAt <= updatedAt` và `deletedAt` không lùi khi vẫn bị xóa.
- Quản lý thiết bị & khóa khôi phục: màn hình tài khoản hiển thị tài khoản
  Google, trạng thái/thời điểm đồng bộ, danh sách thiết bị (tên, public key,
  thời điểm, đã thu hồi), khóa khôi phục hiển thị một lần có xác nhận đã lưu,
  thêm thiết bị mới bằng khóa khôi phục hoặc mã liên kết một lần (CSPRNG, hạn
  10 phút, tối đa 5 lượt thử, thiết bị cũ ký challenge Ed25519), thu hồi thiết
  bị (tự động xoay khóa vault), sao lưu/phục hồi, đăng xuất, xóa tài khoản cùng
  dữ liệu Firestore theo UID.
- Xóa tài khoản có xác thực lại: trước khi xóa dữ liệu Firestore theo UID và
  tài khoản Auth, ứng dụng yêu cầu xác thực lại bằng Google; nếu hủy xác thực
  lại, xác thực lại thất bại/cần đăng nhập gần đây, phiên đăng xuất giữa chừng
  hoặc mất mạng thì giữ nguyên dữ liệu Firestore và dữ liệu đồng bộ local, hiển
  thị trạng thái “Cần xác thực lại để xóa tài khoản”/“Chờ Internet” và cho thử
  lại; khi thành công xóa Firestore theo UID, xóa Auth và dữ liệu đồng bộ local
  nhưng giữ dữ liệu ứng dụng trên máy; chưa cấu hình Firebase hoặc chưa đăng
  nhập báo lỗi rõ.
- Mã liên kết an toàn hơn: mã mới 12 ký tự base32 (56 bit) từ CSPRNG, hiển thị
  rõ thời hạn và số phút còn lại, mã cũ 8 ký tự còn hạn vẫn dùng được; kiểm tra
  mã/hạn/lượt thử và tiêu mã trong giao dịch nguyên tử nên hai yêu cầu đồng thời
  không cùng nhận mã hoặc vượt số lượt thử, mã hết hạn/đã dùng không dùng lại
  được; chữ ký xác nhận v2 ràng buộc approverDeviceId, joinerDeviceId, public
  key, challenge, revision link, băm envelope và nonce xác nhận một lần nên phát
  lại nonce/chữ ký/revision cũ bị từ chối; Security Rules buộc `revision` link
  tăng đúng 1, xác nhận lần đầu cần `approvalNonce` và nonce đã đặt không đổi.
- Xoay khóa vault: sinh khóa vault 256-bit mới, mã hóa lại toàn bộ bản ghi
  (kể cả bài văn khấn riêng) bằng AAD v2 (kể cả bản ghi đã xoay khóa trước đó
  còn AAD v1), bọc lại envelope cho thiết bị còn hoạt động,
  tăng `keyEnvelopeVersion`, lưu lịch sử `source: 'rotation'` để khôi phục và
  tự hoàn tất khi mất mạng/đóng app; thu hồi thiết bị tự động xoay khóa vault
  nên thiết bị bị thu hồi chỉ còn khóa cũ, không giải mã được dữ liệu mới,
  không đồng bộ được và không ghi đè được khóa/envelope; thiết bị mới liên kết
  bằng mã liên kết hoặc khôi phục bằng khóa khôi phục (tạo sau khi xoay) nhận
  khóa mới.
- Nhật ký hoạt động đồng bộ: màn hình trong Cài đặt → Đồng bộ Firebase hiển
  thị thời điểm đồng bộ gần nhất, trạng thái, số bản ghi chờ/xung đột, số vault,
  thiết bị hiện tại, App Check bật/debug, lỗi gần đây đã phân loại và lịch sử
  các lần đồng bộ gần đây; có làm mới, sao chép chẩn đoán không chứa token,
  khóa hay plaintext, và trạng thái tải/lỗi/rỗng.
- Nhiều vault cho một tài khoản: danh sách vault (tên, số thiết bị, thời điểm
  cập nhật, dấu vault hiện tại), tạo vault mới với khóa riêng, chọn vault kể cả
  khi offline, đổi tên và xóa vault khỏi Firestore sau khi xác nhận đã có khóa
  khôi phục/mã liên kết; giữ mặc định một vault cho người dùng hiện tại và
  không chặn ứng dụng offline.
- Đồng bộ tăng dần: sau lần đọc đầy đủ đầu tiên, chỉ đọc các bản ghi có
  `updatedAt` từ mốc đồng bộ trở đi và đẩy sửa local bằng revision đã biết; vẫn
  hợp nhất xung đột, nhận tombstone và tự đọc đầy đủ định kỳ sau 10 lần hoặc
  24 giờ; offline giữ nguyên dữ liệu local và mốc cũ, không đổi schema bản ghi
  công khai hay Security Rules.
- Mốc đồng bộ không phụ thuộc đồng hồ thiết bị: mốc lưu thêm bản đồ revision
  của từng bản ghi lấy từ Firestore, phát hiện lệch đồng hồ giữa các thiết bị
  qua `syncMetadata` (dung sai 5 phút), mốc tương lai hoặc bản ghi có `updatedAt`
  vượt giờ máy để đọc đầy đủ thay vì tin mốc `updatedAt`; bản ghi sửa đúng bằng
  mốc vẫn được đọc tăng dần, tắt mạng rồi bật lại không mất mốc, không bỏ sót
  cập nhật và không hồi sinh tombstone; vẫn đọc đầy đủ định kỳ sau 10 lần hoặc
  24 giờ, xử lý xung đột như cũ; không đổi schema công khai hay Security Rules
  (không thêm index); chi phí đọc tăng dần gồm bản ghi đổi/tombstone và một
  lượt đọc metadata mỗi thiết bị, còn đọc đầy đủ đọc toàn bộ bản ghi của vault
  khi chưa có mốc, lệch đồng hồ, thiếu bản đồ revision hoặc đến kỳ.
- Đối chiếu độc lập lịch âm 1800–2199: thêm bộ test so toàn bộ Tết, tháng nhuận,
  ngày đầu/số ngày mọi tháng, round-trip/liên tục từng ngày, Can Chi
  ngày/tháng/năm, tiết khí 400 năm, biên 1800/2199 và mốc chuyển múi giờ
  1967–1968 với bảng tính sẵn Hồ Ngọc Đức (`amlich-hnd.js`) và đối chiếu chéo
  agereckoner 1901–2099; sửa 3 lỗi gốc: tháng nhuận sát tháng 11 bị gán nhầm
  năm (2034/2129 → 2033/2128), `solarToLunar` trả ngày 0 ở 22/3/1947,
  22/2/1955, 9/4/2062, và tháng 12/1967 tính sai múi giờ ngày kết thúc; golden
  test 1800–2199 không còn khác biệt tháng nhuận nội bộ. Còn ghi nhận đúng sai
  lệch so với bảng công bố: 5 năm tháng nhuận lịch sử 1800–1811, 38 mốc ngày đầu
  tháng trước 1968 (UTC+8/UTC+7/lịch sử), 35 mốc sau 1968 lệch 1 ngày (thuật
  toán rút gọn) — danh sách đầy đủ và nguồn ở `docs/calendar/CALENDAR_VERIFICATION.md`.
  `lunarToSolar`/`daysInLunarMonth` cũng chấp nhận tên năm dương kế tiếp
  `LunarDate(1/11 nhuận, year: 2034/2129)` và quy về tháng nhuận 11 của năm âm
  2033/2128, khớp `solarToLunar`; đã thêm golden test tháng 11 nhuận 2033/2034
  và 2128/2129.
- Tự đồng bộ sau thay đổi local: lưu/sửa/xóa sự kiện, ghi chú, nhắc, bài văn
  khấn riêng, yêu thích, lịch sử hoặc cài đặt phát tín hiệu trong bộ nhớ và được
  gộp bằng debounce 1,5 giây trước khi đồng bộ; mở ứng dụng/trở lại foreground
  đồng bộ ngay; lỗi mạng/timeout/token hết hạn/lỗi tạm thời được thử lại tối đa
  5 lần (15s → 30s → 60s → 120s → 300s); chưa đăng nhập/chưa cấu hình không
  báo lỗi và dữ liệu local vẫn dùng đủ; không chạy đồng bộ trùng khi đang đồng
  bộ mà hẹn một lượt sau.
- Tổng quan hôm nay: màn hình mở từ nút trên thanh ứng dụng của tab Lịch, hiển
  thị ngày âm dương, Can Chi, tiết khí, Trực, giờ hoàng đạo đang diễn ra hoặc
  gần nhất, hướng Tài/Hỷ Thần, sự kiện sắp tới kèm thời gian tương đối, ghi chú
  gần đây, bài văn khấn gợi ý theo ngày âm và thời tiết hiện tại (nếu đã bật);
  có trạng thái rỗng cho sự kiện/ghi chú, nút làm mới, nút về Lịch và giao diện
  xanh ngọc – trắng ngà – champagne, sáng/tối, tiếng Việt.
- Bộ lọc sự kiện trong tab Lịch: lọc theo loại (giỗ, sinh nhật, kỷ niệm, việc
  cần làm — gồm cả sự kiện khác/âm lịch/dương lịch), theo nguồn (lịch âm, lịch
  dương, cá nhân) và theo nhóm (gia đình, sinh nhật, giỗ/tưởng niệm, lễ/Tết,
  công việc, học tập, sức khỏe, khác); áp dụng cho chấm sự kiện ở tháng/tuần,
  số sự kiện trong ngày đang chọn, danh sách sự kiện trong ngày và sự kiện sắp
  tới; hiển thị số lượng khớp bộ lọc trong phạm vi đang xem, nút xóa lọc và
  giữ nguyên lựa chọn khi chuyển tháng; lựa chọn lọc chỉ lưu trên thiết bị
  (khóa SharedPreferences riêng), không nằm trong bản ghi cài đặt đồng bộ E2EE.
- Nhãn trợ năng và cỡ chữ lớn: thẻ chạm và nút chỉ có biểu tượng có nhãn
  semantics/tooltip tiếng Việt, thẻ chạm có vùng chạm tối thiểu 48dp, tiêu đề
  AppBar/bảng chọn/lưới Tiện ích/ô lịch/tháng/năm tự co giãn hoặc cuộn ngang để
  không tràn hay chồng chữ ở cỡ chữ 2.0 trên màn hình 320dp; có 12 test widget
  trợ năng mới (kể cả độ tương phản sáng/tối).
- Ghim và nhãn màu cho ghi chú: ghim ghi chú lên đầu danh sách Sổ tay, dán
  nhãn màu (Quan trọng, Gia đình, Công việc, Khác), lọc theo nhãn kèm từ khóa
  và trạng thái rỗng khi lọc hết; lựa chọn ghim/nhãn lưu local cùng ghi chú
  (schema v5, migration giữ dữ liệu cũ), không đổi nội dung văn bản và không
  thêm phụ thuộc; có widget test cho thao tác ghim, chọn nhãn, lọc và chế độ
  tối.
- Xuất và nhập lịch .ics: xuất sự kiện, giỗ, sinh nhật và nhắc việc hiện có
  thành tệp iCalendar (VEVENT có UID, DTSTART/DTEND, RRULE lặp năm/năm nhuận,
  VALARM nếu có nhắc; thuộc tính mở rộng giữ lịch âm/chính sách nhuận) và nhập
  từ .ics tạo sự kiện mới, bỏ qua trùng theo UID hoặc tiêu đề + ngày, báo số đã
  thêm/bỏ qua/lỗi, không ghi đè dữ liệu khi tệp lỗi; hoạt động offline, không
  thêm phụ thuộc, thao tác trong Cài đặt → Dữ liệu & quyền riêng tư → Sao lưu &
  khôi phục.
- Đếm ngược tới ngày quan trọng: thẻ đếm ngược trong Tổng quan hôm nay và tab
  Sự kiện hiển thị tên sự kiện, ngày sắp tới và số ngày còn lại (gồm hôm nay),
  sắp theo thời gian gần nhất và bỏ qua sự kiện đã qua; dữ liệu lấy từ
  `eventsProvider` và quy tắc lặp `EventRecurrence` hiện có, không sửa dữ liệu
  hay đồng bộ, không thêm phụ thuộc; có trạng thái rỗng khi không có sự kiện
  sắp tới, sáng/tối, tiếng Việt; 8 test mới (4 test đơn vị tính đếm ngược/ngày
  hôm nay và 4 widget test thẻ đếm ngược, gồm trạng thái rỗng, chế độ tối và
  hiển thị trong hai màn hình).
- Widget màn hình chính: thêm Widget Data Provider, Widget Configuration, Widget
  Update Manager, bốn bố cục 1×1/2×2/2×4/4×4, Android AppWidget (RemoteViews,
  resize, nhiều instance, alarm không hao pin liên tục, deep link), iOS WidgetKit
  + SwiftUI qua App Group (Small/Medium/Large), cầu nối Flutter-native, Preview
  Studio và trang quản lý trong Cài đặt; dữ liệu lấy từ Calendar Engine, sự kiện
  SQLite, ngày lễ và lịch pháp hiện có, không tạo dữ liệu lịch mới, không thêm
  phụ thuộc, hoạt động offline; tài liệu `docs/widget/WIDGET_SYSTEM.md` và test
  `test/widget_data_test.dart`; workflow `widget-verification.yml` kiểm tra mã
  nguồn và build artifact Android/iOS.
- Kiểm thử phát hành và APK thử nghiệm: thêm workflow
  `release-verification.yml` chạy analyze/format, 216 unit/widget tests,
  integration test trên Android emulator API 34, 6 calendar golden tests, 58
  E2EE tests, 4 test backup mã hóa trên DB trống (gồm test khôi phục trên DB
  trống như thiết bị mới), 13 backend tests, Firebase Emulator + 29 Security
  Rules tests, source/dependency audit, build APK/AAB và iOS không mã hóa ký
  (iOS dùng Flutter 3.38.10 cho UIScene API, `intl` 0.19–0.20 và deployment
  target iOS 15.0 cho `cloud_firestore`); báo cáo chi tiết ở
  `docs/release/RELEASE_REPORT.md`.
- Cấu hình Firebase thật & CI secrets: mẫu `firebase_config.example.json` (gồm
  `GOOGLE_IOS_REVERSED_CLIENT_ID`, ghi chú gói Spark/không billing), mẫu
  `docs/setup/examples/google-services.json.example` và
  `docs/setup/examples/GoogleService-Info.plist.example`, hướng dẫn đầy đủ
  `docs/setup/FIREBASE_SETUP.md` (Android package
  `vn.lichviet.vietnamese_calendar_premium`, iOS bundle
  `vn.lichviet.vietnameseCalendarPremium`, SHA-1/SHA-256 `keytool`/Gradle,
  OAuth client Android/Web/iOS, App Check/Enforcement); `tool/prepare_platforms.py`
  giữ cố định package/bundle ID và thêm `GIDClientID`/URL scheme từ
  env/`Info.plist`/`GoogleService-Info.plist`/`firebase_config.json` (tự suy ra
  `REVERSED_CLIENT_ID`); `tool/bootstrap_platforms.sh` chép
  `google-services.json`/`GoogleService-Info.plist` tùy chọn vào `android/ios`;
  `tool/configure_firebase_ci.sh` + `android-build.yml`/`ios-build.yml`/`release.yml`
  nhận secrets `FIREBASE_CONFIG_JSON`/`GOOGLE_SERVICES_JSON`/`GOOGLE_SERVICE_INFO_PLIST`
  mà không in nội dung và thêm `--dart-define-from-file=firebase_config.json`
  khi tệp tồn tại; thiếu cấu hình app vẫn chạy offline “Chưa cấu hình Firebase”;
  `pubspec.lock` được giữ và commit (`21daf39`). Cloudflare Worker/D1 chỉ là mã
  cũ để nhập vault Cloudflare cũ, không bắt buộc; chỉ dùng Firebase Spark,
  không billing.
- Bảo vệ Firestore: `firestore.rules` mặc định từ chối, chỉ chủ UID đã xác thực
  được đọc/ghi dưới `users/{uid}`, kiểm tra kiểu/kích thước/trường bắt buộc,
  trường quản trị bất biến, revision bản ghi tăng đúng 1, vòng đời mã liên kết
  (link `revision` tăng đúng 1, xác nhận lần đầu cần `approvalNonce`, nonce đã
  đặt không đổi);
  thiết bị bị thu hồi không tự đặt lại `revokedAt: null` hay sửa envelope/khóa
  của chính nó (chỉ bỏ thu hồi được khi có envelope mới và thiết bị đang hoạt
  động khác ghi `restoredAt`/`restoredByDeviceId`); bộ test Security Rules chạy
  bằng Firebase Emulator Suite trong CI; Firebase App Check trên client (Play
  Integrity/DeviceCheck, debug provider cho thử nghiệm, lỗi App Check không làm
  hỏng chế độ offline); Security Audit kiểm tra secret, phụ thuộc, giấy
  phép/nguồn dữ liệu và kiểm tra định dạng Dart bắt buộc.
- Material 3, sáng/tối, bảng màu xanh ngọc – trắng ngà – champagne.

## Giới hạn

- Sao tốt/xấu chi tiết, Nhị Thập Bát Tú và thuật toán giờ xuất hành sáu trạng
  thái Lý Thuần Phong chưa có bộ dữ liệu/công thức kiểm chứng; giờ xuất hành
  hiện chỉ hiển thị tên, ý nghĩa và nguồn tham khảo, chưa gán cho giờ cụ thể.
  Đã kiểm chứng cấu trúc: mọi bản ghi Trực/Tú/sao/thần ngày/xuất hành có nguồn,
  phương pháp tính và trạng thái; các nguồn truyền thống để `unverified` (chưa
  đối chiếu bản in), nguồn Wikipedia cho 28 Tú là `reference`; đã thêm công thức
  `truc_by_tiet_khi`; chưa xác định tác giả/năm/trang/URL bản in, mốc khởi đầu
  28 Tú hay thuật toán Lý Thuần Phong.
- Backend Cloudflare là mã cũ chỉ để nhập vault Cloudflare cũ (không bắt buộc
  với người dùng mới); nếu triển khai thì cần tài khoản Cloudflare và cấu hình
  D1 `database_id`. Đồng bộ chính thức dùng Firebase Spark miễn phí, không bật
  billing.
- Firebase cần project riêng, OAuth client Android/iOS, SHA-1/SHA-256,
  `firebase_config.json`, `google-services.json`/`GoogleService-Info.plist` (tùy
  chọn) và repository secrets CI cho bản phát hành — mẫu và hướng dẫn đã có
  trong `firebase_config.example.json`, `docs/setup/examples/` và
  `docs/setup/FIREBASE_SETUP.md`; đã kiểm tra đường chưa/có cấu hình, chép tệp,
  `GIDClientID`/URL scheme, package/bundle ID và sinh `pubspec.lock` trên CI,
  nhưng chưa chạy với Firebase project thật, chưa deploy Firestore thật, chưa
  kiểm thử hộp thoại Google đăng nhập thật và chưa chạy đồng bộ trên hai thiết
  bị Android/iOS thật.
- Đã có Firestore Security Rules/App Check trên client; chưa deploy Rules, chưa
  bật Enforcement App Check trên Firebase Console và chưa kiểm thử thật trên
  thiết bị. Rules không xác minh chữ ký Ed25519 phía máy chủ và không cho thiết
  bị bị thu hồi tự đặt lại `revokedAt: null` hay sửa envelope/khóa của chính
  nó (bỏ thu hồi cần envelope mới và thiết bị đang hoạt động khác ghi
  `restoredAt`/`restoredByDeviceId`), nhưng client cùng UID vẫn có thể tự ghi
  các trường đánh dấu khi biết `deviceId` của thiết bị đang hoạt động và ứng
  dụng hiện chưa ghi `restoredAt`/`restoredByDeviceId` khi xác minh lại; thiết
  bị bị thu hồi vẫn đọc/xóa được tài liệu của chính UID cho tới khi token
  Firebase Auth bị thu hồi. Phục hồi bằng khóa khôi phục, thu hồi thiết bị (tự động xoay khóa
  vault), mã liên kết, xoay khóa vault và xóa tài khoản mới có test đơn vị với
  Firestore giả/Firebase Emulator, chưa chạy trên thiết bị thật. Màn hình nhật
  ký đồng bộ/chẩn đoán mới có test đơn vị dữ liệu, chưa có widget test UI hay
  kiểm thử trên thiết bị thật. Xoay khóa vault/thu hồi thiết bị không bọc lại
  `recoveryKeyEnvelope` (không có plaintext khóa khôi phục) nên cần tạo/đổi khóa
  khôi phục mới sau khi xoay/thu hồi (khóa khôi phục cũ chỉ mở được khóa vault
  trước đó); thiết bị bị thu hồi chỉ còn khóa cũ, không giải mã được bản ghi
  mới và bị chặn đồng bộ bởi `revokedAt` (không ghi đè được khóa/envelope);
  chưa có khóa phân tán nên hai thiết bị xoay khóa cùng lúc có thể gặp lỗi mã
  hóa tạm thời. Nhiều vault mới có test đơn vị/
  migration và test Security Rules trên emulator, chưa có widget test UI hay
  kiểm thử trên thiết bị thật; tạo/đổi tên/xóa vault cần mạng; dữ liệu ứng dụng
  trên máy dùng chung giữa các vault; vault chưa có khóa trên thiết bị cần khóa
  khôi phục/mã liên kết để mở; danh sách offline chỉ gồm vault đã biết. Đồng
  bộ tăng dần mới có test đơn vị với Firestore giả và test truy vấn trên
  emulator, chưa đo chi phí/độ trễ hay kiểm thử trên thiết bị thật; mốc đồng bộ
  không phụ thuộc đồng hồ dùng dung sai 5 phút và phát hiện lệch qua
  `syncMetadata` do thiết bị ghi, lệch nhỏ hơn 5 phút không kích hoạt đọc đầy
  đủ, metadata thiết bị khác cũ/lệch xa có thể gây đọc đầy đủ thường xuyên (tốn
  đọc hơn); bản ghi có `updatedAt` vượt giờ máy hoặc mốc tương lai cũng đọc đầy
  đủ; kiểm tra chống phát lại và Rules `updatedAt` vẫn dựa trên đồng hồ thiết
  bị ghi nên sửa cùng bản ghi từ thiết bị đồng hồ nhanh có thể bị từ chối.
  Màn hình Tổng quan hôm nay mới có test đơn vị dữ liệu và widget test trạng
  thái cơ bản, chưa kiểm thử trên thiết bị thật; bài văn khấn gợi ý, giờ hoàng
  đạo/hướng chỉ mang tính tham khảo. Bộ lọc sự kiện trong tab Lịch mới có test
  đơn vị và widget test trên Linux, chưa kiểm thử trên thiết bị thật; lựa chọn
  lọc lưu cục bộ theo thiết bị nên không tự chuyển sang thiết bị khác và không
  ảnh hưởng dữ liệu đồng bộ E2EE. Nhắc lịch theo múi giờ mới có test đơn vị,
  scheduler với SQLite thật và widget test trên Linux, chưa kiểm thử giao thông
  báo thật trên thiết bị; nếu đổi múi giờ khi ứng dụng đóng hẳn, nhắc theo giờ
  thiết bị chỉ được tính lại ở lần mở ứng dụng kế tiếp; lựa chọn múi giờ lưu
  cục bộ theo thiết bị. Bộ lọc và sắp xếp sự kiện trong tab Sự kiện mới có test
  đơn vị và widget test trên Linux, chưa kiểm thử trên thiết bị thật; lựa chọn
  lọc/sắp xếp lưu cục bộ theo thiết bị. Tìm ngày tốt theo việc mới có test đơn
  vị và widget test trên Linux, chưa kiểm thử trên thiết bị thật; kết quả chỉ
  mang tính tham khảo theo dữ liệu lịch pháp chưa đối chiếu bản in. Xem lịch âm
  cả năm mới có test đơn vị và widget test trên Linux, chưa kiểm thử trên thiết
  bị thật; ngày đặc biệt dùng danh sách ngày lễ hiện có chưa đối chiếu bản in;
  tháng nhuận sát tháng 11 đã được sửa gốc (2033/2128 có tháng 11 nhuận,
  2034/2129 không có) và đối chiếu độc lập 1800–2199 đã chạy trong CI, nhưng
  còn sai lệch ghi lại so với bảng công bố (5 năm tháng nhuận lịch sử 1800–1811,
  38 mốc trước 1968 do UTC+8/lịch sử, 35 mốc sau 1968 lệch 1 ngày do thuật toán
  rút gọn) và chưa đối chiếu từng trang lịch in chính thức. Sự kiện trong năm mới có test
  đơn vị và widget test trên Linux, chưa kiểm thử trên thiết bị thật; sự kiện
  được tính lại từ dữ liệu trên thiết bị theo quy tắc lặp lại hiện có, không
  sửa dữ liệu hay đồng bộ.
- Bản ghi cũ dùng AAD v1: `revision`, `cryptoVersion` chưa nằm trong AAD
  (riêng `deletedAt` vẫn được đối chiếu với plaintext); bản ghi được cập nhật
  hoặc xoay khóa (kể cả xoay khóa dở dang với bản ghi đã xoay bằng AAD v1) sẽ
  chuyển sang AAD v2. Bản sao lưu cục bộ là plaintext không chứa bản mã
  Firestore; sau khi khôi phục hoặc nhập vault Cloudflare cũ, lần đồng bộ kế
  tiếp mã hóa bản ghi bằng AAD v2.
- Chống phát lại phía client: kiểm tra dựa trên bản `base` local và `updatedAt`
  của bản ghi; đọc tăng dần chỉ thấy bản ghi có `updatedAt` từ mốc trở đi nên
  bản phát lại cũ hơn mốc chỉ bị phát hiện ở lần đọc đầy đủ định kỳ (10 lần
  hoặc 24 giờ). Không có lịch sử revision do máy chủ ký nên không phân biệt
  được ảnh chụp cũ có revision lớn hơn; người có quyền ghi Firestore (chủ
  project) vẫn có thể sửa dữ liệu ngoài luồng rule. Các test chống phát lại
  mới chạy với Firestore giả trong test Flutter và test Security Rules trên
  Firebase Emulator, chưa chạy với Firebase project hay thiết bị thật.
- Chống phát lại mã liên kết phía client: chữ ký v2 ràng buộc deviceId/envelope/
  revision và nonce một lần; danh sách nonce đã dùng lưu local theo vault (tối
  đa 20) nên thiết bị mới cài lại không còn danh sách cũ; liên kết đã xác nhận
  từ phiên bản trước (không có `approvalNonce`) vẫn xác minh bằng chữ ký v1;
  rules chỉ kiểm tra kiểu/revision/nonce chứ không xác minh chữ ký Ed25519 hay
  giữ lịch sử nonce trên máy chủ. Các test giao dịch đồng thời mới chạy với
  Firestore giả trong test Flutter và kiểm tra rules trên emulator, chưa chạy
  với Firebase project hay thiết bị thật.
- Xóa tài khoản cần xác thực lại: luồng xóa yêu cầu xác thực lại bằng Google
  trước và giữ nguyên dữ liệu Firestore/local khi hủy xác thực lại, cần đăng
  nhập gần đây, đăng xuất giữa chừng hoặc mất mạng. Các test mới chạy với cổng
  xác thực giả và Firestore giả, chưa chạy hộp thoại Google thật hay trên thiết
  bị thật; nếu `User.delete()` vẫn báo cần đăng nhập gần đây sau khi dữ liệu
  Firestore đã bị xóa thì dữ liệu trên máy vẫn giữ để thử lại (cần xóa tài khoản
  Auth ở lần sau).
- Tự đồng bộ sau thay đổi local: không có plugin lắng nghe trạng thái mạng nên
  khi mạng có lại được xử lý bằng thử lại có backoff/foreground/thay đổi local;
  backoff dừng sau 5 lần thử cho tới khi có thay đổi local/mở lại ứng dụng/đồng
  bộ tay; tín hiệu thay đổi local chỉ ở bộ nhớ; backup/nhập vault Cloudflare,
  xác nhận thiết bị mới và tự khôi phục cài đặt từ xa không phát tín hiệu; mới
  kiểm thử đơn vị + widget test với Sync Engine/Firestore giả, chưa kiểm thử app
  lifecycle/mạng/token thật trên thiết bị.
- Nhãn trợ năng/cỡ chữ lớn mới được kiểm thử bằng widget test tự động với
  `TextScaler.linear(2.0)` trên màn hình 320dp; chưa kiểm thử thủ công trên
  thiết bị thật hay trình đọc màn hình thật (TalkBack/VoiceOver). Không đổi
  chức năng/hành vi và không thêm phụ thuộc.
- Ghim/nhãn ghi chú dùng bốn nhãn có sẵn (Quan trọng, Gia đình, Công việc,
  Khác), chưa có nhãn tùy chỉnh; trường ghim/nhãn đi cùng bản ghi ghi chú hiện
  có nên không đổi schema/AAD đồng bộ E2EE.
- Xuất/nhập .ics dùng dán/sao chép qua clipboard (chưa có trình chọn tệp hệ
  thống), chỉ hỗ trợ RRULE lặp năm (chưa lặp tuần/tháng), chưa chuyển múi giờ
  TZID phức tạp; sự kiện nhập được lưu local như mọi sự kiện khác và có thể
  được Sync Engine đồng bộ nếu người dùng đã bật đồng bộ.
- Bản APK/AAB và iOS build từ đợt kiểm thử phát hành là bản thử nghiệm: Android
  dùng debug signing (chưa có keystore phát hành), iOS không mã hóa ký (chưa có
  certificate/provisioning), chưa chạy với Firebase project thật hay đồng bộ hai
  thiết bị thật; integration test mới chạy trên Android emulator API 34, chưa
  chạy trên thiết bị thật/iOS. iOS build dùng Flutter 3.38.10 trong khi
  CI/Android dùng Flutter 3.29.3 (do `firebase_auth` cần UIScene API); cần thống
  nhất Flutter hoặc pin Firebase trước phát hành chính thức. Xem
  `docs/release/RELEASE_REPORT.md` cho P0/P1, tính năng chưa xong, chi phí và
  hướng dẫn cài đặt/cấu hình.
- Chữ ký Ed25519 được lưu nhưng Worker hiện xác thực bằng bearer token.
- iOS build trong CI là bản không mã hóa ký (chưa có certificate/provisioning).
- Integration test cần thiết bị/emulator; CI chạy unit/widget tests trên Linux.
- Chưa có người hiệu đính văn hóa/ngôn ngữ và đối chiếu nguồn in cho toàn bộ
  văn khấn; đã kiểm chứng cấu trúc/trạng thái/trùng lặp cho 100 bài (3 dị bản
  giữ riêng, không trùng ID/tiêu đề/nội dung) nhưng nguồn lichngaytot.com do
  người dùng cung cấp là trang tổng hợp chưa đối chiếu từng bài, chưa xác minh
  quyền sử dụng hay thư mục sách/tác giả/năm/trang; nhóm Thanh Minh/Đoan Ngọ
  chưa có bài; chưa kiểm thử đồng bộ bài văn khấn riêng trên thiết bị thật
  (mới có test đơn vị và test Security Rules trên emulator).
