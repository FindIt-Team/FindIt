import 'package:flutter/material.dart';

import 'app_user.dart';
import '../chat/chat_service.dart';
import '../items/item_service.dart';
import '../../core/app_exception.dart';
import '../../core/async_action.dart';
import 'screens/email_verification_screen.dart';
import 'screens/login_screen.dart';
import 'screens/nickname_screen.dart';
import 'auth_service.dart';
import '../../app/app_router.dart';

/// 세션 변경 시 내부 Navigator를 교체하여 이전 계정의 화면 이력을 제거한다.
class AuthGate extends StatefulWidget {
  const AuthGate({
    super.key,
    required this.authService,
    required this.itemService,
  });
  final ItemService itemService;
  final AuthService authService;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late Stream<AppUser?> _userChanges;
  int _retryRevision = 0;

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
      key: ValueKey((widget.authService, _retryRevision)),
      stream: _userChanges,
      initialData: widget.authService.currentUser,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Scaffold(
            body: SafeArea(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('로그인 상태를 확인하지 못했어요.'),
                    TextButton(
                      onPressed: () => setState(() {
                        _userChanges = widget.authService.userChanges();
                        _retryRevision++;
                      }),
                      child: const Text('다시 시도'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }
        final user = snapshot.data;
        if (user == null) return LoginScreen(authService: widget.authService);
        // Firebase Auth verification must not depend on Firestore availability.
        if (!user.isEmailVerified) {
          return EmailVerificationScreen(
            key: ValueKey(user.id),
            authService: widget.authService,
          );
        }
        if (user.nickname.isEmpty) {
          return NicknameScreen(
            key: ValueKey(user.id),
            authService: widget.authService,
          );
        }
        return _ProfileGate(
          key: ValueKey(user.id),
          user: user,
          authService: widget.authService,
          itemService: widget.itemService,
        );
      },
    );
  }
}

class _SessionNavigator extends StatefulWidget {
  const _SessionNavigator({
    super.key,
    required this.authService,
    required this.itemService,
  });
  final ItemService itemService;
  final AuthService authService;

  @override
  State<_SessionNavigator> createState() => _SessionNavigatorState();
}

class _SessionNavigatorState extends State<_SessionNavigator> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  final _chatService = ChatService();

  @override
  Widget build(BuildContext context) => NavigatorPopHandler<void>(
    onPopWithResult: (_) => _navigatorKey.currentState?.maybePop(),
    child: Navigator(
      key: _navigatorKey,
      onGenerateRoute: (settings) => AppRouter.onGenerateRoute(
        settings,
        authService: widget.authService,
        itemService: widget.itemService,
        chatService: _chatService,
      ),
    ),
  );
}

class _ProfileGate extends StatefulWidget {
  const _ProfileGate({
    super.key,
    required this.user,
    required this.authService,
    required this.itemService,
  });
  final AppUser user;
  final AuthService authService;
  final ItemService itemService;
  @override
  State<_ProfileGate> createState() => _ProfileGateState();
}

class _ProfileGateState extends State<_ProfileGate> {
  late Future<void> _profile = widget.authService.syncProfile();
  final _signOut = AsyncAction();

  @override
  void didUpdateWidget(covariant _ProfileGate oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.user.nickname != widget.user.nickname) {
      _profile = widget.authService.syncProfile();
    }
  }

  @override
  void dispose() {
    _signOut.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
    future: _profile,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      if (snapshot.hasError) {
        return Scaffold(
          body: SafeArea(
            child: Center(
              child: ListenableBuilder(
                listenable: _signOut,
                builder: (context, _) => Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('계정 정보 저장을 마치지 못했어요. 계정은 그대로 유지돼요.'),
                      Text(AppException.from(snapshot.error!).message),
                      if (_signOut.error != null) Text(_signOut.error!.message),
                      FilledButton(
                        onPressed: _signOut.isBusy
                            ? null
                            : () => setState(() {
                                _profile = widget.authService.syncProfile();
                              }),
                        child: const Text('다시 시도'),
                      ),
                      TextButton(
                        onPressed: _signOut.isBusy
                            ? null
                            : () => _signOut.run(widget.authService.signOut),
                        child: const Text('다른 계정으로 로그인'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      }
      return _SessionNavigator(
        key: ValueKey(widget.user.id),
        authService: widget.authService,
        itemService: widget.itemService,
      );
    },
  );
}
