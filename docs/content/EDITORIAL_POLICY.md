# Chính sách biên tập văn khấn

## Mục tiêu

- Cung cấp 100 bài văn khấn truyền thống bằng tiếng Việt, dễ đọc, dễ tra cứu.
- Giữ giọng văn trang nghiêm, kính cẩn, phù hợp không gian thờ tự.
- Minh bạch nguồn, trạng thái biên tập và trạng thái quyền của từng bài.
- Nói rõ mọi bài đều là tham khảo, không bắt buộc, có thể có dị bản vùng miền
  và gia đình.

## Nguyên tắc nội dung

1. **Không bịa nguồn.** Mọi nguồn phải là nguồn thật; nếu chưa đối chiếu thì
   ghi rõ “chưa đối chiếu”. Không dùng lời dẫn nguồn chung chung như “theo
   sách cổ” khi chưa xác định được sách. Không tự điền `author`, `year`,
   `page` hay tên sách khi chưa kiểm tra được thư mục/ấn phẩm.
2. **Không trích nguyên văn nội dung còn bản quyền** khi chưa xác minh quyền
   sử dụng hoặc chưa có sự cho phép.
3. **Biên tập mới từ lưu truyền dân gian**: câu chữ ngắn gọn, đủ ý cầu khấn,
   giữ lòng thành kính; không thêm chi tiết không có trong truyền thống.
4. **Ghi nhận dị bản.** Văn khấn khác nhau theo vùng miền, dòng họ và gia
   đình; bài viết chỉ là bản tham khảo, không bắt buộc. Người dùng có thể sửa
   tên, ngày tháng và lưu bài riêng. Bài dị bản phải được giữ riêng và ghi rõ
   cùng dịp với bài nào, không tự gộp hay tự xóa.
5. **Không biến văn khấn thành chỉ dẫn bắt buộc** về sức khỏe, giao thông,
   pháp lý hay tài chính; chỉ nêu ý nghĩa truyền thống.
6. **Không cộng điểm tốt/xấu** hay tự quy một bài khấn thành “tốt nhất” khi
   chưa có nguồn; trạng thái biên tập phải phản ánh đúng mức độ đối chiếu.

## Trạng thái biên tập

| Mã | Nhãn | Khi nào dùng |
| --- | --- | --- |
| `verified` | Đã xác minh | Đã đối chiếu với ấn phẩm in hoặc nguồn học thuật cụ thể; chỉ dùng khi có bằng chứng và người đối chiếu. |
| `reference` | Tham khảo | Biên soạn theo lưu truyền dân gian hoặc tài liệu tham khảo; chưa đối chiếu bản in cụ thể. |
| `collected` | Bản sưu tầm | Ghi lại từ một nguồn sưu tầm cụ thể; cần dẫn nguồn gốc khi đối chiếu. |
| `adapted` | Bản biên soạn | Biên soạn theo lưu truyền dân gian hoặc tài liệu tham khảo; chưa đối chiếu bản in cụ thể. |
| `needsVerification` | Chưa xác minh | Đã biên soạn theo lưu truyền dân gian nhưng chưa đối chiếu bản in hoặc nguồn học thuật cụ thể (cần đối chiếu thêm). |
| `own` | Bản tự soạn | Người dùng tự viết trên thiết bị. |

## Mức kiểm chứng nguồn

`PrayerArticle.sourceStatus` suy ra từ `editorialStatus` để hiển thị cho người
dùng mà không tự sửa dữ liệu đã lưu:

| Mã | Nhãn | Suy ra từ `editorialStatus` |
| --- | --- | --- |
| `verified` | Đã xác minh | `verified` |
| `reference` | Tham khảo | `reference`, `collected`, `adapted`, `own` |
| `unverified` | Chưa xác minh | `needsVerification` |

Hiện tại cả 100 bài của thư viện đều ở `editorialStatus = needsVerification`
(“Chưa xác minh”) và `sourceStatus = unverified`; `licenseStatus` của cả 100
bài là `unverified`. Chưa có bài nào được chuyển sang `verified`.

