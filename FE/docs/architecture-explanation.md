# 아키텍처 설명 가이드

현재 FindIt 구현을 발표하거나 팀원에게 설명할 때 사용할 순서와 예시다. [파일 구조와 역할](file-guide.md)을 옆에 두고, 필요한 파일만 열어 설명한다.

## 첫 문장에서 붙일 이름

**“기능별로 폴더를 나눈 Feature-first 구조에, Screen·Controller·Service의 책임을 분리했습니다.”**

폴더 구성과 코드 책임을 함께 말하면 전달하기 쉽다. auth는 인증, items는 게시글·사진, profile은 마이페이지다. app은 앱 시작·화면 이동·테마, core는 공통 오류·입력 검증을 담당한다. 복잡한 비동기 상태가 있는 기능에 Controller를 두며, 간단한 화면은 Service를 직접 호출한다.

## 3분 설명 순서

| 시간 | 설명할 내용 | 보여 줄 파일 |
|---|---|---|
| 0:00~0:30 | 사용자가 이메일 인증 후 분실·습득 물품을 등록·검색·관리하는 Flutter 앱이라는 점 | README.md, 메인 화면 |
| 0:30~1:00 | auth·items·profile의 기능별 구성과 app·core의 공통 책임 | file-guide.md의 lib 트리 |
| 1:00~1:40 | Screen은 입력/표시, Controller는 상태/작업 순서, Service는 외부 통신, Model은 데이터라는 역할 | item_form_screen.dart, item_form_controller.dart, item_service.dart, item_draft.dart |
| 1:40~2:20 | 물품 등록 한 번을 예로 사진 업로드와 Firestore 저장 흐름 설명 | 아래 등록 흐름 |
| 2:20~3:00 | Firebase 인증·서버 권한 검사, 사진용 Supabase, 오류 복구와 테스트 설명 | auth_gate.dart, firestore.rules, 사진 함수, 테스트 문서 |

처음부터 모든 파일 이름을 나열할 필요는 없다. “사용자가 등록 버튼을 누르면 코드가 어떤 순서로 실행되는가”를 중심으로 설명한 뒤, 파일 트리를 찾아보기 자료로 사용한다.

## 역할을 그림으로 설명하기

```mermaid
flowchart LR
  Screen[Screen: 입력과 화면 표시] --> Controller[Controller: 상태와 작업 순서]
  Controller --> Service[Service: 외부 통신]
  Model[Model: 주고받는 데이터] --- Controller
  Model --- Service
  Service --> Firebase[Firebase: 인증과 게시글]
  Service --> PhotoAPI[Supabase 함수: 사진 처리]
  PhotoAPI --> Storage[비공개 사진 저장소]
```

이 그림은 등록처럼 Controller를 사용하는 대표 흐름이다. 실제 로그인 등의 간단한 화면은 Service를 직접 호출한다. Screen의 입력 컨트롤러·포커스·모달 상태도 그대로 화면이 소유한다.

| 역할 | 쉬운 표현 | 실제 예 |
|---|---|---|
| Screen / Widget | 사용자가 보고 누르는 부분 | ItemFormScreen, ItemCard |
| Controller | 지금 로딩 중인지, 오류가 났는지, 어떤 순서로 처리할지 결정 | ItemFormController, ItemListController |
| Service | Firebase나 사진 API에 실제 요청을 보내는 부분 | AuthService, ItemService, ItemPhotoStorage |
| Model | 코드 사이에서 전달하는 데이터의 형태 | AppUser, Item, ItemDraft, ItemPage |
| 서버 규칙 / 함수 | 앱 외부에서도 적용되는 접근·데이터 검사 | firestore.rules, item-photos/index.ts |

## 대표 사례: 사진을 포함한 물품 등록

