enum AppErrorCode { configuration, validation, unavailable, unknown }

/// 화면에 보여 줄 메시지와 오류 분류를 데이터 계층 밖으로 전달한다.
class AppException implements Exception {
  const AppException(this.code, this.message);

  final AppErrorCode code;
  final String message;

  factory AppException.from(Object error) => error is AppException
      ? error
      : const AppException(AppErrorCode.unknown, '요청을 완료하지 못했어요. 다시 시도해 주세요.');

  @override
  String toString() => 'AppException(${code.name}): $message';
}
