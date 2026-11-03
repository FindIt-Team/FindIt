import 'package:flutter/material.dart';

import '../../../app/app_router.dart';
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
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(content: Text(delete ? '게시글을 삭제했어요.' : '반환 완료로 변경했어요.')),
    );
  }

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
        appBar: AppBar(title: const Text('물품 상세')),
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
                    final date = item.occurredAt.toUtc().add(
                      const Duration(hours: 9),
                    );
                    return ListView(
                      padding: const EdgeInsets.all(24),
                      children: [
                        Text(
                          '${item.type.label} · ${item.category.label} · ${item.statusLabel}',
                        ),
                        const SizedBox(height: 16),
                        Text(
                          item.title,
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 16),
                        Text('장소: ${item.location}'),
                        Text('날짜: ${date.year}.${date.month}.${date.day}'),
                        const SizedBox(height: 24),
                        const Text('특징 설명'),
                        Text(item.description),
                        const SizedBox(height: 24),
                        Text(
                          item.type == ItemType.lost ? '연락받는 방법' : '보관·인계 방법',
                        ),
                        Text(item.handoffInfo),
                        const SizedBox(height: 24),
                        Text('작성자: ${item.authorNickname}'),
                        if (item.status == ItemStatus.completed) ...[
                          const SizedBox(height: 16),
                          const Text('반환 완료된 물품이에요.'),
                        ],
                        if (item.authorId == widget.currentUserId) ...[
                          const SizedBox(height: 24),
                          ItemActions(
                            item: item,
                            busy: _action.isBusy || _confirming,
                            onEdit: () => Navigator.of(context).pushNamed<bool>(
                              AppRouter.itemForm,
                              arguments: item.id,
                            ),
                            onDelete: () => _manage(delete: true),
                            onComplete: () => _manage(delete: false),
                          ),
                        ],
                      ],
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
