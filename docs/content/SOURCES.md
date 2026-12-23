# Nguồn tham khảo của thư viện văn khấn

Tài liệu này ghi lại những nguồn đã dùng, kết quả kiểm chứng và những nguồn
còn cần nghiên cứu cho 100 bài văn khấn trong ứng dụng. Nguyên tắc: **không
bịa nguồn**; nguồn chưa được đối chiếu thì ghi rõ là “chưa đối chiếu” và
không tự nâng trạng thái lên “đã xác minh”.

## Hiện trạng dữ liệu

- 100 bài trong `assets/data/prayers.json`, `assets/data/prayers_extra_1.json`
  và `assets/data/prayers_extra_2.json` được lưu ở định dạng cũ 9 trường
  (`id`, `title`, `category`, `region`, `occasion`, `content`, `source`,
  `license`, `version`).
- Khi tải, `PrayerLibrary.load()` chuyển từng bài sang cấu trúc mới bằng
  `PrayerArticle.fromLegacyJson` mà không sửa nội dung gốc trong asset.
- `sourceReferences` của mỗi bài có cấu trúc `{title, note, author?, year?,
  page?, url?}`: tiêu đề sách/nguồn, ghi chú đã đối chiếu hay chưa, tác giả,
  năm, trang và URL nếu có. Các trường `author`, `year`, `page` được để trống
  cho cả 100 bài vì chưa xác minh được thư mục/ấn phẩm in cụ thể; **không tự
  điền** tên sách, tác giả, năm hay trang.
- `source` cũ của tất cả các bài là: “Văn khấn cổ truyền Việt Nam – biên tập
  theo lưu truyền dân gian”. Đây là ghi chú biên tập, không phải một ấn phẩm
  cụ thể đã được dẫn; ghi chú này được giữ nguyên trong
  `sourceReferences` với tiêu đề “Ghi chú nguồn của bộ dữ liệu cũ”.
- `region` cũ của tất cả các bài là “Việt Nam”, được chuyển thành `tradition`.
- `intro`, `offeringGuide`, `explanation` của các bài cũ do ứng dụng biên soạn
  an toàn từ danh mục và dịp của bài, không phải trích từ sách; chúng nói rõ
  nội dung chỉ mang tính tham khảo, không bắt buộc.

## Kết quả kiểm chứng 100 bài

- **ID**: 100/100 duy nhất; không có ID trùng. `PrayerLibrary.load()` báo lỗi
  `FormatException` nếu ID trùng.
- **Tiêu đề**: 100/100 duy nhất sau khi chuẩn hóa chữ thường và khoảng trắng;
  không có tiêu đề trùng. `PrayerLibrary.load()` báo lỗi nếu tiêu đề trùng sau
  chuẩn hóa.
- **Nội dung**: không có bài nào trùng hoàn toàn `prayerText` với bài khác.
- **Trạng thái biên tập**: cả 100 bài ở `editorialStatus = needsVerification`
  (“Chưa xác minh”) — bản biên soạn theo lưu truyền dân gian, chưa đối chiếu
  bản in hoặc nguồn học thuật cụ thể.
- **Mức kiểm chứng nguồn** (`sourceStatus` suy ra từ `editorialStatus`): cả 100
  bài ở `unverified` (“Chưa xác minh”).
- **Trạng thái quyền**: cả 100 bài ở `licenseStatus = unverified`
  (“Chưa xác minh quyền sử dụng”) — nội dung truyền thống biên tập mới, dùng
  cá nhân, phi thương mại, có thể có dị bản vùng miền, chưa xác minh quyền
  đối với ấn phẩm in cụ thể.
- **Bài trùng lặp/dị bản**: `findPrayerLibraryIssues()` báo cáo 3 bài dị bản
  theo tiêu đề (giữ riêng, không bị coi là trùng lặp); không có trùng ID,
  trùng tiêu đề hay trùng nội dung:
  | ID | Tiêu đề | Cùng dịp với |
  | --- | --- | --- |
  | `gia-tien-dip-gio-dong` | Văn khấn Gia tiên dịp giỗ (dị bản trang nghiêm) | `gia-tien-ngay-gio` |
  | `gia-tien-dip-tet-dong` | Văn khấn Gia tiên dịp Tết (dị bản) | `gia-tien-tet` |
  | `mung-mot-dong` | Văn khấn mùng Một (dị bản) | `mung-mot-than-linh`, `mung-mot-cau-an` |
  - Ba bài trên là dị bản theo lưu truyền, **chưa đối chiếu bản in để xác định
    bản nào là chuẩn**; không tự gộp hay xóa để tránh mất dữ liệu.
