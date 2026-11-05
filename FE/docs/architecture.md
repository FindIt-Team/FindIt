# FindIt 아키텍처

기준일: 2026-11-05. 현재 구현을 설명하는 문서이며, 이후 도입할 구성은 마지막 절에 별도로 적는다. 검토 기준 스냅샷은 2134f33이다. 이번 리뷰 수정 내역과 검증 결과는 [코드 리뷰](code-review-2026-11-05.md)를 따른다.

## 구성과 선택한 방식

Flutter 앱은 기능별 디렉터리인 auth, items, profile과 공통 app, core로 나뉜다. UI는 Screen/Widget, 복잡한 비동기 상태는 Controller, 외부 SDK/API 호출은 Service가 담당한다. 화면에서 AuthService와 ItemService를 생성자로 전달한다. Repository, UseCase, DI 프레임워크를 별도로 추가하지 않았다. 작은 MVP에서 전달만 하는 계층을 늘리지 않고, 실제 상태와 외부 통신 경계를 테스트하는 구조다.

인증과 게시글은 Firebase Authentication/Firestore, 사진은 Supabase의 비공개 Storage와 Edge Function을 사용한다. Firebase Spark를 유지하는 현재 요구를 따른 구성이다. Supabase 사용자 계정을 따로 만들거나 앱에 관리자 키를 넣지 않는다.

```mermaid
flowchart LR
  App[FindItApp] --> Gate[AuthGate]
  Gate --> Nav[UID별 내부 Navigator]
  Nav --> UI[Screen과 Widget]
  UI --> Auth[AuthService]
  UI --> State[목록과 등록 Controller]
  State --> Items[ItemService]
  Auth --> FA[Firebase Authentication]
  Auth --> DB[Firestore와 보안 규칙]
  Items --> DB
  Items --> Photos[ItemPhotoStorage]
  Photos --> Prefs[계정별 로컬 정리 기록]
  UI --> Picker[ItemPhotoPicker]
  Picker --> Gallery[네이티브 갤러리]
  Picker --> Prefs
  Photos -->|Firebase ID 토큰| API[item-photos Edge Function]
  API -->|호출자 토큰으로 문서 확인| DB
  API -->|서버 전용 권한| Bucket[비공개 사진 버킷]
```

## 코드별 책임

| 위치 | 소유하는 책임 |
|---|---|
| lib/main.dart, app/find_it_app.dart | 바인딩, 초기화 Future, 실패 안내와 재시도, 앱 공통 테마 |
| app/firebase_initializer.dart | 플랫폼별 Firebase 옵션 검사, 기존 기본 앱 재사용, 동시에 진행 중인 초기화 공유 |
| features/auth/auth_gate.dart | 인증 상태 구독, 스트림 오류 재연결, 메일 인증/닉네임/프로필 게이트, UID별 Navigator 수명 |
| app/app_router.dart, app/main_shell.dart | 세션 내부 라우팅, 홈/내 글/마이페이지 탭과 상태 보존 |
| auth/auth_service.dart | Firebase Auth 호출, AppUser 변환, 닉네임, 인증 토큰 갱신, users 문서 동기화, 비밀번호 재설정 메일 |
| auth/controllers | 가입 검증과 중복 실행 방지, 인증 메일 재전송 대기/인증 확인 |
| auth/screens/password_reset_screen.dart | 재설정 이메일 입력, 요청 상태, 화면 내 60초 재요청 대기. 비밀번호 변경 자체는 메일 링크에서 처리 |
| items/item_service.dart | SDK 문서 변환, 서버 조건 조회, 등록/수정/완료/삭제 트랜잭션, 사진 저장·정리 연결 |
| items/controllers/item_list_controller.dart | 조회 구독, 세대 번호를 이용한 오래된 이벤트 차단, 검색 대기, 필터/정렬/더 보기, 캐시·오류 상태 |
| items/controllers/item_form_controller.dart | 폼 검증, 재사용할 등록 ID, 사진 업로드 후 문서 저장 순서, dispose 이후 저장 중단 |
| items/item_photo.dart | 선택 바이트의 불변 복사, JPG/PNG·5MiB 검사, 네이티브 선택, UID/편집 대상에 맞는 복구 |
| items/item_photo_storage.dart | Firebase 토큰으로 사진 API 호출, 계정별 내구성 있는 정리 기록, 업로드/정리 직렬화 |
| items/widgets | 카테고리·날짜·유형 선택, 사진 미리보기와 재시도, 카드·상태 배지·관리 확인창 |
| core/async_action.dart | 로딩·오류·중복 실행 방지와 dispose 이후 알림 차단 |
| core/app_exception.dart, core/text_validators.dart | 사용자에게 표시할 오류와 공통 문자열 검증 |
| firestore.rules, firestore.indexes.json | 실제 서버 접근 권한/필드 불변성/사진 경로 검사와 조회 인덱스 |
| supabase/functions/item-photos | Firebase JWT 검증, 게시글/사진 참조 확인, 크기·형식·경로 검사, Storage 업로드·서명 URL·삭제 |

