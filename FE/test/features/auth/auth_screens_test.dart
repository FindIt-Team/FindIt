import '../../support/fake_item_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:findit/app/find_it_app.dart';
import 'package:findit/core/app_exception.dart';
import 'package:findit/features/auth/app_user.dart';
import 'package:findit/features/auth/screens/login_screen.dart';
import 'package:findit/features/auth/screens/nickname_screen.dart';

import '../../support/fake_auth_service.dart';

Future<void> launch(WidgetTester tester, FakeAuthService auth) async {
  final items = FakeItemService();
  addTearDown(items.close);
  await tester.pumpWidget(
    FindItApp(
      itemService: items,
      initializeFirebase: () async {},
      initializeServices: () async => auth,
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> fillSignup(WidgetTester tester) async {
  await tester.tap(find.text('회원가입'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextFormField).at(0), 'a@example.com');
  await tester.enterText(find.byType(TextFormField).at(1), '학생');
  await tester.enterText(find.byType(TextFormField).at(2), 'password1');
  await tester.ensureVisible(find.text('가입하기'));
  await tester.tap(find.text('가입하기'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('사용자 문서 저장 실패는 계정을 유지하고 재시도 후 인증으로 진행한다', (tester) async {
    final auth = _ProfileFailureAuthService(
      user: const AppUser(
        id: 'a',
        email: 'a@example.com',
        nickname: '학생',
        isEmailVerified: false,
      ),
    );
    addTearDown(auth.close);
    await launch(tester, auth);
    expect(find.text('계정 정보 저장을 마치지 못했어요. 계정은 그대로 유지돼요.'), findsOneWidget);
    expect(auth.currentUser?.id, 'a');
    expect(auth.emailsSent, 0);
    auth.fail = false;
    await tester.tap(find.text('다시 시도'));
    await tester.pumpAndSettle();
    expect(find.text('이메일을 확인해 주세요'), findsOneWidget);
    expect(auth.emailsSent, 1);
    expect(auth.syncCalls, 2);
  });

  testWidgets('로그인 검증·실패 시 입력 유지·재시도', (tester) async {
    final auth = _LoginAuthService();
    addTearDown(auth.close);
    await launch(tester, auth);
    await tester.enterText(find.byType(TextFormField).first, 'invalid');
    await tester.enterText(find.byType(TextFormField).last, 'password1');
    await tester.tap(find.text('로그인'));
    await tester.pumpAndSettle();
    expect(auth.calls, 0);
    expect(find.text('이메일 형식을 확인해 주세요.'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, 'a@example.com');
    await tester.tap(find.text('로그인'));
    await tester.pumpAndSettle();
    expect(auth.calls, 1);
    expect(find.text('인터넷 연결을 확인해 주세요.'), findsOneWidget);
    expect(
      tester
          .widget<TextFormField>(find.byType(TextFormField).last)
          .controller!
          .text,
      'password1',
    );
    auth.fail = false;
    await tester.tap(find.text('로그인'));
    await tester.pumpAndSettle();
    expect(auth.calls, 2);
    expect(find.text('이메일을 확인해 주세요'), findsOneWidget);
  });

  testWidgets('가입 → 메일 발송 → 인증 확인 → 계정 정보 → 로그아웃', (tester) async {
    final auth = _FlowAuthService();
    addTearDown(auth.close);
    await launch(tester, auth);
    await fillSignup(tester);
    expect(find.text('이메일을 확인해 주세요'), findsOneWidget);
    expect(find.text('인증 메일을 보냈어요.'), findsOneWidget);
    expect(auth.emailsSent, 1);
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, '다시 보내기 (60초)'))
          .onPressed,
      isNull,
    );
    await tester.tap(find.text('인증 완료 확인'));
    await tester.pumpAndSettle();
    expect(find.text('분실물·습득물'), findsOneWidget);
    await tester.tap(find.text('마이페이지'));
    await tester.pumpAndSettle();
    expect(find.text('학생'), findsOneWidget);
    expect(find.text('a@example.com'), findsOneWidget);
    await tester.tap(find.text('내 게시글 보기'));
    await tester.pumpAndSettle();
    expect(find.text('내 물품 기록'), findsOneWidget);
    await tester.tap(find.text('마이페이지'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('로그아웃'));
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('내 계정'), findsNothing);
  });

  testWidgets('중복 가입 실패는 입력을 유지하고 로그인으로 돌아간다', (tester) async {
    final auth = _DuplicateAuthService();
    addTearDown(auth.close);
    await launch(tester, auth);
    await fillSignup(tester);
    expect(find.text('이미 가입된 이메일이에요. 로그인해 주세요.'), findsOneWidget);
    expect(
      tester
          .widget<TextFormField>(find.byType(TextFormField).first)
          .controller!
          .text,
      'a@example.com',
    );
    await tester.ensureVisible(find.text('로그인으로'));
    await tester.tap(find.text('로그인으로'));
    await tester.pumpAndSettle();
    expect(find.text('로그인'), findsOneWidget);
    expect(find.text('가입하기'), findsNothing);
  });

  testWidgets('메일 발송 실패는 성공 문구를 표시하지 않고 재전송할 수 있다', (tester) async {
    final auth = _MailFailureAuthService(
      user: const AppUser(
        id: 'a',
        email: 'a@example.com',
        nickname: '학생',
        isEmailVerified: false,
      ),
    );
    addTearDown(auth.close);
    await launch(tester, auth);
    expect(find.text('인증 메일을 보냈어요.'), findsNothing);
    expect(find.text('인터넷 연결을 확인해 주세요.'), findsOneWidget);
    auth.fail = false;
    await tester.tap(find.text('인증 메일 다시 보내기'));
    await tester.pumpAndSettle();
    expect(find.text('인증 메일을 보냈어요.'), findsOneWidget);
    expect(auth.emailsSent, 1);
    await tester.tap(find.text('다른 계정으로 로그인'));
    await tester.pumpAndSettle();
    expect(find.text('로그인'), findsOneWidget);
  });

  testWidgets('닉네임 저장 실패 계정은 재가입 없이 복구한 뒤 인증으로 진행한다', (tester) async {
    final auth = FakeAuthService(
      user: const AppUser(
        id: 'a',
        email: 'a@example.com',
        nickname: '',
        isEmailVerified: false,
      ),
    );
    addTearDown(auth.close);
    await launch(tester, auth);
    expect(find.byType(NicknameScreen), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), '학생');
    await tester.tap(find.text('닉네임 저장'));
    await tester.pumpAndSettle();
    expect(auth.currentUser?.id, 'a');
    expect(auth.currentUser?.nickname, '학생');
    expect(find.text('이메일을 확인해 주세요'), findsOneWidget);
  });
}

class _FlowAuthService extends FakeAuthService {
  @override
  Future<void> reloadUser() async {
    final user = currentUser!;
    setUser(
      AppUser(
        id: user.id,
        email: user.email,
        nickname: user.nickname,
        isEmailVerified: true,
      ),
    );
  }
}

class _DuplicateAuthService extends FakeAuthService {
  @override
  Future<void> signUp({
    required String email,
    required String password,
    required String nickname,
  }) async {
    throw const AppException(
      AppErrorCode.unavailable,
      '이미 가입된 이메일이에요. 로그인해 주세요.',
    );
  }
}

class _MailFailureAuthService extends FakeAuthService {
  _MailFailureAuthService({super.user});
  bool fail = true;
  @override
  Future<void> sendVerificationEmail() async {
    if (fail) {
      throw const AppException(AppErrorCode.unavailable, '인터넷 연결을 확인해 주세요.');
    }
    await super.sendVerificationEmail();
  }
}

class _LoginAuthService extends FakeAuthService {
  int calls = 0;
  bool fail = true;
  @override
  Future<void> signIn({required String email, required String password}) async {
    calls++;
    if (fail) {
      throw const AppException(AppErrorCode.unavailable, '인터넷 연결을 확인해 주세요.');
    }
    await super.signIn(email: email, password: password);
  }
}

class _ProfileFailureAuthService extends FakeAuthService {
  _ProfileFailureAuthService({super.user});
  bool fail = true;
  int syncCalls = 0;
  @override
  Future<void> syncProfile() async {
    syncCalls++;
    if (fail) throw const AppException(AppErrorCode.unavailable, '프로필 저장 실패');
  }
}
