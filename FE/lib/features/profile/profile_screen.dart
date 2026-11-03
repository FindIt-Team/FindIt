import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../../app/design_widgets.dart';
import '../../core/async_action.dart';
import '../auth/auth_service.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.authService,
    required this.onShowMyItems,
  });
  final AuthService authService;
  final VoidCallback onShowMyItems;
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _action = AsyncAction();
  @override
  void dispose() {
    _action.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.authService.currentUser;
    return SafeArea(
      top: false,
      child: ListenableBuilder(
        listenable: _action,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppTheme.brandSoft,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Center(child: DesignIcon('profile_user')),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user?.nickname ?? '',
                              style: Theme.of(context).textTheme.headlineSmall,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              user?.email ?? '',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    '내가 남긴 기록을 한곳에서 관리해요.',
                    style: TextStyle(fontSize: 13),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),
            Text('나의 활동', style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 12),
            InkWell(
              onTap: widget.onShowMyItems,
              borderRadius: BorderRadius.circular(12),
              child: const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Row(
                  children: [
                    DesignIcon('profile_files', size: 22),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text('내 게시글 보기', style: TextStyle(fontSize: 16)),
                    ),
                    DesignIcon('chevron_right', size: 20),
                  ],
                ),
              ),
            ),
            const Divider(),
            const SizedBox(height: 32),
            if (_action.error != null)
              Text(
                _action.error!.message,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            OutlinedButton(
              onPressed: _action.isBusy
                  ? null
                  : () => _action.run(widget.authService.signOut),
              child: Text(_action.isBusy ? '로그아웃 중…' : '로그아웃'),
            ),
          ],
        ),
      ),
    );
  }
}
