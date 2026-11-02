import 'package:flutter_test/flutter_test.dart';
import 'package:findit/core/app_exception.dart';
import 'package:findit/features/auth/controllers/sign_up_controller.dart';
import 'package:findit/features/auth/controllers/email_verification_controller.dart';

import '../../support/fake_auth_service.dart';

void main() {
  test('가입 입력을 검증하고 이메일·닉네임만 정리한다', () async {
    final service = FakeAuthService();
    addTearDown(service.close);
    final model = SignUpController(service);
    addTearDown(model.dispose);
    expect(
      await model.signUp(
        email: 'invalid',
        password: 'password1',
        nickname: '학생',
      ),
      isFalse,
    );
    expect(model.action.error, isA<AppException>());
    expect(service.currentUser, isNull);
    expect(
      await model.signUp(
        email: ' a@example.com ',
        password: 'password1',
        nickname: ' 학생 ',
      ),
      isTrue,
    );
    expect(service.currentUser?.email, 'a@example.com');
    expect(service.currentUser?.nickname, '학생');
  });

  test('인증 메일 중복 요청을 제한하고 시간이 지나면 허용한다', () async {
    final service = FakeAuthService();
    addTearDown(service.close);
    var now = DateTime.utc(2026, 11, 2);
    final model = EmailVerificationController(service, now: () => now);
    addTearDown(model.dispose);
    expect(await model.sendEmail(), isTrue);
    expect(await model.sendEmail(), isFalse);
    expect(service.emailsSent, 1);
    now = now.add(const Duration(seconds: 60));
    expect(await model.sendEmail(), isTrue);
    expect(service.emailsSent, 2);
  });
}
