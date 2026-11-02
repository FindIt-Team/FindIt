# FindIt

분실물·습득물의 등록, 탐색, 연락·인계, 반환 완료를 지원하는 Flutter Android MVP.

Feature-first로 구성하며 UI는 Screen, 외부 통신은 Service, 데이터는 Model에 둔다. 복잡한 상태가 있는 기능만 Controller를 사용한다. 단순한 화면은 StatefulWidget과 setState로 구현할 수 있다.

현재 Firebase Core의 Android 초기화·실패·재시도와 인증 분기·화면 이동 골격, 입력 검증·상태 로직이 있다. 실제 로그인·게시글 폼과 AuthService·ItemService의 Firebase SDK 본문은 아직 구현하지 않았다. 기본 실행에서 SDK 초기화 후 준비 화면이 표시되는 것은 이 때문이다.

## 실행

작업 경로: /Users/yubin/StudioProjects/FindIt-Repo/FE

```sh
flutter pub get
flutter run
```

```sh
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
flutter build apk --debug
```

현재 사용하는 Firebase 패키지는 firebase_core다. 미사용 firebase_auth·cloud_firestore·cupertino_icons는 제거했다. Authentication·Firestore는 필수 기능 구현 시 패키지를 추가하며, 사진·Storage는 P1이다.

## 문서

- [구조와 책임](docs/architecture.md)
- [필수 요구사항과 구현 위치](docs/requirements-map.md)
- [Firebase 설정·검증 상태](docs/firebase-setup.md)
- [디자인 보완 사양](docs/design-spec.md)

정적 분석, 23개 테스트, Android debug 빌드와 에뮬레이터 Firebase Core 초기화를 확인했다. 실제 휴대전화, Auth·Firestore 기능과 서버 권한은 미검증이다. Firestore 규칙은 전체 차단 기본값을 유지한다.
