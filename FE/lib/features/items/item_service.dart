import 'item.dart';
import 'item_draft.dart';

/// 게시글 저장·조회 경계.
abstract interface class ItemService {
  Stream<List<Item>> watchItems({String? authorId});
  Stream<Item?> watchItem(String itemId);
  Future<String> create({required String authorId, required ItemDraft draft});
  Future<void> update({required String itemId, required ItemDraft draft});
  Future<void> delete(String itemId);
  Future<void> complete(String itemId);
}
