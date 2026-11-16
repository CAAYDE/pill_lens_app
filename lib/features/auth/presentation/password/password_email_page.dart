// 화면 02-F 비밀번호 찾기, 02-F-3 가입 정보 없음
// 02-E 로그인 화면에서도, 로그인한 채로 3-1-1 비밀번호 수정에서도 들어온다. 이메일은 직접 입력한다.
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
import '../session_controller.dart';
import '../widgets/auth_form_layout.dart';

class PasswordEmailPage extends ConsumerStatefulWidget {
  const PasswordEmailPage({super.key});

  @override
  ConsumerState<PasswordEmailPage> createState() => _PasswordEmailPageState();
}

class _PasswordEmailPageState extends ConsumerState<PasswordEmailPage> {
  final _email = TextEditingController();

  String? _emailError;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  void _openCodeStep() => context.pushNamed(Routes.passwordCode);

  Future<void> _submit() async {
    final email = _email.text.trim();
    setState(
      () => _emailError = isValidEmail(email) ? null : invalidEmailMessage,
    );
    if (_emailError != null) return;

    setState(() => _busy = true);
    final draft = ref.read(passwordResetDraftProvider.notifier);
    try {
      final sent = await ref
          .read(authRepositoryProvider)
          .sendPasswordResetCode(email);
      draft.codeRequested(email: email, codeSent: sent);
      if (mounted) _openCodeStep();
    } on ApiException catch (exception) {
      if (!mounted) return;
      switch (exception.code) {
        case ApiErrorCode.authEmailNotFound:
          setState(() => _emailError = '이 이메일로 가입한 정보가 없어요.');
        case ApiErrorCode.emailSendLimitExceeded:
          draft.codeRequested(email: email);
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

  @override
  Widget build(BuildContext context) {
    // 흐름이 끝날 때까지 값을 살려 둔다.
    ref.watch(passwordResetDraftProvider);
    return AuthFormLayout(
      headerTitle: '비밀번호 찾기',
      badge: '이메일 로그인',
      title: '비밀번호를 잊으셨나요?',
      description: '가입한 이메일로 6자리 인증번호를 보내드려요.',
      children: [
        AppTextField(
          label: '이메일 주소',
          controller: _email,
          hint: 'example@email.com',
          errorText: _emailError,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.email],
          enabled: !_busy,
        ),
        const SizedBox(height: AppSpacing.s24),
        ValueListenableBuilder(
          valueListenable: _email,
          builder: (context, value, _) => AppButton(
            label: '인증번호 받기',
            loading: _busy,
            onPressed: value.text.isEmpty ? null : _submit,
          ),
        ),
        const SizedBox(height: AppSpacing.s8),
        AuthLink(
          label: ref.read(sessionProvider) == SessionStatus.authenticated
              ? '비밀번호 수정으로 돌아가기'
              : '로그인으로 돌아가기',
          onPressed: () => context.pop(),
        ),
        const SizedBox(height: AppSpacing.s16),
        const AuthNote('메일이 오지 않으면 스팸함도 확인해 주세요. 인증번호를 확인하면 새 비밀번호를 정할 수 있어요.'),
      ],
    );
  }
}
