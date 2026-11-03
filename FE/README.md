# FindIt

분실물·습득물의 등록, 탐색, 연락·인계, 반환 완료를 지원하는 Flutter Android MVP.

Feature-first를 사용한다. Screen은 UI, Service는 Firebase 통신, Model은 데이터를 담당하며 복잡한 상태에만 Controller를 둔다.

## 현재 구현

- Firebase Core 초기화·실패·재시도 및 프로젝트 설정 검사.
- 이메일 가입·로그인·인증 메일·재전송 제한·ID 토큰 갱신·로그아웃.
- Auth 닉네임 복구와 users/{uid} 닉네임·가입 시각 저장, 실패 재시도.
- LOST/FOUND 등록·목록·검색·유형/카테고리 필터·상세·내 게시글.
- 같은 문서 ID로 등록 재시도, 서버 시각 저장, 캐시 목록 안내.
- ItemService의 수정·삭제·반환 완료 트랜잭션과 서버 규칙. 관리 버튼·확인창은 다음 단계다.

사진·Storage·비밀번호 재설정은 P1이다. Figma의 세부 디자인 반영은 기능 검증 후 진행한다.

## 현재 연결 제한

실제 findit-340bc 조회에서 Firestore API 비활성화/미사용 403 응답을 확인했다. Firestore 생성·API 활성화와 검증된 규칙 적용이 필요하다. 실제 서버 데이터 저장·조회와 두 실계정 검증은 완료하지 않았다. [설정 절차](docs/firebase-setup.md)를 따른다.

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
firebase emulators:exec --config firebase.emulators.json --only firestore --project demo-findit 'npm --prefix firebase_tests test'
```

Flutter 테스트 46개와 실제 Emulator 규칙 테스트 7개를 사용한다. fake_cloud_firestore는 Service 테스트 전용이며 실제 서버 권한 검증은 별도의 Emulator 테스트가 담당한다.

## 문서

- [구조와 책임](docs/architecture.md)
- [필수 요구사항과 구현 위치](docs/requirements-map.md)
- [Firebase 설정·스키마·검증 상태](docs/firebase-setup.md)
- [디자인 보완 사양](docs/design-spec.md)
