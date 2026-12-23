# Kiểm thử đồng bộ Android ↔ iOS

Trạng thái: test đơn vị đã có; đã có smoke test Firebase Emulator (Auth +
Firestore) trong CI; **chưa** kiểm thử trên thiết bị thật hay Android/iOS
emulator.

## Đã kiểm thử (test đơn vị)

`test/firebase_sync_test.dart` chạy Sync Engine thật với:

- SQLite thật (`sqflite_common_ffi`, hai thiết bị mô phỏng bằng hai database
  `:memory:`);
- Firestore giả trong bộ nhớ (cùng ngữ nghĩa `expectedRevision` như giao dịch
  Firestore);
- cổng đăng nhập Google giả, kho thiết lập giả, nguồn vault Cloudflare giả.

Các tình huống đã có bằng chứng trong CI:

1. Mã hóa/giải mã bản ghi; sai khóa, bản mã bị sửa, đổi vị trí, sai vault, sai
   phiên bản; AAD v2 phát hiện sửa vault/loại/record/schema/cryptoVersion/
   revision/deletedAt; bản ghi AAD v1 cũ vẫn đọc được.
2. Bọc/giải bọc khóa vault X25519 + HKDF + AES-GCM; sai thiết bị không giải
   được.
3. Hợp nhất khác trường; cùng trường chọn theo `(revision, deviceId)`.
4. Android tạo sự kiện/ghi chú/thiết lập → iOS nhận; iOS sửa ghi chú → Android
   nhận.
5. Yêu thích được thêm rồi xóa → tombstone lan sang thiết bị kia.
6. Mất mạng: dữ liệu local vẫn đọc được, trạng thái “Chờ Internet”, đồng bộ lại
   khi có mạng.
7. Chưa đăng nhập, hủy đăng nhập, đăng xuất, chưa cấu hình Firebase.
8. Lỗi xác thực, quyền, hạn mức, mã hóa, thiết bị bị thu hồi.
9. Xung đột cùng trường: lịch sử xung đột, quy tắc cố định, khôi phục phiên bản.
10. Gửi lại không lặp dữ liệu; tombstone được giữ lại.
11. Nhập vault Cloudflare cũ rồi đẩy lên Firestore.
12. Mã hóa XChaCha20-Poly1305; UUID/tombstone của bản ghi.
13. Nhắc việc được mã hóa, đồng bộ hai chiều và xóa lan tombstone.
14. Cấu hình Firebase Emulator (project demo, host/port).
15. Khóa khôi phục hiển thị một lần, không plaintext, khôi phục thực tế trên
    thiết bị mới rồi đồng bộ được dữ liệu.
16. Mã liên kết một lần: giới hạn lượt thử, hạn ngắn, thiết bị cũ ký challenge
    Ed25519, sửa challenge làm chữ ký sai, `deviceId` không đủ xác thực.
17. Thu hồi thiết bị: chặn đồng bộ sau offline rồi online, bọc lại envelope,
    thiết bị còn lại vẫn đồng bộ, không tự đăng ký lại khi thiếu tài liệu thiết
    bị.
18. Xóa tài khoản: yêu cầu xác thực lại bằng Google trước; chưa xác thực lại,
    xác thực lại thất bại/cần đăng nhập gần đây, đăng xuất giữa chừng hoặc mất
    mạng thì giữ nguyên dữ liệu Firestore và dữ liệu đồng bộ local, trạng thái
    “Cần xác thực lại để xóa tài khoản”/“Chờ Internet” và cho thử lại; thành
    công thì xóa Firestore theo UID và dữ liệu đồng bộ local, giữ dữ liệu ứng
    dụng trên máy; chưa cấu hình Firebase hoặc chưa đăng nhập báo lỗi rõ.
19. Bài văn khấn riêng: mã hóa và đồng bộ hai chiều giữa hai thiết bị (Firestore
    chỉ có bản mã), xóa mềm lan tombstone, hợp nhất ba chiều theo trường, xung
    đột cùng trường có lịch sử/khôi phục và giữ nguyên khi offline/chưa cấu
    hình/đăng xuất.
20. Thu hồi thiết bị và xoay khóa vault: A thu hồi B tự xoay khóa vault (khóa
    256-bit mới, mã hóa lại mọi bản ghi, envelope cho thiết bị còn hoạt động,
    tăng `keyEnvelopeVersion`, lịch sử `source: 'rotation'`), B chỉ còn khóa cũ
    không giải mã được dữ liệu mới, không đồng bộ được và không ghi đè được
    khóa/envelope; thiết bị mới liên kết bằng mã liên kết hoặc khôi phục bằng
    khóa khôi phục (tạo sau khi xoay) nhận khóa mới; mất mạng giữa chừng giữ dữ
    liệu local và tự hoàn tất khi đồng bộ lại; chữ ký Ed25519 chưa được Firestore
    Rules xác minh phía máy chủ.
21. Nhật ký hoạt động/chẩn đoán: lưu lần đồng bộ thành công và lỗi phân loại,
    chẩn đoán có thời điểm/trạng thái/bộ đếm/vault/thiết bị/App Check, báo cáo
    sao chép không chứa khóa hay nội dung, xóa khi xóa tài khoản.
