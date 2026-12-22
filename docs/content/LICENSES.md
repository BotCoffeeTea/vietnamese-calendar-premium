# Quyền sử dụng nội dung văn khấn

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
  công cộng khi chưa có bằng chứng.
