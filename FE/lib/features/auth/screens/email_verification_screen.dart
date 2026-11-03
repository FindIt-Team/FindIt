import 'dart:async';

import 'package:flutter/material.dart';

import '../auth_service.dart';
import '../controllers/email_verification_controller.dart';

class EmailVerificationScreen extends StatefulWidget {
  const EmailVerificationScreen({super.key, required this.authService});
  final AuthService authService;

  @override
  State<EmailVerificationScreen> createState() =>
      _EmailVerificationScreenState();
}

class _EmailVerificationScreenState extends State<EmailVerificationScreen> {
  late final _controller = EmailVerificationController(widget.authService);
  Timer? _timer;
  bool _sent = false;

  @override
  void initState() {
    super.initState();
    _sendEmail();
  }

  Future<void> _sendEmail() async {
    final sent = await _controller.sendEmail();
    if (!mounted) return;
    setState(() => _sent = sent);
    if (sent) {
      _timer?.cancel();
      _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }
        setState(() {});
        if (_controller.resendDelay == Duration.zero) timer.cancel();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: ListenableBuilder(
              listenable: _controller.action,
              builder: (context, _) {
                final busy = _controller.action.isBusy;
                final seconds = (_controller.resendDelay.inMilliseconds / 1000)
                    .ceil();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Icon(Icons.mark_email_unread_outlined, size: 56),
                    const SizedBox(height: 24),
                    Text(
                      '이메일을 확인해 주세요',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 16),
                    Text(widget.authService.currentUser?.email ?? ''),
                    const SizedBox(height: 8),
                    const Text(
                      '메일의 인증 링크를 누른 뒤 아래 버튼으로 완료 여부를 확인해 주세요. 스팸함도 확인해 주세요.',
                    ),
                    if (_sent) ...[
                      const SizedBox(height: 16),
                      const Text('인증 메일을 보냈어요.'),
                    ],
                    if (_controller.action.error != null) ...[
                      const SizedBox(height: 16),
                      Text(
                        _controller.action.error!.message,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: busy ? null : _controller.checkVerification,
                      child: Text(busy ? '처리 중…' : '인증 완료 확인'),
                    ),
                    TextButton(
                      onPressed: busy || seconds > 0 ? null : _sendEmail,
                      child: Text(
                        seconds > 0 ? '다시 보내기 ($seconds초)' : '인증 메일 다시 보내기',
                      ),
                    ),
                    TextButton(
                      onPressed: busy ? null : _controller.signOut,
                      child: const Text('다른 계정으로 로그인'),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    ),
  );
}
