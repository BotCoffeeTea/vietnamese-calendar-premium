# Cấu hình Firebase thật và CI secrets

Tài liệu này mô tả cách chạy ứng dụng với Firebase thật trên Android/iOS mà
không phải sửa mã nguồn. Ứng dụng vẫn chạy đầy đủ offline và hiển thị “Chưa
cấu hình Firebase” khi chưa có `firebase_config.json` hoặc khi thiếu trường bắt
buộc; không crash và không chặn lịch/sự kiện/văn khấn.

> **Chỉ dùng gói Firebase Spark (miễn phí), không bật billing/Blaze.** Các phần
> dùng trong ứng dụng là Firebase Authentication (Google), Cloud Firestore, App
> Check (Play Integrity/DeviceCheck) và Firebase Security Rules. Không dùng Cloud
> Functions, Storage, Hosting hay các dịch vụ cần nâng cấp Blaze. Không đưa khóa
> Admin SDK, service account JSON hay mật khẩu dịch vụ vào repo.

## 1. Thông tin định danh cố định

Các ID dưới đây do `tool/bootstrap_platforms.sh` sinh và được
`tool/prepare_platforms.py` giữ cố định để khớp Firebase Console:

| Nền tảng | ID |
| --- | --- |
| Android package/applicationId/namespace | `vn.lichviet.vietnamese_calendar_premium` |
| iOS bundle identifier | `vn.lichviet.vietnameseCalendarPremium` |
| Firebase project | Tự tạo trên Firebase Console (gói Spark) |

Khi thêm ứng dụng Android/iOS trong Firebase Console, nhập đúng hai ID trên.
Không đổi `--org`, `--project-name` hoặc tên package/bundle nếu không đăng ký lại
ứng dụng trên Firebase Console.

## 2. Chuẩn bị Firebase Console (gói Spark)

1. Tạo Firebase project; chọn gói **Spark** và không bật billing/Blaze.
2. Bật **Authentication → Sign-in method → Google**; thêm email hỗ trợ nếu cần.
3. Tạo **Cloud Firestore** ở chế độ production (vị trí gần Việt Nam, ví dụ
   `asia-southeast1`); không chọn chế độ test mở vĩnh viễn.
4. **Android**: thêm ứng dụng Android với package
   `vn.lichviet.vietnamese_calendar_premium`. Lấy SHA-1 và SHA-256 của keystore
   và thêm vào ứng dụng Android (ít nhất SHA-1 debug khi thử nghiệm; thêm SHA-256
   và SHA-1 của keystore release khi phát hành):
   ```bash
   keytool -list -v -keystore ~/.android/debug.keystore \
     -alias androiddebugkey -storepass android -keypass android
   # Hoặc trên macOS/Linux với keystore release:
   keytool -list -v -keystore /duong/dan/release-keystore.jks -alias release
   # Hoặc dùng Gradle (sau khi bootstrap):
   cd android && ./gradlew signingReport
   ```
   Ghi lại **SHA-1** và **SHA-256** (dạng dấu hai chấm `AB:CD:…`). Trong
   Firebase Console → Project settings → General → Your apps → Android app, thêm
   cả hai fingerprint. Nếu dùng Google Sign-In trên Android cần OAuth client
   Android (Console tự tạo khi thêm package + SHA) và OAuth client Web để lấy
   `idToken`:
   - Console → Project settings → General → Your apps → Web app (hoặc OAuth 2.0
     Client IDs) → sao chép **Client ID** của Web client vào
     `GOOGLE_SERVER_CLIENT_ID`.
   - Trên Android, `google_sign_in` dùng `serverClientId` là Web client ID; OAuth
     client Android có package + SHA-1/SHA-256 tương ứng là bắt buộc để Google
     chấp nhận yêu cầu.
5. **iOS**: thêm ứng dụng iOS với bundle ID
   `vn.lichviet.vietnameseCalendarPremium`. Tạo OAuth client iOS (hoặc sao chép
   `CLIENT_ID`/`REVERSED_CLIENT_ID` trong `GoogleService-Info.plist`):
   - Điền `GOOGLE_IOS_CLIENT_ID` (dạng
     `000000000000-xxxx.apps.googleusercontent.com`).
   - Điền `GOOGLE_IOS_REVERSED_CLIENT_ID` nếu có; nếu để trống,
     `tool/prepare_platforms.py` tự suy ra từ `GOOGLE_IOS_CLIENT_ID` (và đọc
     `REVERSED_CLIENT_ID` trong `GoogleService-Info.plist` nếu có). Tệp
     `Info.plist` sẽ được thêm `GIDClientID` và URL scheme
     `com.googleusercontent.apps…` tự động khi bootstrap/build.
