import 'package:flutter/material.dart';

import 'app_user.dart';
import 'screens/email_verification_screen.dart';
import 'screens/login_screen.dart';
import 'auth_service.dart';
import '../../app/app_router.dart';

/// 세션 변경 시 내부 Navigator를 교체하여 이전 계정의 화면 이력을 제거한다.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key, required this.authService});
  final AuthService authService;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late Stream<AppUser?> _userChanges;

  @override
  void initState() {
    super.initState();
    _userChanges = widget.authService.userChanges();
  }

  @override
  void didUpdateWidget(covariant AuthGate oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.authService != widget.authService) {
      _userChanges = widget.authService.userChanges();
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AppUser?>(
      key: ObjectKey(widget.authService),
      stream: _userChanges,
      initialData: widget.authService.currentUser,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Scaffold(
            body: Center(child: Text('로그인 상태를 확인하지 못했어요.')),
          );
        }
        final user = snapshot.data;
        if (user == null) return const LoginScreen();
        if (!user.isEmailVerified) {
          return const EmailVerificationScreen();
        }
        return _SessionNavigator(key: ValueKey(user.id));
      },
    );
  }
}

class _SessionNavigator extends StatefulWidget {
  const _SessionNavigator({super.key});

  @override
  State<_SessionNavigator> createState() => _SessionNavigatorState();
}

class _SessionNavigatorState extends State<_SessionNavigator> {
  final _navigatorKey = GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) => NavigatorPopHandler<void>(
    onPopWithResult: (_) => _navigatorKey.currentState?.maybePop(),
    child: Navigator(
      key: _navigatorKey,
      onGenerateRoute: AppRouter.onGenerateRoute,
    ),
  );
}