- **Không trích nguyên văn sách còn bản quyền**: hiện chưa xác minh quyền sử
  dụng với bất kỳ trang/ấn phẩm nào; vì vậy không khẳng định đã được cấp phép,
  không dùng `publicDomain` hay `permissionGranted`, và chưa có sự cho phép bằng
  văn bản của chủ quyền nào.

## Nguồn người dùng cung cấp

- <https://lichngaytot.com/van-khan-co-truyen.html> — trang người dùng chỉ
  định để tham khảo khi xây dựng thư viện văn khấn.
  - Đã mở trang để kiểm tra: trang là **trang tổng hợp/danh mục** (“Văn khấn -
    Trọn bộ Văn Khấn Cổ Truyền Việt Nam đúng chuẩn”), liệt kê các nhóm bài và
    liên kết; trang không dẫn sách/tác giả/năm/trang cho từng bài.
  - Đã ghi vào `sourceReferences` của từng bài với vai trò **nguồn tham khảo
    do người dùng cung cấp**, không khẳng định là nguồn gốc của từng bài.
  - Trạng thái: **chưa tải hoặc đối chiếu nội dung từng bài** trong quá trình
    mã nguồn hóa; chưa có xác nhận quyền từ trang này. Cần người phụ trách nội
    dung mở trang và đối chiếu trước khi ghi nguồn cụ thể.

## Nguồn truyền thống/học thuật cần nghiên cứu bổ sung

Chưa có nguồn nào dưới đây được đối chiếu với bản in trong quá trình xây
dựng ứng dụng; danh sách này là hướng nghiên cứu tiếp theo, không phải bằng
chứng đã dùng.

1. **Ngọc Hạp Thông Thư** — sách lịch pháp/tra cứu truyền thống được lưu
   truyền; cần xác định bản in, nhà xuất bản, người biên soạn và năm xuất
   bản trước khi trích dẫn.
2. **Hiệp Kỷ Biện Phương Thư** — tác phẩm lịch pháp cổ (bản Hán, có ảnh hưởng
   tới lịch pháp Việt Nam); cần bản dịch đáng tin cậy và người đối chiếu.
3. **Các tuyển tập văn khấn truyền thống theo vùng miền** — cần ghi rõ người
   sưu tầm, địa phương, thời gian sưu tầm, nhà xuất bản (nếu có) và xin phép
   nếu còn bản quyền.
4. **Văn Khấn Cổ Truyền Việt Nam** (Nguyễn Bích Hằng, NXB Văn hóa - Thông
   tin) — được nhắc tới như tài liệu tham khảo; chưa xác minh thông tin thư
   mục hoặc quyền sử dụng, cần kiểm tra trước khi trích dẫn.
5. **Tài liệu Hán Nôm về nghi lễ gia tiên, Táo Quân, Thổ Công** — cần bản số
   hóa có giấy phép của thư viện/viện nghiên cứu và người hiệu đính chữ Hán.

## Việc cần làm trước khi phát hành thương mại

- Cử người hiệu đính văn hóa/ngôn ngữ và đối chiếu từng bài với ít nhất một
  nguồn in hoặc nguồn học thuật đáng tin cậy; ghi rõ sách/tác giả/năm/trang
  vào `sourceReferences` (`author`, `year`, `page`) sau khi có bằng chứng.
- Chỉ cập nhật `sourceReferences`, `editorialStatus`, `sourceStatus` và
  `licenseStatus` cho từng bài sau khi đối chiếu; không đổi trạng thái sang
  “đã xác minh” (`verified`) khi chưa có bằng chứng.
- Trước khi thêm bài mới hoặc bản chỉnh sửa, chạy kiểm tra trùng ID/tiêu đề và
  `findPrayerLibraryIssues()` để phát hiện trùng lặp/dị bản; giữ bài dị bản
  riêng và ghi rõ cùng dịp với bài nào.
- Với bài sưu tầm hoặc có nguồn chưa rõ, ghi rõ dị bản vùng miền và người
  cung cấp; không trích nguyên văn nội dung còn bản quyền khi chưa có phép.
- Giữ tách bạch giấy phép mã nguồn MIT và giấy phép nội dung văn khấn; xem
  `docs/content/LICENSES.md`.
