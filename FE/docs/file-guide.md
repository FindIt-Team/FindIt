# 프로젝트 파일 구조와 기능

FE 폴더를 기준으로 **왼쪽은 파일 구조, 오른쪽은 담당 기능**을 정리한 문서다. build·.dart_tool·node_modules 같은 빌드/패키지 생성물과 개별 이미지 자산은 생략했다.

## 파일 트리

```text
FE/
├── lib/
│   ├── app/
│   │   ├── app_router.dart                                       # 세션 내부 화면 이동
│   │   ├── app_theme.dart                                        # 공통 디자인 설정
│   │   ├── design_widgets.dart                                   # 공통 화면 요소
│   │   ├── find_it_app.dart                                      # 앱 최상위 구성
│   │   ├── firebase_initializer.dart                             # Firebase 초기화
│   │   ├── main_shell.dart                                       # 메인 탭 구성
│   │   └── startup_screen.dart                                   # 시작 오류 안내
│   ├── core/
│   │   ├── app_exception.dart                                    # 사용자용 오류 변환
│   │   ├── async_action.dart                                     # 비동기 작업 상태
│   │   └── text_validators.dart                                  # 문자열 길이 검사
│   ├── features/
│   │   ├── auth/
│   │   │   ├── controllers/
│   │   │   │   ├── email_verification_controller.dart            # 이메일 인증 요청 제어
│   │   │   │   └── sign_up_controller.dart                       # 회원가입 요청 제어
│   │   │   ├── screens/
│   │   │   │   ├── email_verification_screen.dart                # 메일 인증 안내 화면
│   │   │   │   ├── login_screen.dart                             # 로그인 화면
│   │   │   │   ├── nickname_screen.dart                          # 닉네임 복구 화면
│   │   │   │   ├── password_reset_screen.dart                    # 비밀번호 재설정 화면
│   │   │   │   └── sign_up_screen.dart                           # 회원가입 화면
│   │   │   ├── app_user.dart                                     # 앱 사용자 모델
│   │   │   ├── auth_gate.dart                                    # 인증에 따른 화면 분기
│   │   │   ├── auth_service.dart                                 # 인증과 프로필 통신
│   │   │   └── auth_validators.dart                              # 인증 입력 규칙
│   │   ├── items/
│   │   │   ├── controllers/
│   │   │   │   ├── item_form_controller.dart                     # 등록·수정 저장 상태
│   │   │   │   └── item_list_controller.dart                     # 목록 조회 상태
│   │   │   ├── screens/
│   │   │   │   ├── item_detail_screen.dart                       # 물품 상세 화면
│   │   │   │   ├── item_form_screen.dart                         # 물품 등록·수정 화면
│   │   │   │   ├── item_list_screen.dart                         # 홈·내 글 공용 목록 화면
│   │   │   │   └── my_items_screen.dart                          # 내 게시글 진입 화면
│   │   │   ├── widgets/
│   │   │   │   ├── category_picker.dart                          # 카테고리 선택
│   │   │   │   ├── item_actions.dart                             # 본인 글 관리 UI
│   │   │   │   ├── item_card.dart                                # 목록 카드와 상태 표시
│   │   │   │   ├── item_date_field.dart                          # 분실·습득 날짜 선택
│   │   │   │   ├── item_photo_field.dart                         # 사진 입력 영역
│   │   │   │   ├── item_photo_view.dart                          # 저장 사진 표시
│   │   │   │   └── item_type_selector.dart                       # 분실·습득 유형 선택
│   │   │   ├── item.dart                                         # 게시글과 조회 모델
│   │   │   ├── item_draft.dart                                   # 저장할 입력 모델
│   │   │   ├── item_photo.dart                                   # 사진 데이터와 갤러리 선택
│   │   │   ├── item_photo_storage.dart                           # 사진 API 클라이언트
│   │   │   ├── item_service.dart                                 # 게시글과 사진 통신 연결
│   │   │   └── item_validators.dart                              # 게시글 입력 규칙
│   │   └── profile/
│   │       └── profile_screen.dart                               # 마이페이지 화면
│   ├── firebase_options.dart                                     # FlutterFire가 생성한 플랫폼별 Firebase 연결 설정
│   └── main.dart                                                 # 앱 실행 시작점
├── assets/
│   ├── figma/                                                    # 로고·SVG 아이콘 등 화면 디자인 자산
│   └── fonts/                                                    # 앱에서 사용하는 Noto Sans KR 글꼴
├── supabase/
│   ├── functions/
│   │   └── item-photos/
│   │       ├── index.ts                                          # Firebase 토큰을 검증하고 사진 업로드·URL 발급·삭제 처리
│   │       └── index_test.ts                                     # 사진 API 권한·파일 제한·JWT 서명·실패 응답 테스트
│   ├── migrations/
│   │   ├── 202611040001_item_photos.sql                          # 사진용 비공개 Storage 버킷 최초 생성
│   │   └── 202611040002_photo_limit_5mb.sql                      # 사진 버킷의 파일 한도를 5MiB로 변경
│   ├── operations/
│   │   └── photo-storage-audit.sql                               # 사진 개수·용량·형식·버킷 설정을 읽기 전용으로 점검
│   └── config.toml                                               # 프로젝트와 함수 인증 진입 설정
├── firebase_tests/
│   ├── auth.test.mjs                                             # 로컬 Auth Emulator에서 중복 가입·메일 인증·비밀번호 재설정 검증
│   ├── package.json                                              # Firebase Emulator 테스트 명령과 개발 의존성
│   └── rules.test.mjs                                            # 로컬 Firestore Emulator에서 권한·입력·상태 전이·사진 경로 검증
├── test/
│   ├── app/
│   │   ├── app_navigation_test.dart                              # 탭 이동·경로 연결·계정 화면 이동 검증
│   │   ├── app_startup_test.dart                                 # 앱 시작 성공·실패·재시도 검증
│   │   ├── auth_gate_test.dart                                   # 인증 상태 분기·계정 전환·내부 화면 이력·재연결 검증
│   │   └── firebase_initializer_test.dart                        # Firebase 초기화 중복 방지·설정 일치 검사
│   ├── core/
│   │   └── async_action_test.dart                                # 중복 실행 차단·오류 복구·dispose 보호 검증
│   ├── design/
│   │   └── figma_layout_test.dart                                # 디자인 구성·사진 상세·전체보기·작은 화면 검증
│   ├── features/
│   │   ├── auth/
│   │   │   ├── auth_controllers_test.dart                        # 가입·메일 인증 Controller의 입력·대기·오류 검증
│   │   │   ├── auth_screens_test.dart                            # 가입·로그인·메일 안내·프로필 복구 화면 흐름 검증
│   │   │   ├── auth_service_test.dart                            # 인증 SDK 호출·토큰 갱신·프로필 동기화·오류 변환 검증
│   │   │   └── password_reset_test.dart                          # 재설정 화면 진입·입력·메일 요청·실패·대기 검증
│   │   └── items/
│   │       ├── item_controllers_test.dart                        # 목록 필터·정렬·더 보기·구독 취소·저장 상태 검증
│   │       ├── item_date_field_test.dart                         # 달력 선택·취소·기존 날짜 범위 예외 검증
│   │       ├── item_management_test.dart                         # 본인 수정·삭제·완료와 확인창·상태 충돌 검증
│   │       ├── item_photo_test.dart                              # 사진 선택·업로드·계정 분리·복구·정리 실패 검증
│   │       ├── item_screens_test.dart                            # 목록 검색·화면 이동·등록·저장 실패/지연 검증
│   │       └── item_service_test.dart                            # Firestore 문서 변환·트랜잭션·조회 조건·저장 권한 검사
│   └── support/
│       ├── fake_auth_service.dart                                # 화면/Controller 테스트용 메모리 인증 서비스
│       ├── fake_item_service.dart                                # 화면/Controller 테스트용 메모리 게시글 서비스
│       └── photo_http.dart                                       # 실제 인터넷 요청 없이 사진을 표시하는 테스트 응답
├── android/
│   ├── app/
│   │   ├── src/
│   │   │   └── main/
│   │   │       └── AndroidManifest.xml                           # Android 앱 진입점·인터넷 권한·Activity 설정
│   │   ├── build.gradle.kts                                      # Android 앱 ID·SDK 버전·서명·release 빌드 설정
│   │   └── google-services.json                                  # Android Firebase 연결 설정
│   ├── gradle/
│   │   └── wrapper/
│   │       └── gradle-wrapper.properties                         # 프로젝트가 사용할 Gradle 버전 지정
│   ├── key.properties.example                                    # 전용 배포 서명 키 설정의 빈 양식
│   └── settings.gradle.kts                                       # Flutter·Android·Kotlin 빌드 플러그인 버전 설정
├── ios/
│   └── Runner/
│       ├── GoogleService-Info.plist                              # iOS Firebase 연결 설정
│       └── Info.plist                                            # iOS 앱 설정·사진 접근 용도 문구
├── tool/
│   ├── build_android_release.sh                                  # JDK·서명 조건을 확인하고 테스트/정식 APK 빌드
│   ├── firestore_fault_proxy.mjs                                 # 로컬에서 Firestore 통신 실패를 재현하는 테스트 보조 서버
│   ├── live_network_probe.dart                                   # 명시적 debug 플래그로 실행하는 통신 장애·복구 검증 도구
│   ├── live_permission_probe.dart                                # 명시적 debug 플래그로 실행하는 실서버 권한 검증 도구
│   └── live_photo_probe.dart                                     # 명시적 debug 플래그로 실행하는 실제 사진 API 검증 도구
├── docs/
│   ├── architecture-explanation.md                               # 발표 순서·1분 예시 대본·파일 시연 순서 추천
│   ├── architecture.md                                           # 현재 시스템 구성·책임·인증·저장·권한 경계 설명
│   ├── code-review-2026-11-05.md                                 # 코드 리뷰에서 재현한 결함·수정·회귀 검증 기록
│   ├── design-implementation.md                                  # 디자인 반영 범위와 변경 이력
│   ├── design-spec.md                                            # 디자인 화면·스타일·구현 기준
│   ├── email-verification.md                                     # 이메일 인증 정책과 가입 완료 흐름
│   ├── file-guide.md                                             # 현재 문서: 파일 트리와 파일별 담당 기능
│   ├── firebase-setup.md                                         # Firebase 연결·설정·데이터 검증 안내
│   ├── live-verification.md                                      # 실서버·기기에서 직접 확인한 결과
│   ├── photo-upload.md                                           # 사진 업로드 구조·제한·정리·검증 이력
│   ├── qa-2026-11-04.md                                          # 이전 QA에서 확인한 결함과 검증 범위
│   ├── release-readiness.md                                      # 빌드·서명·배포 준비와 남은 운영 과제
│   └── requirements-map.md                                       # 요구 기능과 해당 구현 파일 연결
├── README.md                                                     # 프로젝트 소개·실행 방법·검증 결과·문서 진입점
├── analysis_options.yaml                                         # Dart 정적 분석과 코드 스타일 규칙
├── firebase.emulators.json                                       # 실서비스와 분리한 로컬 Auth/Firestore 테스트 환경
├── firebase.json                                                 # Firebase 프로젝트·규칙·인덱스·플랫폼 연결 설정
├── firestore.indexes.json                                        # 작성자·상태·유형·카테고리·정렬 조합의 조회 인덱스
├── firestore.rules                                               # 이메일 인증·본인 글 권한·필드·상태·사진 경로를 서버에서 검사
├── pubspec.lock                                                  # 해결된 패키지 버전을 고정해 같은 환경 재현
└── pubspec.yaml                                                  # Flutter 패키지·앱 버전·이미지·글꼴 자산 등록
```

