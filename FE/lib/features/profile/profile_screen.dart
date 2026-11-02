import 'package:flutter/material.dart';

import '../../core/feature_placeholder.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const FeaturePlaceholder(
      icon: Icons.person_outline,
      title: '내 계정',
      description: '계정 정보를 확인하는 화면을 준비하고 있어요.',
    );
  }
}
