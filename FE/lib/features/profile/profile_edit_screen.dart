import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../../app/design_widgets.dart';
import '../../core/async_action.dart';
import '../auth/auth_service.dart';
import '../auth/auth_validators.dart';

class ProfileEditScreen extends StatefulWidget {
  const ProfileEditScreen({super.key, required this.authService});

  final AuthService authService;

  @override
  State<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends State<ProfileEditScreen> {
  final _form = GlobalKey<FormState>();
  final _action = AsyncAction();
  late final _nickname = TextEditingController(
    text: widget.authService.currentUser?.nickname,
  );

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final saved = await _action.run(
      () => widget.authService.updateProfileNickname(_nickname.text),
    );
    if (mounted && saved) Navigator.of(context).pop(true);
  }

  @override
  void dispose() {
    _nickname.dispose();
    _action.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _action,
    builder: (context, _) => PopScope(
      canPop: !_action.isBusy,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('프로필 수정'),
          centerTitle: true,
          leading: DesignBackButton(enabled: !_action.isBusy),
        ),
        body: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: () => FocusScope.of(context).unfocus(),
          child: SafeArea(
            top: false,
            child: Form(
              key: _form,
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  const Center(
                    child: CircleAvatar(
                      radius: 34,
                      backgroundColor: AppTheme.surface,
                      child: DesignIcon('profile_user', size: 32),
                    ),
                  ),
                  const SizedBox(height: 24),
                  FieldLabel(
                    '닉네임',
                    child: TextFormField(
                      controller: _nickname,
                      enabled: !_action.isBusy,
                      textInputAction: TextInputAction.done,
                      decoration: const InputDecoration(helperText: '2~10자'),
                      validator: (value) =>
                          AuthValidators.nickname(value ?? ''),
                      onFieldSubmitted: (_) => _save(),
                    ),
                  ),
                  if (_action.error case final error?)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        error.message,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _action.isBusy ? null : _save,
                    child: Text(_action.isBusy ? '저장 중…' : '저장'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
