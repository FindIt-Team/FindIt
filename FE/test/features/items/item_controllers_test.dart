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
  test('리뷰: 화면 종료 중 구독 취소 오류도 미처리 예외로 전파하지 않는다', () async {
    final cancelled = Completer<void>();
    final stream = StreamController<ItemPage>(onCancel: () => cancelled.future);
    final service = _ControlledItemService()..watch = () => stream.stream;
    addTearDown(service.close);
    addTearDown(stream.close);
    final model = ItemListController(service)..start();
    model.dispose();
    cancelled.completeError(StateError('disposed cancellation failed'));
    await Future<void>.delayed(Duration.zero);
  });
  test('리뷰: 이전 구독 취소 실패가 성공한 새 조회의 오류로 표시되지 않는다', () async {
    final cancelled = Completer<void>();
    final old = StreamController<ItemPage>(onCancel: () => cancelled.future);
    final current = StreamController<ItemPage>();
    final service = _ControlledItemService()..watch = () => old.stream;
    addTearDown(service.close);
    addTearDown(old.close);
    addTearDown(current.close);
    final model = ItemListController(service)..start();
    addTearDown(model.dispose);
    service.watch = () => current.stream;
    model.setFilters(category: ItemCategory.wallet);
    current.add(ItemPage(items: []));
    await Future<void>.delayed(Duration.zero);
    expect(model.error, isNull);
    cancelled.completeError(StateError('old cancellation failed'));
    await Future<void>.delayed(Duration.zero);
    expect(model.error, isNull);
    expect(model.isLoading, isFalse);
  });
  test('30개씩 더 보고 전체 제목 검색·필터 변경·정렬 변경 시 범위를 재설정한다', () async {
    final service = FakeItemService(
      items: [
        for (var i = 0; i < 65; i++)
          Item(
            id: '$i',
            authorId: 'a',
            type: ItemType.found,
            category: i == 0 ? ItemCategory.clothing : ItemCategory.wallet,
            title: i == 0 ? 'Needle' : 'Wallet $i',
            description: '검증 물품',
            location: '검증 장소',
            handoffInfo: '검증용',
            status: ItemStatus.open,
            occurredAt: DateTime.utc(2020),
            createdAt: DateTime.utc(2026).add(Duration(days: i)),
            updatedAt: DateTime.utc(2026),
          ),
      ],
    );
    addTearDown(service.close);
    final model = ItemListController(service)..start();
    addTearDown(model.dispose);
    await Future<void>.delayed(Duration.zero);
    expect(model.items, hasLength(30));
    expect(model.items.first.id, '64');
    expect(model.hasMore, isTrue);
    await model.loadMore();
    await Future<void>.delayed(Duration.zero);
    expect(model.items, hasLength(60));
    await model.loadMore();
    await Future<void>.delayed(Duration.zero);
    expect(model.items, hasLength(65));
    expect(model.hasMore, isFalse);
    model.setFilters(query: 'needle');
    await Future<void>.delayed(const Duration(milliseconds: 370));
    expect(model.items.single.id, '0');
    expect(model.hasMore, isFalse);
    model.setFilters(category: ItemCategory.clothing);
    await Future<void>.delayed(Duration.zero);
    expect(model.items.single.id, '0');
    model.setFilters();
    model.setSort(ItemSort.oldest);
    await Future<void>.delayed(Duration.zero);
    expect(model.items, hasLength(30));
    expect(model.items.first.id, '0');
    expect(model.hasMore, isTrue);
  });
  test('최신순·과거순은 등록 시각을 기준으로 정렬하고 필터·갱신 후에도 유지된다', () async {
    Item sample(String id, int year, ItemCategory category) => Item(
      id: id,
      authorId: 'a',
      type: ItemType.found,
      category: category,
      title: 'Black $id',
      description: '테스트 물품',
      location: '테스트 장소',
      handoffInfo: '검증용',
      status: ItemStatus.open,
      occurredAt: DateTime.utc(2020),
      createdAt: DateTime.utc(year),
      updatedAt: DateTime.utc(year),
    );
    final service = FakeItemService(
      items: [
        sample('new', 2026, ItemCategory.electronics),
        sample('b', 2025, ItemCategory.wallet),
        sample('a', 2025, ItemCategory.electronics),
      ],
    );
    addTearDown(service.close);
    final model = ItemListController(service)..start();
    addTearDown(model.dispose);
    await Future<void>.delayed(Duration.zero);
    expect(model.items.map((item) => item.id), ['new', 'a', 'b']);
    model.setFilters(query: 'black', category: ItemCategory.electronics);
    model.setSort(ItemSort.oldest);
    expect(model.items.map((item) => item.id), ['a', 'new']);
    model.setFilters(query: 'black');
    expect(model.sort, ItemSort.oldest);
    expect(model.items.map((item) => item.id), ['a', 'b', 'new']);
    await service.complete('a');
    await Future<void>.delayed(Duration.zero);
    expect(model.items.map((item) => item.id), ['b', 'new']);
    await model.retry();
    await Future<void>.delayed(Duration.zero);
    expect(model.sort, ItemSort.oldest);
    expect(model.items.map((item) => item.id), ['b', 'new']);
  });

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
  Stream<ItemPage> watchItems({String? authorId, ItemListQuery? options}) =>
      watch();
}
