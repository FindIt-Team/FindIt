# 이메일·비밀번호 가입과 인증 링크 (Spark)

2026-11-03 사용자 요구사항에 따라 Firebase Authentication 기본 기능으로 구현한다. SMTP, Gmail 앱 비밀번호, Cloud Functions, Secret Manager, Admin SDK, 숫자 인증번호를 사용하지 않는다. 프로젝트 결제 설정을 변경하거나 Blaze로 업그레이드하지 않는다.

## 실서버 준비 상태 (2026-11-04)

- `findit-340bc`의 Firestore API를 활성화했다.
- 사용자 선택에 따라 서울 `asia-northeast3`에 `(default)` DB를 생성했다. Standard / Native mode이며 결제 연결은 비활성화(`billingEnabled: false`) 상태다.
- `firebase deploy --only firestore:rules --project findit-340bc --non-interactive`로 규칙을 배포했고, 활성 릴리스의 소스가 로컬 `firestore.rules`와 일치함을 API로 확인했다.
- 배포 전 Auth·Firestore Emulator 테스트 10개가 통과했다. 이후 두 실계정으로 게시글 등록·수정·교차 조회·완료·삭제 결과를 확인하고, 일반 클라이언트의 타인 글 수정·완료·삭제 요청이 서버에서 거절됨을 확인했다. [실서버 검증 기록](live-verification.md)에 환경과 직접 관찰 범위를 구분했다.
- Authentication 초기 설정 후 사용자 승인으로 이메일·비밀번호 로그인을 활성화했다. 서버에서 `enabled: true`, `passwordRequired: true`, `allowDuplicateEmails: false`, `subtype: FIREBASE_AUTH`를 확인했다. 비밀번호 없는 이메일 링크 로그인과 Identity Platform 업그레이드는 사용하지 않는다.
- 실제 가입에서 인증 발송 팝업과 미인증 상태의 확인 거절을 앱에서 관찰했다. 사용자가 실제 메일 수신·링크 인증 완료를 확인했고, 이후 앱의 홈 진입과 마이페이지 계정 표시를 관찰했다. 최종 확인 버튼 클릭 자체는 사용자가 진행해 자동 조작으로 관찰하지 않았다.
- 해당 계정만 읽기 전용으로 조회해 이메일 인증 완료, 이메일 일치 계정 1개, Firestore 프로필 존재, Auth와 닉네임 일치 및 가입 시각 저장을 확인했다. 프로필 필드는 `nickname`, `createdAt`뿐이다. 비밀번호·토큰·UID는 검증 기록에 남기지 않는다.

## 가입·인증 흐름

1. 기존 스타일의 닉네임 → 이메일 → 비밀번호 폼에서 가입한다.
2. `AuthService.signUp`이 `createUserWithEmailAndPassword`를 호출하고 닉네임을 저장한다. 같은 이메일의 비밀번호 계정이 있으면 Firebase의 `email-already-in-use`를 안내한다. Firestore 사용자 목록이나 클라이언트 사전 조회로 중복을 판단하지 않는다.
3. 미인증 세션은 `AuthGate`에서 인증 대기 화면으로 이동한다. 화면 진입 후 `sendEmailVerification`을 호출한다. Firestore 프로필 저장보다 먼저 진행하므로 DB 장애가 인증 메일 발송을 가로막지 않는다.
4. 사용자가 메일 링크를 누른 뒤 팝업의 ‘확인’을 누르면 `reload`와 `getIdToken(true)`를 모두 마친 후 인증 상태를 반영한다. 실패하면 미인증 상태를 유지한다.
5. 인증 후 닉네임 복구가 필요하면 처리하고 `users/{uid}`를 동기화한 뒤 홈에 진입한다. 프로필 저장 실패는 계정을 유지한 채 재시도한다.

Firebase Auth 계정 생성과 FindIt 가입 완료를 구분한다. 인증 메일 발송을 위해 Firebase Auth에는 미인증 대기 계정이 먼저 생긴다. 가입 버튼 이후 FindIt 스타일의 인증 안내 팝업을 표시하고, 팝업의 확인 버튼이 인증 여부와 토큰 갱신을 검사한다. 신규 가입 흐름의 회원 프로필 생성·주요 기능 진입은 이 확인 뒤에 진행한다. Firestore 프로필 저장에 실패하면 가입 완료 화면이나 홈으로 이동하지 않고 재시도한다. Auth 계정 자체가 확인 이후에 생성되는 방식은 아니다.

재발송에는 60초의 화면 대기 시간을 적용한다. 실제 제한과 발송은 Firebase가 처리한다. 미인증 계정으로 다시 가입하려 하지 말고 기존 계정으로 로그인해 인증 대기 화면에서 재발송한다. 앱의 다른 계정 로그인 버튼은 로그아웃을 수행하고 이전 계정의 화면 이력을 제거한다.

이메일 검증 링크(`sendEmailVerification`)이며, 비밀번호 없는 이메일 링크 로그인(`sendSignInLinkToEmail`)과 다른 기능이다. 이메일/비밀번호 로그인 제공자만 활성화하면 된다. Spark 발송 쿼터가 있으므로 무제한으로 간주하지 않는다.

## 접근 제어

