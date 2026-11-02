import '../../../core/app_exception.dart';
import '../../../core/async_action.dart';
import '../auth_service.dart';
import '../auth_validators.dart';

class SignUpController {
  SignUpController(this._service);
  final AuthService _service;
  final action = AsyncAction();

  Future<bool> signUp({
    required String email,
    required String password,
    required String nickname,
  }) => action.run(() async {
    final error = AuthValidators.signUp(
      email: email,
      password: password,
      nickname: nickname,
    );
    if (error != null) throw AppException(AppErrorCode.validation, error);
    await _service.signUp(
      email: email.trim(),
      password: password,
      nickname: nickname.trim(),
    );
  });
  void dispose() => action.dispose();
}