22. Nhiều vault: tạo vault mới có khóa/bản ghi riêng, chọn vault (kể cả offline),
    đổi tên giữ nguyên khóa/envelope, xóa vault sau xác nhận, xóa vault hiện tại
    tự chọn vault còn lại, bản ghi sync local theo từng vault (schema v4) và
    không mất dữ liệu local khi lỗi mạng.
23. Đồng bộ tăng dần: lần đầu đọc đầy đủ rồi lưu mốc, lần sau chỉ đọc thay đổi
    theo `updatedAt`, đẩy sửa local bằng revision đã biết, nhận thay đổi/tombstone
    của thiết bị khác, vẫn phát hiện xung đột và tự đọc đầy đủ định kỳ; offline
    không cập nhật mốc và giữ dữ liệu local.
24. AAD v2 cho bản ghi: sửa từng trường metadata bị phát hiện, bản ghi v1 cũ vẫn
    đọc được, xung đột/khôi phục lịch sử và xoay khóa (kể cả bản ghi v1 cũ) đều
    mã hóa lại bằng AAD v2; sao lưu/nhập vault Cloudflare cũ rồi đồng bộ lại
    dùng AAD v2.
25. Chống phát lại và sửa revision/metadata: bản cũ sau bản mới bị từ chối, giữ
    dữ liệu local và khôi phục được từ lịch sử; `updatedAt`/`deletedAt` lùi,
    revision nhảy bậc và tombstone bị hồi sinh bị từ chối; sửa revision/metadata
    làm sai toàn vẹn bị từ chối; nhiều thiết bị gửi lệch thứ tự hợp nhất đúng và
    không từ chối nhầm.
26. Mã liên kết an toàn hơn: mã mới dài 12 ký tự/56 bit từ CSPRNG, hiển thị rõ
    thời hạn và số phút còn lại, mã cũ 8 ký tự còn hạn vẫn nhận; mã hết hạn
    không dùng lại được; hai yêu cầu đồng thời không cùng nhận mã hoặc cùng trừ
    vượt số lượt thử; chống phát lại challenge bằng chữ ký v2 ràng buộc
    deviceId/envelope/revision và nonce một lần (nonce đã dùng hoặc revision cũ
    bị từ chối); rules buộc link `revision` tăng đúng 1, xác nhận lần đầu cần
    `approvalNonce`, nonce/approval đã đặt không đổi và không giảm dưới 0 lượt
    thử.
27. Tự đồng bộ sau thay đổi local: repository sự kiện/ghi chú/nhắc/văn khấn
    riêng/yêu thích/lịch sử, cài đặt và bộ lập lịch nhắc phát tín hiệu khi ghi
    thành công; debounce 1,5 giây gộp các thay đổi liên tiếp thành một lần đồng
    bộ; app trở lại foreground đồng bộ ngay và hủy debounce đang chờ; tắt mạng
    giữa chừng rồi bật lại thì giữ dữ liệu local và thử lại sau backoff; token
    hết hạn thử lại tối đa 5 lần (15s → 30s → 60s → 120s → 300s) rồi đồng bộ
    lại khi có thay đổi mới; đăng xuất rồi đăng nhập lại không báo lỗi và đồng bộ
    lại; chưa cấu hình Firebase không đồng bộ/không lỗi; không chạy đồng bộ trùng
    khi đang đồng bộ (thay đổi giữa chừng hẹn một lượt sau).
28. Mốc đồng bộ không phụ thuộc đồng hồ: A có đồng hồ nhanh hơn B (2 giờ) vẫn
    nhận bản ghi B sửa nhờ phát hiện lệch đồng hồ qua `syncMetadata` rồi đọc
    đầy đủ; A có đồng hồ chậm hơn B (2 giờ) cũng nhận được bản ghi B sửa; bản
    ghi sửa đúng bằng mốc vẫn được đọc bằng truy vấn tăng dần (không đọc đầy
    đủ); tắt mạng rồi bật lại không mất mốc và không bỏ sót cập nhật; lệch
    đồng hồ không hồi sinh tombstone (remote vẫn là tombstone, không ghi đè
    thêm). Mốc lưu thêm bản đồ `revisions` lấy từ Firestore; không đổi schema
    công khai hay Security Rules; mới kiểm thử với Firestore giả, chưa kiểm thử
    thiết bị thật.

