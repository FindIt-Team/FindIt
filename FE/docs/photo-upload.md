# 사진 1장 업로드

Firebase 프로젝트 `findit-340bc`의 Spark 요금제와 기존 Authentication/Firestore를 유지한다. 사진은 Supabase Free 프로젝트 `gptlqmfktwccqchwkmmj`의 비공개 `findit-item-photos` 버킷에 저장한다. Firebase Storage/Cloud Functions와 별도 사용자 가입은 사용하지 않는다.

## 구현

- 등록·수정에서 갤러리 사진 1장 선택, 변경·제거. 미리보기는 고정된 사진 틀 없이 화면 너비에 맞춰 원본 비율의 높이로 표시한다. 사진 없이도 등록 가능.
- 네이티브 선택기로 최대 1280×1280, 품질 80을 요청한다. 결과가 5MiB를 넘거나 JPG/PNG가 아니면 오류를 표시한다. iOS 사진 용도 문구를 추가했으며 카메라·마이크·광범위 Android 파일 권한은 추가하지 않았다.
- 목록 썸네일과 상세 사진 표시. 상세는 상단 전체 폭·원본 비율 높이의 사진, 작성자, 제목·상태·장소·날짜, 설명·연락/인계 안내 순서다. 사진을 누르면 상태 표시줄·하단 안전 영역까지 검은 배경으로 채운 전체 화면에서 확대/이동하고 닫을 수 있다. 최초 표시는 contain으로 원본 비율과 사진 전체를 유지한다. 조회 실패 시 다시 불러오기 버튼. 기존 사진 없는 문서와 호환한다.
- `Item.imagePath` / `ItemDraft.imagePath`에 경로만 저장하고 짧은 수명의 서명 URL은 Firestore에 저장하지 않는다. 경로는 `FirebaseUID/게시글ID/SHA256.jpg 또는 .png`이다.
- 사진 업로드 성공 후 게시글을 저장한다. 동일 폼 재시도는 게시글 ID와 사진 해시를 재사용해 중복 생성을 피한다. 사진 업로드 실패는 게시글 성공으로 표시하지 않는다.
- 수정 시 기존 사진을 기본값으로 유지하고 명시적 제거는 null로 저장한다. 새 경로 저장 성공 뒤 이전 사진을 정리하며, 글 삭제 뒤에도 사진을 정리한다.

## 보안과 서버

`supabase/functions/item-photos/index.ts`의 Edge Function은 Firebase RS256 ID 토큰을 Google 공개 키로 검증한다. 발급자·audience는 `findit-340bc`로 고정하고 만료와 `email_verified`도 확인한다. 관리자 키는 Edge의 기본 환경 변수에서만 읽는다. 앱은 토큰을 얻기 전·후 현재 계정과 업로드/정리 소유자를 확인하고, 계정이 바뀌면 HTTP 전송 전에 중단한다. 앱은 Firebase ID 토큰을 HTTPS 사진 API에 보내며 Supabase 관리자 키·DB 비밀번호·JWT 서명 키를 포함하지 않는다.

Supabase의 legacy JWT 검사는 Firebase 토큰을 받지 못하므로 이 함수에 한해 끈다. 이는 사용자에게 적용 직전 확인을 받고 전환했다. 요청을 익명으로 허용하는 의미가 아니며, 함수 내부의 Firebase 검증을 통과해야 한다. 다른 프로젝트의 인증 설정은 변경하지 않는다. Firebase custom claim 부여나 신규 가입 트리거는 필요하지 않다.

- POST: 인증된 본인의 OPEN 게시글 또는 아직 만들지 않은 ID만 업로드. Firestore REST 조회에 호출자의 토큰을 보내 서버 권한 검사를 거친다.
- GET: 현재 게시글에서 참조하는 사진에만 120초 서명 URL 발급. URL을 가진 사람은 만료 전까지 사진을 볼 수 있으므로 URL을 로그나 문서에 남기지 않는다. 로그아웃이 기존 서명 URL을 즉시 무효화하지는 않는다.
- DELETE: 본인 경로만 삭제하고 현재 글에서 사용 중인 사진은 409로 거절한다.
- 파일 헤더·최대 2048픽셀·5MiB·MIME 형식과 경로를 검사한다. SVG/HTML과 경로 탈출을 허용하지 않는다. 헤더 검사가 완전한 이미지 디코딩이나 악성 파일 검사를 대신하는 것은 아니다.
- 파일명은 서버에서 계산한 해시이므로 덮어쓰지 않는다. 순차 요청 기준 사용자별 100개 물품 폴더, 폴더별 3개 파일로 임시 파일을 제한한다. 이는 강한 동시성 할당량·전체 서비스 사용량 제한을 대신하지 않는다.
- 버킷 자체도 비공개, JPG/PNG·5MiB 제한이며 클라이언트 직접 접근 정책을 추가하지 않는다. `supabase/migrations/202611040001_item_photos.sql`은 최초 버킷 생성용이며, `202611040002_photo_limit_5mb.sql`을 이어 적용해 한도를 5MiB로 늘린다.
- Firestore 규칙은 사진 경로의 작성자·게시글 ID·해시·확장자를 검증한다. 기존 문서의 사진 필드 누락/null을 허용한다. 외부 저장소의 실제 파일 존재 여부까지 Firestore 규칙에서 보장할 수는 없다.

## 정리와 한계

