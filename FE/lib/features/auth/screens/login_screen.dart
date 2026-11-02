import 'package:flutter/material.dart';

import '../../../core/feature_placeholder.dart';

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: FeaturePlaceholder(
        icon: Icons.lock_outline,
        title: 'FindIt',
        description: '잃어버린 순간부터, 다시 찾는 순간까지.',
      ),
    );
  }
}
