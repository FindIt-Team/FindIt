/// 가입과 게시글 작성에서 함께 사용하는 문자열 길이 검사.
class TextValidators {
  TextValidators._();

  static String? requiredText(
    String value, {
    required String label,
    required int maxLength,
    int minLength = 1,
  }) {
    final length = value.trim().runes.length;
    if (length < minLength || length > maxLength) {
      return '$label 항목은 $minLength~$maxLength자로 입력해 주세요.';
    }
    return null;
  }
}
