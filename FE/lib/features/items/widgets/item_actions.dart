import 'package:flutter/material.dart';

import '../item.dart';

class ItemActions extends StatelessWidget {
  const ItemActions({
    super.key,
    required this.item,
    required this.onEdit,
    required this.onDelete,
    this.onComplete,
    this.busy = false,
    this.compact = false,
  });

  final Item item;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback? onComplete;
  final bool busy;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final open = item.status == ItemStatus.open;
    if (compact) {
      return PopupMenuButton<String>(
        tooltip: '게시글 관리',
        enabled: !busy,
        onSelected: (value) {
          if (value == 'edit') {
            onEdit();
          } else {
            onDelete();
          }
        },
        itemBuilder: (_) => [
          if (open) const PopupMenuItem(value: 'edit', child: Text('수정')),
          const PopupMenuItem(value: 'delete', child: Text('삭제')),
        ],
      );
    }
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        if (open)
          OutlinedButton(
            onPressed: busy ? null : onEdit,
            child: const Text('수정'),
          ),
        OutlinedButton(
          onPressed: busy ? null : onDelete,
          child: const Text('삭제'),
        ),
        if (open && onComplete != null)
          FilledButton(
            onPressed: busy ? null : onComplete,
            child: Text(item.type == ItemType.lost ? '물건을 찾았어요' : '주인에게 돌려줬어요'),
          ),
      ],
    );
  }
}

Future<bool> confirmItemAction(
  BuildContext context, {
  required bool delete,
}) async =>
    await showDialog<bool>(
      context: context,
      useRootNavigator: false,
      builder: (context) => AlertDialog(
        title: Text(delete ? '게시글을 삭제할까요?' : '반환 완료로 변경할까요?'),
        content: Text(
          delete ? '삭제한 글은 복구할 수 없어요.' : '완료한 글은 홈 목록에서 제외되고 내 게시글에 남아요.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(delete ? '삭제' : '완료 처리'),
          ),
        ],
      ),
    ) ??
    false;
