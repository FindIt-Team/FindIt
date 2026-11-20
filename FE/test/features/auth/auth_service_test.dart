import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:findit/core/app_exception.dart';
import 'package:findit/features/auth/app_user.dart';
import 'package:findit/features/auth/auth_service.dart';

void main() {
  late _AuthSdk sdk;
  late AuthService service;
  late FakeFirebaseFirestore db;
  setUp(() {
    sdk = _AuthSdk();
    db = FakeFirebaseFirestore();
    service = AuthService(auth: sdk, firestore: db);
  });
  tearDown(() => sdk.close());

  test('비밀번호 재설정은 세션을 바꾸지 않고 이메일만 정리한다', () async {
    sdk.user = _SdkUser(sdk);
    final before = service.currentUser!.id;
    await service.sendPasswordResetEmail(' a@example.com ');
    expect(sdk.lastEmail, 'a@example.com');
    expect(service.currentUser!.id, before);
    expect(sdk.createCalls, 0);
    sdk.failure = 'user-not-found';
    await service.sendPasswordResetEmail('missing@example.com');
    sdk.failure = 'network-request-failed';
    await expectLater(
      service.sendPasswordResetEmail('a@example.com'),
      throwsA(
        isA<AppException>().having(
          (e) => e.message,
          'message',
          contains('인터넷 연결'),
        ),
      ),
    );
  });

  test('소셜 계정 충돌은 기존 로그인 방법을 안내하고 계정을 새로 만들지 않는다', () async {
    for (final code in [
      'account-exists-with-different-credential',
      'credential-already-in-use',
    ]) {
      sdk.failure = code;
      await expectLater(
        service.signIn(email: 'a@example.com', password: 'password1'),
        throwsA(
          isA<AppException>().having(
            (error) => error.message,
            'message',
            contains('기존'),
          ),
        ),
      );
    }
    expect(sdk.createCalls, 0);
  });

  test('사용자 문서는 처음 생성하고 동기화를 반복해도 가입 시각을 보존한다', () async {
    sdk.user = _SdkUser(sdk)..displayName = '학생';
    await service.syncProfile();
    final ref = db.collection('users').doc('uid');
    final first = (await ref.get()).data()!;
    expect(first.keys.toSet(), {'nickname', 'createdAt'});
    expect(first['nickname'], '학생');
    expect(first['createdAt'], isA<Timestamp>());
    sdk.user!.displayName = '다른이름';
    await service.syncProfile();
    final next = (await ref.get()).data()!;
    expect(next['nickname'], '다른이름');
    expect(next['createdAt'], first['createdAt']);
  });

  test('프로필 수정은 Auth와 Firestore에 새 닉네임을 쓰고 가입 시각을 유지한다', () async {
    sdk.user = _SdkUser(sdk)
      ..displayName = '학생'
      ..emailVerified = true;
    await service.syncProfile();
    final ref = db.collection('users').doc('uid');
    final createdAt = (await ref.get()).get('createdAt');
    final updatedUser = service.userChanges().first;
    await service.updateProfileNickname(' 지우학생 ');
    expect((await updatedUser)?.nickname, '지우학생');
    expect(service.currentUser?.nickname, '지우학생');
    final profile = await ref.get();
    expect(profile.get('nickname'), '지우학생');
    expect(profile.get('createdAt'), createdAt);
  });

  test('프로필 서버 저장에 실패하면 Auth 닉네임을 복구한다', () async {
    sdk.user = _SdkUser(sdk)
      ..displayName = '학생'
      ..emailVerified = true;
    final unavailable = AuthService(
      auth: sdk,
      firestore: _UnavailableFirestore(),
    );
    await expectLater(
      unavailable.updateProfileNickname('지우학생'),
      throwsA(isA<AppException>()),
    );
    expect(unavailable.currentUser?.nickname, '학생');
  });

  test('로그인 이메일만 정리하고 비밀번호 공백은 보존한다', () async {
    await service.signIn(email: ' a@example.com ', password: ' password1 ');
    expect(sdk.lastEmail, 'a@example.com');
    expect(sdk.lastPassword, ' password1 ');
    expect(service.currentUser?.id, 'uid');
  });

  test('중복 이메일과 비활성화된 로그인 제공자 오류를 변환한다', () async {
    sdk.failure = 'email-already-in-use';
    await expectLater(
      service.signUp(
        email: 'a@example.com',
        password: 'password1',
        nickname: '학생',
      ),
      throwsA(
        isA<AppException>().having(
          (e) => e.message,
          'message',
          contains('이미 가입된 이메일'),
        ),
      ),
    );
    sdk.failure = 'operation-not-allowed';
    await expectLater(
      service.signIn(email: 'a@example.com', password: 'password1'),
      throwsA(
        isA<AppException>().having(
          (e) => e.code,
          'code',
          AppErrorCode.configuration,
        ),
      ),
    );
  });

  test('가입 스트림은 닉네임 저장을 기다린 뒤 완성된 사용자만 전달한다', () async {
    final events = <AppUser?>[];
    final subscription = service.userChanges().listen(events.add);
    addTearDown(subscription.cancel);
    sdk.nicknameBarrier = Completer<void>();
    final signup = service.signUp(
      email: 'a@example.com',
      password: 'password1',
      nickname: ' 학생 ',
    );
    await Future<void>.delayed(Duration.zero);
    expect(events, isEmpty);
    sdk.nicknameBarrier!.complete();
    await signup;
    await Future<void>.delayed(Duration.zero);
    expect(events, isNotEmpty);
    expect(events.every((user) => user?.nickname == '학생'), isTrue);
    expect(sdk.createCalls, 1);
  });

  test('가입 중 닉네임 저장 실패는 기존 계정의 닉네임만 재시도한다', () async {
    sdk.failNickname = true;
    await expectLater(
      service.signUp(
        email: 'a@example.com',
        password: 'password1',
        nickname: '학생',
      ),
      throwsA(isA<AppException>()),
    );
    expect(service.currentUser?.nickname, '');
    sdk.failNickname = false;
    await service.updateNickname(' 학생 ');
    expect(service.currentUser?.nickname, '학생');
    expect(sdk.createCalls, 1);
  });

  test('인증 확인은 reload와 강제 토큰 갱신이 모두 끝나야 인증 상태를 노출한다', () async {
    sdk.user = _SdkUser(sdk)..displayName = '학생';
    sdk.user!.tokenBarrier = Completer<void>();
    final events = <AppUser?>[];
    final subscription = service.userChanges().listen(events.add);
    addTearDown(subscription.cancel);
    final refresh = service.reloadUser();
    await Future<void>.delayed(Duration.zero);
    expect(service.currentUser?.isEmailVerified, isFalse);
    expect(events, isEmpty);
    sdk.user!.tokenBarrier!.complete();
    await refresh;
    await Future<void>.delayed(Duration.zero);
    expect(sdk.user!.calls, ['reload', 'token:true']);
    expect(service.currentUser?.isEmailVerified, isTrue);
    expect(events, isNotEmpty);
    expect(events.every((user) => user!.isEmailVerified), isTrue);
  });

  test('토큰 갱신 실패는 인증 완료로 처리하지 않고 다시 확인할 수 있다', () async {
    sdk.user = _SdkUser(sdk)..displayName = '학생';
    sdk.user!.failToken = true;
    await expectLater(service.reloadUser(), throwsA(isA<AppException>()));
    expect(service.currentUser?.isEmailVerified, isFalse);
    sdk.user!.failToken = false;
    await service.reloadUser();
    expect(service.currentUser?.isEmailVerified, isTrue);
  });

  test('메일 발송·로그아웃을 SDK에 전달하고 세션을 제거한다', () async {
    sdk.user = _SdkUser(sdk);
    await service.sendVerificationEmail();
    expect(sdk.user!.emails, 1);
    await service.signOut();
    expect(service.currentUser, isNull);
    await expectLater(
      service.sendVerificationEmail(),
      throwsA(isA<AppException>()),
    );
  });
}