## 설명할 때 먼저 열어 볼 파일

| 순서 | 파일 | 설명할 내용 |
|---|---|---|
| 1 | lib/main.dart | 앱 실행 시작점과 서비스 연결 |
| 2 | lib/app/find_it_app.dart | 초기화 성공/실패와 앱 최상위 구성 |
| 3 | lib/features/auth/auth_gate.dart | 로그인·인증·프로필 상태에 따른 진입 제한 |
| 4 | lib/app/main_shell.dart | 홈·내 게시글·마이페이지 구성 |
| 5 | lib/features/items/screens/item_form_screen.dart | 사용자가 물품을 입력하는 화면 |
| 6 | lib/features/items/controllers/item_form_controller.dart | 입력 검증·사진 업로드·문서 저장 순서 |
| 7 | lib/features/items/item_service.dart | 서버 통신과 게시글 트랜잭션 |
| 8 | firestore.rules | 화면 외부에서도 적용되는 실제 권한 검사 |
| 9 | supabase/functions/item-photos/index.ts | Firebase 인증을 이용한 사진 API |

lib/firebase_options.dart는 생성된 설정 파일이다. pubspec.lock도 도구가 관리하는 버전 기록이다. tool의 실서버 검증 도구는 일반 앱의 실행 경로와 구분해 설명한다.

아키텍처를 발표할 때의 추천 명칭·순서·예시 대본은 [아키텍처 설명 가이드](architecture-explanation.md), 구현 세부 사항은 [현재 아키텍처](architecture.md)를 참고한다.
