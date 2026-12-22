# Kiến trúc Firebase

Trạng thái: đã triển khai mã nguồn + test đơn vị với Firestore giả; chưa chạy
với Firebase Emulator, chưa deploy project Firebase thật và chưa kiểm thử trên
thiết bị Android/iOS.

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
| Mã hóa bản ghi | `domain/record_crypto.dart` | AES-256-GCM theo bản ghi; bọc khóa vault bằng X25519 + HKDF-SHA-256 |
| Hợp nhất | `domain/record_merge.dart` | Hợp nhất ba chiều theo trường, quy tắc thắng cố định |
| Cổng Firestore | `domain/firebase_sync_remote.dart`, `data/firestore_sync_remote.dart` | Đọc/ghi `users/{uid}/vaults/{vaultId}/…` |
| Đăng nhập Google | `data/firebase_google_account_gateway.dart` | Google Sign-In → Firebase Auth |
| Khởi tạo Firebase | `data/firebase_bootstrap.dart`, `data/firebase_client_config.dart` | Khởi tạo theo nhu cầu từ `--dart-define` |
| Sync Engine | `data/sync_engine.dart` | Kéo/đẩy hai chiều, trạng thái, khôi phục lịch sử |
| Kho local | `data/sync_local_store.dart` | Đọc dữ liệu ứng dụng, ghi bảng `firebase_sync_records`/`firebase_sync_history` |
| Nhập vault cũ | `data/legacy_cloudflare_importer.dart` | Đọc ảnh chụp Cloudflare cũ rồi đẩy lên Firestore |
| Giao diện | `presentation/firebase_sync_screen.dart`, `firebase_sync_auto_sync.dart` | Đăng nhập, trạng thái, đồng bộ, khôi phục; tự đồng bộ khi mở lại app |

## Cấu hình

Bản dựng cần thông tin client Firebase truyền qua
`--dart-define-from-file=firebase_config.json` (xem
`firebase_config.example.json`, tệp thật đã gitignore):

- `FIREBASE_PROJECT_ID`, `FIREBASE_API_KEY`, `FIREBASE_APP_ID`,
  `FIREBASE_MESSAGING_SENDER_ID`, `FIREBASE_IOS_APP_ID`,
  `FIREBASE_AUTH_DOMAIN`, `FIREBASE_STORAGE_BUCKET`, `GOOGLE_SERVER_CLIENT_ID`,
  `GOOGLE_IOS_CLIENT_ID`.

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
