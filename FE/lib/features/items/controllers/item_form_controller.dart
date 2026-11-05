import '../../../core/app_exception.dart';
import '../../../core/async_action.dart';
import '../item_service.dart';
import '../item_draft.dart';
import '../item_validators.dart';
import '../item_photo.dart';

class ItemFormController {
  ItemFormController(this._service);
  final ItemService _service;
  final action = AsyncAction();
  String? savedItemId;
  String? _pendingItemId;

  Future<bool> save({
    required ItemDraft draft,
    required String authorId,
    String? itemId,
    SelectedItemPhoto? photo,
  }) => action.run(() async {
    savedItemId = null;
    final error = ItemValidators.draft(draft);
    if (error != null) throw AppException(AppErrorCode.validation, error);
    if (itemId == null && authorId.trim().isEmpty) {
      throw const AppException(AppErrorCode.validation, '로그인이 필요해요.');
    }
    if (itemId == null) _pendingItemId ??= _service.newItemId();
    final targetId = itemId ?? _pendingItemId!;
    final savedDraft = photo == null
        ? draft
        : draft.withImagePath(await _service.uploadPhoto(targetId, photo));
    if (action.isDisposed) return;
    if (itemId == null) {
      final id = await _service.create(
        authorId: authorId,
        draft: savedDraft,
        itemId: _pendingItemId,
      );
      if (!action.isDisposed) savedItemId = id;
    } else {
      await _service.update(itemId: itemId, draft: savedDraft);
      if (!action.isDisposed) savedItemId = itemId;
    }
  });
  void dispose() => action.dispose();
}
