import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/app_router.dart';
import '../../../app/app_theme.dart';
import '../../../app/design_widgets.dart';
import '../widgets/item_card.dart';
import '../widgets/item_photo_view.dart';
import '../../../core/app_exception.dart';
import '../../../core/async_action.dart';
import '../item.dart';
import '../item_service.dart';
import '../widgets/item_actions.dart';

class ItemDetailScreen extends StatefulWidget {
  const ItemDetailScreen({
    super.key,
    required this.itemId,
    required this.itemService,
    required this.currentUserId,
  });
  final String itemId;
  final ItemService itemService;
  final String currentUserId;

  @override
  State<ItemDetailScreen> createState() => _ItemDetailScreenState();
}

class _ItemDetailScreenState extends State<ItemDetailScreen> {
  late Stream<Item?> _item = _watch();
  final _action = AsyncAction();
  bool _confirming = false;

  Stream<Item?> _watch() async* {
    yield* widget.itemService.watchItem(widget.itemId);
  }

  Future<void> _manage({required bool delete}) async {
    if (_confirming || _action.isBusy) return;
    setState(() => _confirming = true);
    final confirmed = await confirmItemAction(context, delete: delete);
    if (!mounted) return;
    setState(() => _confirming = false);
    if (!confirmed) return;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final success = await _action.run(
      () => delete
          ? widget.itemService.delete(widget.itemId)
          : widget.itemService.complete(widget.itemId),
    );
    if (!mounted || !success) return;
    if (delete) navigator.pop();
    showAppNotice(messenger, delete ? '게시글을 삭제했어요.' : '반환 완료로 변경했어요.');
  }

  void _showPhoto(Item item) {
    if (_action.isBusy || _confirming) return;
    showDialog<void>(
      context: context,
      useRootNavigator: false,
      useSafeArea: false,
      builder: (context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light.copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: Colors.black,
          systemNavigationBarDividerColor: Colors.black,
          systemNavigationBarContrastEnforced: false,
        ),
        child: Dialog.fullscreen(
          backgroundColor: Colors.black,
          child: SafeArea(
            child: Stack(
              children: [
                Positioned.fill(
                  child: InteractiveViewer(
                    minScale: 1,
                    maxScale: 4,
                    child: ItemPhotoView(
                      path: item.imagePath!,
                      service: widget.itemService,
                      fit: BoxFit.contain,
                      backgroundColor: Colors.black,
                    ),
                  ),
                ),
                Positioned(
                  top: 8,
                  right: 12,
                  child: IconButton.filled(
                    tooltip: '사진 닫기',
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.black54,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildItem(
    BuildContext context,
    Item item, {
    required bool mine,
    required bool open,
    required bool busy,
  }) => Column(
    children: [
      Expanded(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            if (item.imagePath != null)
              Semantics(
                button: true,
                label: '물품 사진 크게 보기',
                child: GestureDetector(
                  onTap: () => _showPhoto(item),
                  child: Stack(
                    key: const ValueKey('item-detail-photo'),
                    children: [
                      ItemPhotoView(
                        path: item.imagePath!,
                        service: widget.itemService,
                        fit: BoxFit.contain,
                        naturalSize: true,
                      ),
                      Positioned(
                        right: 16,
                        bottom: 16,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Colors.black38,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Padding(
                            padding: EdgeInsets.all(8),
                            child: Icon(
                              Icons.fullscreen_rounded,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const CircleAvatar(
                        radius: 20,
                        backgroundColor: AppTheme.surface,
                        child: Icon(
                          Icons.person_outline_rounded,
                          color: AppTheme.muted,
                          size: 23,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.authorNickname.isEmpty
                                  ? '작성자'
                                  : item.authorNickname,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (mine)
                              const Text(
                                '내가 쓴 게시글',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.muted,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  const Divider(height: 1),
                  const SizedBox(height: 24),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      ItemBadge(
                        item.type.label,
                        highlight: item.type == ItemType.found,
                      ),
                      ItemBadge(item.statusLabel),
                      Text(
                        item.category.label,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    item.title,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 16),
                  _Information('map_pin', item.location),
                  const SizedBox(height: 8),
                  _Information(
                    'calendar',
                    '${itemDate(item.occurredAt)} ${item.type.label}',
                  ),
                  const SizedBox(height: 24),
                  Text(
                    item.description,
                    style: const TextStyle(fontSize: 15, height: 1.7),
                  ),
                  const SizedBox(height: 28),
                  const Divider(height: 1),
                  const SizedBox(height: 24),
                  Text(
                    item.type == ItemType.lost ? '연락받는 방법' : '보관·인계 방법',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    item.handoffInfo,
                    style: const TextStyle(fontSize: 14, height: 1.7),
                  ),
                  const SizedBox(height: 20),
                  if (!open)
                    const Text(
                      '반환 완료된 물품이에요.',
                      style: TextStyle(fontSize: 13, color: AppTheme.muted),
                    ),
                  if (mine && open)
                    OutlinedButton(
                      onPressed: busy ? null : () => _manage(delete: false),
                      child: const Text('반환 완료 처리'),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      if (mine)
        Container(
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: AppTheme.border)),
          ),
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 12),
          child: Row(
            children: [
              if (open) ...[
                Expanded(
                  child: FilledButton(
                    onPressed: busy
                        ? null
                        : () => Navigator.of(context).pushNamed<bool>(
                            AppRouter.itemForm,
                            arguments: item.id,
                          ),
                    child: const Text('수정'),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: OutlinedButton(
                  onPressed: busy ? null : () => _manage(delete: true),
                  child: const Text('삭제'),
                ),
              ),
            ],
          ),
        ),
    ],
  );

  @override
  void dispose() {
    _action.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _action,
    builder: (context, _) => PopScope(
      canPop: !_action.isBusy,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('물품 상세'),
          centerTitle: true,
          leading: DesignBackButton(enabled: !_action.isBusy),
        ),
        body: SafeArea(
          child: Column(
            children: [
              if (_action.isBusy) const LinearProgressIndicator(),
              if (_action.isBusy)
                const Padding(
                  padding: EdgeInsets.all(8),
                  child: Text('서버 확인이 끝날 때까지 기다려 주세요.'),
                ),
              if (_action.error != null)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    _action.error!.message,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              Expanded(
                child: StreamBuilder<Item?>(
                  stream: _item,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(AppException.from(snapshot.error!).message),
                            TextButton(
                              onPressed: () => setState(() => _item = _watch()),
                              child: const Text('다시 조회'),
                            ),
                          ],
                        ),
                      );
                    }
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final item = snapshot.data;
                    if (item == null) {
                      return Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text('삭제되었거나 아직 불러오지 못한 게시글이에요.'),
                            TextButton(
                              onPressed: _action.isBusy
                                  ? null
                                  : () => setState(() => _item = _watch()),
                              child: const Text('다시 조회'),
                            ),
                            TextButton(
                              onPressed: _action.isBusy
                                  ? null
                                  : () => Navigator.of(context).pop(),
                              child: const Text('목록으로'),
                            ),
                          ],
                        ),
                      );
                    }
                    final mine = item.authorId == widget.currentUserId;
                    final open = item.status == ItemStatus.open;
                    final busy = _action.isBusy || _confirming;
                    return _buildItem(
                      context,
                      item,
                      mine: mine,
                      open: open,
                      busy: busy,
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Information extends StatelessWidget {
  const _Information(this.icon, this.text);
  final String icon;
  final String text;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      DesignIcon(icon, size: 16),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          text,
          style: const TextStyle(fontSize: 13, color: AppTheme.muted),
        ),
      ),
    ],
  );
}
