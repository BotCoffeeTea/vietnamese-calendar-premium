# Nguồn tham khảo của thư viện văn khấn

Tài liệu này ghi lại những nguồn đã dùng và những nguồn còn cần nghiên cứu
cho 100 bài văn khấn trong ứng dụng. Nguyên tắc: **không bịa nguồn**; nguồn
chưa được đối chiếu thì ghi rõ là “chưa đối chiếu”.

## Hiện trạng dữ liệu

- 100 bài trong `assets/data/prayers.json`, `assets/data/prayers_extra_1.json`
  và `assets/data/prayers_extra_2.json` được lưu ở định dạng cũ 9 trường
  (`id`, `title`, `category`, `region`, `occasion`, `content`, `source`,
  `license`, `version`).
- Khi tải, `PrayerLibrary.load()` chuyển từng bài sang cấu trúc mới bằng
  `PrayerArticle.fromLegacyJson` mà không sửa nội dung gốc trong asset.
- `source` cũ của tất cả các bài là: “Văn khấn cổ truyền Việt Nam – biên tập
  theo lưu truyền dân gian”. Đây là ghi chú biên tập, không phải một ấn phẩm
  cụ thể đã được dẫn; ghi chú này được giữ nguyên trong
  `sourceReferences` với tiêu đề “Ghi chú nguồn của bộ dữ liệu cũ”.
- `region` cũ của tất cả các bài là “Việt Nam”, được chuyển thành `tradition`.
- Trạng thái biên tập của cả 100 bài: `editorialStatus = needsVerification`
  (“Cần đối chiếu thêm”) — bản biên soạn theo lưu truyền dân gian, chưa đối
  chiếu bản in cụ thể.
- Trạng thái quyền của cả 100 bài: `licenseStatus = unverified`
  (“Chưa xác minh quyền sử dụng”) — nội dung truyền thống biên tập mới, dùng
  cá nhân, phi thương mại, có thể có dị bản vùng miền, chưa xác minh quyền
  đối với ấn phẩm in cụ thể.
- `intro`, `offeringGuide`, `explanation` của các bài cũ do ứng dụng biên soạn
  an toàn từ danh mục và dịp của bài, không phải trích từ sách; chúng nói rõ
  nội dung chỉ mang tính tham khảo, không bắt buộc.

## Nguồn người dùng cung cấp

- <https://lichngaytot.com/van-khan-co-truyen.html> — trang người dùng chỉ
  định để tham khảo khi xây dựng thư viện văn khấn.
  - Đã ghi vào `sourceReferences` của từng bài với vai trò **nguồn tham khảo
    do người dùng cung cấp**, không khẳng định là nguồn gốc của từng bài.
  - Trạng thái: **chưa tải hoặc đối chiếu nội dung từng bài** trong quá trình
    mã nguồn hóa; cần người phụ trách nội dung mở trang và đối chiếu trước khi
    ghi nguồn cụ thể.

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
  nguồn in hoặc nguồn học thuật đáng tin cậy.
- Cập nhật `sourceReferences`, `editorialStatus` và `licenseStatus` cho từng
  bài sau khi đối chiếu; không đổi trạng thái sang “đã xác minh” khi chưa có
  bằng chứng.
- Với bài sưu tầm hoặc có nguồn chưa rõ, ghi rõ dị bản vùng miền và người
  cung cấp; không trích nguyên văn nội dung còn bản quyền khi chưa có phép.
