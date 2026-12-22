# Chính sách biên tập văn khấn

## Mục tiêu

- Cung cấp 100 bài văn khấn truyền thống bằng tiếng Việt, dễ đọc, dễ tra cứu.
- Giữ giọng văn trang nghiêm, kính cẩn, phù hợp không gian thờ tự.
- Minh bạch nguồn, trạng thái biên tập và trạng thái quyền của từng bài.

## Nguyên tắc nội dung

1. **Không bịa nguồn.** Mọi nguồn phải là nguồn thật; nếu chưa đối chiếu thì
   ghi rõ “chưa đối chiếu”. Không dùng lời dẫn nguồn chung chung như “theo
   sách cổ” khi chưa xác định được sách.
2. **Không trích nguyên văn nội dung còn bản quyền** khi chưa xác minh quyền
   sử dụng hoặc chưa có sự cho phép.
3. **Biên tập mới từ lưu truyền dân gian**: câu chữ ngắn gọn, đủ ý cầu khấn,
   giữ lòng thành kính; không thêm chi tiết không có trong truyền thống.
4. **Ghi nhận dị bản.** Văn khấn khác nhau theo vùng miền, dòng họ và gia
   đình; bài viết chỉ là bản tham khảo, không bắt buộc. Người dùng có thể sửa
   tên, ngày tháng và lưu bài riêng.
5. **Không biến văn khấn thành chỉ dẫn bắt buộc** về sức khỏe, giao thông,
   pháp lý hay tài chính; chỉ nêu ý nghĩa truyền thống.
6. **Không cộng điểm tốt/xấu** hay tự quy một bài khấn thành “tốt nhất” khi
   chưa có nguồn; trạng thái biên tập phải phản ánh đúng mức độ đối chiếu.

## Trạng thái biên tập

| Mã | Nhãn | Khi nào dùng |
| --- | --- | --- |
| `collected` | Bản sưu tầm | Ghi lại từ một nguồn sưu tầm cụ thể; cần dẫn nguồn gốc khi đối chiếu. |
| `adapted` | Bản biên soạn | Biên soạn theo lưu truyền dân gian hoặc tài liệu tham khảo; chưa đối chiếu bản in cụ thể. |
| `needsVerification` | Cần đối chiếu thêm | Đã biên soạn theo lưu truyền dân gian nhưng cần đối chiếu thêm với bản in hoặc nhà nghiên cứu văn hóa. |
| `own` | Bản tự soạn | Người dùng tự viết trên thiết bị. |

Hiện tại cả 100 bài của thư viện đều ở `needsVerification`.

## Quy trình đưa bài vào thư viện

1. Xác định dịp, nhóm, vùng miền/truyền thống và mục đích sử dụng của bài.
2. Đối chiếu với nguồn (bản in hoặc nguồn học thuật) nếu có; ghi rõ nguồn,
   người cung cấp, năm và trang nếu trích dẫn.
3. Viết `intro`, `offeringGuide`, `explanation` ngắn gọn, nói rõ tính tham
   khảo và khả năng có dị bản vùng miền.
4. Ghi `sourceReferences` với tiêu đề, ghi chú đối chiếu và URL (nếu có).
5. Chọn `editorialStatus` và `licenseStatus` đúng mức đã kiểm chứng.
6. Thêm bài vào asset hoặc để người dùng lưu bài riêng; không ghi đè bài gốc.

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
