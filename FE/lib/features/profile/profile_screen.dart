import 'package:flutter/material.dart';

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
      child: ListenableBuilder(
        listenable: _action,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text('내 계정', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 24),
            Text(user?.nickname ?? ''),
            Text(user?.email ?? ''),
            const SizedBox(height: 24),
            OutlinedButton(
              onPressed: widget.onShowMyItems,
              child: const Text('내 게시글 보기'),
            ),
            if (_action.error != null)
              Text(
                _action.error!.message,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            FilledButton(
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
