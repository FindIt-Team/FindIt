import '../../../core/app_exception.dart';
import '../../../core/async_action.dart';
import '../auth_service.dart';

class EmailVerificationController {
  EmailVerificationController(this._service, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final AuthService _service;
  final action = AsyncAction();
  final DateTime Function() _now;
  DateTime? _lastSentAt;

  Duration get resendDelay {
    final sentAt = _lastSentAt;
    if (sentAt == null) return Duration.zero;
    final remaining = const Duration(seconds: 60) - _now().difference(sentAt);
    return remaining.isNegative ? Duration.zero : remaining;
  }

  Future<bool> sendEmail() => action.run(() async {
    if (resendDelay > Duration.zero) {
      throw const AppException(
        AppErrorCode.validation,
        '잠시 후 인증 메일을 다시 요청해 주세요.',
      );
    }
    await _service.sendVerificationEmail();
    if (!action.isDisposed) _lastSentAt = _now();
  });

  Future<bool> checkVerification() => action.run(() async {
    await _service.reloadUser();
    if (_service.currentUser?.isEmailVerified != true) {
      throw const AppException(
        AppErrorCode.validation,
        '메일의 인증 링크를 누른 뒤 다시 확인해 주세요.',
      );
    }
  });

  Future<bool> signOut() => action.run(_service.signOut);

  void dispose() => action.dispose();
}
