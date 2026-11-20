import 'package:flutter/material.dart';

import '../../../app/app_theme.dart';
import '../item_service.dart';

class ItemPhotoView extends StatefulWidget {
  const ItemPhotoView({
    super.key,
    required this.path,
    required this.service,
    this.fit = BoxFit.cover,
    this.backgroundColor = AppTheme.surface,
    this.naturalSize = false,
    this.thumbnailWidth,
  });
  final String path;
  final ItemService service;
  final BoxFit fit;
  final Color backgroundColor;
  final bool naturalSize;
  final double? thumbnailWidth;
  @override
  State<ItemPhotoView> createState() => _ItemPhotoViewState();
}

class _ItemPhotoViewState extends State<ItemPhotoView> {
  late Future<String> _url = widget.service.photoUrl(widget.path);
  @override
  void didUpdateWidget(covariant ItemPhotoView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.path != widget.path || oldWidget.service != widget.service) {
      _url = widget.service.photoUrl(widget.path);
    }
  }

  Widget _placeholder(Widget child) =>
      widget.naturalSize ? AspectRatio(aspectRatio: 1, child: child) : child;

  Widget _loading() => _placeholder(
    const Center(
      child: SizedBox.square(
        dimension: 20,
        child: CircularProgressIndicator(strokeWidth: 2),
      ),
    ),
  );

  Widget _failure() => _placeholder(
    Center(
      child: IconButton(
        tooltip: '사진 다시 불러오기',
        icon: const Icon(Icons.broken_image_outlined, color: AppTheme.hint),
        onPressed: () =>
            setState(() => _url = widget.service.photoUrl(widget.path)),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: widget.backgroundColor,
    child: FutureBuilder<String>(
      future: _url,
      builder: (context, snapshot) {
        if (snapshot.hasError) return _failure();
        if (!snapshot.hasData) return _loading();
        final thumbnailWidth = widget.thumbnailWidth;
        return Image.network(
          snapshot.data!,
          fit: widget.fit,
          width: double.infinity,
          height: widget.naturalSize ? null : double.infinity,
          cacheWidth: thumbnailWidth == null
              ? null
              : (thumbnailWidth * MediaQuery.devicePixelRatioOf(context))
                    .ceil(),
          semanticLabel: '물품 사진',
          errorBuilder: (context, error, stackTrace) => _failure(),
          frameBuilder: (context, child, frame, _) =>
              frame == null ? _loading() : child,
        );
      },
    ),
  );
}
