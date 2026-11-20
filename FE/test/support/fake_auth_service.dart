import 'dart:async';

import 'package:findit/features/auth/auth_service.dart';
import 'package:findit/features/auth/app_user.dart';

/// 테스트 전용. 실제 인증·중복 이메일·서버 권한을 검증하지 않는다.
class FakeAuthService implements AuthService {
  FakeAuthService({AppUser? user}) : _user = user;
  AppUser? _user;
  int emailsSent = 0;
  final resetEmails = <String>[];
  final _changes = StreamController<AppUser?>.broadcast(sync: true);

  @override
  AppUser? get currentUser => _user;
  @override
  Stream<AppUser?> userChanges() => _changes.stream;

  void setUser(AppUser? user) {
    _user = user;
    _changes.add(user);
  }

  @override
  Future<void> signIn({required String email, required String password}) async {
    setUser(
      AppUser(
        id: 'test-user',
        email: email,
        nickname: '테스트',
        isEmailVerified: false,
      ),
    );
  }

  @override
  Future<void> signUp({
    required String email,
    required String password,
    required String nickname,
  }) async {
    setUser(
      AppUser(
        id: 'test-user',
        email: email,
        nickname: nickname,
        isEmailVerified: false,
      ),
    );
  }

  @override
  Future<void> updateNickname(String nickname) async {
    final user = _user!;
    setUser(
      AppUser(
        id: user.id,
        email: user.email,
        nickname: nickname.trim(),
        isEmailVerified: user.isEmailVerified,
      ),
    );
  }

  @override
  Future<void> syncProfile() async {}

  @override
  Future<void> updateProfileNickname(String nickname) async {
    await updateNickname(nickname);
    await syncProfile();
  }

  @override
  Future<void> sendVerificationEmail() async {
    emailsSent++;
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    resetEmails.add(email.trim());
  }

  @override
  Future<void> reloadUser() async {
    _changes.add(_user);
  }

  @override
  Future<void> signOut() async {
    setUser(null);
  }

  Future<void> close() => _changes.close();
}
