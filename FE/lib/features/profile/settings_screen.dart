import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../../app/design_widgets.dart';
import '../auth/auth_service.dart';
import '../auth/screens/password_reset_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.authService});

  final AuthService authService;

  @override
  Widget build(BuildContext context) {
    final user = authService.currentUser;
    return Scaffold(
      appBar: AppBar(
        title: const Text('설정'),
        centerTitle: true,
        leading: const DesignBackButton(),
      ),
      body: SafeArea(
        top: false,
        child: user == null
            ? const SizedBox.shrink()
            : ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
                children: [
                  Text('계정 정보', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('가입 이메일'),
                    subtitle: Text(user.email),
                    trailing: Text(
                      user.isEmailVerified ? '인증 완료' : '미인증',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  const Divider(height: 1, color: AppTheme.border),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('비밀번호 재설정'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: user.email.isEmpty
                        ? null
                        : () => Navigator.of(context).push<void>(
                            MaterialPageRoute(
                              builder: (_) => PasswordResetScreen(
                                authService: authService,
                                initialEmail: user.email,
                              ),
                            ),
                          ),
                  ),
                ],
              ),
      ),
    );
  }
}
