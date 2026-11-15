// 화면 3-1-1 비밀번호 수정, 3-1-1a 입력 오류
// 바꾸면 서버가 이 기기도 로그아웃시키므로(백엔드 #65) 3-1-1-1은 01 시작 + 토스트다.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/network/api_error.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_header.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/app_toast.dart';
import '../../auth/presentation/auth_validators.dart';
import '../../auth/presentation/session_controller.dart';
import '../../auth/presentation/widgets/auth_form_layout.dart';

class PasswordChangePage extends ConsumerStatefulWidget {
  const PasswordChangePage({super.key});

  @override
  ConsumerState<PasswordChangePage> createState() => _PasswordChangePageState();
}

class _PasswordChangePageState extends ConsumerState<PasswordChangePage> {
  final _current = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  late final _form = Listenable.merge([_current, _password, _confirm]);

  String? _currentError;
  String? _passwordError;
  String? _confirmError;
  bool _busy = false;

  @override
  void dispose() {
    _current.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final password = _password.text;
    setState(() {
      _currentError = null;
      _passwordError = isValidPassword(password)
          ? null
          : invalidPasswordMessage;
      _confirmError = password == _confirm.text ? null : '비밀번호가 서로 달라요.';
    });
    if (_passwordError != null || _confirmError != null) return;

    // 성공하면 이 화면이 사라지므로 토스트를 띄울 곳을 미리 받아 둔다.
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await ref
          .read(authRepositoryProvider)
          .changePassword(
            currentPassword: _current.text,
            newPassword: password,
          );
      showAppToastOn(messenger, '비밀번호를 수정했어요. 다시 로그인해 주세요.');
      await ref.read(sessionProvider.notifier).clearLocalSession();
    } on ApiException catch (exception) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        switch (exception.code) {
          case ApiErrorCode.authWrongPassword:
            _currentError = '현재 비밀번호가 맞지 않아요.';
          case ApiErrorCode.authSamePassword:
            _passwordError = exception.message;
          default:
            showAppToastOn(messenger, exception.message);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: AppColors.bgSurface,
      appBar: const AppHeader(title: '비밀번호 수정'),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s20),
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.s24,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text('비밀번호를 수정해 주세요', style: textTheme.headlineSmall),
                        const SizedBox(height: AppSpacing.s20),
                        AppTextField(
                          label: '현재 비밀번호',
                          controller: _current,
                          hint: '현재 비밀번호 입력',
                          errorText: _currentError,
                          obscure: true,
                          textInputAction: TextInputAction.next,
                          autofillHints: const [AutofillHints.password],
                          enabled: !_busy,
                        ),
                        const SizedBox(height: AppSpacing.s16),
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
                        const SizedBox(height: AppSpacing.s16),
                        AppTextField(
                          label: '새 비밀번호 확인',
                          controller: _confirm,
                          hint: '새 비밀번호를 한 번 더 입력',
                          errorText: _confirmError,
                          obscure: true,
                          textInputAction: TextInputAction.done,
                          autofillHints: const [AutofillHints.newPassword],
                          enabled: !_busy,
                        ),
                        const SizedBox(height: AppSpacing.s8),
                        // 로그인한 채로 02-F 비밀번호 찾기로 간다. 이메일은 직접 입력한다.
                        AuthLink(
                          label: '현재 비밀번호를 잊으셨나요?',
                          onPressed: _busy
                              ? null
                              : () => context.pushNamed(Routes.passwordEmail),
                        ),
                      ],
                    ),
                  ),
                ),
                Text(
                  '수정하면 모든 기기에서 로그아웃돼요.\n새 비밀번호로 다시 로그인해 주세요.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.s12),
                ListenableBuilder(
                  listenable: _form,
                  builder: (context, _) => AppButton(
                    label: '비밀번호 수정',
                    loading: _busy,
                    onPressed:
                        _current.text.isEmpty ||
                            _password.text.isEmpty ||
                            _confirm.text.isEmpty
                        ? null
                        : _submit,
                  ),
                ),
                const SizedBox(height: AppSpacing.s16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
