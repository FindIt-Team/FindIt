import 'package:flutter/material.dart';

import '../item.dart';

class ItemCard extends StatelessWidget {
  const ItemCard({
    super.key,
    required this.item,
    required this.onTap,
    this.actions,
  });
  final Item item;
  final VoidCallback onTap;
  final Widget? actions;

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      onTap: onTap,
      leading: const SizedBox(
        width: 48,
        height: 48,
        child: ColoredBox(
          color: Color(0xFFF3F3F3),
          child: Icon(Icons.inventory_2_outlined),
        ),
      ),
      title: Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        '${item.type.label} · ${item.category.label} · ${item.statusLabel}\n${item.location}',
      ),
      isThreeLine: true,
      trailing: actions ?? const Icon(Icons.chevron_right),
    ),
  );
}
