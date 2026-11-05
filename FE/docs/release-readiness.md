# 배포 준비와 운영 점검

## 2026-11-05 변경

- 로그인에서 비밀번호 재설정 화면으로 이동한다. 입력한 이메일을 전달하고, 형식 검증 후 Firebase 기본 재설정 링크를 요청한다. 가입 여부와 관계없이 같은 안내를 표시하며 네트워크 실패는 별도로 안내한다. 성공 후 같은 화면에서 60초 동안 재요청을 막는다. 앱을 통한 비밀번호 입력/변경은 제공하지 않고 Firebase 메일의 링크에서 변경한다. 기존 이메일 인증·가입 완료 게이트는 유지한다.
- Firebase Auth Emulator에서 링크 요청, 잘못된 코드 거절, 새 비밀번호 적용, 코드 재사용 거절, 기존 비밀번호 거절, 같은 UID 로그인까지 검증한다. 유효한 재설정 링크는 메일 소유권 증명이므로 Emulator에서 emailVerified도 true가 됐다. 요청만으로는 로그인되거나 계정이 생성되지 않는다. 실제 메일 수신·링크 시연은 별도다.
- 홈과 내 게시글은 최초 30개(+다음 존재 여부 확인용 1개)를 구독한다. 더 보기는 범위를 30개씩 넓혀 하나의 구독으로 교체한다. 유형·카테고리·홈의 진행 중 상태·내 글 작성자 조건은 Firestore에서 먼저 적용한다. 정렬은 등록 시각과 문서 ID를 사용한다. 조건·정렬 변경 시 조회 범위를 초기화하고 이전 구독의 늦은 이벤트는 무시한다.
- 제목 부분 검색은 350ms 입력 대기 후 선택된 서버 필터의 전체 결과에서 수행한다. Firestore의 기본 쿼리로 전체 부분 검색을 대체할 수 없어 검색 시 limit를 제거한다. 첫 30개에 없는 글도 검색되며 데이터 증가 시 별도 검색 인덱스가 필요하다. 일반 목록의 더 보기도 커서로 이전 페이지를 고정하는 방식이 아니므로 범위 확장 시 앞부분을 재조회할 수 있다.
- 내 게시글 칩의 숫자는 일부 조회 개수를 전체 개수로 오해하지 않도록 제거했다. 정확한 전체 집계가 필요하면 서버 aggregate count를 별도로 설계한다.
- 조회 조합의 복합 인덱스는 firestore.indexes.json으로 관리한다. 앱 배포 전에 인덱스 배포 및 READY 상태를 확인한다. 규칙은 인덱스 배포와 별개이며 이번 인덱스 작업에서 권한을 완화하지 않았다.

실서버 확인: 2026-11-05 findit-340bc의 인덱스 31개 READY를 확인하고, 각 필터·정렬 조합 31개를 Firestore REST runQuery(읽기 전용, 최대 1개, 문서 이름만 선택)로 검증했다. 사용자 게시글을 추가하지 않았다.

## Android 빌드

Gradle을 8.14에서 패치 버전 8.14.4로 갱신하고, AGP 8.11.1과 Kotlin 2.4.21을 유지한다. Firebase Auth 25가 Kotlin 2.4 메타데이터를 사용하므로 Kotlin 2.2.21로 낮추면 컴파일이 실패한다. AGP 기본 lint의 Kotlin 2.2 메타데이터 진단은 android.experimental.lint.version=9.4.1로 lint만 갱신해 해결했다. lint 검사 자체를 비활성화하거나 메타데이터 검사를 무시하지 않는다.

Android Studio에 포함된 JDK 21로 lint를 검증했다. 시스템 기본 JDK 25를 사용한 Gradle 8.14 실행은 실패한다. 빌드 스크립트는 JDK 17/21을 확인하고, JAVA_HOME이 없으면 macOS Android Studio의 JDK를 선택한다. 다른 환경에서는 설치한 JDK 경로를 명시한다.

```sh
bash tool/build_android_release.sh --test --no-pub
```

현재 앱 ID com.example.findit은 사용자 요청에 따라 유지한다. 정식 ID·서명 키는 아직 미정이다. 키가 없으면 테스트 APK는 기존 debug 인증서를 사용한다. key.properties가 있으면 전용 release 서명을 사용한다. 실제 파일·키는 Git ignore 대상이다.

정식 배포 준비 시 android/key.properties.example을 android/key.properties로 복사하고 로컬에서 키 경로·비밀번호·별칭을 입력한다. 비밀번호는 채팅·문서·저장소에 기록하지 않는다. 키는 소유자가 안전하게 생성·백업해야 하며 이번 작업에서는 만들지 않았다.

