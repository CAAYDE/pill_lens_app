// 화면 02-F-2 새 비밀번호 설정
// 성공하면 서버가 새 토큰을 준다. 로그인 화면에서 왔으면 1 홈으로,
// 로그인한 채로 3-1-1에서 왔으면 로그인을 유지한 채 3-1 프로필 수정으로 돌아간다.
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

  /// 로그인한 채로 3-1-1 비밀번호 수정에서 들어왔는지.
  late final bool _fromMyPage =
      ref.read(sessionProvider) == SessionStatus.authenticated;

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
    // 화면이 닫힌 뒤에 토스트를 띄울 곳을 미리 받아 둔다.
    final messenger = ScaffoldMessenger.of(context);
    try {
      final tokens = await ref
          .read(authRepositoryProvider)
          .resetPassword(
            email: draft.email,
            newPassword: password,
            resetToken: draft.verificationToken,
          );
      await ref
          .read(sessionProvider.notifier)
          .establish(tokens, LoginMethod.email);
      showAppToastOn(messenger, '비밀번호를 바꿨어요');
      if (!mounted) return;
      if (_fromMyPage) {
        ref.invalidate(meProvider);
        popUntilRoute(context, Routes.profileEdit);
      } else {
        context.goNamed(Routes.home);
      }
    } on ApiException catch (exception) {
      if (!mounted) return;
      showAppToast(context, exception.message);
      // 검증 토큰이 만료되면 이메일 입력부터 다시 해야 한다.
      if (exception.code == ApiErrorCode.emailVerificationInvalid ||
          exception.code == ApiErrorCode.authEmailNotFound) {
        _backToStart();
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// 로그인 화면이나 3-1-1 비밀번호 수정으로 돌아간다.
  void _backToStart() => _fromMyPage
      ? popUntilRoute(context, Routes.passwordChange)
      : popUntilRoute(context, Routes.login);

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
            label: _fromMyPage ? '비밀번호 수정으로 돌아가기' : '로그인으로 돌아가기',
            onPressed: _backToStart,
          ),
          const SizedBox(height: AppSpacing.s16),
          AuthNote(
            _fromMyPage
                ? '바꾸면 이 기기는 로그인이 유지되고 다른 기기에서는 로그아웃돼요.'
                : '바꾸면 바로 로그인돼요. 다른 기기에서는 로그아웃돼요.',
          ),
        ],
      ),
    );
  }
}