6. **App Check**:
   - Android: đăng ký ứng dụng App Check với provider **Play Integrity**;
     thêm SHA-256 release (và debug nếu thử).
   - iOS: đăng ký App Check với provider **DeviceCheck** (hoặc App Attest nếu
     Console yêu cầu; mã nguồn đang dùng `AppleDeviceCheckProvider`).
   - Khi thử nghiệm dùng debug provider: đặt `FIREBASE_APP_CHECK_DEBUG=true`
     hoặc để trống khi `FIREBASE_USE_EMULATOR=true`; chạy app một lần để lấy
     debug token trong logcat/Xcode, rồi đăng ký token trong Firebase Console →
     App Check → Apps → Manage debug tokens. **Không commit debug token** và
     không dùng cho bản phát hành.
7. Deploy Security Rules (từ máy có Firebase CLI, không chạy trên thiết bị):
   ```bash
   firebase login
   firebase use --add   # chọn project Spark vừa tạo
   firebase deploy --only firestore:rules
   ```
   Chỉ bật Enforcement App Check cho Firestore **sau khi** đã thử token thật/debug
   trên project; khi bật, request không có token hợp lệ có thể bị từ chối. Kiểm
   tra trạng thái trong Firebase Console → App Check → APIs → Firestore.

## 3. Tệp cấu hình trên máy

### `firebase_config.json`

Sao chép mẫu và điền các giá trị từ Firebase Console → Project settings →
General → Your apps:

```bash
cp firebase_config.example.json firebase_config.json
```

Các trường bắt buộc để app coi là đã cấu hình:
`FIREBASE_PROJECT_ID`, `FIREBASE_API_KEY`, `FIREBASE_APP_ID`,
`FIREBASE_MESSAGING_SENDER_ID`. Các trường khác:

- `FIREBASE_IOS_APP_ID`: app ID iOS (nếu có; nếu trống dùng `FIREBASE_APP_ID`).
- `FIREBASE_AUTH_DOMAIN`, `FIREBASE_STORAGE_BUCKET`: tùy chọn theo Console.
- `GOOGLE_SERVER_CLIENT_ID`: OAuth Web client ID cho Google Sign-In Android.
- `GOOGLE_IOS_CLIENT_ID`, `GOOGLE_IOS_REVERSED_CLIENT_ID`: OAuth client iOS;
  dùng bởi `tool/prepare_platforms.py` để thêm `GIDClientID`/URL scheme vào
  `Info.plist` (không cần sửa code Dart).
- `FIREBASE_USE_EMULATOR`: `"true"` khi chạy emulator; mặc định `"false"`.
- `FIREBASE_EMULATOR_HOST`, `FIREBASE_AUTH_EMULATOR_PORT` (9099),
  `FIREBASE_FIRESTORE_EMULATOR_PORT` (8080): chỉ dùng với emulator.
- `FIREBASE_APP_CHECK_ENABLED`: mặc định `"true"`; đặt `"false"` khi chưa bật
  App Check trên Console hoặc cần tắt tạm.
- `FIREBASE_APP_CHECK_DEBUG`: `"true"` cho debug provider; để trống khi chạy
  emulator sẽ tự dùng debug provider; `"false"` để tắt rõ ràng.

`firebase_config.json` là cấu hình client công khai, không phải khóa bí mật, và
đã có trong `.gitignore`; không commit tệp thật. Build với:

```bash
flutter build apk --release --dart-define=APP_ENV=production \
  --dart-define-from-file=firebase_config.json
flutter build appbundle --release --dart-define=APP_ENV=production \
  --dart-define-from-file=firebase_config.json
flutter build ios --release --no-codesign \
  --dart-define=APP_ENV=production \
  --dart-define-from-file=firebase_config.json
```

Khi chưa có `firebase_config.json`, bỏ cờ `--dart-define-from-file`; ứng dụng vẫn
build và chạy offline, phần đồng bộ hiển thị “Chưa cấu hình Firebase”.

### `google-services.json` và `GoogleService-Info.plist` (tùy chọn)

Hai tệp này đã có trong `.gitignore`; mẫu nằm ở
`docs/setup/examples/google-services.json.example` và
`docs/setup/examples/GoogleService-Info.plist.example`. Chúng là cấu hình client
công khai, không phải khóa bí mật.

- Nếu dùng, tải từ Firebase Console và đặt đúng tên ở **thư mục gốc repo**:
  `google-services.json` và `GoogleService-Info.plist`.
- `bash tool/bootstrap_platforms.sh` sẽ sao chép chúng vào
  `android/app/google-services.json` và `ios/Runner/GoogleService-Info.plist`
  (thư mục `android/` và `ios/` được sinh lại mỗi lần bootstrap).
