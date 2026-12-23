# Quyền sử dụng nội dung văn khấn

## Hai loại giấy phép khác nhau

- **Mã nguồn và tài liệu kỹ thuật** trong repository (Dart/Flutter, script,
  test, tài liệu kỹ thuật): theo giấy phép **MIT** ở tệp `LICENSE` ở thư mục
  gốc — được sử dụng, sao chép, sửa đổi và phân phối theo điều kiện MIT.
- **Nội dung văn khấn** (100 bài trong `assets/data/prayers*.json`, gồm phần
  chữ bài khấn, giới thiệu, hướng dẫn lễ vật và giải thích): là nội dung
  truyền thống được biên tập mới theo lưu truyền dân gian, **không tự động
  thuộc phạm vi cấp phép MIT**. Trạng thái quyền hiện là `unverified` — dùng
  cá nhân, phi thương mại; chưa xác minh quyền đối với ấn phẩm in cụ thể;
  không tuyên bố đã được cấp phép thương mại hay đã thuộc phạm vi công cộng.
- Giấy phép MIT của mã nguồn không thay thế việc rà soát/xin phép đối với nội
  dung văn khấn; trạng thái `unverified` của nội dung văn khấn không làm thay
  đổi hiệu lực MIT của mã nguồn. Khi phát hành thương mại ứng dụng, cần rà
  soát/xin phép quyền nội dung riêng.

## Nội dung lịch pháp

- Dữ liệu trong `assets/data/lich_phap/` (Trực, 28 Tú, sao tốt/xấu, thần ngày,
  giờ xuất hành, hướng Tài/Hỷ Thần) là nội dung biên soạn mới từ tên gọi và quy
  tắc truyền thống, chưa đối chiếu bản in; `license` là
  `tu_bien_soan_chua_doi_chieu` và trạng thái nguồn là `unverified` (riêng nguồn
  URL Wikipedia cho 28 Tú là `reference`).
- Nội dung lịch pháp tách khỏi giấy phép MIT mã nguồn giống nội dung văn khấn;
  MIT ở tệp `LICENSE` không tự động cấp phép lại nội dung lịch pháp; xem
  `docs/calendar/LICH_PHAP.md`.

## Trạng thái hiện tại

- 100 bài văn khấn trong ứng dụng là nội dung truyền thống được **biên tập
  mới** theo lưu truyền dân gian, không chép nguyên văn từ một ấn phẩm còn
  bản quyền nào.
- `licenseStatus` của cả 100 bài là `unverified`
  (“Chưa xác minh quyền sử dụng”): nội dung truyền thống biên tập mới; dùng
  cá nhân, phi thương mại; có thể có dị bản vùng miền; **chưa xác minh quyền
  đối với ấn phẩm in cụ thể**.
- Chưa có sự cho phép bằng văn bản của chủ quyền nào cho nội dung hiện tại.
  Vì vậy chưa dùng trạng thái `permissionGranted`.
- Chưa chứng minh được nội dung thuộc phạm vi công cộng bằng nguồn cụ thể.
  Vì vậy chưa dùng trạng thái `publicDomain` cho dữ liệu mới nhập.
- Trang <https://lichngaytot.com/van-khan-co-truyen.html> do người dùng cung
  cấp chỉ được ghi là nguồn tham khảo chưa đối chiếu, không phải nguồn mà
  ứng dụng đã sao chép nguyên văn; chưa có xác nhận quyền từ trang này.
- Các trường dẫn nguồn sách/tác giả/năm/trang (`author`, `year`, `page`) hiện
  để trống vì chưa xác minh được thư mục/ấn phẩm; không tự điền nguồn giả.

## Các trạng thái quyền trong dữ liệu

| Mã | Nhãn | Ý nghĩa |
| --- | --- | --- |
| `unverified` | Chưa xác minh quyền sử dụng | Dùng cho 100 bài biên soạn mới từ lưu truyền dân gian khi chưa kiểm tra ấn phẩm in. |
| `publicDomain` | Đã xác minh công cộng | Chỉ dùng khi có bằng chứng nội dung thuộc phạm vi công cộng. |
| `permissionGranted` | Đã có sự cho phép | Chỉ dùng khi có sự cho phép của chủ quyền. |
| `ownContent` | Nội dung tự soạn | Bài riêng do người dùng tự soạn trên thiết bị. |

## Bài riêng của người dùng

- Bài do người dùng viết mới có `licenseStatus = ownContent`; người dùng tự
  chịu trách nhiệm về nội dung.
- Bản chỉnh sửa riêng từ bài có sẵn giữ nguyên `licenseStatus` và
  `sourceReferences` của bài gốc, kèm `basedOnId` để chỉ rõ nguồn gốc.
- Bài riêng lưu trên thiết bị, có thể nằm trong bản sao lưu cá nhân; khi người
  dùng chọn đồng bộ Firebase, bài riêng được mã hóa E2EE trước khi gửi lên
  Firestore, chỉ người dùng giải mã được và không được công bố công khai.

## Lưu ý pháp lý

- Trước khi phát hành thương mại, cần rà soát quyền đối với mọi nguồn in được
  dùng để đối chiếu và xin phép nếu trích dẫn nội dung còn bản quyền.
- Không tuyên bố nội dung hiện tại là đã được cấp phép hoặc đã thuộc phạm vi
  công cộng khi chưa có bằng chứng; chi tiết kiểm chứng nguồn ở
  `docs/content/SOURCES.md`, chính sách biên tập ở
  `docs/content/EDITORIAL_POLICY.md`.
