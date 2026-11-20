import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:findit/app/find_it_app.dart';
import 'package:findit/features/auth/app_user.dart';
import 'package:findit/features/items/screens/my_items_screen.dart';

import '../support/fake_auth_service.dart';
import '../support/fake_item_service.dart';

const _user = AppUser(
  id: 'test-user',
  email: 'test@example.com',
  nickname: '테스트',
  isEmailVerified: true,
);

void main() {
  late FakeItemService items;
  setUp(() => items = FakeItemService());
  tearDown(() => items.close());
  testWidgets('기본 탭에서 각 기능 화면으로 이동할 수 있다', (tester) async {
    final auth = FakeAuthService(user: _user);
    addTearDown(auth.close);
    await tester.pumpWidget(
      FindItApp(
        itemService: items,
        initializeFirebase: () async {},
        initializeServices: () async => auth,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('등록된 물품'), findsOneWidget);
    expect(find.byType(MyItemsScreen, skipOffstage: false), findsNothing);

    await tester.tap(find.text('내 게시글'));
    await tester.pumpAndSettle();
    expect(find.text('내가 남긴 물품 기록이에요.'), findsNothing);
    expect(find.text('어떤 물건을 찾고 있나요?'), findsOneWidget);
    expect(find.text('등록된 물품'), findsNothing);

    await tester.tap(find.text('마이페이지'));
    await tester.pumpAndSettle();
    expect(find.text('테스트'), findsOneWidget);
    expect(find.byType(MyItemsScreen, skipOffstage: false), findsOneWidget);
    expect(find.text('test@example.com'), findsNothing);
    expect(find.text('나의 활동'), findsNothing);
    final logout = find.widgetWithText(OutlinedButton, '로그아웃');
    final navigation = find.byType(NavigationBar);
    expect(
      tester.getTopLeft(navigation).dy - tester.getBottomLeft(logout).dy,
      closeTo(16, 2),
    );

    await tester.tap(find.text('홈'));
    await tester.pumpAndSettle();
    expect(find.text('등록된 물품'), findsOneWidget);
  });

  testWidgets('마이페이지의 프로필에서 닉네임을 저장하고 같은 탭으로 돌아간다', (tester) async {
    final auth = FakeAuthService(user: _user);
    addTearDown(auth.close);
    await tester.pumpWidget(
      FindItApp(
        itemService: items,
        initializeFirebase: () async {},
        initializeServices: () async => auth,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byTooltip('설정'), findsNothing);
    await tester.tap(find.text('마이페이지'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.chevron_right_rounded));
    await tester.pumpAndSettle();
    expect(find.text('프로필 수정'), findsOneWidget);
    final nickname = find.byType(TextFormField);
    expect(
      tester.widget<TextFormField>(nickname).controller!.text,
      _user.nickname,
    );
    await tester.enterText(nickname, '김');
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();
    expect(auth.currentUser?.nickname, _user.nickname);
    expect(find.text('닉네임 항목은 2~10자로 입력해 주세요.'), findsOneWidget);

    await tester.enterText(nickname, '새로운이름');
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();
    expect(find.text('새로운이름'), findsOneWidget);
    expect(find.byTooltip('설정'), findsOneWidget);
    expect(auth.currentUser?.nickname, '새로운이름');
  });

  testWidgets('설정에서 가입 정보를 확인하고 비밀번호를 재설정한다', (tester) async {
    final auth = FakeAuthService(user: _user);
    addTearDown(auth.close);
    await tester.pumpWidget(
      FindItApp(
        itemService: items,
        initializeFirebase: () async {},
        initializeServices: () async => auth,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('마이페이지'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('설정'));
    await tester.pumpAndSettle();
    expect(find.text(_user.email), findsOneWidget);
    expect(find.text('인증 완료'), findsOneWidget);
    expect(find.text('채팅 메시지 미리보기'), findsNothing);

    await tester.tap(find.text('비밀번호 재설정'));
    await tester.pumpAndSettle();
    expect(find.text(_user.email), findsOneWidget);
    await tester.tap(find.text('재설정 링크 보내기'));
    await tester.pumpAndSettle();
    expect(auth.resetEmails, [_user.email]);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