Screen은 TextEditingController, 포커스, 모달, 확인창처럼 UI 수명에 속한 상태를 가진다. 모든 화면에 Controller를 강제하지 않는다. Item/AppUser/ItemDraft/ItemPage는 Flutter 화면 밖에서도 테스트할 수 있는 데이터 모델이며 Firebase Timestamp와 Snapshot은 ItemService에서 변환한다. ItemListQuery는 SDK와 독립적인 조회 조건이다.

## 인증과 가입 완료

1. Firebase Core를 초기화한 뒤 AuthService를 연결한다. 실패는 재시도로 복구한다.
2. 로그아웃 상태는 LoginScreen, 미인증 계정은 EmailVerificationScreen으로 간다. Firebase 기본 방식상 Auth 계정은 인증 메일 발송 전에 존재한다.
3. 앱의 확인 동작은 User.reload와 강제 ID 토큰 갱신을 모두 기다린다. 갱신이 실패하면 인증 완료로 취급하지 않는다.
4. 인증 후 닉네임이 없으면 기존 계정의 닉네임만 복구한다. 재가입하지 않는다.
5. users/{uid} 프로필 동기화가 끝나야 내부 Navigator를 연다. 트랜잭션으로 최초 createdAt을 보존한다. 실패해도 계정은 유지하고 재시도/로그아웃을 제공한다.
6. UID가 바뀌면 내부 Navigator와 이전 화면·컨트롤러를 폐기한다. 삭제 확인창과 사진 전체보기는 세션 내부 Navigator를 사용한다.

AuthService의 _changeUser는 가입/닉네임/토큰 변경이 끝나기 전의 중간 상태가 userChanges를 통해 UI로 전달되지 않도록 진행 중 작업을 기다린다. 일반 로그인/재설정 요청은 AsyncAction으로 중복 제출을 막는다. 비밀번호 재설정 요청은 세션을 만들거나 새 계정을 생성하지 않는다. 메일에서 유효한 코드로 비밀번호를 바꾼 뒤 사용자가 다시 로그인한다. 계정 존재 여부와 관계없이 같은 발송 안내를 표시한다.

## 게시글 조회와 저장

기본 목록은 서버에서 작성자·진행 상태·유형·카테고리를 먼저 거르고 createdAt과 문서 ID로 정렬한다. 처음 30개와 다음 데이터 존재 여부 확인용 1개를 조회한다. 더 보기는 30개씩 범위를 넓혀 하나의 구독을 교체한다. 고정 커서 페이지를 누적하는 방식이 아니므로 확장 시 앞부분을 재조회할 수 있다. 홈과 내 글은 IndexedStack에서 각각 구독을 유지한다.

제목 검색은 350ms 대기 후 전체 부분 검색의 완전성을 유지하기 위해 해당 서버 필터 결과의 limit를 제거한다. 선택된 첫 페이지 안에서만 검색하지 않는다. 이것은 소규모 MVP의 선택이며 큰 데이터의 전문 검색을 해결한 구조는 아니다.

Controller의 세대 번호가 이전 구독 이벤트를 거절한다. 취소 작업의 실패는 새 조회의 실패로 표시하지 않고, dispose 시에도 관찰해 미처리 예외로 흘리지 않는다. 조회 스트림은 includeMetadataChanges로 캐시 상태를 표시하고 hasPendingWrites 스냅샷은 건너뛰어 미확정 서버 시각·쓰기를 성공 상태로 표시하지 않는다.

등록은 현재 폼이 보관한 동일 문서 ID로 재시도한다. 이미 문서가 있으면 작성자와 입력이 같은지 확인하고 같은 요청만 기존 ID를 반환한다. 내용이 다르면 덮어쓰지 않는다. 수정/완료/삭제도 문서를 읽는 트랜잭션에서 실제 작성자와 상태를 확인한다. OPEN 글만 수정·완료하고 COMPLETED 글은 삭제만 한다. UI의 버튼 노출은 편의이며 권한의 근거는 서버 규칙이다.

문자열은 trim하고 날짜는 한국 날짜의 시작 시각을 UTC Timestamp로 저장한다. 생성·수정 시각은 서버 시각이다. 재시도 ID의 보장은 폼 수명 안에서만 제공하며 텍스트 영구 초안은 없다. 오프라인 쓰기를 즉시 성공으로 표시하지 않고 지연 안내를 제공한다.

## 사진 저장의 일관성과 복구

사진은 선택 사항이며 게시글당 1장이다. 갤러리에서 최대 1280×1280·품질 80을 요청하고 JPG/PNG·5MiB를 앱에서 확인한다. 서버는 본문 크기와 JPEG/PNG 헤더·최대 2048 픽셀을 별도로 확인한다. 경로는 UID/게시글ID/SHA256.확장자이며 같은 바이트 재시도는 같은 이름을 사용한다.

