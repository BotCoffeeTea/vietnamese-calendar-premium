import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../domain/firebase_sync_models.dart';
import '../domain/firebase_sync_remote.dart';
import 'firebase_bootstrap.dart';
import 'firebase_client_config.dart';

/// Đăng nhập Google qua Google Sign-In SDK rồi xác thực với Firebase Auth.
///
/// Chỉ dùng Google để xác định danh tính (Firebase UID); không dùng Gmail,
/// UID hay access token làm khóa mã hóa.
class FirebaseGoogleAccountGateway implements GoogleAccountGateway {
  FirebaseGoogleAccountGateway(this._config);

  final FirebaseClientConfig _config;

  @override
  bool get isConfigured => _config.isConfigured;

  @override
  Future<FirebaseSyncAccount?> currentAccount() async {
    if (!_config.isConfigured) return null;
    await FirebaseBootstrap.ensureInitialized(_config);
    return _toAccount(FirebaseAuth.instance.currentUser);
  }

  @override
  Future<FirebaseSyncAccount?> signInWithGoogle() async {
    if (!_config.isConfigured) {
      throw const FirebaseSyncException(
        'Bản dựng này chưa cấu hình Firebase (thiếu --dart-define).',
      );
    }
    await FirebaseBootstrap.ensureInitialized(_config);
    final google = _googleSignIn();
    final googleAccount = await google.signIn();
    if (googleAccount == null) return null;
    final authentication = await googleAccount.authentication;
    final credential = GoogleAuthProvider.credential(
      idToken: authentication.idToken,
      accessToken: authentication.accessToken,
    );
    final userCredential = await FirebaseAuth.instance.signInWithCredential(
      credential,
    );
    return _toAccount(userCredential.user);
  }

  @override
  Future<void> signOut() async {
    if (!_config.isConfigured) return;
    await FirebaseBootstrap.ensureInitialized(_config);
    try {
      await _googleSignIn().signOut();
    } catch (_) {
      // Lỗi plugin Google Sign-In không được chặn việc đăng xuất Firebase.
    }
    await FirebaseAuth.instance.signOut();
  }

  @override
  Future<bool> reauthenticateWithGoogle() async {
    if (!_config.isConfigured) {
      throw const FirebaseSyncException(
        'Bản dựng này chưa cấu hình Firebase (thiếu --dart-define).',
      );
    }
    await FirebaseBootstrap.ensureInitialized(_config);
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw const FirebaseSyncException('Chưa đăng nhập bằng Google.');
    }
    final googleAccount = await _googleSignIn().signIn();
    if (googleAccount == null) return false;
    final authentication = await googleAccount.authentication;
    final credential = GoogleAuthProvider.credential(
      idToken: authentication.idToken,
      accessToken: authentication.accessToken,
    );
    await user.reauthenticateWithCredential(credential);
    return true;
  }

  @override
  Future<void> deleteAccount() async {
    if (!_config.isConfigured) return;
    await FirebaseBootstrap.ensureInitialized(_config);
    final user = FirebaseAuth.instance.currentUser;
    try {
      await _googleSignIn().signOut();
    } catch (_) {
      // Vẫn xóa tài khoản Firebase nếu plugin Google Sign-In lỗi.
    }
    if (user != null) {
      await user.delete();
    }
    await FirebaseAuth.instance.signOut();
  }

  GoogleSignIn _googleSignIn() {
    final serverClientId = _config.serverClientId;
    return GoogleSignIn(
      scopes: const <String>['email'],
      serverClientId: serverClientId.isEmpty ? null : serverClientId,
    );
  }

  FirebaseSyncAccount? _toAccount(User? user) {
    if (user == null) return null;
    return FirebaseSyncAccount(
      uid: user.uid,
      email: user.email,
      displayName: user.displayName,
    );
  }
}
