import 'package:flutter/material.dart';

import '../../../core/async_action.dart';
import '../auth_service.dart';
import '../auth_validators.dart';

/// 계정 생성 후 닉네임 저장만 실패한 경우 계정을 다시 만들지 않고 복구한다.
class NicknameScreen extends StatefulWidget {
  const NicknameScreen({super.key, required this.authService});
  final AuthService authService;

  @override
  State<NicknameScreen> createState() => _NicknameScreenState();
}

class _NicknameScreenState extends State<NicknameScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nickname = TextEditingController();
  final _action = AsyncAction();

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    await _action.run(() => widget.authService.updateNickname(_nickname.text));
  }

  @override
  void dispose() {
    _nickname.dispose();
    _action.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('닉네임 설정')),
    body: GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => FocusScope.of(context).unfocus(),
      child: SafeArea(
      child: ListenableBuilder(
        listenable: _action,
        builder: (context, _) => Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              const Text('계정은 생성되었어요. 닉네임 저장을 마쳐 주세요.'),
              TextFormField(
                controller: _nickname,
                enabled: !_action.isBusy,
                decoration: const InputDecoration(
                  labelText: '닉네임',
                  helperText: '2~10자',
                ),
                validator: (value) => AuthValidators.nickname(value ?? ''),
              ),
              if (_action.error != null) Text(_action.error!.message),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _action.isBusy ? null : _save,
                child: const Text('닉네임 저장'),
              ),
              TextButton(
                onPressed: _action.isBusy
                    ? null
                    : () => _action.run(widget.authService.signOut),
                child: const Text('다른 계정으로 로그인'),
              ),
            ],
          ),
        ),
      ),
      ),
    ),
  );
}
