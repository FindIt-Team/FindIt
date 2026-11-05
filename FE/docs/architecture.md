# FindIt 구조

프로젝트: /Users/yubin/StudioProjects/FindIt-Repo/FE

Feature-first를 사용한다. 기능별로 데이터·외부 통신·화면을 모으며, 상태가 복잡한 기능에만 Controller를 사용한다.

## 실제 구성

```text
lib/
  main.dart
  firebase_options.dart
  app/
    find_it_app.dart
    firebase_initializer.dart
    app_router.dart
    main_shell.dart
    startup_screen.dart
    app_theme.dart
  core/
    app_exception.dart
    async_action.dart
    text_validators.dart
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
        password_reset_screen.dart
        sign_up_screen.dart
        nickname_screen.dart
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
        my_items_screen.dart
        item_detail_screen.dart
        item_form_screen.dart
      widgets/
        item_card.dart
        item_actions.dart
    profile/
      profile_screen.dart
test/
  app/
  core/
  features/auth/
  features/items/
  support/
firebase_tests/
  package.json
  package-lock.json
  rules.test.mjs
firebase.emulators.json
```

## 책임과 데이터 흐름

| 코드 | 책임 |
|---|---|
| main·FindItApp | 바인딩 준비와 초기화 Future 소유. Core 초기화 후 AuthService 연결. ItemService는 생성자에서 SDK를 호출하지 않고 실제 사용할 때 접근한다. |
| firebase_initializer | 생성된 플랫폼 옵션으로 초기화. 기존 기본 앱과 동시 요청 재사용, projectId·appId 일치 확인. |
| AuthGate | 로그인 → 이메일 인증 → 닉네임 복구 → Firestore 사용자 문서 동기화 → 홈 분기. 실패 시 계정을 보존해 재시도/로그아웃 제공. |
| 세션 Navigator | UID가 바뀌면 이전 화면 이력 폐기. NavigatorPopHandler로 시스템 뒤로 가기 전달. |
| AppRouter·MainShell | AuthService·ItemService를 필요한 화면에 명시적으로 전달. 홈·내 글·계정 탭 상태 유지. |
| AuthService | 인증 SDK 호출·닉네임 저장·사용자/ID 토큰 갱신·프로필 문서 트랜잭션. SDK 예외를 앱 오류로 변환. |
| ItemService | 게시글 문서 변환, 조회·저장·관리 트랜잭션, 실제 세션/작성자 검사. 서버 규칙도 별도로 적용한다. |
| Item·ItemDraft·ItemPage | 저장된 물품, 작성 입력, 목록과 캐시 여부를 표현한다. Firebase Timestamp·Snapshot은 Service 밖에 전달하지 않는다. |
| ItemListController | 구독·취소·재시도, 캐시 상태, 검색·복합 필터·최신순 정렬. 내 글도 authorId와 onlyOpen 옵션으로 처리한다. |
| ItemFormController | 입력 검증·저장 흐름과 결과. 폼의 재시도는 같은 문서 ID를 사용한다. |
| 인증 Controller | 가입 검증/요청과 인증 메일·60초 재전송 제한·인증 확인. |
| AsyncAction | 여러 기능에서 실제 공유하는 로딩·오류·중복 실행 방지·dispose 보호. 상속 대신 포함한다. |

Screen은 입력과 UI 상태를 담당한다. 로그인·계정·상세 조회는 로컬 상태를 사용하며 모든 화면에 MVVM을 강제하지 않는다. 공통 오류와 문자열 검사만 core에 둔다. Repository·UseCase·DI 프레임워크는 없다.

## 저장과 오류 처리

등록 화면은 날짜를 한국 시간의 날짜 시작 시각으로 변환한다. Service는 문자열을 trim하고 Enum 저장 코드·Timestamp·서버 생성/수정 시각으로 변환한다. 비밀번호와 사용자 이메일은 Firestore에 저장하지 않는다.

ItemService.create는 지정된 문서가 이미 있으면 작성자와 입력을 비교한다. 같은 저장의 재시도는 기존 ID를 반환하고 다른 입력으로 덮어쓰지 않는다. 트랜잭션은 서버 확인 후 완료하므로 오프라인 쓰기를 성공으로 표시하지 않는다. 10초가 지나면 폼이 저장 지연을 안내하며 원래 요청을 유지한다.

