import 'package:firebase_core/firebase_core.dart';

enum AppErrorCode { configuration, validation, conflict, unavailable, unknown }

/// 화면에 보여 줄 메시지와 오류 분류를 데이터 계층 밖으로 전달한다.
class AppException implements Exception {
  const AppException(this.code, this.message);

  final AppErrorCode code;
  final String message;

  factory AppException.from(Object error) {
    if (error is AppException) return error;
    if (error is FirebaseException) {
      final message = switch (error.code) {
        'permission-denied' => '이 정보를 확인하거나 변경할 권한이 없어요.',
        'unavailable' ||
        'network-request-failed' => '인터넷 연결을 확인한 뒤 다시 시도해 주세요.',
        'unauthenticated' => '로그인이 만료되었어요. 다시 로그인해 주세요.',
        'not-found' => '요청한 정보를 찾을 수 없어요.',
        'failed-precondition' => '정보를 불러오지 못했어요. 잠시 후 다시 시도해 주세요.',
        _ => '데이터 요청을 완료하지 못했어요. 다시 시도해 주세요.',
      };
      return AppException(AppErrorCode.unavailable, message);
    }
    return const AppException(
      AppErrorCode.unknown,
      '요청을 완료하지 못했어요. 다시 시도해 주세요.',
    );
  }

  @override
  String toString() => 'AppException(${code.name}): $message';
}
