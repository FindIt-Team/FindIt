# Firebase 설정과 검증 상태

프로젝트 경로: /Users/yubin/StudioProjects/FindIt-Repo/FE

최신 상태(2026-11-04): 서울 Standard 기본 Firestore DB 생성과 규칙 배포, 이메일·비밀번호 로그인 활성화와 중복 이메일 금지, 실메일 인증·프로필 저장·두 계정의 게시글 검증을 완료했다. 이전 403·404 기록은 초기 설정 전 이력이다. iOS SDK의 통신 장애·복구 검증과 저장 지연 UI 검증도 완료했으며, 환경별 확인 범위는 [실서버 검증 기록](live-verification.md)을 기준으로 한다. 결제 연결은 비활성화 상태다.

- Firebase 프로젝트: findit-340bc
- Android applicationId·namespace: com.example.findit
- iOS 최소 지원 버전: 15.0 (현재 Firebase Apple SDK 요구사항).
- iOS bundle ID: com.example.findit, Firebase iOS app: 1:911685566960:ios:933071285108cceda65d35
- iOS의 GoogleService-Info.plist를 Runner 리소스에 포함하고 플랫폼별 Dart 옵션에 연결했다.
- 기존 firebase_options.dart·google-services.json·Android Gradle 설정을 보존했다.
- 실제 패키지: firebase_core 5.1.0, firebase_auth 7.0.1, cloud_firestore 7.1.0.
- 테스트 전용: fake_cloud_firestore 4.5.0과 기존 Core SDK 경계 테스트 패키지.

## 현재 실서버 상태

2026-11-03에 다음 읽기 전용 명령을 실행했다.

```sh
firebase firestore:databases:list --project findit-340bc
```

응답은 HTTP 403이며 Cloud Firestore API가 사용되지 않았거나 비활성화되었다는 내용이었다. 기본 데이터베이스의 존재 여부는 확인하지 못했다. 프로젝트나 DB를 임의로 만들지 않았다.

기본 앱의 Core 초기화와 AuthService 연결은 이전 Android 에뮬레이터 실행에서 검증했다. 이번 Firestore 단계는 로컬 SDK fake·화면 테스트와 실제 Firestore Emulator로 검증했으며 실계정·실서버 데이터 저장·조회는 미검증이다.

## 사용자가 직접 할 설정

