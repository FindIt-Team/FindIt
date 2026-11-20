import 'package:flutter/material.dart';

import '../../../core/async_action.dart';
import '../../../app/app_theme.dart';
import '../../../app/design_widgets.dart';
import '../auth_service.dart';
import '../auth_validators.dart';
import 'sign_up_screen.dart';
import 'password_reset_screen.dart';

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
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => FocusScope.of(context).unfocus(),
        child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
          child: Center(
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
                        const SizedBox(height: 32),
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: FindItLogo(),
                        ),
                        const SizedBox(height: 24),
                        Text.rich(
                          const TextSpan(
                            children: [
                              TextSpan(text: '잃어버린 순간부터,\n'),
                              TextSpan(
                                text: '다시 찾는 순간까지.',
                                style: TextStyle(color: AppTheme.brandColor),
                              ),
                            ],
                          ),
                          style: Theme.of(context).textTheme.headlineLarge,
                        ),
                        const SizedBox(height: 64),
                        FieldLabel(
                          '이메일',
                          child: TextFormField(
                            controller: _email,
                            enabled: !_action.isBusy,
                            decoration: const InputDecoration(
                              hintText: '이메일을 입력해주세요',
                            ),
                            keyboardType: TextInputType.emailAddress,
                            autofillHints: const [AutofillHints.username],
                            autocorrect: false,
                            textInputAction: TextInputAction.next,
                            validator: (value) =>
                                AuthValidators.email(value ?? ''),
                          ),
                        ),
                        const SizedBox(height: 16),
                        FieldLabel(
                          '비밀번호',
                          child: TextFormField(
                            controller: _password,
                            enabled: !_action.isBusy,
                            obscureText: _hidePassword,
                            enableSuggestions: false,
                            autocorrect: false,
                            autofillHints: const [AutofillHints.password],
                            decoration: InputDecoration(
                              hintText: '비밀번호를 입력해주세요',
                              suffixIcon: IconButton(
                                tooltip: _hidePassword ? '비밀번호 표시' : '비밀번호 숨기기',
                                onPressed: () => setState(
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
                                (value ?? '').isEmpty ? '비밀번호를 입력해 주세요.' : null,
                            onFieldSubmitted: (_) {
                              if (!_action.isBusy) _signIn();
                            },
                          ),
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
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            style: TextButton.styleFrom(
                              foregroundColor: AppTheme.muted,
                              textStyle: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                            onPressed: _action.isBusy
                                ? null
                                : () => Navigator.of(context).push<void>(
                                    MaterialPageRoute(
                                      builder: (_) => PasswordResetScreen(
                                        authService: widget.authService,
                                        initialEmail: _email.text.trim(),
                                      ),
                                    ),
                                  ),
                            child: const Text('비밀번호를 잊으셨나요?'),
                          ),
                        ),
                        FilledButton(
                          onPressed: _action.isBusy ? null : _signIn,
                          child: Text(_action.isBusy ? '로그인 중…' : '로그인'),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 0,
                          children: [
                            const Text(
                              '아직 계정이 없으신가요?',
                              style: TextStyle(
                                fontSize: 13,
                                color: AppTheme.muted,
                              ),
                            ),
                            TextButton(
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                                minimumSize: const Size(0, 48),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              onPressed: _action.isBusy
                                  ? null
                                  : () => setState(() => _showSignUp = true),
                              child: const Text(
                                '회원가입',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  decoration: TextDecoration.underline,
                                ),
                              ),
                            ),
                          ],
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
      ),
    );
  }
}