class _UnavailableFirestore extends FakeFirebaseFirestore {
  @override
  Future<T> runTransaction<T>(
    TransactionHandler<T> transactionHandler, {
    Duration timeout = const Duration(seconds: 30),
    int maxAttempts = 5,
  }) async =>
      throw FirebaseException(plugin: 'cloud_firestore', code: 'unavailable');
}

class _AuthSdk extends Fake implements FirebaseAuth {
  _SdkUser? user;
  String? failure;
  String? lastEmail;
  String? lastPassword;
  bool failNickname = false;
  int createCalls = 0;
  Completer<void>? nicknameBarrier;
  final changes = StreamController<User?>.broadcast();

  @override
  User? get currentUser => user;
  @override
  Stream<User?> userChanges() => changes.stream;

  void _checkFailure() {
    if (failure != null) throw FirebaseAuthException(code: failure!);
  }

  @override
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    _checkFailure();
    lastEmail = email;
    lastPassword = password;
    user = _SdkUser(this);
    changes.add(user);
    return _Credential(user!);
  }

  @override
  Future<UserCredential> createUserWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    createCalls++;
    return signInWithEmailAndPassword(email: email, password: password);
  }

  @override
  Future<void> signOut() async {
    user = null;
    changes.add(null);
  }

  @override
  Future<void> sendPasswordResetEmail({
    required String email,
    ActionCodeSettings? actionCodeSettings,
  }) async {
    _checkFailure();
    lastEmail = email;
  }

  Future<void> close() => changes.close();
}

class _SdkUser extends Fake implements User {
  _SdkUser(this.auth);
  final _AuthSdk auth;
  @override
  String get uid => 'uid';
  @override
  String get email => 'a@example.com';
  @override
  String? displayName;
  @override
  bool emailVerified = false;
  final calls = <String>[];
  int emails = 0;
  bool failToken = false;
  Completer<void>? tokenBarrier;

  @override
  Future<void> updateDisplayName(String? name) async {
    await auth.nicknameBarrier?.future;
    if (auth.failNickname) {
      throw FirebaseAuthException(code: 'network-request-failed');
    }
    displayName = name;
    auth.changes.add(this);
  }

  @override
  Future<void> reload() async {
    calls.add('reload');
    emailVerified = true;
    auth.changes.add(this);
  }

  @override
  Future<String?> getIdToken([bool forceRefresh = false]) async {
    calls.add('token:$forceRefresh');
    await tokenBarrier?.future;
    if (failToken) throw FirebaseAuthException(code: 'network-request-failed');
    return 'test-token';
  }

  @override
  Future<void> sendEmailVerification([
    ActionCodeSettings? actionCodeSettings,
  ]) async {
    emails++;
  }
}

class _Credential extends Fake implements UserCredential {
  _Credential(this.value);
  final User value;
  @override
  User get user => value;
}
