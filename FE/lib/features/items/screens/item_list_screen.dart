import 'package:flutter/material.dart';

import '../../../core/feature_placeholder.dart';

class ItemListScreen extends StatelessWidget {
  const ItemListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const FeaturePlaceholder(
      icon: Icons.search,
      title: '분실물·습득물',
      description: '물품을 검색하고 확인하는 화면을 준비하고 있어요.',
    );
  }
}