- UI: 미인증 사용자는 홈·목록·등록·상세·수정 화면에 진입하지 못한다.
- Service: ItemService는 로그인과 이메일 인증을 검사한다.
- Firestore: `request.auth.token.email_verified == true`가 모든 게시글 읽기·생성·수정·완료·삭제의 선행 조건이다. 작성자·필드·상태 전환 검사도 유지한다.
- `users/{uid}`는 본인 최소 프로필에 한해서만 기존 접근을 허용한다. 이메일·비밀번호·인증 플래그는 허용 필드가 아니다. 앱은 이 동기화도 인증 후에 진행한다.
- Firestore의 `emailVerified` 필드를 임의로 추가해도 Auth 토큰의 검증 상태를 바꿀 수 없다. 해당 필드 쓰기 자체도 규칙이 거절한다.

## 이메일·비밀번호와 소셜 로그인 중복 검토

현재 소셜 로그인은 구현하지 않았다. Firebase 콘솔 Authentication 설정에서 **이메일 주소당 하나의 계정(One account per email address)** 정책을 유지/확인해야 한다. 로컬 코드만으로 프로젝트의 이 설정을 강제하거나 현재 설정이 확인됐다고 보고하지 않는다.

소셜 도입 시 적용할 정책:

- `account-exists-with-different-credential`이면 새 계정을 만들거나 이메일 문자열로 Firestore 문서를 합치지 않는다. 기존 방법으로 먼저 로그인해 소유권을 확인한 뒤 해당 사용자의 `linkWithCredential`로 새 자격 증명을 연결한다. 명시적 연결은 기존 UID와 게시글 소유 관계를 유지한다.
- `credential-already-in-use`는 다른 UID의 로그인 정보를 임의로 옮기지 않고 기존 계정으로 로그인하도록 안내한다.
- 신뢰되는 공급자의 이메일은 Firebase 정책에 따라 자동 연결/처리되는 경우도 있다. 공급자 이메일을 앱이 임의로 검증 완료로 간주하지 않고 Firebase의 사용자·토큰 상태를 따른다.
- 공급자 충돌 오류 메시지는 AuthService에서 처리했다. 소셜 버튼·OAuth 및 실제 연결 흐름은 이번 변경 범위에 추가하지 않았다.
- 이메일 열거 방지가 켜져 있으면 `fetchSignInMethodsForEmail`로 가입 여부나 공급자를 사전 확정할 수 없으므로 이 메서드에 중복 방지를 의존하지 않는다. 로그인 실패의 일반적인 이메일/비밀번호 오류 메시지도 유지한다.

## Firebase 콘솔 확인 사항

1. Spark 요금제를 유지한다. 기본 인증 메일을 위해 SMTP 계정·비밀번호·Functions를 설정할 필요가 없다.
2. Authentication → 로그인 제공자의 이메일/비밀번호를 활성화하고 이메일당 하나의 계정 정책을 확인한다.
3. Authentication → 이메일 템플릿에서 이메일 주소 인증 템플릿을 확인한다. 기본 발신자와 기본 링크 처리 화면을 사용한다.
4. 게시글 기능에는 Firestore API 활성화·기본 DB·보안 규칙 적용이 필요하지만, 가입·인증 메일 발송 자체는 Firestore와 독립적이다. Firestore도 무료 할당량 내에서 사용하며 인증 링크를 이유로 Blaze 전환을 요구하지 않는다.

별도의 읽기 전용 Billing API 조회에서 `billingEnabled: false`를 확인했다. 결제 설정은 변경하지 않았다. 초기 Auth 설정의 `CONFIGURATION_NOT_FOUND` 404와 Firestore API 비활성화 403은 초기 설정·활성화 후 해소됐다. 실제 메일 수신 여부는 사용자 확인, 앱 진입과 서버 인증·프로필 상태는 직접 관찰/조회한 결과를 구분해 기록했다. 기존 OTP 서버는 이 채팅에서 배포한 적이 없으며 새로 배포하거나 클라우드 자원을 임의 삭제하지 않았다.

## 검증

```sh
flutter analyze
flutter test
firebase emulators:exec --config firebase.emulators.json --only auth,firestore --project demo-findit 'npm --prefix firebase_tests test'
```

Flutter 테스트는 발송 실패·재발송 제한·인증 확인·토큰 갱신 실패·미인증 화면 차단·프로필 장애 복구를 확인한다. Auth Emulator는 실제 Firebase 기본 API의 중복 가입 거절과 인증 링크 적용 후 토큰 변경을 검증한다. Firestore Emulator는 미인증 CRUD 거절과 인증 플래그 위조 거절을 검증한다. Emulator에서 실제 이메일을 보내거나 실계정을 생성하지 않는다. iPhone 16 Pro 시뮬레이터에서도 네이티브 빌드·Firebase 초기화 성공과 닉네임 → 이메일 → 비밀번호 가입 폼을 확인했다. 실제 계정 가입·메일 수신은 이 확인에 포함하지 않았다.

공식 근거: [비밀번호 가입](https://firebase.google.com/docs/auth/flutter/password-auth), [계정 중복 정책](https://support.google.com/firebase/answer/9134820?hl=en), [계정 연결 오류 처리](https://firebase.google.com/docs/auth/flutter/errors), [인증된 이메일과 공급자 정책](https://firebase.google.com/docs/auth/users/), [Spark 발송 쿼터](https://firebase.google.com/docs/auth/limits).
