import 'dart:async';

import 'package:findit/features/items/item_service.dart';
import 'package:findit/features/items/item.dart';
import 'package:findit/features/items/item_draft.dart';
import 'package:findit/features/items/item_photo.dart';

/// 테스트 전용 메모리 저장소. Firebase 서버 권한을 흉내 내지 않는다.
class FakeItemService implements ItemService {
  FakeItemService({List<Item> items = const []}) {
    for (final item in items) {
      _items[item.id] = item;
    }
  }

  final Map<String, Item> _items = {};
  final _changes = StreamController<List<Item>>.broadcast(sync: true);
  int _nextId = 0;
  int createCalls = 0;

  Stream<List<Item>> _watchAll() => Stream.multi((controller) {
    final subscription = _changes.stream.listen(
      controller.add,
      onError: controller.addError,
      onDone: controller.close,
    );
    controller.onCancel = subscription.cancel;
    controller.add(List.unmodifiable(_items.values));
  });

  void _emit() => _changes.add(List.unmodifiable(_items.values));

  @override
  Future<String> uploadPhoto(String itemId, SelectedItemPhoto photo) async =>
      'a/$itemId/${photo.hash}.${photo.contentType == 'image/png' ? 'png' : 'jpg'}';

  @override
  Future<String> photoUrl(String path) async => 'https://example.com/$path';

  @override
  String newItemId() {
    String id;
    do {
      id = 'test-item-${_nextId++}';
    } while (_items.containsKey(id));
    return id;
  }

  @override
  Stream<ItemPage> watchItems({
    String? authorId,
    ItemListQuery? options,
  }) => _watchAll().map((items) {
    final filtered = items
        .where(
          (item) =>
              (authorId == null || item.authorId == authorId) &&
              (options?.onlyOpen != true || item.status == ItemStatus.open) &&
              (options?.type == null || item.type == options!.type) &&
              (options?.category == null || item.category == options!.category),
        )
        .toList();
    if (options != null) {
      filtered.sort((a, b) {
        final result = options.oldestFirst
            ? a.createdAt.compareTo(b.createdAt)
            : b.createdAt.compareTo(a.createdAt);
        return result == 0 ? a.id.compareTo(b.id) : result;
      });
    }
    return ItemPage(
      items: options?.limit == null
          ? filtered
          : filtered.take(options!.limit!).toList(),
      hasMore: options?.limit != null && filtered.length > options!.limit!,
    );
  });

  @override
  Stream<Item?> watchItem(String itemId) => _watchAll().map((items) {
    for (final item in items) {
      if (item.id == itemId) return item;
    }
    return null;
  });

  @override
  Future<Item?> getItem(String itemId) async => _items[itemId];

  @override
  Future<String> create({
    required String authorId,
    required ItemDraft draft,
    String? itemId,
  }) async {
    createCalls++;
    final id = itemId ?? newItemId();
    if (_items.containsKey(id)) return id;
    final now = DateTime.now();
    _items[id] = Item(
      id: id,
      imagePath: draft.imagePath,
      authorId: authorId,
      type: draft.type,
      category: draft.category,
      title: draft.title,
      description: draft.description,
      location: draft.location,
      occurredAt: draft.occurredAt,
      handoffInfo: draft.handoffInfo,
      status: ItemStatus.open,
      createdAt: now,
      updatedAt: now,
    );
    _emit();
    return id;
  }

  Item _replace(Item item, {ItemDraft? draft, ItemStatus? status}) => Item(
    id: item.id,
    authorId: item.authorId,
    authorNickname: item.authorNickname,
    type: draft?.type ?? item.type,
    category: draft?.category ?? item.category,
    title: draft?.title ?? item.title,
    description: draft?.description ?? item.description,
    location: draft?.location ?? item.location,
    occurredAt: draft?.occurredAt ?? item.occurredAt,
    handoffInfo: draft?.handoffInfo ?? item.handoffInfo,
    status: status ?? item.status,
    createdAt: item.createdAt,
    updatedAt: DateTime.now(),
    imageUrl: item.imageUrl,
    imagePath: draft == null ? item.imagePath : draft.imagePath,
  );

  @override
  Future<void> update({
    required String itemId,
    required ItemDraft draft,
  }) async {
    final item = _items[itemId];
    if (item == null) throw StateError('없는 테스트 게시글');
    _items[itemId] = _replace(item, draft: draft);
    _emit();
  }

  @override
  Future<void> delete(String itemId) async {
    _items.remove(itemId);
    _emit();
  }

  @override
  Future<void> complete(String itemId) async {
    final item = _items[itemId];
    if (item == null) throw StateError('없는 테스트 게시글');
    _items[itemId] = _replace(item, status: ItemStatus.completed);
    _emit();
  }

  Future<void> close() => _changes.close();
}
