import 'package:flutter/material.dart';

import '../../../app/app_theme.dart';
import '../item.dart';

class ItemTypeSelector extends StatelessWidget {
  const ItemTypeSelector({super.key, required this.value, this.onChanged});
  final ItemType value;
  final ValueChanged<ItemType>? onChanged;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: AppTheme.surface,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Padding(
      padding: const EdgeInsets.all(4),
      child: Row(
        children: [
          for (final type in ItemType.values)
            Expanded(
              child: Semantics(
                selected: type == value,
                inMutuallyExclusiveGroup: true,
                button: true,
                enabled: onChanged != null,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  curve: Curves.easeOut,
                  decoration: BoxDecoration(
                    color: type == value ? Colors.white : Colors.transparent,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: type == value
                          ? AppTheme.brandColor
                          : Colors.transparent,
                      width: 1.2,
                    ),
                  ),
                  child: Material(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      key: ValueKey('item-type-${type.name}'),
                      borderRadius: BorderRadius.circular(14),
                      onTap: onChanged == null ? null : () => onChanged!(type),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 14,
                        ),
                        child: Text(
                          type.label,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: type == value
                                ? FontWeight.w600
                                : FontWeight.w400,
                            color: onChanged == null
                                ? AppTheme.hint
                                : type == value
                                ? AppTheme.ink
                                : AppTheme.muted,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}
