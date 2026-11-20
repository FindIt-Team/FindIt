import 'package:flutter/material.dart';

import '../../../app/design_widgets.dart';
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
  bool _hidePassword = true;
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
            centerTitle: true,
            leading: DesignBackButton(
              enabled: !busy,
              onPressed: widget.onLogin,
            ),
          ),
          bottomNavigationBar: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
              child: FilledButton(
                onPressed: busy ? null : _submit,
                child: Text(_controller.action.isBusy ? '가입 중…' : '가입하기'),
              ),
            ),
          ),
          body: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: () => FocusScope.of(context).unfocus(),
            child: SafeArea(
              top: false,
            child: Align(
              alignment: Alignment.topCenter,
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
                          Text(
                            '다시 찾는 시작',
                            style: Theme.of(context).textTheme.headlineLarge,
                          ),
                          const SizedBox(height: 32),
                          FieldLabel(
                            '닉네임',
                            child: TextFormField(
                              key: const ValueKey('signup-nickname'),
                              controller: _nickname,
                              enabled: !busy,
                              decoration: const InputDecoration(
                                hintText: '닉네임을 입력해주세요',
                              ),
                              textInputAction: TextInputAction.next,
                              validator: (value) =>
                                  AuthValidators.nickname(value ?? ''),
                            ),
                          ),
                          const SizedBox(height: 16),
                          FieldLabel(
                            '이메일',
                            child: TextFormField(
                              key: const ValueKey('signup-email'),
                              controller: _email,
                              enabled: !busy,
                              keyboardType: TextInputType.emailAddress,
                              autofillHints: const [AutofillHints.email],
                              autocorrect: false,
                              textInputAction: TextInputAction.next,
                              decoration: const InputDecoration(
                                hintText: 'name@example.com',
                              ),
                              validator: (value) =>
                                  AuthValidators.email(value ?? ''),
                            ),
                          ),
                          const SizedBox(height: 16),
                          FieldLabel(
                            '비밀번호',
                            child: TextFormField(
                              key: const ValueKey('signup-password'),
                              controller: _password,
                              enabled: !busy,
                              obscureText: _hidePassword,
                              autocorrect: false,
                              enableSuggestions: false,
                              autofillHints: const [AutofillHints.newPassword],
                              decoration: InputDecoration(
                                hintText: '비밀번호를 입력해주세요',
                                suffixIcon: IconButton(
                                  tooltip: _hidePassword
                                      ? '비밀번호 표시'
                                      : '비밀번호 숨기기',
                                  onPressed: busy
                                      ? null
                                      : () => setState(
                                          () => _hidePassword = !_hidePassword,
                                        ),
                                  icon: _hidePassword
                                      ? const DesignIcon('eye_off', size: 18)
                                      : const Icon(
                                          Icons.visibility_outlined,
                                          size: 18,
                                        ),
                                ),
                              ),
                              validator: (value) =>
                                  AuthValidators.password(value ?? ''),
                              onFieldSubmitted: (_) {
                                if (!busy) _submit();
                              },
                            ),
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
                        ],
                      ),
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