```text
사용자가 등록 버튼을 누름
  → ItemFormScreen: 입력한 내용을 ItemDraft로 묶음
  → ItemFormController: 검증·중복 제출 차단·재시도할 게시글 ID 유지
  → ItemService.uploadPhoto / ItemPhotoStorage: Firebase ID 토큰으로 사진 요청
  → Supabase Edge Function: 인증·크기·형식·소유권 검사 후 비공개 Storage 저장
  → ItemService.create: 사진 경로를 포함해 Firestore 트랜잭션으로 게시글 저장
  → Controller가 성공 결과를 전달
  → 화면이 목록으로 돌아가고 등록 결과를 표시
```

사진은 선택 사항이므로 사진이 없으면 사진 전송 단계를 건너뛴다. 사진과 게시글은 서로 다른 저장소에 있어 하나의 트랜잭션으로 묶이지 않는다. 업로드·정리 기록과 재시도를 마련했지만 서버 정기 청소와 완전한 동시성 제어는 후속 과제다.

## 1분 예시 대본

> FindIt은 Flutter로 만든 분실물·습득물 관리 앱입니다. 코드는 인증, 게시글, 마이페이지처럼 기능별로 나눴습니다.
>
> 각 기능에서는 화면 표시와 입력을 Screen이 담당하고, 검색이나 저장처럼 상태가 복잡한 작업은 Controller가 관리합니다. 실제 Firebase와 사진 API 통신은 Service가 담당하고, Item이나 AppUser 같은 Model로 데이터를 주고받습니다.
>
> 예를 들어 물품을 등록하면 화면에서 입력을 모으고, Controller가 입력 검증과 중복 제출을 막은 뒤 Service에 저장을 요청합니다. 사진이 있으면 먼저 비공개 사진 저장소에 올리고, 받은 경로를 게시글과 함께 Firestore에 저장합니다.
>
> 로그인과 이메일 소유 확인은 Firebase Authentication을 사용합니다. 앱에서 인증 상태에 따라 진입을 제한하고, 서버 보안 규칙에서도 인증과 작성자 권한을 검사합니다. 이처럼 화면, 상태, 통신, 서버 권한을 나눠 수정과 테스트가 가능하도록 구성했습니다.

## 설계 선택을 덧붙일 때

- **기능별 폴더:** 게시글 기능을 수정할 때 관련 화면·상태·통신·위젯을 items에서 찾을 수 있다.
- **필요한 곳의 Controller:** 목록 구독과 저장 순서처럼 복잡한 상태를 분리하고, 간단한 화면은 구조를 작게 유지했다.
- **생성자로 서비스 전달:** 화면과 Controller가 사용할 서비스를 전달받아 테스트에서 메모리 서비스를 넣을 수 있다.
- **관리형 백엔드:** Firebase가 인증과 게시글 데이터를, Supabase가 사진 API와 저장소를 맡는다. 서버 기능은 이 관리형 서비스들에서 실행된다.
- **Firebase와 Supabase를 함께 사용하는 이유:** 기존 Firebase 인증·Firestore와 Spark 유지 요구를 보존하면서 사진 저장을 Supabase에 연결했다. Supabase 사용자 계정을 따로 가입시키지 않고 Firebase 토큰을 함수에서 검증한다.
- **인증 완료의 의미:** Firebase Auth 계정은 메일 발송 전에 만들어진다. 앱에서는 미인증 상태를 제한하고, 링크 인증을 확인한 후 프로필 동기화를 마쳐 주요 기능으로 진입한다.
- **UI와 서버 권한:** 본인에게만 수정 버튼을 보여 주는 UI와 별개로 Firestore 규칙·함수에서 실제 요청을 검사한다.
- **오류 처리:** 중복 제출 차단, 같은 ID 재시도, 계정 전환 시 화면 폐기, 사진 정리 실패 보관, 인증 상태 재연결을 예로 든다.
- **검증 근거:** 현재 Flutter 92개·Firebase Emulator 12개·사진 API 8개 테스트가 있다. 실제 기기·실서버 시연 이력과 자동 테스트의 범위는 구분해서 설명한다.

상세 구현과 운영 한계를 질문받으면 [아키텍처](architecture.md), [코드 리뷰](code-review-2026-11-05.md), [배포 준비](release-readiness.md)를 참고한다.