- Ứng dụng khởi tạo Firebase từ Dart bằng `firebase_config.json`, không dùng
  Gradle plugin `google-services`; vì vậy hai tệp này không bắt buộc để build,
  nhưng nếu có thì package/bundle ID trong đó phải khớp
  `vn.lichviet.vietnamese_calendar_premium` /
  `vn.lichviet.vietnameseCalendarPremium`. `GoogleService-Info.plist` còn được
  `tool/prepare_platforms.py` đọc để lấy `CLIENT_ID`/`REVERSED_CLIENT_ID` khi
  `firebase_config.json` chưa điền hai trường OAuth iOS.

## 4. GitHub Actions secrets

Thêm trong GitHub → repository → Settings → Secrets and variables → Actions →
**New repository secret** (không commit giá trị vào repo):

| Secret | Nội dung | Bắt buộc |
| --- | --- | --- |
| `FIREBASE_CONFIG_JSON` | Toàn bộ nội dung `firebase_config.json` (JSON client công khai) | Có nếu muốn build có đồng bộ Firebase thật |
| `GOOGLE_SERVICES_JSON` | Toàn bộ nội dung `google-services.json` (tùy chọn) | Không |
| `GOOGLE_SERVICE_INFO_PLIST` | Toàn bộ nội dung `GoogleService-Info.plist` (tùy chọn) | Không |
| `ANDROID_DEBUG_KEYSTORE_BASE64` | Nội dung Base64 của keystore JKS debug cố định (alias `androiddebugkey`, mật khẩu store/key `android`) | Khuyến nghị để SHA không đổi giữa các runner |

### Cố định Android Debug keystore cho GitHub Actions

Workflow `.github/workflows/android-debug-fingerprints.yml` đọc repository secret
`ANDROID_DEBUG_KEYSTORE_BASE64`, giải mã thành
`$HOME/.android/debug.keystore`, kiểm tra alias `androiddebugkey`, rồi dùng
chính tệp đó để build APK và in SHA-1/SHA-256. Không lưu keystore trong Git,
artifact hay cache.

Để tạo secret một lần trên máy tin cậy (nếu chưa được cung cấp keystore đã tạo):

```bash
keytool -genkeypair -v -storetype JKS -keystore debug.keystore \
  -storepass android -keypass android -alias androiddebugkey \
  -keyalg RSA -keysize 2048 -validity 10000 \
  -dname "CN=Android Debug,O=Android,C=US"
base64 < debug.keystore | tr -d '\n'
```

Sao chép chuỗi Base64 làm giá trị của repository secret
`ANDROID_DEBUG_KEYSTORE_BASE64`. Không dán chuỗi này vào issue, chat công khai,
file trong repo hoặc log. Nếu secret chưa được cấu hình, workflow vẫn build
được nhưng cảnh báo rõ rằng fingerprint của runner đó là tạm thời; không dùng
SHA tạm thời để cấu hình Google Sign-In. Khi secret đã có, lần chạy kế tiếp sẽ
hiện `Persistent keystore configured: true`; dùng SHA in ra ở lần đó để cập
nhật Firebase Console (thay fingerprint tạm thời trước đây).

Các workflow `android-build.yml`, `ios-build.yml`, `release.yml` chạy
`tool/configure_firebase_ci.sh` trước khi bootstrap:

- Nếu secret được đặt, script ghi tệp vào thư mục gốc repo, kiểm tra JSON/plist
  hợp lệ và **không in nội dung**; bootstrap sao chép tiếp vào `android/ios`.
- Nếu secret không được đặt, build vẫn tiếp tục không cần Firebase; app chạy
  offline ở trạng thái “Chưa cấu hình Firebase”.
- Các bước build thêm `--dart-define-from-file=firebase_config.json` khi tệp tồn
  tại, nên không cần sửa workflow/lệnh build thủ công.
- Không đưa keystore, mật khẩu keystore, service account JSON hay token debug
  App Check vào secrets của repo trừ khi bạn tự quản lý ký phát hành; repo hiện
  vẫn build APK/AAB bằng debug signing và iOS không mã hóa ký.

Script dùng tại máy (nếu muốn tạo tệp từ biến môi trường, không in nội dung):

```bash
export FIREBASE_CONFIG_JSON="$(cat firebase_config.json)"
# tùy chọn:
# export GOOGLE_SERVICES_JSON="$(cat google-services.json)"
# export GOOGLE_SERVICE_INFO_PLIST="$(cat GoogleService-Info.plist)"
bash tool/configure_firebase_ci.sh
bash tool/bootstrap_platforms.sh
```

## 5. App Check và Enforcement

- Client tự bật App Check khi `appCheckEnabled` (mặc định `true`) sau khi khởi
  tạo Firebase; lỗi App Check được bắt để không làm hỏng chế độ offline.
- Thử trên máy/emulator với debug provider trước, đăng ký debug token trên
  Console; xem token trong logcat (Android) / Xcode console (iOS) hoặc qua
  `FirebaseAppCheck.instance.getToken()`.
