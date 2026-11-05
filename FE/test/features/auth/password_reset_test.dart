import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:findit/app/app_theme.dart';
import 'package:findit/core/app_exception.dart';
import 'package:findit/features/auth/screens/login_screen.dart';
import 'package:findit/features/auth/screens/password_reset_screen.dart';

import '../../support/fake_auth_service.dart';

void main() {
  testWidgets('로그인 이메일 전달·입력 검증·메일 요청·재전송 제한·뒤로가기', (tester) async {
    final auth = FakeAuthService();
    addTearDown(auth.close);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: LoginScreen(authService: auth),
      ),
    );
    await tester.enterText(find.byType(TextFormField).first, 'invalid');
    await tester.ensureVisible(find.text('비밀번호를 잊으셨나요?'));
    await tester.tap(find.text('비밀번호를 잊으셨나요?'));
    await tester.pumpAndSettle();
    expect(find.byType(PasswordResetScreen), findsOneWidget);
    expect(find.text('invalid'), findsOneWidget);
    await tester.tap(find.text('재설정 링크 보내기'));
    await tester.pumpAndSettle();
    expect(auth.resetEmails, isEmpty);
    expect(find.text('이메일 형식을 확인해 주세요.'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), ' a@example.com ');
    await tester.tap(find.text('재설정 링크 보내기'));
    await tester.pumpAndSettle();
    expect(auth.resetEmails, ['a@example.com']);
    expect(auth.currentUser, isNull);
    expect(find.textContaining('등록된 이메일이면'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    await tester.pump(const Duration(seconds: 61));
    await tester.pumpAndSettle();
    // Wall-clock cooldown is also checked on submission; leaving cancels its timer.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('invalid'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('전송 실패는 성공 안내 없이 재시도하고 작은 화면에서도 스크롤한다', (tester) async {
    tester.view.physicalSize = const Size(320, 620);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final auth = _FailResetAuth();
    addTearDown(auth.close);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: PasswordResetScreen(
          authService: auth,
          initialEmail: 'a@example.com',
        ),
      ),
    );
    await tester.ensureVisible(find.text('재설정 링크 보내기'));
    await tester.tap(find.text('재설정 링크 보내기'));
    await tester.pumpAndSettle();
    expect(find.text('연결을 확인해 주세요.'), findsOneWidget);
    expect(find.textContaining('등록된 이메일이면'), findsNothing);
    auth.fail = false;
    await tester.ensureVisible(find.text('재설정 링크 보내기'));
    await tester.tap(find.text('재설정 링크 보내기'));
    await tester.pumpAndSettle();
    expect(auth.resetEmails, ['a@example.com']);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}

class _FailResetAuth extends FakeAuthService {
  bool fail = true;
  @override
  Future<void> sendPasswordResetEmail(String email) async {
    if (fail) {
      throw const AppException(AppErrorCode.unavailable, '연결을 확인해 주세요.');
    }
    await super.sendPasswordResetEmail(email);
  }
}
