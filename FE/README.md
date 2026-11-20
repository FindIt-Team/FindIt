# FindIt

분실물·습득물의 등록, 탐색, 연락·인계, 반환 완료를 지원하는 Flutter Android MVP.

Feature-first를 사용한다. Screen은 UI, Service는 Firebase 통신, Model은 데이터를 담당하며 복잡한 상태에만 Controller를 둔다.

## 현재 구현

- Firebase Core 초기화·실패·재시도 및 프로젝트 설정 검사.
- 이메일 가입·로그인·인증 메일·재전송 제한·비밀번호 재설정 링크·ID 토큰 갱신·로그아웃.
- Auth 닉네임 복구와 users/{uid} 닉네임·가입 시각 저장, 실패 재시도.
- LOST/FOUND 등록·목록·검색·유형/카테고리 필터·상세·내 게시글.
- 같은 문서 ID로 등록 재시도, 서버 시각 저장, 캐시 목록 안내.
- 본인 게시글 수정·삭제·반환 완료와 확인창, 완료 후 홈 제외·내 글 보존.

사진 1장 선택·업로드·교체·제거와 목록/상세 표시를 Supabase Free 비공개 저장소로 추가했다. [사진 저장 구조와 검증](docs/photo-upload.md)을 참고한다. 비밀번호 재설정 링크, 30개씩 확장하는 목록 조회와 서버 분류 필터를 추가했다. 제목 부분 검색은 전체 결과를 유지하며 검색 서버 확장은 별도다. [배포·운영 준비](docs/release-readiness.md)를 참고한다. Figma 기준 7개 화면의 첫 디자인 반영을 적용했다. 원본 로고·SVG 아이콘·Noto Sans KR와 공통 테마를 사용하며 실제 기기 시각 검수는 남아 있다. [디자인 반영 범위](docs/design-implementation.md)를 참고한다.

Firebase Authentication 기본 이메일·비밀번호 가입과 이메일 인증 링크를 사용한다. Spark 요금제에서 사용하며 [인증 정책과 설정](docs/email-verification.md)에 따라 이메일 중복·미인증 접근을 차단한다.

## 실제 Firebase 검증 상태

2026-11-04 기준 findit-340bc의 서울 Standard 기본 Firestore DB 생성과 보안 규칙 배포를 완료했다. 이메일·비밀번호 로그인 활성화와 이메일당 하나의 계정 정책을 확인했다. 실제 가입·메일 수신·링크 인증 후 홈 진입과 서버 프로필 저장, 두 실계정의 게시글 교차 검증을 완료했다. 실제 비관리자 클라이언트에서 타인 글 수정·완료·삭제의 서버 거절도 확인했다. iOS Simulator에서 캐시 조회와 SDK 통신 오류·복구·동일 ID 재시도·중복 방지를 검증했고 Android debug APK 빌드와 임시 ARM64 가상 기기의 설치·Firebase 초기 실행도 확인했다. Android 실계정 시연·실기기와 실제 통신망 단절·절전·백그라운드 검증은 남아 있다. [실서버 검증 기록](docs/live-verification.md), [이메일 인증 기록](docs/email-verification.md), [Firebase 설정](docs/firebase-setup.md)을 참고한다.

2026-11-04 프로젝트 QA에서 사진의 계정 전환·복구·폼 종료 관련 오류 3건을 수정했다. [QA 결과와 남은 검증](docs/qa-2026-11-04.md)을 참고한다.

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

규칙 테스트는 실제 Firebase를 사용하지 않는 demo-findit 로컬 Emulator에서 실행한다.

```sh
npm --prefix firebase_tests ci
firebase emulators:exec --config firebase.emulators.json --only auth,firestore --project demo-findit 'npm --prefix firebase_tests test'
```

Flutter 테스트 92개와 실제 Emulator 테스트 12개(Auth 3개·규칙 9개), 사진 API Deno 테스트 8개를 사용한다. fake_cloud_firestore는 Service 테스트 전용이며 실제 서버 권한 검증은 별도의 Emulator 테스트가 담당한다.

## 문서

- [파일 구조와 파일별 기능](docs/file-guide.md)
- [아키텍처 설명 순서와 발표 예시](docs/architecture-explanation.md)
- [구조와 책임](docs/architecture.md)
- [2026-11-05 코드 리뷰·수정·검증](docs/code-review-2026-11-05.md)
- [필수 요구사항과 구현 위치](docs/requirements-map.md)
- [Firebase 설정·스키마·검증 상태](docs/firebase-setup.md)
- [디자인 보완 사양](docs/design-spec.md)
