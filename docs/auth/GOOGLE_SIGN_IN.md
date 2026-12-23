# Đăng nhập bằng Google

Trạng thái: mã nguồn + test với cổng đăng nhập giả; đã có chế độ Firebase
Emulator cho Auth/Firestore (smoke test tạo/đăng nhập lại và kiểm tra UID ổn
định), màn hình tài khoản quản lý thiết bị/khóa khôi phục/thu hồi/xóa tài
khoản, và tài liệu/mẫu cấu hình OAuth + CI secrets
(`docs/setup/FIREBASE_SETUP.md`, `tool/configure_firebase_ci.sh`); package/bundle
ID được giữ cố định bởi `tool/prepare_platforms.py`. Chưa cấu hình OAuth client
thật cho Android/iOS và chưa kiểm thử hộp thoại Google trên thiết bị.

## Nguyên tắc

- Đăng nhập là **tùy chọn**; không đăng nhập vẫn dùng đủ mọi chức năng offline.
- Firebase Authentication xác định danh tính; dữ liệu dùng Firebase UID ổn định,
  **không** dùng địa chỉ Gmail làm ID dữ liệu.
- Không dùng access token Google hay Gmail làm khóa mã hóa.
- Đăng xuất không xóa dữ liệu trên máy.

## Luồng

1. Người dùng bấm “Đăng nhập bằng Google” ở màn hình “Cài đặt → Đồng bộ
   Firebase (Google)”.
2. `FirebaseGoogleAccountGateway` gọi Google Sign-In SDK
   (`GoogleSignIn(scopes: ['email'], serverClientId: …)`).
3. Lấy `idToken`/`accessToken`, đổi sang `GoogleAuthProvider.credential`, gọi
   `FirebaseAuth.instance.signInWithCredential`.
4. Nhận Firebase UID (`FirebaseSyncAccount.uid`) và chạy đồng bộ lần đầu.
5. Nếu người dùng hủy hộp thoại, ứng dụng ở trạng thái “Chưa đăng nhập”.

## Cấu hình cần người dùng cung cấp

1. Tạo Firebase project (gói miễn phí Spark, không bật billing/Blaze), bật
   Authentication → Google. Ý nghĩa từng trường cấu hình ở
   `docs/setup/FIREBASE_SETUP.md`.
2. **Android**: thêm ứng dụng Android với package
   `vn.lichviet.vietnamese_calendar_premium`; thêm SHA-1 và SHA-256 của keystore
   (debug/release tuỳ nhu cầu; lệnh `keytool`/`./gradlew signingReport` có trong
   `docs/setup/FIREBASE_SETUP.md`); tạo OAuth client Android; lấy OAuth client
   Web (điền `GOOGLE_SERVER_CLIENT_ID`).
3. **iOS**: thêm ứng dụng iOS với bundle identifier
   `vn.lichviet.vietnameseCalendarPremium`; tạo OAuth client iOS, điền
   `GOOGLE_IOS_CLIENT_ID` và `GOOGLE_IOS_REVERSED_CLIENT_ID` (tool
   `tool/prepare_platforms.py` tự thêm `GIDClientID` và URL scheme vào
   `Info.plist` từ biến môi trường lúc build, `Info.plist` hiện có,
   `GoogleService-Info.plist` hoặc `firebase_config.json`; nếu thiếu
   `REVERSED_CLIENT_ID` thì tự suy ra từ `CLIENT_ID`).
4. Điền `firebase_config.json` từ `firebase_config.example.json` và build với
   `--dart-define-from-file=firebase_config.json` (gồm cả
   `FIREBASE_APP_CHECK_ENABLED`/`FIREBASE_APP_CHECK_DEBUG`; mẫu
   `google-services.json`/`GoogleService-Info.plist` ở
   `docs/setup/examples/`; xem `docs/setup/FIREBASE_SETUP.md` và
   `docs/security/FIRESTORE_RULES.md`).
5. Bật App Check cho ứng dụng Android (Play Integrity) và iOS (DeviceCheck)
   trên Firebase Console, sau đó bật Enforcement cho Firestore; deploy
   `firestore.rules` (`firebase deploy --only firestore:rules`). Khi thử nghiệm
   với debug provider, đăng ký debug token trên Firebase Console → App Check →
   Apps → Manage debug tokens; không commit token và không dùng cho bản phát
   hành. Chưa thực hiện các bước này trên project thật trong repo.

