import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:findit/core/app_exception.dart';
import 'package:findit/features/items/item.dart';
import 'package:findit/features/items/item_draft.dart';
import 'package:findit/features/items/controllers/item_form_controller.dart';
import 'package:findit/features/items/controllers/item_list_controller.dart';

import '../../support/fake_item_service.dart';

ItemDraft draft(String title, ItemCategory category) => ItemDraft(
  type: ItemType.found,
  category: category,
  title: title,
  description: '테스트용 물품 특징',
  location: '테스트 보관 장소',
  occurredAt: DateTime.utc(2020),
  handoffInfo: '테스트 담당자에게 확인해 주세요.',
);

void main() {
  test('잘못된 입력은 외부 저장 요청 전에 거절한다', () async {
    final service = FakeItemService();
    addTearDown(service.close);
    final model = ItemFormController(service);
    addTearDown(model.dispose);
    expect(
      await model.save(authorId: 'a', draft: draft(' ', ItemCategory.other)),
      isFalse,
    );
    expect(model.action.error, isA<AppException>());
    expect(service.createCalls, 0);
  });

  test('복합 필터를 적용하고 완료 글은 홈에서 제외하되 내 글에는 남긴다', () async {
    final service = FakeItemService();
    addTearDown(service.close);
    final id = await service.create(
      authorId: 'a',
      draft: draft('Black Earbuds', ItemCategory.electronics),
    );
    await service.create(
      authorId: 'b',
      draft: draft('Black Wallet', ItemCategory.wallet),
    );
    await service.complete(id);

    final home = ItemListController(service);
    final mine = ItemListController(service, authorId: 'a', onlyOpen: false);
    addTearDown(home.dispose);
    addTearDown(mine.dispose);
    home.start();
    mine.start();
    await Future<void>.delayed(Duration.zero);
    expect(home.items.map((item) => item.title), ['Black Wallet']);
    expect(mine.items.single.id, id);
    mine.setFilters(
      query: ' EARBUDS ',
      type: ItemType.found,
      category: ItemCategory.electronics,
    );
    expect(mine.items.single.id, id);
    mine.setFilters(category: ItemCategory.clothing);
    expect(mine.items, isEmpty);
  });
  test('조회 시작의 동기 예외도 오류 상태로 전환하고 재시도할 수 있다', () async {
    final service = _ControlledItemService();
    addTearDown(service.close);
    service.watch = () => throw StateError('query setup failed');
    final model = ItemListController(service);
    addTearDown(model.dispose);
    model.start();
    expect(model.isLoading, isFalse);
    expect(model.error, isNotNull);
    service.watch = () => Stream.value(ItemPage(items: <Item>[]));
    await model.retry();
    await Future<void>.delayed(Duration.zero);
    expect(model.isLoading, isFalse);
    expect(model.error, isNull);
    expect(model.items, isEmpty);
  });

  test('스트림 오류 후 재시도는 이전 구독을 취소하고 새 구독을 만든다', () async {
    final service = _ControlledItemService();
    addTearDown(service.close);
    var cancellations = 0;
    final failed = StreamController<ItemPage>(onCancel: () => cancellations++);
    final recovered = StreamController<ItemPage>();
    addTearDown(failed.close);
    addTearDown(recovered.close);
    service.watch = () => failed.stream;
    final model = ItemListController(service);
    addTearDown(model.dispose);
    model.start();
    failed.addError(StateError('offline'));
    await Future<void>.delayed(Duration.zero);
    expect(model.error, isNotNull);
    service.watch = () => recovered.stream;
    await model.retry();
    expect(cancellations, 1);
    expect(model.isLoading, isTrue);
    expect(model.error, isNull);
    recovered.add(ItemPage(items: <Item>[]));
    await Future<void>.delayed(Duration.zero);
    expect(model.isLoading, isFalse);
    expect(model.error, isNull);
  });
}

class _ControlledItemService extends FakeItemService {
  late Stream<ItemPage> Function() watch;

  @override
  Stream<ItemPage> watchItems({String? authorId}) => watch();
}
