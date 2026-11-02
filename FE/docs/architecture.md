# FindIt 구조

작업 경로: /Users/yubin/StudioProjects/FindIt-Repo/FE

Feature-first를 사용한다. 기능 안에서 Screen은 UI·사용자 입력, Model은 데이터, Service는 외부 통신을 담당한다. Controller는 여러 상태·비동기 작업을 조정할 때만 사용한다. 모든 화면에 MVVM을 강제하지 않는다.

## 현재 구조

```text
lib/
  main.dart
  firebase_options.dart
  app/
    find_it_app.dart
    firebase_initializer.dart
    app_router.dart
    app_theme.dart
    main_shell.dart
    startup_screen.dart
  core/
    app_exception.dart
    async_action.dart
    text_validators.dart
    feature_placeholder.dart
  features/
    auth/
      app_user.dart
      auth_service.dart
      auth_validators.dart
      auth_gate.dart
      controllers/
        sign_up_controller.dart
        email_verification_controller.dart
      screens/
        login_screen.dart
        email_verification_screen.dart
    items/
      item.dart
      item_draft.dart
      item_validators.dart
      item_service.dart
      controllers/
        item_list_controller.dart
        item_form_controller.dart
      screens/
        item_list_screen.dart
        item_detail_screen.dart
        item_form_screen.dart
        my_items_screen.dart
    profile/
      profile_screen.dart
test/
  app/
  core/
  features/auth/
  features/items/
  support/
```

## 책임과 판단

| 코드 | 책임과 도입 이유 |
|---|---|
| main → FindItApp | 바인딩 준비 후 앱 실행. 루트 State가 초기화 Future를 한 번 만들고 로딩·실패·재시도를 표시한다. build에서 초기화하지 않는다. |
| firebase_initializer | 생성된 플랫폼 옵션으로 SDK 초기화. 기존 기본 앱과 동시 요청 재사용, 프로젝트/app ID 확인. |
| AuthGate | 로그인·이메일 인증 상태에 따른 화면 선택. 계정 전환 시 이전 Navigator 이력을 제거한다. NavigatorPopHandler로 시스템 뒤로 가기를 내부 Navigator에 전달한다. |
| app_router·main_shell | 상세·등록·수정 경로와 홈·내 글·계정 탭. UI 조립과 초기화는 다른 책임이다. |
| SignUpController | 가입 입력 검증과 계정 생성 요청. 인증 메일은 EmailVerificationController가 담당한다. |
| EmailVerificationController | 인증 갱신, 재전송 제한, 비동기 작업 상태. |
| ItemListController | 스트림 구독·해제, 조회 시작·스트림 오류 처리와 재시도, 검색·유형·카테고리 필터, 최신순 정렬. 내 글도 authorId와 onlyOpen 옵션으로 사용한다. |
| ItemFormController | 작성/수정 입력 검증과 저장, 저장된 ID 상태. |
| AsyncAction | 가입·인증·저장 Controller에서 공통으로 사용하는 중복 실행 방지·오류·dispose 처리. 상속 대신 포함해서 사용한다. |
| Model·Validator | 저장된 Item과 입력 ItemDraft를 분리한다. Item 관련 Enum은 item.dart에 함께 둔다. 입력 검증은 기능별 Validator가 담당한다. |
| Service | UI가 Firebase SDK를 직접 다루지 않도록 외부 접근을 모은다. 현재 AuthService·ItemService는 실제 소비자와 테스트 fake가 사용하는 API 계약이며 SDK 본문은 미구현이다. |

단순한 로그인·프로필·상세 화면은 실제 UI를 구현할 때 로컬 상태와 Service를 사용한다. Firebase 처리·권한 검사를 UI에 넣지 않는다. 복잡해질 때 해당 기능 Controller를 추가한다.

## 제거·통합

