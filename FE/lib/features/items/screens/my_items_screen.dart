import 'package:flutter/material.dart';

import '../../../core/feature_placeholder.dart';

class MyItemsScreen extends StatelessWidget {
  const MyItemsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const FeaturePlaceholder(
      icon: Icons.article_outlined,
      title: '내 물품 기록',
      description: '작성한 글과 반환 상태를 관리하는 화면을 준비하고 있어요.',
    );
  }
}
