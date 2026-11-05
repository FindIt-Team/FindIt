import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:findit/app/find_it_app.dart';
import 'package:findit/core/app_exception.dart';
import 'package:findit/features/auth/app_user.dart';
import 'package:findit/features/items/controllers/item_form_controller.dart';
import 'package:findit/features/items/item.dart';
import 'package:findit/features/items/item_draft.dart';
import 'package:findit/features/items/screens/item_detail_screen.dart';
import 'package:findit/features/items/screens/item_form_screen.dart';
import 'package:findit/features/items/widgets/item_type_selector.dart';

import '../../support/fake_auth_service.dart';
import '../../support/fake_item_service.dart';

const _user = AppUser(
  id: 'a',
  email: 'a@example.com',
  nickname: '학생',
  isEmailVerified: true,
);
ItemDraft _draft(String title) => ItemDraft(
  type: ItemType.found,
  category: ItemCategory.electronics,
  title: title,
  description: '물품 특징',
  location: '테스트 장소',
  occurredAt: DateTime.utc(2020),
  handoffInfo: '테스트 담당자에게 확인해 주세요.',
);

void main() {
  testWidgets('홈 정렬 메뉴에서 과거순을 선택하고 탭 전환 후에도 유지한다', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(440, 1200);
    addTearDown(tester.view.reset);
    Item sample(String id, int year) => Item(
      id: id,
      authorId: 'a',
      type: ItemType.lost,
      category: ItemCategory.wallet,
      title: '$id wallet',
      description: '테스트 물품',
      location: '테스트 장소',
      handoffInfo: '검증용',
      status: ItemStatus.open,
      occurredAt: DateTime.utc(2020),
      createdAt: DateTime.utc(year),
      updatedAt: DateTime.utc(year),
    );
    final auth = FakeAuthService(user: _user);
    final items = FakeItemService(
      items: [sample('Older', 2025), sample('Newer', 2026)],
    );
    addTearDown(auth.close);
    addTearDown(items.close);
    await tester.pumpWidget(
      FindItApp(
        itemService: items,
        initializeFirebase: () async {},
        initializeServices: () async => auth,
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('Newer wallet')).dy,
      lessThan(tester.getTopLeft(find.text('Older wallet')).dy),
    );
    await tester.tap(find.byTooltip('정렬 순서'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('과거순'));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('Older wallet')).dy,
      lessThan(tester.getTopLeft(find.text('Newer wallet')).dy),
    );
    await tester.tap(find.text('마이페이지'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('홈'));
    await tester.pumpAndSettle();
    expect(find.text('과거순'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Older wallet')).dy,
      lessThan(tester.getTopLeft(find.text('Newer wallet')).dy),
    );
  });

  testWidgets('빈 캐시는 서버에 글이 없다고 단정하지 않고 연결 상태를 안내한다', (tester) async {
    final auth = FakeAuthService(user: _user);
    final items = _CachedItems();
    addTearDown(auth.close);
    addTearDown(items.close);
    await tester.pumpWidget(
      FindItApp(
        itemService: items,
        initializeFirebase: () async {},
        initializeServices: () async => auth,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('저장된 목록을 확인하고 있어요. 이전 정보일 수 있어요.'), findsOneWidget);
    expect(find.text('아직 등록된 물품이 없어요.'), findsNothing);
  });

  testWidgets('목록의 복합 검색·초기화·상세·내 게시글을 연결한다', (tester) async {
    final auth = FakeAuthService(user: _user);
    final items = FakeItemService();
    addTearDown(auth.close);
    addTearDown(items.close);
    await items.create(authorId: 'a', draft: _draft('Black Earbuds'));
    await items.create(authorId: 'b', draft: _draft('White Earbuds'));
    await tester.pumpWidget(
      FindItApp(
        itemService: items,
        initializeFirebase: () async {},
        initializeServices: () async => auth,
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, ' BLACK ');
    await tester.pumpAndSettle();
    expect(find.text('Black Earbuds'), findsOneWidget);
    expect(find.text('White Earbuds'), findsNothing);
    await tester.ensureVisible(find.text('의류').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('의류').first);
    await tester.pumpAndSettle();
    expect(find.text('검색 결과가 없어요.'), findsOneWidget);
    expect(find.text('검색·필터 초기화'), findsNothing);
    await tester.ensureVisible(find.byTooltip('검색어 지우기'));
    await tester.tap(find.byTooltip('검색어 지우기'));
    await tester.pumpAndSettle();
    expect(find.text('아직 해당 분류의 게시글이 없어요.'), findsOneWidget);
    await tester.ensureVisible(find.text('모든 물품').first);
    await tester.tap(find.text('모든 물품').first);
    await tester.pumpAndSettle();
    await Scrollable.ensureVisible(
      tester.element(find.text('Black Earbuds')),
      alignment: 0.5,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Black Earbuds'));
    await tester.pumpAndSettle();
    expect(find.byType(ItemDetailScreen), findsOneWidget);
    expect(find.text('보관·인계 방법'), findsOneWidget);
    expect(find.text('테스트 담당자에게 확인해 주세요.'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('내 게시글'));
    await tester.pumpAndSettle();
    expect(find.text('Black Earbuds'), findsOneWidget);
    expect(find.text('White Earbuds'), findsNothing);
  });

  testWidgets('FOUND 버튼은 같은 등록 폼에서 초기 유형을 선택하고 저장 후 목록에 반영한다', (tester) async {
    final auth = FakeAuthService(user: _user);
    final items = FakeItemService();
    addTearDown(auth.close);
    addTearDown(items.close);
    await tester.pumpWidget(
      FindItApp(
        itemService: items,
        initializeFirebase: () async {},
        initializeServices: () async => auth,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('습득물 등록'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<ItemTypeSelector>(find.byType(ItemTypeSelector)).value,
      ItemType.found,
    );
    await tester.tap(find.byKey(const ValueKey('item-type-lost')));
    await tester.pumpAndSettle();
    expect(find.text('분실 날짜'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('item-type-found')));
    await tester.pumpAndSettle();
    expect(find.text('습득 날짜'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('item-물품명')), '파란 이어폰');
    await tester.tap(find.byKey(const ValueKey('item-category-picker')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('전자기기').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('item-장소')), '테스트 보관 장소');
    await tester.ensureVisible(find.text('날짜 선택'));
    await tester.tap(find.text('날짜 선택'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('확인'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('item-특징 설명')));
    await tester.enterText(find.byKey(const ValueKey('item-특징 설명')), '파란 케이스');
    await tester.ensureVisible(find.byKey(const ValueKey('item-보관·인계 방법')));
    await tester.enterText(
      find.byKey(const ValueKey('item-보관·인계 방법')),
      '테스트 담당자에게 확인해 주세요.',
    );
    await tester.ensureVisible(find.text('등록하기'));
    await tester.tap(find.text('등록하기'));
    await tester.pumpAndSettle();
    expect(items.createCalls, 1);
    final savedPage = await tester.runAsync(
      () => items.watchItems(authorId: 'a').first,
    );
    expect(savedPage!.items.single.type, ItemType.found);
    expect(find.text('게시글을 등록했어요.'), findsOneWidget);
    await tester.ensureVisible(find.text('파란 이어폰'));
    expect(find.text('파란 이어폰'), findsOneWidget);
  });

  test('저장 실패 후 재시도에는 같은 문서 ID를 사용한다', () async {
    final service = _FailOnceService();
    addTearDown(service.close);
    final controller = ItemFormController(service);
    addTearDown(controller.dispose);
    expect(await controller.save(authorId: 'a', draft: _draft('이어폰')), isFalse);
    expect(await controller.save(authorId: 'a', draft: _draft('이어폰')), isTrue);
    expect(service.ids.length, 2);
    expect(service.ids[0], service.ids[1]);
  });

  testWidgets('저장 지연은 중복 제출·뒤로 가기를 막고 실패 후 입력을 보존해 재시도한다', (tester) async {
    final auth = FakeAuthService(user: _user);
    final items = _DeferredSaveService();
    addTearDown(auth.close);
    addTearDown(items.close);
    await tester.pumpWidget(
      FindItApp(
        itemService: items,
        initializeFirebase: () async {},
        initializeServices: () async => auth,
      ),
    );
    await tester.pumpAndSettle();
    await _openAndFillFoundForm(tester);
    await tester.tap(find.text('등록하기'));
    await tester.pump();
    expect(items.attempts, 1);
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, '저장 중…'))
          .onPressed,
      isNull,
    );
    await tester.tap(find.text('저장 중…'));
    await tester.pageBack();
    await tester.pump(const Duration(seconds: 11));
    expect(find.byType(ItemFormScreen), findsOneWidget);
    expect(items.attempts, 1);
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pump();
    expect(
      find.text('저장 확인이 지연되고 있어요. 새 글을 만들지 않고 결과를 기다리고 있어요.'),
      findsOneWidget,
    );
    expect(find.text('게시글을 등록했어요.'), findsNothing);

    items.first.completeError(
      const AppException(AppErrorCode.unavailable, '인터넷 연결을 확인한 뒤 다시 시도해 주세요.'),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ItemFormScreen), findsOneWidget);
    expect(find.text('인터넷 연결을 확인한 뒤 다시 시도해 주세요.'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, 1200));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextFormField>(find.byKey(const ValueKey('item-물품명')))
          .controller!
          .text,
      '파란 이어폰',
    );
    await tester.tap(find.text('등록하기'));
    await tester.pumpAndSettle();
    expect(items.attempts, 2);
    expect(items.ids[0], items.ids[1]);
    expect(find.byType(ItemFormScreen), findsNothing);
    expect(find.text('파란 이어폰'), findsOneWidget);
    expect(find.text('게시글을 등록했어요.'), findsOneWidget);
  });
}

Future<void> _openAndFillFoundForm(WidgetTester tester) async {
  await tester.tap(find.text('습득물 등록'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byKey(const ValueKey('item-물품명')), '파란 이어폰');
  await tester.tap(find.byKey(const ValueKey('item-category-picker')));
  await tester.pumpAndSettle();
  await tester.tap(find.text('전자기기').last);
  await tester.pumpAndSettle();
  await tester.enterText(find.byKey(const ValueKey('item-장소')), '테스트 보관 장소');
  await tester.ensureVisible(find.text('날짜 선택'));
  await tester.tap(find.text('날짜 선택'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('확인'));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.byKey(const ValueKey('item-특징 설명')));
  await tester.enterText(find.byKey(const ValueKey('item-특징 설명')), '파란 케이스');
  await tester.ensureVisible(find.byKey(const ValueKey('item-보관·인계 방법')));
  await tester.enterText(
    find.byKey(const ValueKey('item-보관·인계 방법')),
    '테스트 담당자에게 확인해 주세요.',
  );
}

class _DeferredSaveService extends FakeItemService {
  final first = Completer<void>();
  final ids = <String?>[];
  int attempts = 0;
  @override
  Future<String> create({
    required String authorId,
    required ItemDraft draft,
    String? itemId,
  }) async {
    attempts++;
    ids.add(itemId);
    if (attempts == 1) await first.future;
    return super.create(authorId: authorId, draft: draft, itemId: itemId);
  }
}

class _FailOnceService extends FakeItemService {
  final ids = <String?>[];
  @override
  Future<String> create({
    required String authorId,
    required ItemDraft draft,
    String? itemId,
  }) async {
    ids.add(itemId);
    if (ids.length == 1) {
      throw const AppException(AppErrorCode.unavailable, '연결 실패');
    }
    return super.create(authorId: authorId, draft: draft, itemId: itemId);
  }
}

class _CachedItems extends FakeItemService {
  @override
  Stream<ItemPage> watchItems({String? authorId, ItemListQuery? options}) =>
      Stream.value(ItemPage(items: [], isFromCache: true));
}
