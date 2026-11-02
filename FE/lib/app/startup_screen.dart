import 'package:flutter/material.dart';

class StartupScreen extends StatelessWidget {
  const StartupScreen({
    super.key,
    this.onRetry,
    this.message = '앱을 시작할 준비가 되지 않았어요.',
  });
  final VoidCallback? onRetry;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'FindIt',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 16),
                Text(message, textAlign: TextAlign.center),
                if (onRetry != null) ...[
                  const SizedBox(height: 16),
                  FilledButton(onPressed: onRetry, child: const Text('다시 시도')),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
