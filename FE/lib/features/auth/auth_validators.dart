import '../../core/text_validators.dart';

/// 인증 기능에서만 사용하는 입력 규칙.
class AuthValidators {
  AuthValidators._();

  static String? email(String value) {
    final email = value.trim();
    if (email.isEmpty) return '이메일을 입력해 주세요.';
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      return '이메일 형식을 확인해 주세요.';
    }
    return null;
  }

  static String? password(String value) {
    if (value.length < 8 ||
        !RegExp(r'[a-zA-Z]').hasMatch(value) ||
        !RegExp(r'[0-9]').hasMatch(value)) {
      return '비밀번호는 영문과 숫자를 포함해 8자 이상 입력해 주세요.';
    }
    return null;
  }

  static String? signIn({required String email, required String password}) =>
      AuthValidators.email(email) ??
      (password.isEmpty ? '비밀번호를 입력해 주세요.' : null);

  static String? signUp({
    required String email,
    required String password,
    required String nickname,
  }) =>
      AuthValidators.email(email) ??
      AuthValidators.password(password) ??
      AuthValidators.nickname(nickname);

  static String? nickname(String value) => TextValidators.requiredText(
    value,
    label: '닉네임',
    minLength: 2,
    maxLength: 10,
  );
}
