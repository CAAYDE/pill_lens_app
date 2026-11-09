// 화면 02-E 이메일 로그인, 02-E-1 로그인 실패
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/providers.dart';
import '../../../../app/router.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/network/api_error.dart';
import '../../../../core/storage/app_prefs.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/app_toast.dart';
import '../auth_validators.dart';
import '../session_controller.dart';
import '../widgets/auth_form_layout.dart';

class EmailLoginPage extends ConsumerStatefulWidget {
  const EmailLoginPage({super.key, this.initialEmail});

  final String? initialEmail;

  @override
  ConsumerState<EmailLoginPage> createState() => _EmailLoginPageState();
}

class _EmailLoginPageState extends ConsumerState<EmailLoginPage> {
  late final _email = TextEditingController(text: widget.initialEmail);
  final _password = TextEditingController();
  late final _form = Listenable.merge([_email, _password]);

  String? _emailError;
  String? _passwordError;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _email.text.trim();
    setState(() {
      _passwordError = null;
      _emailError = isValidEmail(email) ? null : invalidEmailMessage;
    });
    if (_emailError != null) return;

    setState(() => _busy = true);
    try {
      final tokens = await ref
          .read(authRepositoryProvider)
          .loginWithEmail(email: email, password: _password.text);
      await ref
          .read(sessionProvider.notifier)
          .establish(tokens, LoginMethod.email);
    } on ApiException catch (exception) {
      if (!mounted) return;
      if (exception.code == ApiErrorCode.authInvalidCredentials) {
        setState(() => _passwordError = '이메일 또는 비밀번호가 맞지 않아요.');
      } else {
        showAppToast(context, exception.message);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AutofillGroup(
      child: AuthFormLayout(
        headerTitle: '이메일 로그인',
        badge: '이메일 로그인',
        title: '이메일로 로그인',
        description: '가입한 이메일과 비밀번호를 입력해 주세요.',
        children: [
          AppTextField(
            label: '이메일 주소',
            controller: _email,
            hint: 'example@email.com',
            errorText: _emailError,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.email],
            enabled: !_busy,
          ),
          const SizedBox(height: AppSpacing.s20),
          AppTextField(
            label: '비밀번호',
            controller: _password,
            hint: '비밀번호 입력',
            errorText: _passwordError,
            obscure: true,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.password],
            enabled: !_busy,
          ),
          const SizedBox(height: AppSpacing.s24),
          ListenableBuilder(
            listenable: _form,
            builder: (context, _) => AppButton(
              label: '로그인',
              loading: _busy,
              onPressed: _email.text.isEmpty || _password.text.isEmpty
                  ? null
                  : _submit,
            ),
          ),
          const SizedBox(height: AppSpacing.s8),
          AuthLink(
            label: '비밀번호 찾기',
            onPressed: () => context.pushNamed(Routes.passwordEmail),
          ),
          const SizedBox(height: AppSpacing.s8),
          const AuthNote('계정이 없나요?'),
          AuthLink(
            label: '이메일로 가입하기',
            onPressed: () => context.pushReplacementNamed(Routes.emailSignup),
          ),
        ],
      ),
    );
  }
}
