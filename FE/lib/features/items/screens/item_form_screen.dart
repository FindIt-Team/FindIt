import 'package:flutter/material.dart';

import '../../../core/feature_placeholder.dart';

class ItemFormScreen extends StatelessWidget {
  const ItemFormScreen({super.key, this.itemId});
  final String? itemId;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(itemId == null ? '물품 등록' : '물품 수정')),
    body: const FeaturePlaceholder(
      icon: Icons.edit_outlined,
      title: '물품 기록',
      description: '물품 정보와 연락·인계 방법을 입력하는 화면을 준비하고 있어요.',
    ),
  );
}
