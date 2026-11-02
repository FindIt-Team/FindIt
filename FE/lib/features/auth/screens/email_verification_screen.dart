import 'package:flutter/material.dart';

import '../../../core/feature_placeholder.dart';

class EmailVerificationScreen extends StatelessWidget {
  const EmailVerificationScreen({super.key});

  @override
  Widget build(BuildContext context) => const Scaffold(
    body: FeaturePlaceholder(
      icon: Icons.mark_email_unread_outlined,
      title: '이메일 인증',
      description: '이메일 인증을 마친 뒤 이용할 수 있어요.',
    ),
  );
}
