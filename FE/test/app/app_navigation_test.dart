import '../support/fake_item_service.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:findit/app/find_it_app.dart';
import 'package:findit/features/auth/app_user.dart';

import '../support/fake_auth_service.dart';

void main() {
  late FakeItemService items;
  setUp(() => items = FakeItemService());
  tearDown(() => items.close());
  testWidgets('기본 탭에서 각 기능 화면으로 이동할 수 있다', (tester) async {
    final auth = FakeAuthService(
      user: const AppUser(
        id: 'test-user',
        email: 'test@example.com',
        nickname: '테스트',
        isEmailVerified: true,
      ),
    );
    addTearDown(auth.close);
    await tester.pumpWidget(
      FindItApp(
        itemService: items,
        initializeFirebase: () async {},
        initializeServices: () async => auth,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('분실물·습득물'), findsOneWidget);

    await tester.tap(find.text('내 게시글'));
    await tester.pumpAndSettle();
    expect(find.text('내 물품 기록'), findsOneWidget);
    expect(find.text('분실물·습득물'), findsNothing);

    await tester.tap(find.text('마이페이지'));
    await tester.pumpAndSettle();
    expect(find.text('내 계정'), findsOneWidget);

    await tester.tap(find.text('홈'));
    await tester.pumpAndSettle();
    expect(find.text('분실물·습득물'), findsOneWidget);
  });
}
