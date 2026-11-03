import 'package:flutter/material.dart';

import '../../../core/app_exception.dart';
import '../item.dart';
import '../item_service.dart';

class ItemDetailScreen extends StatefulWidget {
  const ItemDetailScreen({
    super.key,
    required this.itemId,
    required this.itemService,
  });
  final String itemId;
  final ItemService itemService;

  @override
  State<ItemDetailScreen> createState() => _ItemDetailScreenState();
}

class _ItemDetailScreenState extends State<ItemDetailScreen> {
  late Stream<Item?> _item = _watch();
  Stream<Item?> _watch() async* {
    yield* widget.itemService.watchItem(widget.itemId);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('물품 상세')),
    body: StreamBuilder<Item?>(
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
                  onPressed: () => setState(() => _item = _watch()),
                  child: const Text('다시 조회'),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('목록으로'),
                ),
              ],
            ),
          );
        }
        final date = item.occurredAt.toUtc().add(const Duration(hours: 9));
        return ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(
              '${item.type.label} · ${item.category.label} · ${item.statusLabel}',
            ),
            const SizedBox(height: 16),
            Text(item.title, style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 16),
            Text('장소: ${item.location}'),
            Text('날짜: ${date.year}.${date.month}.${date.day}'),
            const SizedBox(height: 24),
            const Text('특징 설명'),
            Text(item.description),
            const SizedBox(height: 24),
            Text(item.type == ItemType.lost ? '연락받는 방법' : '보관·인계 방법'),
            Text(item.handoffInfo),
            const SizedBox(height: 24),
            Text('작성자: ${item.authorNickname}'),
            if (item.status == ItemStatus.completed) ...[
              const SizedBox(height: 16),
              const Text('반환 완료된 물품이에요.'),
            ],
          ],
        );
      },
    ),
  );
}
