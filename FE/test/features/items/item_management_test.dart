import 'dart:async';

import 'package:flutter/material.dart';
import 'package:findit/features/items/widgets/category_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:findit/app/find_it_app.dart';
import 'package:findit/core/app_exception.dart';
import 'package:findit/features/auth/app_user.dart';
import 'package:findit/features/items/item.dart';
import 'package:findit/features/items/item_draft.dart';
import 'package:findit/features/items/screens/item_detail_screen.dart';

import '../../support/fake_auth_service.dart';
import '../../support/fake_item_service.dart';

ItemDraft _draft({String title = '검은 이어폰'}) => ItemDraft(
  type: ItemType.found,
  category: ItemCategory.electronics,
  title: title,
  description: '물품 특징',
  location: '테스트 보관 장소',
  occurredAt: DateTime.utc(2020),
  handoffInfo: '테스트 담당자에게 확인해 주세요.',
);

void main() {
  late FakeAuthService auth;
  late _ManagedItems items;
  late String id;

  Future<void> launch(WidgetTester tester, {bool otherUser = false}) async {
    auth = FakeAuthService(
      user: AppUser(
        id: otherUser ? 'b' : 'a',
        email: 'a@example.com',
        nickname: '학생',
        isEmailVerified: true,
      ),
    );
    items = _ManagedItems();
    addTearDown(auth.close);
    addTearDown(items.close);
    id = await items.create(authorId: 'a', draft: _draft());
    await tester.pumpWidget(
      FindItApp(
        itemService: items,
        initializeFirebase: () async {},
        initializeServices: () async => auth,
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> detail(WidgetTester tester, {bool otherUser = false}) async {
    await launch(tester, otherUser: otherUser);
    await tester.ensureVisible(find.text('검은 이어폰'));
    await tester.tap(find.text('검은 이어폰'));
    await tester.pumpAndSettle();
  }

  Future<void> tapAction(WidgetTester tester, String label) async {
    if (find.text(label).evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        find.text(label),
        250,
        scrollable: find
            .descendant(
              of: find.byType(ListView).last,
              matching: find.byType(Scrollable),
            )
            .first,
      );
    }
    await tester.ensureVisible(find.text(label));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  testWidgets('타인 게시글 상세에는 관리 동작이 없다', (tester) async {
    await detail(tester, otherUser: true);
    await tester.drag(find.byType(ListView).last, const Offset(0, -1000));
    await tester.pumpAndSettle();
    expect(find.text('수정'), findsNothing);
    expect(find.text('삭제'), findsNothing);
    expect(find.text('반환 완료 처리'), findsNothing);
  });

  testWidgets('완료 확인 취소는 저장하지 않고 완료 후 홈에서 제외·내 글에 보존한다', (tester) async {
    await detail(tester);
    await tapAction(tester, '반환 완료 처리');
    expect(find.text('반환 완료로 변경할까요?'), findsOneWidget);
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(items.completeCalls, 0);
    await tapAction(tester, '반환 완료 처리');
    await tester.tap(find.text('완료 처리'));
    await tester.pumpAndSettle();
    expect(items.completeCalls, 1);
    expect(find.text('반환 완료로 변경했어요.'), findsOneWidget);
    expect(find.text('반환 완료된 물품이에요.'), findsOneWidget);
    expect(find.text('수정'), findsNothing);
    expect(find.text('반환 완료 처리'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('검은 이어폰'), findsNothing);
    await tester.tap(find.text('내 게시글'));
    await tester.pumpAndSettle();
    expect(find.text('삭제'), findsOneWidget);
    expect(find.text('수정'), findsNothing);
  });

  testWidgets('수정 폼은 기존 카테고리를 유지하며 변경 내용이 상세에 반영된다', (tester) async {
    await detail(tester);
    await tapAction(tester, '수정');
    expect(
      tester.widget<ItemCategoryField>(find.byType(ItemCategoryField)).value,
      ItemCategory.electronics,
    );
    await tester.tap(find.byKey(const ValueKey('item-category-picker')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('category-wallet')));
    await tester.pumpAndSettle();
    expect(find.text('카테고리 선택'), findsNothing);
    expect(
      tester.widget<ItemCategoryField>(find.byType(ItemCategoryField)).value,
      ItemCategory.wallet,
    );
    await tester.enterText(find.byKey(const ValueKey('item-물품명')), '수정한 이어폰');
    await tapAction(tester, '변경사항 저장');
    expect(items.updateCalls, 1);
    expect(find.byType(ItemDetailScreen), findsOneWidget);
    await tester.ensureVisible(find.text('수정한 이어폰'));
    expect(find.text('수정한 이어폰'), findsOneWidget);
    expect(find.text('지갑·카드'), findsOneWidget);
    expect(find.text('변경사항을 저장했어요.'), findsOneWidget);
  });

  testWidgets('편집 중 완료된 글은 덮어쓰지 않고 최신 상세로 돌아간다', (tester) async {
    await detail(tester);
    await tapAction(tester, '수정');
    await items.complete(id);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('item-물품명')),
      '저장되면 안 되는 변경',
    );
    await tapAction(tester, '변경사항 저장');
    expect(find.byType(ItemDetailScreen), findsOneWidget);
    expect(find.text('완료된 글은 수정할 수 없어요.'), findsOneWidget);
    expect((await items.getItem(id))!.title, '검은 이어폰');
    expect(find.text('변경사항을 저장했어요.'), findsNothing);
  });

  testWidgets('삭제 취소·실패는 상세를 유지하고 성공한 경우에만 목록으로 돌아간다', (tester) async {
    await detail(tester);
    await tapAction(tester, '삭제');
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(items.deleteCalls, 0);
    items.failDelete = true;
    await tapAction(tester, '삭제');
    await tester.tap(find.widgetWithText(FilledButton, '삭제'));
    await tester.pumpAndSettle();
    expect(items.deleteCalls, 1);
    expect(find.byType(ItemDetailScreen), findsOneWidget);
    expect(find.text('삭제 요청에 실패했어요.'), findsOneWidget);
    expect(find.text('게시글을 삭제했어요.'), findsNothing);
    items.failDelete = false;
    await tapAction(tester, '삭제');
    await tester.tap(find.widgetWithText(FilledButton, '삭제'));
    await tester.pumpAndSettle();
    expect(items.deleteCalls, 2);
    expect(find.byType(ItemDetailScreen), findsNothing);
    expect(find.text('게시글을 삭제했어요.'), findsOneWidget);
    expect(await items.getItem(id), isNull);
  });

  testWidgets('삭제 서버 확인 전에는 성공 안내·중복 요청·뒤로 가기를 허용하지 않는다', (tester) async {
    await detail(tester);
    items.deleteBarrier = Completer<void>();
    await tapAction(tester, '삭제');
    await tester.tap(find.widgetWithText(FilledButton, '삭제'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(items.deleteCalls, 1);
    expect(find.text('게시글을 삭제했어요.'), findsNothing);
    expect(
      tester
          .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, '삭제'))
          .onPressed,
      isNull,
    );
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.byType(ItemDetailScreen), findsOneWidget);
    items.deleteBarrier!.complete();
    await tester.pumpAndSettle();
    expect(items.deleteCalls, 1);
    expect(find.text('게시글을 삭제했어요.'), findsOneWidget);
  });

  testWidgets('로그아웃하면 이전 계정의 삭제 확인창도 제거된다', (tester) async {
    await detail(tester);
    await tapAction(tester, '삭제');
    expect(find.byType(AlertDialog), findsOneWidget);
    await auth.signOut();
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('로그인'), findsOneWidget);
    expect(items.deleteCalls, 0);
  });

  testWidgets('내 게시글 카드에서 수정·삭제해도 현재 목록을 유지한다', (tester) async {
    await launch(tester);
    await tester.tap(find.text('내 게시글'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('수정'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('item-물품명')),
      '목록에서 수정한 물품',
    );
    await tapAction(tester, '변경사항 저장');
    expect(find.byType(ItemDetailScreen), findsNothing);
    await tester.ensureVisible(find.text('삭제'));
    expect(find.text('목록에서 수정한 물품'), findsOneWidget);
    await tester.tap(find.text('삭제'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '삭제'));
    await tester.pumpAndSettle();
    expect(find.text('내가 남긴 물품 기록이에요.'), findsNothing);
    expect(find.text('어떤 물건을 찾고 있나요?'), findsOneWidget);
    expect(find.text('게시글을 삭제했어요.'), findsOneWidget);
    expect(find.text('목록에서 수정한 물품'), findsNothing);
  });
}

class _ManagedItems extends FakeItemService {
  int updateCalls = 0;
  int deleteCalls = 0;
  int completeCalls = 0;
  bool failDelete = false;
  Completer<void>? deleteBarrier;

  @override
  Future<void> update({
    required String itemId,
    required ItemDraft draft,
  }) async {
    updateCalls++;
    final item = await getItem(itemId);
    if (item?.status == ItemStatus.completed) {
      throw const AppException(AppErrorCode.conflict, '완료된 글은 수정할 수 없어요.');
    }
    await super.update(itemId: itemId, draft: draft);
  }

  @override
  Future<void> delete(String itemId) async {
    deleteCalls++;
    await deleteBarrier?.future;
    if (failDelete) {
      throw const AppException(AppErrorCode.unavailable, '삭제 요청에 실패했어요.');
    }
    await super.delete(itemId);
  }

  @override
  Future<void> complete(String itemId) async {
    completeCalls++;
    await super.complete(itemId);
  }
}