Storage와 Firestore 사이에 원자적 트랜잭션은 없다. 업로드 전에 기기에 정리 대상을 기록해 응답 유실도 추적한다. 저장 중 파일을 지우지 않도록 업로드와 정리는 직렬화하고 임시 사진 정리는 1시간 뒤로 미룬다. 게시글 저장 성공 시 해당 임시 기록을 지운다. 교체·삭제의 정리 대상은 기기에 기록한 후 백그라운드에서 삭제하며 실패는 다음 목록 진입/변경 시 재시도한다. API도 사용 중인 사진 삭제를 거절한다.

앱 삭제·기기 분실·Firestore 작업 직후 강제 종료 등으로 파일이 남을 수 있으므로 완전한 서버 정기 청소를 보장하지 않는다. Free 저장 공간 1GB와 전송/함수 한도, 비활동 일시 중지를 운영 시 확인해야 한다. 사진 원본의 메타데이터 완전 제거는 별도로 보장하지 않는다.

2026-11-05 사용자 승인 후 실제 SQL Editor에서 파일 0개·총 0바이트와 비공개/JPG·PNG/5MiB 버킷 설정을 확인했다. 재사용 가능한 읽기 전용 점검은 supabase/operations/photo-storage-audit.sql에 있다. 서버 정기 정리는 [운영 준비](release-readiness.md)의 미완료 항목으로 관리한다.

Android 프로세스 종료 시 선택 결과는 선택 전에 기록한 UID·게시글 ID·선택 식별자가 일치하는 폼에서만 `retrieveLostData`로 한 번 복구한다. 소유 정보가 없는 이전 캐시는 자동 복구하지 않는다. 복구/선택 기록 처리는 직렬화하며 복구 중에는 다른 사진 선택을 막는다. 입력한 텍스트/편집 경로 자체의 영구 초안 복구는 제공하지 않는다. 실제 Android 기기에서 사진 선택·권한·프로세스 복구 검증은 남아 있다.

## 검증과 재배포

Flutter 테스트, Deno API 테스트와 Firebase Emulator 규칙 테스트를 사용한다. 소유권·크기/MIME·경로 위조·사용 중 사진 삭제 차단·삭제 실패 보관·계정 분리·동일 ID 재시도·선택 취소를 검사한다.

```sh
flutter test
flutter analyze
FINDIT_PHOTO_TEST=true npx --yes deno test --node-modules-dir=none --allow-env --allow-net supabase/functions/item-photos/index_test.ts
firebase emulators:exec --config firebase.emulators.json --only auth,firestore --project demo-findit 'npm --prefix firebase_tests test'
```

배포한 함수의 코드와 버킷 설정은 Supabase 대시보드에서 확인한다. CLI를 사용하려면 사용자 본인의 Supabase 로그인이 필요하다. 앱의 기본 URL은 위 프로젝트이며 테스트 대상을 바꿀 경우 `--dart-define=FINDIT_PHOTO_URL=...`을 사용한다. Firebase 규칙은 `firebase deploy --only firestore:rules --project findit-340bc`로 배포한다.

실서버 검증 도구는 debug 전용 `tool/live_photo_probe.dart`이며, 기존 인증 완료 세션과 자체 생성한 테스트 게시글·작은 PNG만 사용한다. 일반 앱 실행에서는 작동하지 않는다. 2026-11-04 iOS Simulator의 기존 인증 완료 세션으로 실제 업로드·동일 사진 재시도·Firestore 참조 저장·서명 URL 다운로드와 바이트 일치·교체·제거·삭제 정리를 확인했다. 익명/위조 토큰은 401, 사용 중 사진 삭제는 409, 타인 경로 삭제는 403, 교체된 사진의 URL 요청은 404였다. 자체 생성한 게시글 삭제와 Supabase 버킷에 파일이 남지 않은 것을 확인했다. 서명 검증 보강 버전을 재배포한 뒤에는 읽기 전용 모드로 실제 Firebase 토큰 수락 및 익명/위조 토큰 거절을 다시 확인했다. 실제 iOS 갤러리 선택기 열림도 확인했으며 사용자의 사진은 선택/업로드하지 않았다.

이후 사용자 요청으로 앱·Edge Function·실제 버킷의 한도를 5MiB(5,242,880바이트)로 늘렸다. 정확히 5MiB 허용·1바이트 초과 거절을 Dart/Deno 경계 테스트로 확인하고 저장된 버킷 5MB 설정을 재확인했다. 앞선 실서버 업로드 시연은 작은 PNG를 사용했으며 5MiB 파일의 실제 전송 시연과 구분한다.

최종 Flutter 테스트 79개, Deno 사진 API 테스트 8개, Firebase Emulator 테스트 11개와 정적 분석을 통과했다. Deno 테스트는 실제 RSA 서명을 사용해 서명 변조·발급자·프로젝트·만료·인증 플래그·발급 시각을 검증한다. Android debug APK와 iOS Simulator 빌드가 성공했다. Android 실제 갤러리/기기 테스트는 남아 있다.


사진 중심 상세 UI 변경 후 Flutter 테스트 79개와 정적 분석을 통과했다. 세로 사진이 전체 폭·원본 비율 높이로 표시되는지, 전체 화면 확대 열기·닫기, 수정 시 원본 전체 미리보기와 선택 취소/제거, 기존 게시글 완료·수정·삭제 및 좁은 화면 동작을 확인했다. 화면 렌더링은 생성한 지갑 그림 테스트 데이터를 사용하며 실제 사용자 사진을 사용하지 않는다.