Khi build trên GitHub Actions, đặt repository secrets `FIREBASE_CONFIG_JSON`
(bắt buộc nếu muốn bản build có đồng bộ Firebase thật),
`GOOGLE_SERVICES_JSON`, `GOOGLE_SERVICE_INFO_PLIST` (tùy chọn); script
`tool/configure_firebase_ci.sh` ghi chúng vào repo mà không in nội dung, và
thiếu secrets thì build vẫn chạy offline. Không commit các tệp thật.

Để thử với Firebase Emulator trước khi có project thật: chạy
`firebase emulators:start --project demo-lichviet --only auth,firestore` và đặt
`FIREBASE_USE_EMULATOR=true` (có thể để trống các trường project; ứng dụng dùng
project demo). Android emulator mặc định dùng host `10.0.2.2`, iOS
simulator/desktop dùng `localhost`; đặt `FIREBASE_EMULATOR_HOST` khi dùng thiết
bị thật. Hộp thoại Google Sign-In thật vẫn cần OAuth client Android/iOS.

Không commit `google-services.json`, `GoogleService-Info.plist` hay
`firebase_config.json` (đã có trong `.gitignore`). Cấu hình client Firebase
không phải khóa bí mật và không thay thế Security Rules. `firestore.rules` và
App Check trên client đã có trong repo; xem `docs/security/FIRESTORE_RULES.md`
và `docs/security/THREAT_MODEL.md`.

## Tài khoản, thiết bị và xóa tài khoản

- Màn hình “Cài đặt → Đồng bộ Firebase (Google)” hiển thị tài khoản Google hiện
  tại, trạng thái/thời điểm đồng bộ, danh sách thiết bị đã liên kết (tên, public
  key, thời điểm, đã thu hồi hay chưa), khóa khôi phục, thêm thiết bị mới bằng
  khóa khôi phục hoặc mã liên kết một lần, sao lưu/phục hồi, đăng xuất và xóa
  tài khoản cùng dữ liệu đồng bộ.
- Xóa tài khoản: trước tiên yêu cầu xác thực lại bằng Google
  (`reauthenticateWithCredential` với credential Google mới); nếu người dùng hủy
  hộp thoại, xác thực lại thất bại/cần đăng nhập gần đây, phiên đăng xuất giữa
  chừng hoặc mất mạng thì **không** xóa dữ liệu Firestore và dữ liệu đồng bộ
  local, trạng thái chuyển sang “Cần xác thực lại để xóa tài khoản” (hoặc “Chờ
  Internet”/“Chưa đăng nhập”) và người dùng có thể bấm lại để thử lại. Khi xác
  thực lại thành công: xóa dữ liệu Firestore theo Firebase UID, gọi
  `FirebaseAuth.currentUser.delete()` rồi xóa dữ liệu đồng bộ cục bộ; dữ liệu ứng
  dụng trên máy vẫn còn. Nếu `User.delete()` vẫn báo cần đăng nhập gần đây sau
  khi Firestore đã xóa, ứng dụng báo rõ và giữ dữ liệu trên máy để thử lại.
  Chưa cấu hình Firebase hoặc chưa đăng nhập được báo lỗi rõ ràng, không xóa dữ
  liệu.
- Đăng xuất không xóa dữ liệu trên máy.

## Lưu ý về App Store (iOS)

App Store Guideline 4.8 (dịch vụ đăng nhập bên thứ ba) có thể yêu cầu thêm
“Sign in with Apple” như phương thức tương đương nếu ứng dụng dùng đăng nhập bên
thứ ba khác. Bước này **chưa triển khai**; khi nộp App Store cần kiểm tra lại
và bổ sung nếu bị yêu cầu, không loại bỏ Google Sign-In.

## Trạng thái & kiểm thử

- Đã kiểm thử: trạng thái chưa đăng nhập, hủy đăng nhập, đăng xuất, lỗi xác
  thực/quyền/hạn mức/mất mạng được phân loại đúng (test với cổng giả); xóa tài
  khoản yêu cầu xác thực lại bằng Google: chưa xác thực lại, xác thực lại lỗi/cần
  đăng nhập gần đây, đăng xuất giữa chừng, mất mạng và thành công (test với cổng
  xác thực giả; chưa chạy hộp thoại Google thật).
- Chưa kiểm thử: hộp thoại Google thật trên Android/iOS, đổi tài khoản, token
  hết hạn, tài khoản bị vô hiệu hóa, xác thực lại thật trên thiết bị.
