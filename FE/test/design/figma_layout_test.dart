import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:findit/app/app_router.dart';
import 'package:findit/app/design_widgets.dart';
import 'package:findit/app/find_it_app.dart';
import 'package:findit/features/auth/app_user.dart';
import 'package:findit/features/items/item.dart';

import '../support/fake_auth_service.dart';
import '../support/fake_item_service.dart';

const _previewDir = String.fromEnvironment('FINDIT_PREVIEW_DIR');
const _boundary = ValueKey('design-preview');
const _user = AppUser(
  id: 'a',
  email: 'jiwoo@example.com',
  nickname: '지우님',
  isEmailVerified: true,
);

Future<void> _capture(WidgetTester tester, String name) async {
  expect(tester.takeException(), isNull);
  if (_previewDir.isEmpty) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_boundary),
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    await Directory(_previewDir).create(recursive: true);
    await File(
      '$_previewDir/$name.png',
    ).writeAsBytes(data!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  setUpAll(() async {
    final loader = FontLoader('NotoSansKR')
      ..addFont(rootBundle.load('assets/fonts/NotoSansKR.ttf'));
    await loader.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  });

  Future<void> launch(
    WidgetTester tester,
    FakeAuthService auth,
    FakeItemService items, {
    double width = 393,
    double textScale = 1,
  }) async {
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 852);
    tester.view.padding = const FakeViewPadding(top: 48, bottom: 34);
    addTearDown(tester.view.reset);
    addTearDown(auth.close);
    addTearDown(items.close);
    await tester.pumpWidget(
      RepaintBoundary(
        key: _boundary,
        child: MediaQuery.fromView(
          view: tester.view,
          child: FindItApp(
            itemService: items,
            initializeFirebase: () async {},
            initializeServices: () async => auth,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => precacheImage(
        const AssetImage('assets/figma/logo.png'),
        tester.element(find.byType(FindItApp)),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('Figma 화면: 인증·목록·상세·수정·계정이 렌더링되고 이동한다', (tester) async {
    final auth = FakeAuthService();
    final now = DateTime.utc(2026, 10, 21);
    final items = FakeItemService(
      items: [
        Item(
          id: 'sample',
          authorId: 'a',
          authorNickname: '지우',
          type: ItemType.found,
          category: ItemCategory.electronics,
          title: '흰색 무선 이어폰 케이스',
          description: '성수역 2번 출구 앞 벤치에서 주웠어요.\n케이스만 있고 이어폰은 들어 있지 않아요.',
          location: '성수역 2번 출구',
          occurredAt: now,
          handoffInfo: '역무실에 문의해주세요.',
          status: ItemStatus.open,
          createdAt: now,
          updatedAt: now,
        ),
      ],
    );
    await launch(tester, auth, items);
    await _capture(tester, 'login');
    await tester.tap(find.text('회원가입'));
    await tester.pumpAndSettle();
    await _capture(tester, 'signup');
    auth.setUser(
      const AppUser(
        id: 'pending',
        email: 'recipient@example.com',
        nickname: '가입 대기',
        isEmailVerified: false,
      ),
    );
    await tester.pumpAndSettle();
    await _capture(tester, 'verification-dialog');
    auth.setUser(_user);
    await tester.pumpAndSettle();
    await _capture(tester, 'home');
    await tester.ensureVisible(find.text('흰색 무선 이어폰 케이스'));
    await tester.tap(find.text('흰색 무선 이어폰 케이스'));
    await tester.pumpAndSettle();
    await _capture(tester, 'detail');
    await tester.tap(find.text('수정'));
    await tester.pumpAndSettle();
    await _capture(tester, 'edit');
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('내 게시글'));
    await tester.pumpAndSettle();
    await _capture(tester, 'my-items');
    await tester.tap(find.text('마이페이지'));
    await tester.pumpAndSettle();
    await _capture(tester, 'profile');
  });

  testWidgets('좁은 화면·확대 글꼴·키보드에서 폼과 관리 버튼에 접근할 수 있다', (tester) async {
    final auth = FakeAuthService(user: _user);
    final items = FakeItemService();
    await launch(tester, auth, items, width: 320, textScale: 1.5);
    await _capture(tester, 'narrow-home');
    final navigator = tester.state<NavigatorState>(find.byType(Navigator).last);
    navigator.pushNamed(AppRouter.itemForm);
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 290);
    await tester.pumpAndSettle();
    final handoff = find.byKey(const ValueKey('item-연락받는 방법'));
    await tester.scrollUntilVisible(
      handoff,
      150,
      scrollable: find
          .descendant(
            of: find.byType(ListView).last,
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.enterText(handoff, '담당자에게 확인해주세요.');
    await tester.pumpAndSettle();
    expect(find.text('등록하기').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _capture(tester, 'narrow-keyboard-form');
    expect(find.byType(FieldLabel), findsWidgets);
  });
}
