import '../support/fake_item_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:findit/app/find_it_app.dart';
import 'package:findit/features/auth/app_user.dart';

import '../support/fake_auth_service.dart';

const _verifiedUser = AppUser(
  id: 'a',
  email: 'a@example.com',
  nickname: '테스트',
  isEmailVerified: true,
);

void main() {
  late FakeItemService items;
  setUp(() => items = FakeItemService());
  tearDown(() => items.close());
  late FakeAuthService auth;
  setUp(() {
    auth = FakeAuthService(user: _verifiedUser);
  });
  tearDown(() => auth.close());

  testWidgets('Firebase 초기화 이후에만 Service와 기존 화면을 연결한다', (tester) async {
    final order = <String>[];
    await tester.pumpWidget(
      FindItApp(
        itemService: items,
        initializeFirebase: () async {
          order.add('firebase');
        },
        initializeServices: () async {
          order.add('services');
          return auth;
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(order, ['firebase', 'services']);
    expect(find.text('최근 등록된 물품'), findsOneWidget);
  });

  testWidgets('초기화 실패 시 Service에 진입하지 않고 재시도할 수 있다', (tester) async {
    var attempts = 0;
    var serviceLoads = 0;
    await tester.pumpWidget(
      FindItApp(
        itemService: items,
        initializeFirebase: () async {
          attempts++;
          if (attempts == 1) throw StateError('initialization failed');
        },
        initializeServices: () async {
          serviceLoads++;
          return auth;
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('앱을 시작하지 못했어요. 다시 시도해 주세요.'), findsOneWidget);
    expect(serviceLoads, 0);
    expect(find.text('최근 등록된 물품'), findsNothing);

    await tester.tap(find.text('다시 시도'));
    await tester.pumpAndSettle();
    expect(attempts, 2);
    expect(serviceLoads, 1);
    expect(find.text('최근 등록된 물품'), findsOneWidget);
  });

  testWidgets('초기화 이후 Service 구성에 실패해도 오류 화면을 표시한다', (tester) async {
    await tester.pumpWidget(
      FindItApp(
        itemService: items,
        initializeFirebase: () async {},
        initializeServices: () async {
          throw StateError('services not ready');
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('앱을 시작하지 못했어요. 다시 시도해 주세요.'), findsOneWidget);
    expect(find.text('다시 시도'), findsOneWidget);
    expect(find.text('최근 등록된 물품'), findsNothing);
  });

  testWidgets('Firebase 초기화만으로 인증된 화면을 만들지 않는다', (tester) async {
    await tester.pumpWidget(
      FindItApp(itemService: items, initializeFirebase: () async {}),
    );
    await tester.pumpAndSettle();
    expect(find.text('앱을 시작할 준비가 되지 않았어요.'), findsOneWidget);
    expect(find.text('최근 등록된 물품'), findsNothing);
  });

  testWidgets('앱 위젯을 다시 빌드해도 초기화와 Service 구성을 반복하지 않는다', (tester) async {
    var firebaseCalls = 0;
    var serviceCalls = 0;
    Future<void> initializeFirebase() async {
      firebaseCalls++;
    }

    Future<FakeAuthService> initializeServices() async {
      serviceCalls++;
      return auth;
    }

    await tester.pumpWidget(
      FindItApp(
        itemService: items,
        initializeFirebase: initializeFirebase,
        initializeServices: initializeServices,
      ),
    );
    await tester.pumpAndSettle();
    await tester.pumpWidget(
      FindItApp(
        itemService: items,
        initializeFirebase: initializeFirebase,
        initializeServices: initializeServices,
      ),
    );
    await tester.pumpAndSettle();
    expect(firebaseCalls, 1);
    expect(serviceCalls, 1);
    expect(find.text('최근 등록된 물품'), findsOneWidget);
  });
}
