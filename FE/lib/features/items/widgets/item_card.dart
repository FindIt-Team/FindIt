import 'package:flutter/material.dart';

import '../../../app/app_theme.dart';
import '../item.dart';
import '../item_service.dart';
import 'item_photo_view.dart';

class ItemBadge extends StatelessWidget {
  const ItemBadge(this.label, {super.key, this.highlight = false});
  final String label;
  final bool highlight;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: highlight ? AppTheme.brandSoft : AppTheme.surface,
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      label,
      style: TextStyle(
        fontSize: 11,
        height: 1.2,
        fontWeight: FontWeight.w700,
        color: highlight ? AppTheme.ink : AppTheme.muted,
      ),
    ),
  );
}

String itemDate(DateTime value) {
  final date = value.toUtc().add(const Duration(hours: 9));
  return '${date.year}.${date.month.toString().padLeft(2, '0')}.${date.day.toString().padLeft(2, '0')}';
}

class ItemCard extends StatelessWidget {
  static const _thumbnailWidth = 88.0;

  const ItemCard({
    super.key,
    required this.item,
    required this.onTap,
    this.actions,
    this.itemService,
  });
  final Item item;
  final VoidCallback onTap;
  final Widget? actions;
  final ItemService? itemService;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppTheme.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: _thumbnailWidth,
                    height: 96,
                    decoration: BoxDecoration(
                      color: AppTheme.surface,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: item.imagePath != null && itemService != null
                        ? ItemPhotoView(
                            path: item.imagePath!,
                            service: itemService!,
                            thumbnailWidth: _thumbnailWidth,
                          )
                        : Icon(
                            switch (item.category) {
                              ItemCategory.electronics =>
                                Icons.devices_outlined,
                              ItemCategory.wallet =>
                                Icons.account_balance_wallet_outlined,
                              ItemCategory.clothing => Icons.checkroom_outlined,
                              ItemCategory.lifestyle =>
                                Icons.inventory_2_outlined,
                              ItemCategory.other => Icons.category_outlined,
                            },
                            color: AppTheme.hint,
                            size: 30,
                          ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            ItemBadge(
                              item.type.label,
                              highlight: item.type == ItemType.found,
                            ),
                            ItemBadge(item.statusLabel),
                          ],
                        ),
                        const SizedBox(height: 7),
                        Text(
                          item.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 7),
                        Text(
                          item.location,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${itemDate(item.occurredAt)} · ${item.category.label}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (actions != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: Column(children: [const Divider(), actions!]),
            ),
        ],
      ),
    ),
  );
}
