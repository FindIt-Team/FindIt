import 'dart:async';

import 'package:flutter/material.dart';

import '../../../app/app_theme.dart';
import '../../../app/design_widgets.dart';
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
    body: Stack(
      children: [
        const SafeArea(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Align(
              alignment: Alignment.topLeft,
              child: FindItLogo(compact: true),
            ),
          ),
        ),
        const ModalBarrier(color: Color(0x66000000), dismissible: false),
        SafeArea(
          child: Center(
            child: Dialog(
              backgroundColor: Colors.white,
              surfaceTintColor: Colors.transparent,
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 24,
                vertical: 16,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: ListenableBuilder(
                    listenable: _controller.action,
                    builder: (context, _) {
                      final busy = _controller.action.isBusy;
                      final seconds =
                          (_controller.resendDelay.inMilliseconds / 1000)
                              .ceil();
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Center(
                            child: Container(
                              width: 64,
                              height: 64,
                              decoration: const BoxDecoration(
                                color: AppTheme.brandSoft,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.mark_email_unread_outlined,
                                color: AppTheme.brandColor,
                                size: 30,
                              ),
                            ),
                          ),
                          const SizedBox(height: 24),
                          Text(
                            _sent ? '인증 링크를 보냈어요' : '이메일을 확인해 주세요',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _sent
                                ? '아래 이메일로 인증 링크를 보냈어요.'
                                : busy
                                ? '인증 메일을 보내고 있어요.'
                                : '인증 메일 발송 상태를 확인해주세요.',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            widget.authService.currentUser?.email ?? '',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 24),
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: AppTheme.brandSoft,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: const Column(
                              children: [
                                _VerificationStep('1', '메일에서 인증 링크를 눌러주세요.'),
                                Padding(
                                  padding: EdgeInsets.symmetric(vertical: 12),
                                  child: Divider(),
                                ),
                                _VerificationStep(
                                  '2',
                                  'FindIt으로 돌아와 확인을 눌러주세요.',
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            '메일이 보이지 않으면 스팸함도 확인해주세요.',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          if (_controller.action.error != null) ...[
                            const SizedBox(height: 12),
                            Text(
                              _controller.action.error!.message,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                                fontSize: 13,
                              ),
                            ),
                          ],
                          const SizedBox(height: 24),
                          FilledButton(
                            onPressed: busy
                                ? null
                                : _controller.checkVerification,
                            child: Text(busy ? '처리 중…' : '확인'),
                          ),
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: busy || seconds > 0 ? null : _sendEmail,
                            child: Text(
                              seconds > 0
                                  ? '다시 보내기 ($seconds초)'
                                  : '인증 메일 다시 보내기',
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
        ),
      ],
    ),
  );
}

class _VerificationStep extends StatelessWidget {
  const _VerificationStep(this.number, this.message);
  final String number;
  final String message;
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        number,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Text(message, style: const TextStyle(fontSize: 13, height: 1.6)),
      ),
    ],
  );
}
