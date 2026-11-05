import 'package:flutter/material.dart';

import '../../../app/app_theme.dart';
import '../item_photo.dart';
import '../item_service.dart';
import 'item_photo_view.dart';

class ItemPhotoField extends StatelessWidget {
  const ItemPhotoField({
    super.key,
    required this.service,
    this.photo,
    this.path,
    required this.busy,
    required this.onPick,
    required this.onRemove,
    this.error,
  });
  final ItemService service;
  final SelectedItemPhoto? photo;
  final String? path;
  final bool busy;
  final VoidCallback onPick;
  final VoidCallback onRemove;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final hasPhoto = photo != null || path != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '사진 (선택)',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 10),
        if (hasPhoto)
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: ColoredBox(
              color: AppTheme.surface,
              child: photo != null
                  ? Image.memory(
                      photo!.bytes,
                      fit: BoxFit.contain,
                      width: double.infinity,
                      semanticLabel: '선택한 물품 사진',
                      errorBuilder: (_, _, _) => const Center(
                        child: Text('사진을 표시할 수 없어요. 다시 선택해 주세요.'),
                      ),
                    )
                  : ItemPhotoView(
                      path: path!,
                      service: service,
                      fit: BoxFit.contain,
                      naturalSize: true,
                    ),
            ),
          )
        else
          SizedBox(
            width: double.infinity,
            height: 88,
            child: OutlinedButton.icon(
              key: const ValueKey('item-photo-pick'),
              onPressed: busy ? null : onPick,
              icon: const Icon(Icons.add_photo_alternate_outlined, size: 22),
              label: const Text('사진 추가'),
              style: OutlinedButton.styleFrom(foregroundColor: AppTheme.muted),
            ),
          ),
        if (hasPhoto)
          Row(
            children: [
              TextButton(
                onPressed: busy ? null : onPick,
                child: const Text('사진 변경'),
              ),
              TextButton(
                onPressed: busy ? null : onRemove,
                child: const Text('사진 제거'),
              ),
            ],
          ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              error!,
              style: TextStyle(
                color: Theme.of(context).colorScheme.error,
                fontSize: 12,
              ),
            ),
          ),
      ],
    );
  }
}
