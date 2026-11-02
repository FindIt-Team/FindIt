# 기획서 필수 기능별 구현 위치

기준: 사용자 제공 FindIt 기획서의 P0, 필수 화면·예외·권한·MVP 완료 조건, 이후 추가된 이메일 인증 요구.

이 문서는 구현 위치를 지정한다. 구조 파일·기존 상태 처리 코드가 있다는 사실이 기능 완성을 뜻하지 않는다. Firebase Core 초기화는 연결했고, 인증·게시글 SDK 본문과 화면 폼은 아직 구현하지 않았다.

표에서 auth/, items/, profile/은 lib/features/ 아래 경로다. Service는 기능별 하나만 사용한다. 복잡한 상태는 Controller, 단순한 UI 상태는 Screen에서 처리한다. 아래 표는 구현 계획을 포함하며 미래 파일은 기능 구현 시 추가한다.

## 계정·인증

| 필수 요구 | UI·상태 로직 | Firebase 연동·검증 위치 |
|---|---|---|
| 이메일 회원가입·닉네임 | auth/screens/sign_up_screen.dart(기능 구현 시 추가) + auth/controllers/sign_up_controller.dart | auth/auth_service.dart의 signUp, auth/auth_validators.dart |
| 중복 이메일 가입 차단 | 가입 Controller의 오류 표시 | AuthService.signUp에서 Firebase Auth 결과 처리. Firestore 이메일 목록 조회로 대체하지 않음 |
| 이메일·비밀번호 로그인 | auth/screens/login_screen.dart + Screen의 로컬 상태 | AuthService.signIn |
| 이메일 소유 확인·인증 메일 재전송 | auth/screens/email_verification_screen.dart + auth/controllers/email_verification_controller.dart | AuthService.sendVerificationEmail·reloadUser, lib/features/auth/auth_gate.dart |
| 인증 상태·세션 유지·앱 재실행 | lib/features/auth/auth_gate.dart | AuthService.currentUser·userChanges |
| 계정 정보·로그아웃 | profile/profile_screen.dart + Screen의 로컬 상태 | AuthService.signOut, AuthGate에서 화면 이력·계정 범위 초기화 |
| users/{uid}의 닉네임·가입 시각 저장 | auth/app_user.dart를 화면 데이터로 사용 | AuthService의 가입·프로필 읽기/쓰기, firestore.rules. 비밀번호는 Firestore에 저장하지 않음 |

## 게시글 등록·탐색·관리

| 필수 요구 | UI·상태 로직 | 저장·검증 위치 |
|---|---|---|
| LOST/FOUND 등록 | items/screens/item_form_screen.dart + items/controllers/item_form_controller.dart | items/item_service.dart의 create, items/item.dart의 ItemType |
| 물품명·카테고리·장소·날짜·특징 설명 | 등록·수정 폼과 ItemFormController | items/item.dart, item_draft.dart, item.dart의 ItemCategory, ItemService |
| 전체 사용자의 게시글 목록 | items/screens/item_list_screen.dart + items/controllers/item_list_controller.dart | ItemService.watchItems, items/widgets/item_card.dart(목록 UI 구현 시 추가) |
| 물품 상세 조회 | items/screens/item_detail_screen.dart + Screen의 로컬 상태 | ItemService.watchItem |
| 제목 부분 검색 | 목록 화면·ItemListController | 소량 데이터의 클라이언트 검색. 실제 조회 범위는 ItemService에서 일치하도록 보장 |
| 유형·다섯 카테고리 필터·복합 조건 | 목록 화면·ItemListController | item.dart의 ItemType·ItemCategory. 검색·유형·카테고리는 AND |
| LOST 연락 안내·FOUND 보관/인계 안내 | 등록·수정·상세 화면, 각각의 Controller 또는 화면 상태 | ItemDraft.handoffInfo·Item.handoffInfo 필수, ItemService 저장·조회 |
| 내 게시글 목록 | items/screens/my_items_screen.dart + items/controllers/item_list_controller.dart(authorId, onlyOpen: false) | ItemService.watchItems(authorId: 로그인 UID) |
| 본인 글 수정 | ItemFormScreen·ItemFormController | ItemService.update, firestore.rules |
| 본인 글 삭제 | ItemDetailScreen·화면 상태, 내 글 화면의 진입 | ItemService.delete, firestore.rules |
| 본인 글 반환 완료 | ItemDetailScreen·화면 상태 | ItemService.complete, item.dart의 ItemStatus, firestore.rules |
| 찾는 중·보관 중·반환 완료 표시 | ItemCard·상세·내 글 화면, 목록·내 글 Controller 또는 화면 상태 | Item.type·status·statusLabel |
| 등록·상세·수정 이동 | lib/app/app_router.dart, main_shell.dart | 경로 인자와 인증된 사용자 범위의 화면 이력 |

분실·습득 장소/날짜와 handoffInfo의 입력 필수 조건을 유지한다. 사진은 필수 데이터가 아니며 사진이 없는 카드도 같은 흐름으로 작동해야 한다.

## 입력·권한·예외·운영 범위

