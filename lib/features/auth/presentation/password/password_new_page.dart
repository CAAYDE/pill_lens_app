// 화면 02-F-2 새 비밀번호 설정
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
import '../auth_flow_draft.dart';
import '../auth_validators.dart';
import '../session_controller.dart';
import '../widgets/auth_form_layout.dart';

class PasswordNewPage extends ConsumerStatefulWidget {
  const PasswordNewPage({super.key});

  @override
  ConsumerState<PasswordNewPage> createState() => _PasswordNewPageState();
}

class _PasswordNewPageState extends ConsumerState<PasswordNewPage> {
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  late final _form = Listenable.merge([_password, _confirm]);

  String? _passwordError;
  String? _confirmError;
  bool _busy = false;

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final password = _password.text;
    setState(() {
      _passwordError = isValidPassword(password)
          ? null
          : invalidPasswordMessage;
      _confirmError = password == _confirm.text ? null : '비밀번호가 서로 달라요.';
    });
    if (_passwordError != null || _confirmError != null) return;

    setState(() => _busy = true);
    final draft = ref.read(passwordResetDraftProvider);
    try {
      final tokens = await ref
          .read(authRepositoryProvider)
          .resetPassword(
            email: draft.email,
            newPassword: password,
            resetToken: draft.verificationToken,
          );
      if (mounted) showAppToast(context, '비밀번호를 바꿨어요');
      await ref
          .read(sessionProvider.notifier)
          .establish(tokens, LoginMethod.email);
    } on ApiException catch (exception) {
      if (!mounted) return;
      showAppToast(context, exception.message);
      // 검증 토큰이 만료되면 이메일 입력부터 다시 해야 한다.
      if (exception.code == ApiErrorCode.emailVerificationInvalid ||
          exception.code == ApiErrorCode.authEmailNotFound) {
        context.goNamed(Routes.emailLogin);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final email = ref.read(passwordResetDraftProvider).email;
    return AutofillGroup(
      child: AuthFormLayout(
        headerTitle: '비밀번호 재설정',
        badge: '이메일 로그인',
        title: '새 비밀번호를 정해 주세요',
        description: '$email 계정의 비밀번호를 바꿔요.',
        children: [
          AppTextField(
            label: '새 비밀번호',
            controller: _password,
            hint: '영문과 숫자를 섞어 8자 이상',
            errorText: _passwordError,
            obscure: true,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.newPassword],
            enabled: !_busy,
          ),
          const SizedBox(height: AppSpacing.s20),
          AppTextField(
            label: '새 비밀번호 확인',
            controller: _confirm,
            hint: '한 번 더 입력',
            errorText: _confirmError,
            obscure: true,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.newPassword],
            enabled: !_busy,
          ),
          const SizedBox(height: AppSpacing.s24),
          ListenableBuilder(
            listenable: _form,
            builder: (context, _) => AppButton(
              label: '비밀번호 바꾸기',
              loading: _busy,
              onPressed: _password.text.isEmpty || _confirm.text.isEmpty
                  ? null
                  : _submit,
            ),
          ),
          const SizedBox(height: AppSpacing.s8),
          AuthLink(
            label: '로그인으로 돌아가기',
            onPressed: () => context.goNamed(Routes.emailLogin),
          ),
          const SizedBox(height: AppSpacing.s16),
          const AuthNote('바꾸면 바로 로그인돼요. 다른 기기에서는 로그아웃돼요.'),
        ],
      ),
    );
  }
}
