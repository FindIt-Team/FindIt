import 'app_user.dart';

/// Firebase 인증 접근 경계.
abstract interface class AuthService {
  AppUser? get currentUser;
  Stream<AppUser?> userChanges();
  Future<void> signIn({required String email, required String password});
  Future<void> signUp({
    required String email,
    required String password,
    required String nickname,
  });
  Future<void> sendVerificationEmail();
  Future<void> reloadUser();
  Future<void> signOut();
}