문서 ID 재사용은 현재 폼 수명 동안 보장한다. 앱을 강제 종료한 뒤 사용자가 같은 내용을 새로 등록하는 경우까지 자동으로 판별하는 영구 작업 보관함은 구현하지 않았다.

users 문서는 UID로 한 번 만들고 재동기화해도 createdAt을 보존한다. 프로필 실패를 계정 생성 실패로 취급하지 않는다. 캐시 목록은 이전 정보임을 표시하며 빈 캐시만으로 서버에 글이 없다고 단정하지 않는다.

사용이 끝난 FeaturePlaceholder는 제거했다. 실제 목록·내 글에서 쓰는 ItemCard만 추가했다.

## 검증과 남은 범위

기존 35개 검증을 보존하고 사용자 문서·트랜잭션·중복 방지·등록/조회·캐시·복구를 포함해 Flutter 테스트 79개를 구성했다. fake 테스트와 실제 서버 권한을 구분하기 위해 demo-findit Emulator 테스트 11개(Auth 2개·Firestore 규칙 9개)와 사진 API Deno 테스트 8개를 사용한다.

2026-11-04 서울 Standard 기본 Firestore DB 생성과 규칙 배포, 실제 가입·메일 인증·프로필 저장 및 두 실계정의 게시글 흐름 검증을 완료했다. 비관리자 클라이언트의 타인 글 수정·완료·삭제 거절과 iOS SDK 통신 장애·복구·동일 ID 재시도도 확인했다. 직접 관찰 범위와 테스트 데이터 정리는 [실서버 검증 기록](live-verification.md)을 따른다.

상세와 내 글의 관리 동작·확인창을 연결했다. Android 실기기·실제 통신망 단절, Figma 세부 디자인 검수는 남아 있다. 사진 1장은 추가 구현했으며 [저장 구조와 한계](photo-upload.md)를 따른다.

## 게시글 관리 UI

본인 OPEN 글의 상세에는 수정·삭제·완료, COMPLETED 글에는 삭제만 제공한다. LOST/FOUND 완료 버튼 문구는 구분한다. 내 글 카드의 메뉴는 수정·삭제만 제공하고 완료는 상세에서 처리한다. 버튼 노출은 UX이며 실제 세션·작성자·상태 검사는 ItemService 트랜잭션과 서버 규칙이 담당한다.

item_actions.dart는 여러 화면에서 쓰는 관리 버튼·메뉴와 확인창 UI다. 화면별 AsyncAction이 쓰기 상태를 소유하므로 카드가 목록에서 사라져도 결과 안내를 처리할 수 있다. 삭제·완료 성공은 Service 완료 뒤에만 표시하며 요청 중에는 중복 입력을 막는다. 상세에서는 처리 중 뒤로 가기도 막는다.

확인창은 useRootNavigator: false로 인증 세션 내부 Navigator에 쌓는다. 로그아웃/계정 전환 시 이전 계정의 확인창이 남지 않는다. 카드의 키는 item.id로 지정한다.

수정 시작은 ItemService.getItem의 서버 단일 조회를 사용한다. 기존 카테고리와 입력을 폼에 채우며 타인의 글이나 완료 글은 편집하지 못하게 한다. 조회 실패는 재시도할 수 있다. 편집 중 완료된 글은 conflict 오류로 덮어쓰지 않고 최신 상세로 돌아간다. 폼 경로의 결과는 true(저장), false(상태 충돌), null(취소)이며 내 글 카드에서 충돌하면 해당 상세를 연다.

목록·상세 스트림은 hasPendingWrites인 스냅샷을 건너뛰고 메타데이터 변경도 구독해 서버 확인 전 상태나 미확정 타임스탬프를 표시하지 않는다. 캐시 여부 안내는 유지한다.

기존 46개에 타인 동작 숨김·완료/삭제 확인·수정 초기값·상태 충돌·중복 요청·로그아웃 확인창·카드 관리 흐름 8개를 추가했다. 새 패키지와 전달만 하는 Controller는 추가하지 않았다.