1. [Firebase 콘솔](https://console.firebase.google.com/project/findit-340bc/firestore)에서 기존 프로젝트의 Firestore Database를 연다.
2. 기본 데이터베이스가 없으면 생성한다. MVP는 표준 Firestore API와 (default) 데이터베이스를 사용한다. 운영 모드로 시작하고 사용할 위치를 확인한 뒤 선택한다.
3. API 비활성화 안내가 있으면 해당 프로젝트의 Cloud Firestore API를 활성화한다. 이미 활성화했다면 반영 후 다시 확인한다.
4. Authentication의 이메일/비밀번호 제공자가 활성화되어 있는지 확인한다. 별도 이메일 링크 로그인 제공자를 켤 필요는 없다.
5. [firestore.rules](../firestore.rules)를 검토해 해당 프로젝트에 적용한다. 콘솔 Rules에 같은 내용을 붙여넣거나 아래 명령을 사용한다. 현재 로컬 파일은 검증했지만 실제 프로젝트에는 배포하지 않았다.

```sh
firebase deploy --only firestore:rules --project findit-340bc
```

규칙을 allow read, write: if true로 풀어서 연결하지 않는다. 초기 전체 차단 규칙이 서버에 남아 있으면 사용자 문서 저장이 거절되어 앱이 프로필 재시도 화면에 머무는 것이 정상이다. 기본 DB가 준비되면 옵션 파일을 다시 생성할 필요는 없다.

두 계정에서 가입 → 메일 수신/링크 → 인증 확인 → 프로필 저장 → LOST/FOUND 등록 → 교차 검색/상세 → 내 게시글 범위를 검증한다. 실제 휴대전화와 재실행 세션 유지·네트워크 단절·저장 지연도 확인한다. 관리 버튼·확인창도 구현했으므로 수정·삭제·완료와 완료 글 정책까지 함께 검증한다.

## 앱 시작 흐름

main → FindItApp → firebase_initializer 순서로 Core를 초기화한다. 기존 기본 앱과 진행 중인 요청을 재사용하며 실패하면 오류·재시도 화면을 표시한다.

AuthGate는 로그인하지 않은 사용자의 로그인/가입 화면, 이메일 인증, 닉네임 복구, users 문서 동기화, 홈을 순서대로 연결한다. 사용자 문서 저장 실패는 계정을 삭제하거나 다시 생성하지 않고 재시도/로그아웃으로 처리한다.

## 데이터 구조와 권한

| 경로 | 필드·정책 |
|---|---|
| users/{uid} | nickname, createdAt(서버 시각). 가입 직후 미인증 사용자도 본인 문서를 생성·조회할 수 있다. 이메일·비밀번호는 저장하지 않는다. |
| items/{itemId} | authorId, authorNickname, type, category, title, description, location, occurredAt, handoffInfo, status, createdAt, updatedAt. 생성/수정 시각은 서버 값이다. |
| 게시글 읽기 | 로그인·이메일 인증 사용자만 가능. 사용자 전체 목록/타인 프로필 조회는 허용하지 않는다. |
| 게시글 쓰기 | 생성자는 실제 UID와 일치해야 한다. 본인 OPEN 글만 수정·완료 가능하고 완료 후 재개방/수정은 금지한다. 본인 글 삭제는 완료 여부와 관계없이 가능하다. |

필수 필드·길이·Enum·미래 날짜·허용되지 않은 필드와 authorId/createdAt 변조를 서버에서 검사한다. 작성자 닉네임은 생성 시 본인 users 문서와 일치해야 한다. 운영 대상 승인과 학교 연락·보관 절차는 별도 운영 요건이며 이메일 인증만으로 학교 사용 승인을 증명하지 않는다.

MVP의 최대 100건 가상 테스트 데이터 전체를 검색한다. 조회 limit로 검색 후보를 잘라내지 않고, 정렬·제목 검색·유형/카테고리 AND 필터는 Controller에서 처리한다. 더 큰 운영에는 페이지 로딩/검색 설계를 추가해야 한다. 현재 쿼리는 단일 authorId 조건이라 복합 인덱스를 새로 요구하지 않는다.

## 로컬 검증

```sh
flutter analyze
flutter test
flutter build apk --debug --no-pub
npm --prefix firebase_tests ci
firebase emulators:exec --config firebase.emulators.json --only auth,firestore --project demo-findit 'npm --prefix firebase_tests test'
```

- Flutter: 65개 테스트. 기존 인증·초기화·탐색 검증 보존.
- 실제 Emulator: 10개 시나리오(Auth 2개·Firestore 규칙 8개) 통과. Auth 포트 19099·Firestore 포트 18180, demo-findit 프로젝트만 사용하며 실서버와 분리했다.
- 테스트 SDK는 firebase와 @firebase/rules-unit-testing을 사용한다. 취약한 전이 의존성을 피하도록 gRPC를 수정 버전 1.14.7로 고정했으며 npm install의 감사 결과는 취약점 0건이다.
- Android debug APK 빌드 성공. 정적 분석·포맷 검사도 통과했다. 이번 단계의 실제 기기·실서버 CRUD 검증은 수행하지 않았다.
- Figma 세부 디자인, 사진/Storage P1, 실제 사용자 시연은 남아 있다.

거절 시나리오의 성공은 비인가 요청이 차단되었다는 뜻이다. 로컬 테스트 통과를 실제 프로젝트 배포·연결 완료로 간주하지 않는다.

설계 근거: [Firestore 트랜잭션](https://firebase.google.com/docs/firestore/manage-data/transactions), [서버 규칙 조건](https://firebase.google.com/docs/firestore/security/rules-conditions), [규칙 테스트](https://firebase.google.com/docs/rules/unit-tests).

## 관리 화면 검증

상세·내 글 관리 UI를 연결하고 기존 46개 테스트에 관리 흐름 8개를 추가했다. 수정/삭제/완료·확인 취소·실패·중복 요청·계정 전환을 fake 기반으로 검증한다. 수정 초기값은 서버 단일 조회를 사용한다. 실서버 검증을 대신하는 것은 아니며 Firebase 설정·규칙 배포는 이번 단계에서 변경하지 않았다.

## iOS 시작 오류 수정 (2026-11-03)

iPhone 시뮬레이터의 시작 오류는 iOS Firebase 옵션 누락과 기존 실행 앱의 네이티브 플러그인 미연결 상태에서 발생했다. 같은 프로젝트에 `com.example.findit` iOS 앱을 등록하고 공식 SDK 설정을 받아 Dart 옵션·Runner 리소스에 연결했다. CocoaPods와 Xcode의 최소 지원 버전은 현재 SDK 요구사항에 맞춰 iOS 15.0으로 설정했다.

전체 iOS 앱을 다시 빌드·설치한 뒤 iPhone 16 Pro 시뮬레이터에서 `Firebase ready: project=findit-340bc`와 초기화 완료 로그, 로그인 화면 진입을 확인했다. 초기화·시작 흐름 테스트 12개와 정적 분석도 통과했다. 계정 가입이나 Firestore 데이터 쓰기 검증은 이 확인에 포함하지 않았다.

## Spark 기본 인증 전환 (2026-11-03)

SMTP·숫자 인증번호·Cloud Functions 코드를 제거하고 기본 Auth 가입/링크 검증으로 전환했다. 메일 인증을 프로필 저장보다 먼저 수행한다. 현재 검증은 Flutter 65개, Auth Emulator 2개, Firestore 규칙 8개이며 실제 메일 수신이나 실서버 규칙 배포를 완료한 것으로 간주하지 않는다. Billing API의 읽기 전용 조회에서 결제 연결 비활성화를 확인했으며 결제 설정은 바꾸지 않았다. Authentication 설정 API는 404로 확인하지 못했다. 세부 정책과 콘솔 확인 사항은 [이메일 인증 안내](email-verification.md)를 따른다.
