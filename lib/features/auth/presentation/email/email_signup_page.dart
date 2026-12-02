// 화면 02-D 이메일 가입, 02-D-1 이미 가입된 이메일
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/providers.dart';
import '../../../../app/router.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/network/api_error.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/app_toast.dart';
import '../auth_flow_draft.dart';
import '../auth_validators.dart';
import '../widgets/auth_form_layout.dart';

class EmailSignupPage extends ConsumerStatefulWidget {
  const EmailSignupPage({super.key});

  @override
  ConsumerState<EmailSignupPage> createState() => _EmailSignupPageState();
}

class _EmailSignupPageState extends ConsumerState<EmailSignupPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  late final _form = Listenable.merge([_email, _password]);

  String? _emailError;
  String? _passwordError;
  bool _alreadyRegistered = false;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _openCodeStep() => context.pushNamed(Routes.emailCode);

  Future<void> _submit() async {
    final email = _email.text.trim();
    final password = _password.text;
    setState(() {
      _alreadyRegistered = false;
      _emailError = isValidEmail(email) ? null : invalidEmailMessage;
      _passwordError = isValidPassword(password)
          ? null
          : invalidPasswordMessage;
    });
    if (_emailError != null || _passwordError != null) return;

    setState(() => _busy = true);
    final draft = ref.read(emailSignupDraftProvider.notifier);
    try {
      final sent = await ref.read(authRepositoryProvider).sendSignupCode(email);
      draft.codeRequested(email: email, password: password, codeSent: sent);
      if (mounted) _openCodeStep();
    } on ApiException catch (exception) {
      if (!mounted) return;
      switch (exception.code) {
        case ApiErrorCode.authEmailAlreadyExists:
          setState(() {
            _alreadyRegistered = true;
            _emailError = '이미 가입된 이메일이에요. 로그인해 주세요.';
          });
        case ApiErrorCode.emailSendLimitExceeded:
          draft.codeRequested(email: email, password: password);
          _openCodeStep();
        case ApiErrorCode.emailSendFailed:
          showAppToast(
            context,
            '메일을 보내지 못했어요',
            actionLabel: '다시 보내기',
            onAction: _submit,
          );
        default:
          showAppToast(context, exception.message);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// 로그인 화면(02-E)에서 들어오므로 닫고 돌아간다. 이미 가입된 이메일이면 그 이메일을 넘긴다.
  void _goToLogin() =>
      context.pop(_alreadyRegistered ? _email.text.trim() : null);

  @override
  Widget build(BuildContext context) {
    // 흐름이 끝날 때까지 값을 살려 둔다.
    ref.watch(emailSignupDraftProvider);
    return AutofillGroup(
      child: AuthFormLayout(
        headerTitle: '이메일 가입',
        badge: '이메일 가입 ①',
        title: '이메일로 가입하기',
        description: '이메일과 비밀번호를 입력해 주세요.',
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
            hint: '영문과 숫자를 섞어 8자 이상',
            errorText: _passwordError,
            obscure: true,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.newPassword],
            enabled: !_busy,
          ),
          const SizedBox(height: AppSpacing.s24),
          ListenableBuilder(
            listenable: _form,
            builder: (context, _) => AppButton(
              label: '인증번호 받기',
              loading: _busy,
              onPressed: _email.text.isEmpty || _password.text.isEmpty
                  ? null
                  : _submit,
            ),
          ),
          const SizedBox(height: AppSpacing.s8),
          AuthLink(
            label: _alreadyRegistered ? '이 이메일로 로그인하기' : '이미 계정이 있으면 로그인',
            onPressed: _goToLogin,
          ),
          const SizedBox(height: AppSpacing.s16),
          const AuthNote(
            '입력한 이메일로 6자리 인증번호를 보내드려요.\n인증 후 이름을 입력하고 약관에 동의하면 가입이 끝나요.',
          ),
        ],
      ),
    );
  }
}
