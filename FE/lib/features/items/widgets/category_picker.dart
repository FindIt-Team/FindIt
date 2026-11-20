import 'package:flutter/material.dart';

import '../../../app/app_theme.dart';
import '../../../app/design_widgets.dart';
import '../item.dart';

class ItemCategoryField extends StatelessWidget {
  const ItemCategoryField({super.key, this.value, this.onChanged});
  final ItemCategory? value;
  final ValueChanged<ItemCategory>? onChanged;

  @override
  Widget build(BuildContext context) => FormField<ItemCategory>(
    key: ValueKey(value),
    initialValue: value,
    enabled: onChanged != null,
    validator: (category) => category == null ? '카테고리를 선택해 주세요.' : null,
    builder: (state) => Semantics(
      button: true,
      enabled: onChanged != null,
      child: InkWell(
        key: const ValueKey('item-category-picker'),
        borderRadius: BorderRadius.circular(12),
        onTap: onChanged == null
            ? null
            : () async {
                FocusScope.of(context).unfocus();
                final selected = await showModalBottomSheet<ItemCategory>(
                  context: context,
                  showDragHandle: true,
                  useSafeArea: true,
                  isScrollControlled: true,
                  backgroundColor: Colors.white,
                  constraints: BoxConstraints(
                    maxWidth: 480,
                    maxHeight: MediaQuery.sizeOf(context).height * .85,
                  ),
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(24),
                    ),
                  ),
                  builder: (context) => SafeArea(
                    top: false,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            '카테고리 선택',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 16),
                          for (final category in ItemCategory.values)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: ListTile(
                                key: ValueKey('category-${category.name}'),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  side: BorderSide(
                                    color: value == category
                                        ? AppTheme.brandColor
                                        : Colors.transparent,
                                  ),
                                ),
                                selected: value == category,
                                selectedTileColor: AppTheme.brandSoft,
                                title: Text(
                                  category.label,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: value == category
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                    color: AppTheme.ink,
                                  ),
                                ),
                                onTap: () =>
                                    Navigator.of(context).pop(category),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
                if (!context.mounted || !state.mounted || selected == null) {
                  return;
                }
                state.didChange(selected);
                onChanged?.call(selected);
              },
        child: InputDecorator(
          decoration: InputDecoration(
            enabled: onChanged != null,
            errorText: state.errorText,
            suffixIcon: const Padding(
              padding: EdgeInsets.all(16),
              child: DesignIcon('chevron_down', size: 16),
            ),
          ),
          child: Text(
            value?.label ?? '선택',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w400,
              color: value == null ? AppTheme.hint : AppTheme.ink,
            ),
          ),
        ),
      ),
    ),
  );
}
