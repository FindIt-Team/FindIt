import 'dart:io';
import 'dart:async';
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
import 'package:findit/features/items/widgets/item_photo_view.dart';
import 'package:findit/features/items/screens/item_detail_screen.dart';
import 'package:findit/features/items/screens/item_form_screen.dart';
import '../support/photo_http.dart';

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
    await tester.tap(find.byTooltip('정렬 순서'));
    await tester.pumpAndSettle();
    await _capture(tester, 'sort-menu');
    await tester.tap(find.text('과거순'));
    await tester.pumpAndSettle();
    await _capture(tester, 'home-oldest');
    await tester.ensureVisible(find.text('흰색 무선 이어폰 케이스'));
    await tester.tap(find.text('흰색 무선 이어폰 케이스'));
    await tester.pumpAndSettle();
    await _capture(tester, 'detail');
    await tester.tap(find.text('수정'));
    await tester.pumpAndSettle();
    await _capture(tester, 'edit');
    await tester.tap(find.byKey(const ValueKey('item-date-picker')));
    await tester.pumpAndSettle();
    await _capture(tester, 'date-picker');
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('item-category-picker')));
    await tester.pumpAndSettle();
    await _capture(tester, 'category-picker');
    await tester.tap(find.byKey(const ValueKey('category-electronics')));
    await tester.pumpAndSettle();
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
    showAppNotice(
      tester.state<ScaffoldMessengerState>(
        find.byType(ScaffoldMessenger).first,
      ),
      '반환 완료로 변경했어요.',
    );
    await tester.pumpAndSettle();
    expect(find.text('반환 완료로 변경했어요.'), findsOneWidget);
    await _capture(tester, 'notice');
    tester
        .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger).first)
        .removeCurrentSnackBar();
    await tester.pumpAndSettle();
  });

  testWidgets('세로 사진은 원본 비율의 전체 폭으로 표시되고 전체 화면 확대 및 수정 미리보기를 지원한다', (
    tester,
  ) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawColor(const Color(0xFFEEEAE4), BlendMode.src);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(44, 96, 232, 196),
        const Radius.circular(18),
      ),
      Paint()..color = const Color(0xFF342E2A),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(44, 176, 232, 116),
        const Radius.circular(18),
      ),
      Paint()..color = const Color(0xFF493F38),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(208, 170, 74, 52),
        const Radius.circular(10),
      ),
      Paint()..color = const Color(0xFF67564B),
    );
    canvas.drawCircle(
      const Offset(244, 196),
      7,
      Paint()..color = const Color(0xFFE4B78C),
    );
    final picture = recorder.endRecording();
    final bytes = await tester.runAsync(() async {
      final image = await picture.toImage(320, 400);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      return data!.buffer.asUint8List();
    });
    picture.dispose();
    final clearPhotoFixture = usePhotoFixture(bytes!);
    await tester.runAsync(() async {
      const original = NetworkImage('https://example.com/a/photo/fixture.png');
      for (final image in <ImageProvider<Object>>[
        original,
        const ResizeImage(original, width: 88),
      ]) {
        final ready = Completer<void>();
        final stream = image.resolve(ImageConfiguration.empty);
        final listener = ImageStreamListener(
          (_, _) => ready.complete(),
          onError: (Object error, StackTrace? stack) =>
              ready.completeError(error, stack),
        );
        stream.addListener(listener);
        await ready.future;
        stream.removeListener(listener);
      }
    });
    final now = DateTime.utc(2026, 11, 4);
    final item = Item(
      id: 'photo',
      authorId: 'a',
      authorNickname: '지우',
      type: ItemType.lost,
      category: ItemCategory.wallet,
      title: '검은 반지갑을 찾고 있어요',
      description: '성수역 근처에서 잃어버렸어요.\n안쪽에 작은 이니셜이 있어요.',
      location: '성수역 2번 출구',
      occurredAt: now,
      handoffInfo: '역무실에 맡겨주세요.',
      status: ItemStatus.open,
      createdAt: now,
      updatedAt: now,
      imagePath: 'a/photo/fixture.png',
    );
    final auth = FakeAuthService(user: _user);
    final items = FakeItemService(items: [item]);
    await launch(tester, auth, items);
    final navigator = tester.state<NavigatorState>(find.byType(Navigator).last);
    navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => ItemDetailScreen(
          itemId: item.id,
          itemService: items,
          currentUserId: 'a',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byKey(const ValueKey('item-detail-photo'))),
      const Size(393, 491.25),
    );
    expect(
      tester.widget<ItemPhotoView>(find.byType(ItemPhotoView)).fit,
      BoxFit.contain,
    );
    await _capture(tester, 'photo-detail');
    await tester.tap(find.byKey(const ValueKey('item-detail-photo')));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsOneWidget);
    expect(
      tester.getRect(find.byType(Dialog)),
      const Rect.fromLTWH(0, 0, 393, 852),
    );
    expect(
      tester.widget<Dialog>(find.byType(Dialog)).backgroundColor,
      Colors.black,
    );
    expect(
      tester
          .widget<ItemPhotoView>(
            find.descendant(
              of: find.byType(Dialog),
              matching: find.byType(ItemPhotoView),
            ),
          )
          .fit,
      BoxFit.contain,
    );
    await _capture(tester, 'photo-fullscreen');
    await tester.tap(find.byTooltip('사진 닫기'));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsNothing);
    navigator.push(
      MaterialPageRoute<void>(
        builder: (_) =>
            ItemFormScreen(itemService: items, authorId: 'a', itemId: item.id),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.widget<ItemPhotoView>(find.byType(ItemPhotoView)).fit,
      BoxFit.contain,
    );
    await _capture(tester, 'photo-edit');
    clearPhotoFixture();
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
    final description = find.byKey(const ValueKey('item-특징 설명'));
    await tester.scrollUntilVisible(
      description,
      150,
      scrollable: find
          .descendant(
            of: find.byType(ListView).last,
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.enterText(description, '검은색 지퍼가 달려 있어요.');
    await tester.pumpAndSettle();
    expect(find.text('등록하기').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _capture(tester, 'narrow-keyboard-form');
    expect(find.byType(FieldLabel), findsWidgets);
    tester.view.viewInsets = const FakeViewPadding();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('item-category-picker')),
      -150,
      scrollable: find
          .descendant(
            of: find.byType(ListView).last,
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await Scrollable.ensureVisible(
      tester.element(find.byKey(const ValueKey('item-category-picker'))),
      alignment: .5,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('item-category-picker')));
    await tester.pumpAndSettle();
    await _capture(tester, 'narrow-category-picker');
    await tester.tap(find.byKey(const ValueKey('category-other')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('item-date-picker')),
      150,
      scrollable: find
          .descendant(
            of: find.byType(ListView).last,
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await Scrollable.ensureVisible(
      tester.element(find.byKey(const ValueKey('item-date-picker'))),
      alignment: .5,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('item-date-picker')));
    await tester.pumpAndSettle();
    await _capture(tester, 'narrow-date-picker');
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
  });
}