저장 순서는 로컬 정리 예약 기록 → 사진 API 업로드 → Firestore 참조 저장 → 정리 예약 해제다. 예약은 요청 전 기록하므로 응답 유실도 추적하고 1시간 뒤부터 정리 대상으로 본다. 폼이 사라지면 업로드 이후 문서 저장을 시작하지 않는다. 기존 사진 교체/게시글 삭제 후 정리 실패는 커밋된 게시글의 실패로 보고하지 않고 기기에 남겨 재시도한다.

로컬 정리 기록은 UID별로 분리하고 파싱 결과의 형태·자기 경로·시각을 검사한다. JSON 손상은 새 업로드를 막지 않으며 해석할 수 없는 기록을 삭제 요청으로 보내지 않는다. 통신 실패가 나면 그 배치를 중단해 사진 수만큼 타임아웃이 누적되지 않게 한다. API의 409는 현재 사용 중인 사진이므로 오래된 정리 예약을 해제한다. 향후 실제 교체/삭제가 발생하면 그때 다시 예약한다.

Android 선택 복구는 선택 식별자·UID·편집 대상이 일치할 때만 retrieveLostData를 한 번 호출한다. 알 수 없는 이전 캐시는 복구하지 않는다. 메타데이터 변경은 직렬화한다. 사진 상세는 원본 비율, 전체보기는 검은 안전 영역·contain·확대/이동을 사용한다. 서명 URL은 120초이고 로드 실패 시 재요청한다.

Firestore와 Storage 사이에 원자적 트랜잭션은 없다. 사진 참조 검사와 삭제 사이의 동시 수정까지 완전히 잠그는 서버 조정자는 없다. 앱 삭제/장애로 로컬 기록을 잃으면 고아 파일이 남을 수 있다. 정기 서버 청소를 구현했다고 간주하지 않는다. 자세한 제한은 [사진 저장](photo-upload.md)을 따른다.

## 서버의 신뢰 경계

| 경계 | 실제 검사 |
|---|---|
| Firestore users | 로그인 UID와 문서 ID 일치, 닉네임 길이, 최초 서버 생성 시각, 가입 시각 불변. 미인증 본인 프로필은 규칙상 허용하되 앱은 인증 뒤 동기화 |
| Firestore items 읽기 | request.auth와 email_verified 확인 |
| Firestore items 쓰기 | 인증·작성자·프로필 닉네임, 허용 필드/형식/길이, 상태 전이, 서버 시각, 사진 경로 소유자·문서 ID·해시 |
| Edge Function 진입 | Firebase RS256 서명·정확한 issuer/audience·만료·iat/auth_time·email_verified. legacy Supabase JWT 검사는 이 자체 검사로 대체 |
| 사진 업로드 | 새 글 또는 본인 OPEN 글, 경로 요소, 실제 수신 바이트 수와 이미지 헤더, 순차 요청 기준 폴더/파일 개수 제한 |
| 사진 읽기/삭제 | 호출자 토큰으로 Firestore 확인. 현재 공개된 참조에만 URL 발급. 본인 미사용 사진만 삭제 요청 허용 |
| 관리자 키 | Supabase 서버 환경에만 존재하고 앱에 포함하지 않음. Firestore·자체 로컬 정리 기록에 토큰을 저장하지 않으며 로그인 세션은 Firebase Auth SDK가 관리 |

Firestore 규칙은 Storage 실제 파일의 존재를 확인할 수 없다. 서버의 사진 수 제한은 동시 요청까지 원자적으로 예약하는 할당량이 아니다. JWT 서명 검사도 별도의 실시간 사용자 차단 목록 조회를 대신하지 않는다.

## 검증과 변경 방법

Flutter의 서비스·컨트롤러·화면 테스트, demo-findit Auth/Firestore Emulator의 실제 권한 테스트, Deno의 사진 API·실제 RSA 서명 테스트를 구분한다. fake_cloud_firestore는 문서 변환과 트랜잭션 경로를 검사하며 실제 권한 증거로 사용하지 않는다. 회귀 테스트의 재현 결과는 [코드 리뷰](code-review-2026-11-05.md)에 있다.

변경은 입력/UI, Controller 상태, Service 데이터, 서버 규칙/API 중 영향을 받는 경계에 맞춰 수행한다. 게시글 필드/사진 경로를 바꾸면 앱·규칙·함수·테스트를 함께 검토한다. UI만 바뀌면 불필요한 서버 배포를 하지 않는다. 현재 리뷰는 Dart 클라이언트 수정이며 서버 정책·API 계약은 유지한다.

정식 앱 ID·전용 키는 사용자 확정 전까지 유지한다. 키 연결과 release 빌드 방법은 [배포 준비](release-readiness.md)를 따른다. 소셜 로그인·채팅·푸시는 현재 구현 범위에 포함되지 않으며 이 리뷰에서 새 기능으로 추가하지 않았다.