- Với project thật, đăng ký Play Integrity/DeviceCheck, thêm SHA-256 của bản
  phát hành vào Android app, rồi mới bật **Enforcement** cho Firestore trong
  Firebase Console → App Check → APIs.
- Khi bật Enforcement, nếu app vẫn báo lỗi quyền truy cập, kiểm tra lại: app đã
  đăng ký đúng package/bundle, SHA-256 đã thêm, debug token đã đăng ký (nếu dùng
  debug), thiết bị có Google Play Services/DeviceCheck và `FIREBASE_APP_CHECK_DEBUG`
  đúng.

## 6. `pubspec.lock`

Quyết định: **giữ và commit `pubspec.lock`** cho ứng dụng Flutter này để mọi
người và CI dùng đúng phiên bản phụ thuộc đã kiểm thử. Không đưa vào
`.gitignore`, không sửa tay; khi nâng phụ thuộc, chạy `flutter pub get` bằng
Flutter 3.29.3 rồi commit lại `pubspec.lock` cùng thay đổi `pubspec.yaml`.

`pubspec.lock` đã được sinh bằng `flutter pub get` với Flutter 3.29.3 và commit
trong `21daf39` (sinh từ trạng thái mã tại commit `aa4c728`); hiện không có
thay đổi `pubspec.yaml` nào sau đó.

## 7. Cloudflare cũ và gói miễn phí

- Đồng bộ chính thức là **Firebase Authentication + Cloud Firestore E2EE, gói
  Spark miễn phí, không bật billing/Blaze**.
- Mã Cloudflare Worker + D1 (`backend/`, `lib/features/sync/`) chỉ còn là mã cũ
  để **nhập vault Cloudflare cũ** và giữ tương thích; người dùng mới không cần
  triển khai Cloudflare, không cần tài khoản Cloudflare và không cần bật billing.
- Không cần tạo Cloudflare Worker/D1 khi cấu hình Firebase; chỉ giữ lại để đọc
  vault cũ trong `docs/migration/CLOUDFLARE_TO_FIREBASE.md`.

## 8. Tự kiểm chứng bằng emulator và phần cần người dùng cung cấp

Đã tự kiểm chứng trong repo/CI (không cần tài khoản Firebase thật):

- Test đơn vị cấu hình client: thiếu trường bắt buộc thì `isConfigured == false`,
  chế độ emulator dùng project demo `demo-lichviet`, cấu hình App Check bật/tắt.
- Workflow `firebase-emulator.yml`: smoke test Auth + Firestore Emulator và
  29/29 test Security Rules; chạy trên Firebase Emulator Suite với Node 24/Java
  25.
- Test đơn vị Sync Engine với Firestore giả; test đơn vị Google Sign-In với cổng
  giả; test App Check chỉ ở cấu hình client.
- Script bootstrap/prepare/configure và việc sinh `pubspec.lock` đã được kiểm
  tra trên CI tại commit `aa4c728` bằng workflow tạm `#1` (đã xóa sau khi xác
  minh): `bash -n` hai script, `py_compile`, đường chưa cấu hình (không có
  `GIDClientID`/URL scheme, vẫn giữ package/bundle ID), đường có cấu hình (chép
  đúng `google-services.json`/`GoogleService-Info.plist`, `GIDClientID` và URL
  scheme đúng vị trí trong `Info.plist`, package/bundle ID đúng), đường tự suy
  ra `REVERSED_CLIENT_ID` từ `GOOGLE_IOS_CLIENT_ID`, rồi `flutter pub get` sinh
  `pubspec.lock` và `tool/security_check.py` pass. Trên cùng commit `aa4c728`,
  CI `#142`, Security Audit `#102` và Firebase Emulator `#110` cũng pass.

Phần **cần người dùng cung cấp** để kiểm tra production (repo chưa chạy thật):

- Firebase project thật trên gói Spark, bật Google Sign-In, tạo Firestore, thêm
  Android package + SHA-1/SHA-256, tạo OAuth client Android/Web/iOS, đặt
  `FIREBASE_CONFIG_JSON`/các secrets, deploy `firestore.rules`.
- Kiểm thử hộp thoại Google Sign-In thật, xác thực lại Google khi xóa tài khoản,
  phục hồi bằng khóa khôi phục, thu hồi/xoay khóa vault trên thiết bị Android/iOS
  thật.
- Đăng ký App Check Play Integrity/DeviceCheck, đăng ký debug token, bật
  Enforcement trên Firebase Console và kiểm tra log/token thật trên thiết bị.
- Chạy end-to-end đồng bộ hai thiết bị Android/iOS thật với Firestore thật và
  xác nhận trước khi xóa mã Cloudflare cũ.

Không tuyên bố đã chạy thật các bước trên khi chưa có project/cấu hình/OAuth
thật; trạng thái chi tiết nằm trong `docs/release/STATUS.md`.