| 필수 요구 | 구현 위치 |
|---|---|
| 빈 제목·잘못된 이메일·입력 길이·미래 날짜 차단 | AuthValidators, ItemValidators, 각 폼 상태. 공통 문자열 길이 검사만 lib/core/text_validators.dart |
| 생성자의 authorId가 로그인 UID와 일치 | ItemFormController에서 UID 전달, ItemService에서 실제 인증 사용자 확인, firestore.rules에서 서버 검증 |
| 타인 수정·삭제·완료 차단 | 상세·내 글 UI의 작성자 동작 노출 + ItemService + firestore.rules. 버튼 숨김만으로 완료하지 않음 |
| authorId·createdAt 변경 차단·필드/Enum/상태 전환 검증 | firestore.rules, Service의 쓰기 payload |
| 이메일 미인증·로그아웃 상태 차단 | AuthGate와 firestore.rules |
| users 문서의 본인 권한·정보 조회 범위 | AuthService와 firestore.rules |
| 로딩·비어 있음·검색 결과 없음·오류 표시 | 각 Screen·Controller 또는 화면 상태. AsyncAction은 공통 실행·오류 처리만 담당 |
| 연결 끊김·조회 재시도·저장 지연 | ItemService·AuthService에서 SDK 상태/오류 처리, Controller 또는 Screen에서 안내 |
| 중복 제출·실패 후 입력 유지 | 각 폼 Screen·Controller 또는 화면 상태, lib/core/async_action.dart |
| dispose·계정 전환 시 구독/상태 정리 | Controller.dispose·Screen.dispose, AuthGate |
| 승인된 소수 사용자·가상 데이터 운영 | 테스트 사용자/배포 대상 설정, Service·보안 규칙의 접근 정책, docs/design-spec.md. 이메일 인증만으로 학교의 사용 승인을 증명하지 않음 |
| 승인된 연락·보관 절차·전화번호 공개 강요 금지 | 등록·상세 안내 문구와 docs/design-spec.md. 실제 운영 채널은 학교 협의 후 확정 |

## 완료 검증과 결과물

| 필수 검증·결과물 | 위치 |
|---|---|
| 두 계정 가입·로그인·교차 등록/조회·검색·인계·완료 시연 | integration_test/에 실제 테스트 추가, 실제 Android 기기 검증. 현재 실행 가능한 테스트 없음. 검증 계획은 아래에 통합 |
| 작성자 외 변경 차단·필드 검증 기록 | firebase_tests/에 Emulator Suite 규칙 테스트 추가. 현재 실행 가능한 테스트 없음. 검증 계획은 아래에 통합 |
| Flutter 단위·화면 테스트 | test/app, test/features, test/core, test/support의 Service fake |
| 실제 Firebase 프로젝트 설정·인덱스 | firebase.json, firestore.indexes.json. firebase_options.dart와 Android 설정은 findit-340bc에 연결됨 |
| Android 테스트 빌드 | 기존 android/ 설정과 Flutter 빌드. 구조 정리 후 debug APK 빌드·에뮬레이터 Core 초기화 재검증. 배포하지 않음 |
| Figma 화면 반영·UI 컴포넌트 | 각 Screen, 필요 시 만드는 items/widgets, lib/app/app_theme.dart, 실제 에셋 추가 시 assets/. 원본 Figma와 미구현 폼은 별도 구현 단계 |
| 소스·README·데이터/권한 명세·시연·사용자 테스트 기록 | README.md, docs/architecture.md, docs/design-spec.md, 본 문서. 실제 결과 기록은 측정 후 추가 |

현재 firestore.rules는 전체 차단 기본값이다. 작성자 권한·이메일 인증 규칙의 구현 완료 상태로 간주하지 않는다.

## 선택 기능과 제외 범위

- 사진 1장 선택·업로드·표시: 기존 기획대로 P1. 도입 시 ItemService·등록 화면·카드·상세에 추가한다. 이미지별 별도 Service 파일은 실제 필요가 확인될 때 만든다.
- 비밀번호 재설정: P1. 도입 시 AuthService와 인증 화면에 추가한다.
- 채팅·자동 매칭·지도·푸시·관리자 대시보드·다중 사진·소셜 로그인은 기존 MVP 제외 범위를 유지한다.

## 서버 권한·통합 검증 계획

계획만 있던 firebase_tests/README.md와 integration_test/README.md를 이 문서로 합쳤다. 해당 폴더는 실행 가능한 테스트를 작성할 때 만든다. Flutter fake의 통과는 서버 권한을 증명하지 않는다.

Emulator Suite 규칙 테스트:

- 미로그인·이메일 미인증 사용자의 게시글 접근 차단.
- 인증된 테스트 사용자의 조회와 자신의 게시글 생성 허용.
- 타인 게시글 수정·삭제·완료 차단.
- authorId·createdAt 변경, 허용되지 않은 필드·Enum·입력 길이 차단.
- 작성자의 OPEN → COMPLETED 허용, 재개방과 완료 글 수정 차단.
- 사용자 프로필의 본인 권한과 이메일·개인정보 조회 범위.

실제 서비스 구현 후 두 Android 테스트 계정으로 가입 → 이메일 인증 → 분실/습득 등록 → 교차 탐색 → 연락/인계 확인 → 작성자 완료를 검증한다. 계정 전환 시 이전 데이터 제거, 로그아웃 후 뒤로 가기, 중복 제출·연결 끊김·저장 지연·잘못된 권한·사진 없는 화면을 함께 확인한다. 실제 프로젝트 ID와 규칙을 확인하고 검증하기 전 배포하지 않는다.
