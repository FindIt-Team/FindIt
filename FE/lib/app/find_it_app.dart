import 'package:flutter/material.dart';

import '../features/auth/auth_gate.dart';
import '../features/auth/auth_service.dart';
import '../features/items/item_service.dart';
import 'app_theme.dart';
import 'firebase_initializer.dart' as firebase;
import 'startup_screen.dart';

class FindItApp extends StatefulWidget {
  const FindItApp({
    super.key,
    required this.itemService,
    this.initializeFirebase = firebase.initializeFirebase,
    this.initializeServices,
  });

  final ItemService itemService;
  final Future<void> Function() initializeFirebase;
  final Future<AuthService?> Function()? initializeServices;

  @override
  State<FindItApp> createState() => _FindItAppState();
}

class _FindItAppState extends State<FindItApp> {
  late Future<AuthService?> _startup;
  bool _isStarting = false;

  @override
  void initState() {
    super.initState();
    _startup = _start();
  }

  Future<AuthService?> _start() async {
    _isStarting = true;
    try {
      await widget.initializeFirebase();
      debugPrint('[FindIt] Firebase initialization completed.');
      return await widget.initializeServices?.call();
    } catch (error, stackTrace) {
      debugPrint('[FindIt] App initialization failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      rethrow;
    } finally {
      _isStarting = false;
    }
  }

  void _retry() {
    if (_isStarting) return;
    setState(() {
      _startup = _start();
    });
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'FindIt',
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light,
    home: FutureBuilder<AuthService?>(
      future: _startup,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return StartupScreen(
            message: '앱을 시작하지 못했어요. 다시 시도해 주세요.',
            onRetry: _retry,
          );
        }
        final authService = snapshot.data;
        return authService == null
            ? const StartupScreen()
            : AuthGate(
                authService: authService,
                itemService: widget.itemService,
              );
      },
    ),
  );
}
