import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/app_exception.dart';
import 'app_user.dart';
import 'auth_validators.dart';

class AuthService {
  AuthService({FirebaseAuth? auth, FirebaseFirestore? firestore})
    : _auth = auth ?? FirebaseAuth.instance,
      _firestore = firestore;

  final FirebaseAuth _auth;
  final FirebaseFirestore? _firestore;
  Future<void>? _pendingChange;
  String? _requiresTokenRefreshUid;

  AppUser? get currentUser {
    final user = _auth.currentUser;
    if (user == null) return null;
    return AppUser(
      id: user.uid,
      email: user.email ?? '',
      nickname: user.displayName ?? '',
      isEmailVerified:
          user.emailVerified && _requiresTokenRefreshUid != user.uid,
    );
  }

  Stream<AppUser?> userChanges() => _auth.userChanges().asyncMap((_) async {
    // 계정 생성·프로필 저장·토큰 갱신이 끝난 상태만 화면에 전달한다.
    await _pendingChange;
    return currentUser;
  });

  Future<void> signIn({required String email, required String password}) =>
      _request(() async {
        await _auth.signInWithEmailAndPassword(
          email: email.trim(),
          password: password,
        );
      });

  Future<void> signUp({
    required String email,
    required String password,
    required String nickname,
  }) => _changeUser(() async {
    final result = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    await result.user!.updateDisplayName(nickname.trim());
  });

  Future<void> updateNickname(String nickname) => _changeUser(() async {
    await _requireUser().updateDisplayName(nickname.trim());
  });

  Future<void> updateProfileNickname(String nickname) async {
    final uid = _requireUser().uid;
    final value = nickname.trim();
    if (AuthValidators.nickname(value) case final error?) {
      throw AppException(AppErrorCode.validation, error);
    }
    await _changeUser(() async {
      final user = _requireUser();
      if (user.uid != uid) {
        throw const AppException(AppErrorCode.validation, '로그인 계정이 변경되었어요.');
      }
      final previous = user.displayName;
      if (previous != value) await user.updateDisplayName(value);
      try {
        await _writeProfile(uid, value);
      } catch (_) {
        // Restore the account display name if the profile write failed.
        if (previous != value && _auth.currentUser?.uid == uid) {
          try {
            await user.updateDisplayName(previous);
          } on FirebaseAuthException {
            // A retry can reconcile both stores once connectivity returns.
          }
        }
        rethrow;
      }
    });
  }

  Future<void> syncProfile() => _request(() async {
    final user = _requireUser();
    final nickname = user.displayName?.trim() ?? '';
    if (nickname.isEmpty) {
      throw const AppException(AppErrorCode.validation, '닉네임 설정을 마쳐 주세요.');
    }
    await _writeProfile(user.uid, nickname);
  });

  Future<void> _writeProfile(String uid, String nickname) async {
    final db = _firestore ?? FirebaseFirestore.instance;
    final ref = db.collection('users').doc(uid);
    await db.runTransaction((transaction) async {
      final snapshot = await transaction.get(ref);
      if (!snapshot.exists) {
        transaction.set(ref, {
          'nickname': nickname,
          'createdAt': FieldValue.serverTimestamp(),
        });
      } else if (snapshot.data()?['nickname'] != nickname) {
        transaction.update(ref, {'nickname': nickname});
      }
    });
  }

  Future<void> sendVerificationEmail() =>
      _request(() => _requireUser().sendEmailVerification());

  Future<void> sendPasswordResetEmail(String email) => _request(() async {
    final address = email.trim();
    try {
      await _auth.sendPasswordResetEmail(email: address);
    } on FirebaseAuthException catch (error) {
      // 계정 존재 여부를 노출하지 않는다. 네트워크·요청 제한 오류는 재시도 안내한다.
      if (error.code != 'user-not-found') rethrow;
    }
  });

  Future<void> reloadUser() => _changeUser(() async {
    final user = _requireUser();
    _requiresTokenRefreshUid = user.uid;
    await user.reload();
    final refreshed = _requireUser();
    await refreshed.getIdToken(true);
    _requiresTokenRefreshUid = null;
  });

  Future<void> signOut() => _request(() async {
    await _auth.signOut();
    _requiresTokenRefreshUid = null;
  });

  User _requireUser() =>
      _auth.currentUser ??
      (throw const AppException(AppErrorCode.validation, '로그인이 필요해요.'));

  Future<void> _changeUser(Future<void> Function() task) async {
    final previous = _pendingChange;
    final done = Completer<void>();
    _pendingChange = done.future;
    try {
      await previous;
      await _request(task);
    } finally {
      done.complete();
      if (identical(_pendingChange, done.future)) _pendingChange = null;
    }
  }

  Future<void> _request(Future<void> Function() task) async {
    try {
      await task();
    } on FirebaseAuthException catch (error) {
      final message = switch (error.code) {
        'email-already-in-use' => '이미 가입된 이메일이에요. 로그인해 주세요.',
        'account-exists-with-different-credential' ||
        'account-exists-with-different-credentials' =>
          '같은 이메일의 기존 계정이 있어요. 기존 로그인 방법으로 로그인해 주세요.',
        'credential-already-in-use' ||
        'email-already-exists' => '이미 다른 계정에 연결된 로그인 정보예요. 기존 계정으로 로그인해 주세요.',
        'provider-already-linked' => '이미 연결된 로그인 방법이에요.',
        'invalid-email' => '이메일 형식을 확인해 주세요.',
        'weak-password' => '비밀번호가 보안 기준에 맞지 않아요. 다른 비밀번호를 입력해 주세요.',
        'invalid-credential' ||
        'wrong-password' ||
        'user-not-found' => '이메일 또는 비밀번호를 확인해 주세요.',
        'user-disabled' => '사용이 중지된 계정이에요.',
        'network-request-failed' => '인터넷 연결을 확인한 뒤 다시 시도해 주세요.',
        'too-many-requests' => '요청이 너무 많아요. 잠시 후 다시 시도해 주세요.',
        'operation-not-allowed' => '이메일 로그인이 활성화되지 않았어요. 관리자에게 문의해 주세요.',
        'user-token-expired' ||
        'invalid-user-token' => '로그인이 만료되었어요. 다시 로그인해 주세요.',
        _ => '인증 요청을 완료하지 못했어요. 다시 시도해 주세요.',
      };
      throw AppException(
        error.code == 'operation-not-allowed'
            ? AppErrorCode.configuration
            : AppErrorCode.unavailable,
        message,
      );
    } on FirebaseException catch (error) {
      throw AppException.from(error);
    }
  }
}
