import 'package:flutter/material.dart';

import '../../app/app_router.dart';
import '../../app/app_theme.dart';
import '../../app/design_widgets.dart';
import '../../core/async_action.dart';
import '../auth/auth_service.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.authService});
  final AuthService authService;
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _action = AsyncAction();

  Future<void> _editProfile() async {
    final updated = await Navigator.of(
      context,
    ).pushNamed<bool>(AppRouter.profileEdit);
    if (!mounted || updated != true) return;
    setState(() {});
    showAppNotice(ScaffoldMessenger.of(context), '프로필을 저장했어요.');
  }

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
        builder: (context, _) => CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.all(24),
              sliver: SliverToBoxAdapter(
                child: _buildProfileCard(context, user?.nickname),
              ),
            ),
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_action.error case final error?)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          error.message,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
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
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileCard(BuildContext context, String? nickname) => Material(
    color: AppTheme.surface,
    borderRadius: BorderRadius.circular(16),
    clipBehavior: Clip.antiAlias,
    child: Semantics(
      button: true,
      label: '프로필 수정',
      child: InkWell(
        onTap: _action.isBusy ? null : _editProfile,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              const CircleAvatar(
                radius: 28,
                backgroundColor: Colors.white,
                child: DesignIcon('profile_user', size: 28),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  nickname ?? '',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.chevron_right_rounded, color: AppTheme.muted),
            ],
          ),
        ),
      ),
    ),
  );
}