## Trùng lặp và dị bản

- `PrayerLibrary.load()` kiểm tra **ID duy nhất** và **tiêu đề duy nhất** sau
  khi chuẩn hóa chữ thường/khoảng trắng; nếu trùng sẽ báo lỗi thay vì hiển thị
  dữ liệu trùng.
- `findPrayerLibraryIssues()` (và `PrayerLibrary.findIssues()`) báo cáo các
  trường hợp trùng ID, trùng tiêu đề, trùng nội dung và bài dị bản (tiêu đề có
  chữ “dị bản”), kèm các bài cùng danh mục + dịp để người biên tập so sánh.
- Hiện có 3 bài dị bản được ghi rõ trong tiêu đề, giữ riêng và đối chiếu cùng
  dịp với bài gốc; không phải bài trùng lặp; chưa xác định bản nào là chuẩn vì
  chưa đối chiếu bản in. Danh sách chi tiết ở `docs/content/SOURCES.md`.
- Khi thêm bài mới: không trùng ID/tiêu đề với bài đã có; nếu là dị bản thì ghi
  rõ “(dị bản)” trong tiêu đề và cùng dịp với bài gốc.

## Quy trình đưa bài vào thư viện

1. Xác định dịp, nhóm, vùng miền/truyền thống và mục đích sử dụng của bài.
2. Đối chiếu với nguồn (bản in hoặc nguồn học thuật) nếu có; ghi rõ nguồn,
   người cung cấp, sách/tác giả/năm/trang hoặc URL nếu trích dẫn. Không tự tạo
   thông tin dẫn nguồn.
3. Viết `intro`, `offeringGuide`, `explanation` ngắn gọn, nói rõ tính tham
   khảo và khả năng có dị bản vùng miền.
4. Ghi `sourceReferences` với tiêu đề, ghi chú đối chiếu, `author`, `year`,
   `page` (nếu có bằng chứng) và URL (nếu có).
5. Chọn `editorialStatus` và `licenseStatus` đúng mức đã kiểm chứng; chỉ dùng
   `verified`/`publicDomain`/`permissionGranted` khi có bằng chứng.
6. Kiểm tra trùng lặp/dị bản bằng `findPrayerLibraryIssues()` và bảo đảm ID,
   tiêu đề không trùng trước khi thêm.
7. Thêm bài vào asset hoặc để người dùng lưu bài riêng; không ghi đè bài gốc.

## Bài riêng của người dùng

- Người dùng có thể viết bài mới hoặc chỉnh sửa bản sao bài có sẵn và lưu
  riêng trên thiết bị; bài gốc trong thư viện không bị thay đổi.
- Bài riêng được lưu trong SQLite (`prayer_personal_articles`), xóa là xóa
  mềm; có thể nằm trong bản sao lưu cá nhân. Khi người dùng chọn đồng bộ
  Firebase (tùy chọn), bài riêng được mã hóa E2EE trước khi gửi lên Firestore
  và đồng bộ giữa các thiết bị; không công bố công khai.
- Bài riêng từ bài gốc giữ nguồn và trạng thái quyền của bài gốc, kèm
  `basedOnId`; bài tự soạn có trạng thái `editorialStatus = own` và
  `licenseStatus = ownContent`.
- Người dùng tự chịu trách nhiệm khi sửa nội dung bài riêng.

## Hiển thị và kiểm thử

- Màn hình chi tiết hiển thị nguồn tham khảo (tiêu đề, ghi chú, tác giả/năm/
  trang nếu có, URL), trạng thái nguồn, trạng thái biên tập, trạng thái quyền
  sử dụng của từng bài và ghi rõ mọi bài là tham khảo, không bắt buộc, có thể
  có dị bản theo vùng miền và gia đình.
- Test đơn vị kiểm tra trạng thái nguồn/biên tập/quyền của 100 bài, cấu trúc
  `sourceReferences`, ID/tiêu đề không trùng, phát hiện trùng lặp/dị bản và các
  trường hợp trùng lặp dựng sẵn.
