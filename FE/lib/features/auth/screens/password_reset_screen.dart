import 'dart:async';

import 'package:flutter/material.dart';

import '../../../app/app_theme.dart';
import '../../../app/design_widgets.dart';
import '../../../core/async_action.dart';
import '../auth_service.dart';
import '../auth_validators.dart';

class PasswordResetScreen extends StatefulWidget {
  const PasswordResetScreen({
    super.key,
    required this.authService,
    this.initialEmail = '',
  });

  final AuthService authService;
  final String initialEmail;

  @override
  State<PasswordResetScreen> createState() => _PasswordResetScreenState();
}

class _PasswordResetScreenState extends State<PasswordResetScreen> {
  final _form = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.initialEmail);
  final _action = AsyncAction();
  bool _sent = false;
  DateTime? _resendAt;
  Timer? _timer;

  int get _secondsLeft {
    final milliseconds =
        _resendAt?.difference(DateTime.now()).inMilliseconds ?? 0;
    return milliseconds <= 0 ? 0 : (milliseconds / 1000).ceil();
  }

  Future<void> _send() async {
    if (_secondsLeft > 0 || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final success = await _action.run(
      () => widget.authService.sendPasswordResetEmail(_email.text),
    );
    if (!mounted || !success) return;
    setState(() {
      _sent = true;
      _resendAt = DateTime.now().add(const Duration(seconds: 60));
    });
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      setState(() {});
      if (_secondsLeft == 0) timer.cancel();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _email.dispose();
    _action.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('비밀번호 재설정'),
      centerTitle: true,
      leading: const DesignBackButton(),
    ),
    body: GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => FocusScope.of(context).unfocus(),
      child: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: ListenableBuilder(
              listenable: _action,
              builder: (context, _) => Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 16),
                    FieldLabel(
                      '이메일',
                      child: TextFormField(
                        controller: _email,
                        enabled: !_action.isBusy && _secondsLeft == 0,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.done,
                        autofillHints: const [AutofillHints.email],
                        autocorrect: false,
                        decoration: const InputDecoration(
                          hintText: '이메일을 입력해주세요',
                        ),
                        validator: (value) => AuthValidators.email(value ?? ''),
                        onFieldSubmitted: (_) => _send(),
                      ),
                    ),
                    if (_sent) ...[
                      const SizedBox(height: 20),
                      Semantics(
                        liveRegion: true,
                        child: const Text(
                          '등록된 이메일이면 재설정 링크가 도착해요.\n받은편지함과 스팸함을 확인해 주세요.',
                          style: TextStyle(color: AppTheme.muted),
                        ),
                      ),
                    ],
                    if (_action.error != null) ...[
                      const SizedBox(height: 16),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          _action.error!.message,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: _action.isBusy || _secondsLeft > 0
                          ? null
                          : _send,
                      child: Text(
                        _action.isBusy
                            ? '요청 중…'
                            : _secondsLeft > 0
                            ? '$_secondsLeft초 후 다시 보내기'
                            : _sent
                            ? '링크 다시 보내기'
                            : '재설정 링크 보내기',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      ),
    ),
  );
}
