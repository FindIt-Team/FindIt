import 'package:flutter/material.dart';

import '../auth_service.dart';
import '../auth_validators.dart';
import '../controllers/sign_up_controller.dart';

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({
    super.key,
    required this.authService,
    required this.onLogin,
  });
  final AuthService authService;
  final VoidCallback onLogin;

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _nickname = TextEditingController();
  final _password = TextEditingController();
  late final _controller = SignUpController(widget.authService);

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    await _controller.signUp(
      email: _email.text,
      password: _password.text,
      nickname: _nickname.text,
    );
  }

  @override
  void dispose() {
    _email.dispose();
    _nickname.dispose();
    _password.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller.action,
    builder: (context, _) {
      final busy = _controller.action.isBusy;
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && !busy) widget.onLogin();
        },
        child: Scaffold(
          appBar: AppBar(
            title: const Text('회원가입'),
            leading: BackButton(onPressed: busy ? null : widget.onLogin),
          ),
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: AutofillGroup(
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text('이메일 인증 후 FindIt을 이용할 수 있어요.'),
                          const SizedBox(height: 24),
                          TextFormField(
                            controller: _email,
                            enabled: !busy,
                            decoration: const InputDecoration(labelText: '이메일'),
                            keyboardType: TextInputType.emailAddress,
                            autofillHints: const [AutofillHints.email],
                            autocorrect: false,
                            textInputAction: TextInputAction.next,
                            validator: (value) =>
                                AuthValidators.email(value ?? ''),
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _nickname,
                            enabled: !busy,
                            decoration: const InputDecoration(
                              labelText: '닉네임',
                              helperText: '2~10자',
                            ),
                            textInputAction: TextInputAction.next,
                            validator: (value) =>
                                AuthValidators.nickname(value ?? ''),
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _password,
                            enabled: !busy,
                            obscureText: true,
                            autocorrect: false,
                            enableSuggestions: false,
                            autofillHints: const [AutofillHints.newPassword],
                            decoration: const InputDecoration(
                              labelText: '비밀번호',
                              helperText: '영문·숫자 포함 8자 이상',
                            ),
                            validator: (value) =>
                                AuthValidators.password(value ?? ''),
                            onFieldSubmitted: (_) {
                              if (!busy) _submit();
                            },
                          ),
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
                            onPressed: busy ? null : _submit,
                            child: Text(busy ? '가입 중…' : '가입하기'),
                          ),
                          TextButton(
                            onPressed: busy ? null : widget.onLogin,
                            child: const Text('로그인으로'),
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
    },
  );
}