Ngoài ra workflow `firebase-emulator.yml` chạy smoke test với Firebase Emulator
thật (Auth + Firestore): tạo tài khoản, đăng nhập lại kiểm tra UID ổn định,
ghi/đọc/xóa bản ghi theo đúng đường dẫn `users/{uid}/vaults/{vaultId}/records`
và các trường bản mã; sau đó chạy bộ test Firestore Security Rules
(`tool/firestore_rules_test.mjs`) kiểm tra các trường hợp được phép/từ chối,
dữ liệu sai kiểu, thiếu/thừa trường, sửa trường quản trị, vượt kích thước,
thiết bị chưa đăng ký/bị thu hồi và vòng đời mã liên kết (xem
`docs/security/FIRESTORE_RULES.md`). Bằng chứng: Firebase Emulator `#89`
(<https://github.com/BotCoffeeTea/vietnamese-calendar-premium/actions/runs/51221178532>)
pass smoke test và 29/29 test Security Rules (0 fail, gồm `recordType = prayer`,
tên vault, nhiều vault, truy vấn `updatedAt`, `updatedAt` không giảm/`deletedAt`
hợp lệ/không lùi khi xóa tiếp, thiết bị bị thu hồi không tự bỏ thu hồi/sửa
envelope, không sửa được thiết bị khác, `cryptoVersion` v2 cho AAD ràng buộc
metadata, revision liên kết tăng đúng 1/xác nhận lần đầu cần `approvalNonce`) trên
commit `51fa7cf`; trước đó Firebase Emulator `#85` trên `33d4d3b`, `#81` trên `1ef7a69`, `#78` trên `d1e5df6`, `#74` trên `3c06479`, `#69` trên `465cec9`,
`#66` trên `e039da3`, `#60` trên `3008f8d`, `#57` trên `283278e`, `#53` trên
`b757d5a`, `#47` trên `86af6a9`, `#43` trên `2c3ef40`, `#38` trên `b7cd2cf`,
`#34` trên `36eded4` và `#30` trên `4b3f149`.

## Chưa kiểm thử (cần thiết bị thật)

Các tình huống bắt buộc theo đặc tả nhưng chưa có bằng chứng trên thiết bị:

- Đăng nhập Google trên Android và iOS; đổi tài khoản Google; token hết hạn;
  tài khoản bị vô hiệu hóa; mất mạng khi đang đăng nhập.
- Hai thiết bị Android/iOS thật dùng cùng Firebase UID, đồng bộ hai chiều.
- Cả hai thiết bị offline rồi online lại; một thiết bị offline, một online.
- Cài lại ứng dụng; phục hồi bằng khóa khôi phục/chuyển khóa thiết bị trên
  thiết bị thật (đã có test đơn vị với Firestore giả; chưa chạy trên thiết bị).
- Thu hồi thiết bị khác từ giao diện trên thiết bị thật (đã có test đơn vị).
- Xoay khóa vault trên hai thiết bị thật, kể cả mất mạng giữa chừng, thiết bị bị
  thu hồi và tạo/đổi khóa khôi phục sau khi xoay (đã có test đơn vị).
- Màn hình nhật ký đồng bộ/chẩn đoán trên thiết bị thật, gồm trạng thái
  tải/lỗi/rỗng và sao chép chẩn đoán (đã có test đơn vị dữ liệu chẩn đoán, chưa
  có widget test UI).
- Màn hình danh sách vault (tạo/chọn/đổi tên/xóa) trên thiết bị thật và hai
  thiết bị cùng UID với nhiều vault (đã có test đơn vị engine/migration; chưa có
  widget test UI).
- Đồng bộ tăng dần trên hai thiết bị thật: số lượt đọc/chi phí Firestore, lệch
  đồng hồ thiết bị (A nhanh/chậm hơn B, sửa đúng mốc, tombstone), xung đột và
  lần đọc đầy đủ định kỳ (đã có test đơn vị với Firestore giả và test truy vấn
  trên emulator); chưa kiểm thử lệch đồng hồ/metadata `syncMetadata` thật trên
  thiết bị hay Firebase project thật, chưa đo chi phí đọc tăng dần/đọc đầy đủ
  trên Firestore thật.
- Tự đồng bộ trên thiết bị thật: app lifecycle thật (mở/từ nền trở về), tắt/bật
  mạng thật, token Firebase hết hạn thật, đăng xuất rồi đăng nhập lại, debounce
  khi sửa nhiều mục liên tiếp và thử lại có backoff (đã có test đơn vị + widget
  test với Sync Engine/Firestore giả, chưa chạy trên thiết bị thật).
- Đồng bộ bài văn khấn riêng giữa hai thiết bị thật (đã có test đơn vị với
  Firestore giả và kiểm tra `recordType = prayer` trong test Security Rules).
- Xóa tài khoản Firebase Auth thật và kiểm tra dữ liệu Firestore bị xóa theo UID;
  hộp thoại xác thực lại Google thật (chưa xác thực lại/cần đăng nhập gần đây/
  đăng xuất giữa chừng/mất mạng) trên thiết bị thật (đã có test đơn vị với cổng
  xác thực giả và Firestore giả).
- Firebase tạm ngừng/vượt hạn mức trên project thật.
- Kích thước payload lớn, ghi đồng thời từ hai thiết bị.
- App Check token thật (Play Integrity trên Android, DeviceCheck trên iOS),
  debug token App Check và Enforcement trên Firebase Console (mới có cấu hình
  client + test đơn vị cấu hình; chưa chạy trên thiết bị thật/project thật).
- Firestore Security Rules trên project thật (mới chạy bộ test bằng Firebase
  Emulator Suite trong `firebase-emulator.yml`, chưa deploy lên project thật).

Không đánh dấu các tình huống trên là PASS cho tới khi chạy trên thiết bị thật.
