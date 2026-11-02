import 'package:flutter/material.dart';

import '../../../core/feature_placeholder.dart';

class ItemDetailScreen extends StatelessWidget {
  const ItemDetailScreen({super.key, required this.itemId});
  final String itemId;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('물품 상세')),
    body: const FeaturePlaceholder(
      icon: Icons.inventory_2_outlined,
      title: '물품 정보',
      description: '물품의 특징과 연락·인계 안내를 확인하는 화면을 준비하고 있어요.',
    ),
  );
}
