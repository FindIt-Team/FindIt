import '../support/fake_item_service.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:findit/app/app_router.dart';
import 'package:findit/app/find_it_app.dart';
import 'package:findit/features/auth/app_user.dart';
import 'package:findit/features/auth/screens/email_verification_screen.dart';
import 'package:findit/features/auth/screens/login_screen.dart';
import 'package:findit/features/items/screens/item_detail_screen.dart';

import '../support/fake_auth_service.dart';

const verifiedUser = AppUser(
  id: 'a',
  email: 'a@example.com',
  nickname: '학생 A',
  isEmailVerified: true,
);

void main() {
  late FakeItemService items;
  setUp(() => items = FakeItemService());
  tearDown(() => items.close());
  testWidgets('리뷰: 인증 상태 스트림 실패 후 앱 재시작 없이 다시 연결한다', (tester) async {
    final auth = _RetryAuthService();
    addTearDown(auth.close);
    await tester.pumpWidget(
      FindItApp(
        itemService: items,
        initializeFirebase: () async {},
        initializeServices: () async => auth,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('로그인 상태를 확인하지 못했어요.'), findsOneWidget);
    expect(find.text('등록된 물품'), findsNothing);
    await tester.tap(find.text('다시 시도'));
    await tester.pumpAndSettle();
    expect(find.text('등록된 물품'), findsOneWidget);
    expect(auth.attempts, 2);
  });
  testWidgets('연결 설정 없이는 인증된 홈을 표시하지 않는다', (tester) async {
    await tester.pumpWidget(
      FindItApp(itemService: items, initializeFirebase: () async {}),
    );
    await tester.pumpAndSettle();
    expect(find.text('앱을 시작할 준비가 되지 않았어요.'), findsOneWidget);
    expect(find.text('등록된 물품'), findsNothing);
  });

  testWidgets('로그인과 이메일 인증 상태에 따라 화면을 바꾼다', (tester) async {
    final auth = FakeAuthService();
    addTearDown(auth.close);
    await tester.pumpWidget(
      FindItApp(
        itemService: items,
        initializeFirebase: () async {},
        initializeServices: () async => auth,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);

    auth.setUser(
      const AppUser(
        id: 'a',
        email: 'a@example.com',
        nickname: '학생 A',
        isEmailVerified: false,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(EmailVerificationScreen), findsOneWidget);
    expect(find.text('등록된 물품'), findsNothing);

    auth.setUser(verifiedUser);
    await tester.pumpAndSettle();
    expect(find.text('등록된 물품'), findsOneWidget);

    final navigator = tester.state<NavigatorState>(find.byType(Navigator).last);
    navigator.pushNamed(AppRouter.itemDetail, arguments: 'item-1');
    await tester.pumpAndSettle();
    expect(find.byType(ItemDetailScreen), findsOneWidget);

    await auth.signOut();
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(ItemDetailScreen), findsNothing);
    expect(navigator.mounted, isFalse);
  });

  testWidgets('계정 전환 시 이전 계정의 상세 화면을 제거한다', (tester) async {
    final auth = FakeAuthService(user: verifiedUser);
    addTearDown(auth.close);
    await tester.pumpWidget(
      FindItApp(
        itemService: items,
        initializeFirebase: () async {},
        initializeServices: () async => auth,
      ),
    );
    await tester.pumpAndSettle();
    final navigator = tester.state<NavigatorState>(find.byType(Navigator).last);
    navigator.pushNamed(AppRouter.itemDetail, arguments: 'item-a');
    await tester.pumpAndSettle();

    auth.setUser(
      const AppUser(
        id: 'b',
        email: 'b@example.com',
        nickname: '학생 B',
        isEmailVerified: true,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ItemDetailScreen), findsNothing);
    expect(find.text('등록된 물품'), findsOneWidget);
    expect(navigator.mounted, isFalse);
  });
  testWidgets('시스템 뒤로 가기는 내부 상세 화면에서 목록으로 돌아간다', (tester) async {
    final auth = FakeAuthService(user: verifiedUser);
    addTearDown(auth.close);
    await tester.pumpWidget(
      FindItApp(
        itemService: items,
        initializeFirebase: () async {},
        initializeServices: () async => auth,
      ),
    );
    await tester.pumpAndSettle();
    final navigator = tester.state<NavigatorState>(find.byType(Navigator).last);
    navigator.pushNamed(AppRouter.itemDetail, arguments: 'item-a');
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(ItemDetailScreen), findsNothing);
    expect(find.text('등록된 물품'), findsOneWidget);
  });
}

class _RetryAuthService extends FakeAuthService {
  _RetryAuthService() : super(user: verifiedUser);
  int attempts = 0;
  @override
  Stream<AppUser?> userChanges() => ++attempts == 1
      ? Stream.error(StateError('temporary session stream failure'))
      : Stream.value(currentUser);
}
