# Kiến trúc Firebase

Trạng thái: đã triển khai mã nguồn + test đơn vị với Firestore giả + cấu
hình/smoke test Firebase Emulator (workflow `firebase-emulator.yml`) + quản lý
thiết bị, khóa khôi phục, mã liên kết, thu hồi và xóa tài khoản; chưa deploy
project Firebase thật, chưa chạy với cấu hình Firebase thật và chưa kiểm thử
hộp thoại Google Sign-In trên thiết bị Android/iOS.

## Sơ đồ

```
              LỊCH VIỆT NAM PREMIUM
                       |
             Flutter Android / iOS
                       |
           +-----------+-----------+
           |                       |
       Local SQLite           Google Sign-In
           |                       |
       Offline-first         Firebase Auth
           |                       |
           |                  Firebase UID
           |                       |
           +-----------+-----------+
                       |
               E2EE Encryption
                       |
                  Firestore
                       |
              Encrypted vault
                       |
           +-----------+-----------+
           |                       |
         Android                  iOS
           |                       |
        Decrypt                  Decrypt
           |                       |
    Local SQLite             Local SQLite
```

## Thành phần (thư mục `lib/features/firebase_sync/`)

| Thành phần | Tệp | Vai trò |
| --- | --- | --- |
| Mô hình dữ liệu | `domain/firebase_sync_models.dart` | Bản ghi plaintext/bản mã, vault, thiết bị, trạng thái, lịch sử, xung đột |
| Mã hóa/khóa khôi phục | `domain/record_crypto.dart`, `domain/recovery_key.dart` | AES-256-GCM hoặc XChaCha20-Poly1305 theo bản ghi; bọc khóa vault bằng X25519 + HKDF-SHA-256; envelope khóa khôi phục HKDF-SHA-256 + AES-256-GCM; mã liên kết CSPRNG |
| Quản lý thiết bị | `data/sync_engine.dart` | Danh sách thiết bị, khóa khôi phục một lần, mã liên kết một lần + chữ ký Ed25519, thu hồi và bọc lại envelope, xóa tài khoản theo UID |
| Hợp nhất | `domain/record_merge.dart` | Hợp nhất ba chiều theo trường, quy tắc thắng cố định |
| Cổng Firestore | `domain/firebase_sync_remote.dart`, `data/firestore_sync_remote.dart` | Đọc/ghi `users/{uid}/vaults/{vaultId}/…` |
| Đăng nhập Google | `data/firebase_google_account_gateway.dart` | Google Sign-In → Firebase Auth |
| Khởi tạo Firebase | `data/firebase_bootstrap.dart`, `data/firebase_client_config.dart` | Khởi tạo theo nhu cầu từ `--dart-define`; hỗ trợ Firebase Emulator |
| Smoke Emulator | `firebase.json`, `tool/firebase_emulator_smoke.mjs`, `.github/workflows/firebase-emulator.yml` | Kiểm tra Auth + Firestore Emulator và đúng đường dẫn/trường bản ghi |
| Sync Engine | `data/sync_engine.dart` | Kéo/đẩy hai chiều, trạng thái, khôi phục lịch sử |
| Kho local | `data/sync_local_store.dart` | Đọc dữ liệu ứng dụng, ghi bảng `firebase_sync_records`/`firebase_sync_history` |
| Nhập vault cũ | `data/legacy_cloudflare_importer.dart` | Đọc ảnh chụp Cloudflare cũ rồi đẩy lên Firestore |
| Giao diện | `presentation/firebase_sync_screen.dart`, `firebase_sync_auto_sync.dart` | Tài khoản Google, trạng thái/đồng bộ, danh sách thiết bị, khóa khôi phục, mã liên kết, sao lưu/phục hồi, đăng xuất, xóa tài khoản, khôi phục lịch sử; tự đồng bộ khi mở lại app |

## Cấu hình

Bản dựng cần thông tin client Firebase truyền qua
`--dart-define-from-file=firebase_config.json` (xem
`firebase_config.example.json`, tệp thật đã gitignore):

- `FIREBASE_PROJECT_ID`, `FIREBASE_API_KEY`, `FIREBASE_APP_ID`,
  `FIREBASE_MESSAGING_SENDER_ID`, `FIREBASE_IOS_APP_ID`,
  `FIREBASE_AUTH_DOMAIN`, `FIREBASE_STORAGE_BUCKET`, `GOOGLE_SERVER_CLIENT_ID`,
  `GOOGLE_IOS_CLIENT_ID`.
- `FIREBASE_USE_EMULATOR`, `FIREBASE_EMULATOR_HOST`,
  `FIREBASE_AUTH_EMULATOR_PORT` (mặc định 9099),
  `FIREBASE_FIRESTORE_EMULATOR_PORT` (mặc định 8080).

## Firebase Emulator (trước khi có cấu hình Firebase thật)

- Chạy emulator: `firebase emulators:start --project demo-lichviet --only auth,firestore`
  (cấu hình cổng trong `firebase.json`; UI ở cổng 4000).
- Bật trong bản dựng: `FIREBASE_USE_EMULATOR=true` (kèm
  `--dart-define-from-file=firebase_config.json`); nếu chưa điền
  `FIREBASE_PROJECT_ID`/`FIREBASE_API_KEY`/`FIREBASE_APP_ID`/
  `FIREBASE_MESSAGING_SENDER_ID`, cấu hình emulator tự dùng project demo
  `demo-lichviet` và giá trị demo.
- Host mặc định: `10.0.2.2` cho Android emulator, `localhost` cho iOS
  simulator/desktop; đặt `FIREBASE_EMULATOR_HOST` khi dùng thiết bị thật (địa
  chỉ IP của máy chạy emulator).
- `FirebaseBootstrap` gọi `useAuthEmulator` và `useFirestoreEmulator` sau khi
  khởi tạo Firebase. Workflow `firebase-emulator.yml` chạy smoke test với Auth
  emulator (tạo/đăng nhập lại, kiểm tra UID ổn định) và Firestore emulator
  (đúng đường dẫn `users/{uid}/vaults/{vaultId}/records/{recordId}` và các
  trường bản mã) trước khi cần project Firebase thật.
- Google Sign-In thật vẫn cần OAuth client Android/iOS; emulator chỉ giúp kiểm
  tra Auth/Firestore cục bộ.

Nếu thiếu cấu hình, ứng dụng chạy bình thường ở trạng thái “Chưa cấu hình
Firebase”; Firebase chỉ được khởi tạo khi người dùng thực sự đăng nhập/đồng bộ
(`FirebaseBootstrap.ensureInitialized`).

Không dùng Gradle plugin `google-services`; `google-services.json` và
`GoogleService-Info.plist` (nếu có) chỉ để tham chiếu khi cần, không bắt buộc.
Không có `firebase_admin`, khóa Admin SDK hay mật khẩu dịch vụ trong repo.

## Lưu ý

- Ứng dụng không phụ thuộc vào Firebase để hoạt động offline.
- Cloudflare Worker + D1 (`backend/`) vẫn được giữ nguyên cho tới khi xác nhận
  đồng bộ Firebase chạy đúng trên Android và iOS.
- Firebase App Check và Firestore Security Rules nâng cao thuộc bước roadmap
  tiếp theo; xem `docs/security/E2EE_DESIGN.md` và `docs/sync/FIRESTORE_SYNC.md`.