- BaseViewModel 상속을 제거하고 실제 공유 비동기 동작만 AsyncAction으로 분리했다.
- bootstrap의 초기화·오류 처리를 FindItApp의 한 경로로 모았다. AuthService를 직접 전달하므로 AppDependencies 래퍼를 제거했다.
- 단순 전달만 하던 Login·Profile·ItemDetail ViewModel과 MyItems 상속 클래스를 제거했다.
- 참조되지 않는 가입 화면·ItemCard 골격과 내용 없는 assets·테스트 예약 폴더를 제거했다. 가입·카드 요구사항은 유지하며 실제 기능과 함께 파일을 만든다.
- 규칙·통합 테스트의 계획 README는 요구사항 문서에 합쳤다. 실행 가능한 테스트는 삭제하지 않았다.
- 미사용 firebase_auth·cloud_firestore·cupertino_icons를 제거했다. 현재 Core 초기화와 SDK 경계 테스트에 쓰는 패키지는 유지했다.
- Repository·UseCase·별도 DI·상태 관리 패키지는 추가하지 않았다.

core에는 실제 여러 기능에서 공유하는 오류, 비동기 실행 상태, 문자열 길이 검사, 임시 UI만 둔다. auth/items에서만 쓰는 코드는 해당 기능에 둔다.

## 보존과 검증

기존 19개 검증 시나리오를 유지하고 루트 재빌드 시 초기화가 반복되지 않는 테스트를 추가했다. 가입 검증·메일 재전송 제한·목록 필터·구독 해제·계정 전환·화면 이동·초기화 실패 재시도를 보존했다.

Firebase 생성 파일과 Android 설정은 변경하지 않았다. Core 초기화·SDK 경계 검증과 실제 서비스 기능 검증은 구분한다. 구현할 필수 기능과 서버 규칙 검증 계획은 [요구사항](requirements-map.md), 실행 결과는 [Firebase 기록](firebase-setup.md)을 따른다.

읽는 순서: main → FindItApp → firebase_initializer → AuthGate → 관심 기능의 Screen·Controller·Service → test/support와 해당 테스트.

## 최종 점검

기존 구조를 유지하며 재현된 시스템 뒤로 가기 문제, 목록 조회의 동기 예외와 재시도 경로를 수정했다. 기존 20개에 회귀 테스트 3개를 추가해 23개가 통과했다. 상위 저장소의 *.lock 규칙에 대해 FE/.gitignore에서 pubspec.lock 예외를 추가했다. 앱의 실제 해결된 의존성 버전도 함께 버전 관리할 수 있다.

추가로 제거할 중복 계층이나 지금 필요한 새 폴더·패키지는 발견하지 않았다. Service 계약은 인증 분기·Controller·테스트 fake의 실제 경계이므로 유지한다. 임시 Screen과 FeaturePlaceholder도 현재 화면 이동 확인에 사용하므로 실제 UI로 교체할 때 정리한다.

기능 구현 시 반드시 완료할 항목:

| 항목 | 구현 위치·기준 |
|---|---|
| 실제 Service 연결 | AuthService·ItemService의 SDK 본문과 화면/Controller에 필요한 Service 전달. 현재 일반 실행은 준비 화면이다. |
| 인증 완료 갱신 | AuthService.reloadUser에서 사용자와 ID 토큰 갱신. 가입 계정 생성과 프로필 저장 중 일부만 실패한 경우도 복구한다. |
| 데이터 변환·오류 매핑 | 각 Service에서 Timestamp·Enum·필드 변환, SDK 오류를 AppException으로 변환. UI에 SDK 타입을 노출하지 않는다. |
| 서버 권한 | firestore.rules에서 이메일 인증·작성자·필드·상태 전환 검사. 현재 전체 차단 규칙을 검증된 규칙으로 교체한다. |
| 중복 저장·오프라인 | 확정되지 않은 저장을 새 create 요청으로 반복하지 않는다. 같은 문서 ID로 복구할 수 있도록 실제 저장 API와 화면 동작을 함께 구현한다. |
| 최종 사용자 흐름 | 등록 버튼의 LOST/FOUND 초기값 전달, 실제 폼·상태 연결, 두 계정의 교차 조회·권한·네트워크·Android 실행 검증. |

이 항목들은 미구현 기능의 완료 조건이며 파일 골격을 미리 추가하지 않는다. 상세 요구사항과 서버·통합 검증 계획은 requirements-map.md를 따른다.