```sh
bash tool/build_android_release.sh --production --no-pub
```

production 명령은 key.properties가 없으면 빌드 전에 중단한다. Gradle에서도 findit.requireReleaseSigning=true이면 누락된 서명을 거절한다. 이 명령은 앱 ID 확정이나 Play Store 출시 승인을 대신하지 않는다. 서명 인증서가 바뀌면 기존 테스트 앱에 업데이트 설치되지 않을 수 있으므로 데이터 보존/재설치를 사전에 확인한다.

근거: [Firebase 비밀번호 재설정](https://firebase.google.com/docs/auth/flutter/manage-users#send_a_password_reset_email), [Kotlin·Gradle 호환 표](https://kotlinlang.org/docs/gradle-configure-project.html), [lint 버전 별도 지정](https://developer.android.com/develop/ui/compose/tooling/lint), [Gradle 8.14.4 패치](https://docs.gradle.org/8.14.4/release-notes.html), [Gradle Java 호환 표](https://docs.gradle.org/current/userguide/compatibility.html).

## 사진 운영

supabase/operations/photo-storage-audit.sql은 FindIt 전용 버킷의 총 파일 수·용량·경로/MIME/크기 이상·기간별 파일 수와 버킷 설정을 읽는다. 1GiB를 모니터링 예산으로 두고 80%에 경고를 반환한다. 요금제 한도나 외부 전송량·함수 호출량까지 측정하는 쿼리는 아니다.

사용자의 읽기 전용 점검 승인 후 실제 Supabase SQL Editor에서 확인했다. 파일 0개, 총 0바이트, 예산 경고 false이며 버킷은 public=false, file_size_limit=5242880, allowed_mime_types=[image/jpeg,image/png]였다. 현재 정리할 사진은 없다. 파일·정책·버킷 설정을 변경하지 않았다.

오래된 파일은 미사용 파일을 뜻하지 않는다. Supabase에는 Firestore 참조를 직접 확인하는 연결이 없으므로 나이만으로 지우는 cron은 배포하지 않는다. 삭제 후보를 식별하려면 신뢰할 수 있는 서버에서 Firestore items.imagePath 전체 참조와 Storage 목록을 대조해야 한다. 정기 정리 도입에는 서버 인증 수단, 실행 스케줄, 업로드/게시글 저장과 정리의 동시성 설계가 추가로 필요하다. 현재 앱의 정리 재시도는 그대로 유지한다.

## 검증 결과

- 코드 리뷰 후 Flutter 전체 92개, Firebase Emulator 12개(Auth 3개·규칙 9개), Deno 사진 API 8개 통과. 분석 오류 없음, Dart 65개 파일 포맷 변경 없음, git diff --check 통과. 수정 근거는 [코드 리뷰](code-review-2026-11-05.md)를 따른다.
- 목록 회귀는 65개 데이터의 30→60→65개 확장, 동일 시각 정렬, 완료 글 제외, 첫 조회 범위 밖 제목 검색, 필터/정렬 변경을 검증했다.
- 갱신한 lint의 release 분석과 Gradle 8.14.4 최종 release APK 빌드 통과. 최종 빌드에 Kotlin 메타데이터 호환 오류는 없었다. 외부 플러그인의 Java unchecked 안내는 남아 있다.
- production 스크립트와 Gradle 필수 서명 옵션이 키 설정 누락을 거절함을 확인했다. 실제 전용 키로 서명한 결과는 아직 없다.
- 최신 배포 파일: FindIt-1.0.0-20261105-reviewed.apk, 63,570,048바이트. v2 서명 검증 통과, 현재 인증서는 Android Debug다. SHA-256: 838dae73a6e0adb899f5ffc380c8c862ab6f65f4150ea0b28d00042801e57739.
- 사용자가 직접 APK 테스트를 선택했으므로 이 최종 APK의 실기기 설치·인증 이후 동작을 대신 검증하지 않았다.

## 아직 필요한 확인

- 사용자의 Android 실기기 APK 테스트: 실제 메일 수신·가입/인증·로그인/재설정, 사진 선택/권한·5MiB 전송·상세 확대, 수정/완료/삭제, 프로세스 종료·재실행·네트워크 복구.
- 정식 앱 ID와 전용 배포 키 확정 및 Firebase Android 등록 갱신.
- 사용량 모니터링 주기 설정. 서버 정기 정리와 대규모 부분 검색은 아직 완료된 기능으로 간주하지 않는다.
