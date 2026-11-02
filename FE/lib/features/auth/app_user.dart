/// UI에 Firebase User 타입을 노출하지 않는 불변 사용자 모델.
class AppUser {
  const AppUser({
    required this.id,
    required this.email,
    required this.nickname,
    required this.isEmailVerified,
  });

  final String id;
  final String email;
  final String nickname;
  final bool isEmailVerified;
}
