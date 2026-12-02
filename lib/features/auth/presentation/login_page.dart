// 화면 02-E 로그인, 02-E-1 로그인 실패, 01-a 최근 로그인 표시
// Figma 2 시안 「로그인 후보 2, 이메일 입력폼」(11/24, 지호가 고른 안).
// 이메일 로그인 입력칸과 간편 로그인(카카오, 네이버)을 한 화면에 둔다.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/network/api_error.dart';
import '../../../core/storage/app_prefs.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/app_toast.dart';
import '../domain/auth_models.dart';
import 'auth_validators.dart';
import 'session_controller.dart';
import 'social_sign_in_actions.dart';
import 'widgets/social_login_buttons.dart';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _email = TextEditingController();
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

  bool get _canSubmit =>
      !_busy && _email.text.isNotEmpty && _password.text.isNotEmpty;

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

  /// 가입 화면에서 「이미 가입된 이메일」로 돌아오면 그 이메일을 채운다.
  Future<void> _openSignup() async {
    final email = await context.pushNamed<String>(Routes.emailSignup);
    if (email != null && mounted) {
      _email.text = email;
      _password.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final lastMethod = ref.read(appPrefsProvider).lastLoginMethod;
    final muted = textTheme.bodySmall?.copyWith(color: AppColors.textSecondary);

    return Scaffold(
      backgroundColor: AppColors.bgSurface,
      body: SafeArea(
        child: AutofillGroup(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.s24,
              AppSpacing.s24,
              AppSpacing.s24,
              AppSpacing.s24,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.s20,
              children: [
                Text('로그인', style: textTheme.displaySmall),
                AppTextField(
                  label: '이메일',
                  controller: _email,
                  hint: 'example@email.com',
                  errorText: _emailError,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.email],
                  enabled: !_busy,
                ),
                AppTextField(
                  label: '비밀번호',
                  controller: _password,
                  hint: '비밀번호 입력',
                  errorText: _passwordError,
                  obscure: true,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.password],
                  enabled: !_busy,
                  onSubmitted: (_) {
                    if (_canSubmit) _submit();
                  },
                ),
                ListenableBuilder(
                  listenable: _form,
                  builder: (context, _) => LastLoginBadge(
                    show: lastMethod == LoginMethod.email,
                    child: AppButton(
                      label: '로그인',
                      loading: _busy,
                      onPressed: _email.text.isEmpty || _password.text.isEmpty
                          ? null
                          : _submit,
                    ),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _InlineLink(
                      label: '비밀번호 찾기',
                      style: muted,
                      onPressed: () => context.pushNamed(Routes.passwordEmail),
                    ),
                    _InlineLink(
                      label: '이메일로 회원가입',
                      style: textTheme.labelMedium?.copyWith(
                        fontSize: 15,
                        color: AppColors.primary,
                      ),
                      onPressed: _openSignup,
                    ),
                  ],
                ),
                Row(
                  spacing: AppSpacing.s12,
                  children: [
                    const Expanded(
                      child: Divider(color: AppColors.lineDefault),
                    ),
                    Text(
                      '간편 로그인',
                      style: textTheme.bodySmall?.copyWith(
                        fontSize: 14,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const Expanded(
                      child: Divider(color: AppColors.lineDefault),
                    ),
                  ],
                ),
                LastLoginBadge(
                  show: lastMethod == LoginMethod.kakao,
                  child: KakaoLoginButton(
                    onPressed: () =>
                        startSocialSignIn(context, ref, SocialProvider.kakao),
                  ),
                ),
                LastLoginBadge(
                  show: lastMethod == LoginMethod.naver,
                  child: NaverLoginButton(
                    onPressed: () =>
                        startSocialSignIn(context, ref, SocialProvider.naver),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 한 줄에 양쪽으로 붙는 글자 링크. 터치 높이는 44 이상.
class _InlineLink extends StatelessWidget {
  const _InlineLink({
    required this.label,
    required this.style,
    required this.onPressed,
  });

  final String label;
  final TextStyle? style;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        minimumSize: const Size(0, 44),
        padding: EdgeInsets.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: Text(label, style: style),
    );
  }
}
