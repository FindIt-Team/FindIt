import 'package:flutter/material.dart';

import '../../../core/async_action.dart';
import '../auth_service.dart';
import '../auth_validators.dart';
import 'sign_up_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.authService});
  final AuthService authService;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _action = AsyncAction();
  bool _showSignUp = false;
  bool _hidePassword = true;

  Future<void> _signIn() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    await _action.run(
      () => widget.authService.signIn(
        email: _email.text.trim(),
        password: _password.text,
      ),
    );
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _action.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_showSignUp) {
      return SignUpScreen(
        authService: widget.authService,
        onLogin: () => setState(() => _showSignUp = false),
      );
    }
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: ListenableBuilder(
                listenable: _action,
                builder: (context, _) => AutofillGroup(
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'FindIt',
                          style: Theme.of(context).textTheme.headlineLarge,
                        ),
                        const SizedBox(height: 8),
                        const Text('잃어버린 순간부터, 다시 찾는 순간까지.'),
                        const SizedBox(height: 32),
                        TextFormField(
                          controller: _email,
                          enabled: !_action.isBusy,
                          decoration: const InputDecoration(labelText: '이메일'),
                          keyboardType: TextInputType.emailAddress,
                          autofillHints: const [AutofillHints.username],
                          autocorrect: false,
                          textInputAction: TextInputAction.next,
                          validator: (value) =>
                              AuthValidators.email(value ?? ''),
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _password,
                          enabled: !_action.isBusy,
                          obscureText: _hidePassword,
                          enableSuggestions: false,
                          autocorrect: false,
                          autofillHints: const [AutofillHints.password],
                          decoration: InputDecoration(
                            labelText: '비밀번호',
                            suffixIcon: IconButton(
                              tooltip: _hidePassword ? '비밀번호 표시' : '비밀번호 숨기기',
                              onPressed: () => setState(
                                () => _hidePassword = !_hidePassword,
                              ),
                              icon: Icon(
                                _hidePassword
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                            ),
                          ),
                          validator: (value) =>
                              (value ?? '').isEmpty ? '비밀번호를 입력해 주세요.' : null,
                          onFieldSubmitted: (_) {
                            if (!_action.isBusy) _signIn();
                          },
                        ),
                        if (_action.error != null) ...[
                          const SizedBox(height: 16),
                          Text(
                            _action.error!.message,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ],
                        const SizedBox(height: 24),
                        FilledButton(
                          onPressed: _action.isBusy ? null : _signIn,
                          child: Text(_action.isBusy ? '로그인 중…' : '로그인'),
                        ),
                        TextButton(
                          onPressed: _action.isBusy
                              ? null
                              : () => setState(() => _showSignUp = true),
                          child: const Text('회원가입'),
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
}
