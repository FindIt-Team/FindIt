# Firebase 연결 상태

프로젝트 경로: /Users/yubin/StudioProjects/FindIt-Repo/FE

- Firebase 프로젝트: findit-340bc
- Android applicationId·namespace: com.example.findit
- lib/firebase_options.dart와 android/app/google-services.json은 기존 생성 파일을 그대로 유지했다.
- Firebase SDK 초기화에 사용하는 패키지는 firebase_core다. SDK 경계 테스트는 firebase_core_platform_interface를 사용한다.
- 미사용 firebase_auth·cloud_firestore는 제거했다. 인증·게시글 SDK 본문을 구현할 때 다시 추가한다. Storage·사진 기능은 기존 P1이다.

## 시작 흐름

main에서 Flutter 바인딩을 준비하고 FindItApp을 실행한다. 루트 State는 initState에서 초기화 Future를 보관한다. 화면 재빌드는 SDK 호출을 반복하지 않는다.

firebase_initializer는 DefaultFirebaseOptions.currentPlatform으로 초기화한다. 이미 있는 기본 앱은 projectId·appId를 확인하고 재사용한다. 진행 중인 SDK 요청을 공유하고 실패한 요청은 해제해 재시도가 가능하다.

FindItApp은 로딩 중 진행 표시, 실패 시 기존 오류·재시도 화면을 표시한다. 성공 후 연결된 AuthService가 있으면 AuthGate로 진행하며, 현재 일반 실행은 실제 Service 구현이 없어 기존 준비 화면을 유지한다. 테스트의 Service fake는 실제 Firebase 기능 완료를 뜻하지 않는다.

## 구조 변경 후 검증

2026-11-02에 다음을 확인했다.

- flutter analyze: 오류 없음.
- flutter test: 23개 통과. 기존 19개 시나리오와 루트 재빌드 검증을 보존하고 시스템 뒤로 가기·목록 오류 복구 3개 추가.
- flutter build apk --debug --no-pub: 성공.
- Android 에뮬레이터 Medium_Phone_API_36.1: 새 APK 설치·실행, 아래 Core 초기화 로그 확인.

```text
[FindIt] Firebase ready: project=findit-340bc, app=[DEFAULT]
[FindIt] Firebase initialization completed.
```

APK: build/app/outputs/flutter-apk/app-debug.apk. 실행 대상: com.example.findit/.MainActivity.

기존 AVD 데이터에 공간이 부족해 /private/tmp의 별도 임시 데이터·캐시 디스크로 실행했다. 기존 사용자 데이터를 지우지 않았으며 검증 후 임시 실행 환경을 정리한다. 기존 Kotlin 2.4.21·JVM 17·Gradle 설정은 이번 정리에서 변경하지 않았다.

## 아직 확인해야 할 사항

실제 휴대전화 실행과 Firebase Authentication의 가입·중복 이메일·메일 인증·세션 유지, Firestore CRUD·권한·네트워크 동작은 미검증이다. Firestore 규칙은 기존 전체 차단 상태이며 이번에 배포하지 않았다. SDK 초기화 성공은 서버 통신이나 기능 권한의 검증을 뜻하지 않는다.

실제 기능 구현 시 Firebase 콘솔에서 이메일/비밀번호 로그인 활성화와 Firestore 준비 상태를 확인하고 Service를 구현한다. AuthGate에 실제 AuthService를 연결한 뒤 두 계정으로 [요구사항 검증 계획](requirements-map.md)을 수행한다. 사진 기능을 도입할 때만 Storage 설정·패키지를 준비한다.

직접 실행 시 Android 기기를 연결하거나 저장 공간이 충분한 AVD를 선택해 flutter run -d <기기ID>를 실행한다. Firebase 설정을 다시 생성할 필요는 없다.
