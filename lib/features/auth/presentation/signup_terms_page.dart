// 약관 동의(가입 마지막 단계). Figma 2 시안 「약관 동의, 체크 전」「약관 동의, 모두 체크」
// 「약관 동의, 이메일과 같은 화면」(11/24).
// 로그인 후보 2에는 01의 「시작하면 동의한 것으로 봐요」 문구가 없어서, 가입 직전에 직접 동의를 받는다.
// 「동의하고 가입하기」는 늘 눌린다. 필수 항목이 빠졌으면 이유를 보여 주고 가입은 부르지 않는다
// (꺼진 버튼은 왜 안 눌리는지 알려 주지 않아서, 12/10 지호). 필수를 다 체크했을 때만 가입 API를 부른다.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/network/api_error.dart';
import '../../../core/storage/app_prefs.dart';
import '../../../core/storage/token_storage.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_error_text.dart';
import '../../../core/widgets/app_header.dart';
import '../../../core/widgets/app_toast.dart';
import '../../onboarding/presentation/terms_page.dart';
import 'auth_flow_draft.dart';
import 'session_controller.dart';
import 'social_sign_in_service.dart';

/// 소셜 가입 약관 동의(04-T)로 넘기는 값. 04에서 정한 이름을 함께 들고 간다.
class SocialSignupTermsArgs {
  const SocialSignupTermsArgs({required this.signup, required this.name});

  final SocialSignupArgs signup;
  final String name;
}

/// 가입 API를 부르고 로그인 상태로 만든다. 갈 곳은 라우터가 정한다(방금 가입했으면 05).
/// 실패하면 서버 문구를 토스트로 보이고, [backToLogin] 코드면 로그인 화면으로 돌아간다.
Future<void> _completeSignup(
  BuildContext context,
  WidgetRef ref, {
  required Future<TokenPair> Function() signup,
  required LoginMethod method,
  required Set<ApiErrorCode> backToLogin,
}) async {
  try {
    final tokens = await signup();
    await ref
        .read(sessionProvider.notifier)
        .establish(tokens, method, signedUp: true);
  } on ApiException catch (exception) {
    if (!context.mounted) return;
    showAppToast(context, exception.message);
    if (backToLogin.contains(exception.code)) {
      popUntilRoute(context, Routes.login);
    }
  }
}

/// 04-b-T 이메일 가입 약관 동의. 이메일, 비밀번호, 인증 토큰은 가입 흐름 draft에 있다.
class EmailSignupTermsPage extends ConsumerWidget {
  const EmailSignupTermsPage({super.key, required this.name});

  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SignupTermsView(
    onAgree: () {
      final draft = ref.read(emailSignupDraftProvider);
      return _completeSignup(
        context,
        ref,
        signup: () => ref
            .read(authRepositoryProvider)
            .signupWithEmail(
              email: draft.email,
              password: draft.password,
              name: name,
              emailVerificationToken: draft.verificationToken,
            ),
        method: LoginMethod.email,
        // 인증 토큰은 30분이라 지나면 이메일 입력부터 다시 해야 한다.
        backToLogin: const {
          ApiErrorCode.emailVerificationInvalid,
          ApiErrorCode.authEmailAlreadyExists,
        },
      );
    },
  );
}

/// 04-T 소셜 가입 약관 동의. 이메일 가입과 같은 화면이다.
class SocialSignupTermsPage extends ConsumerWidget {
  const SocialSignupTermsPage({super.key, required this.args});

  final SocialSignupTermsArgs args;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SignupTermsView(
    onAgree: () => _completeSignup(
      context,
      ref,
      signup: () => ref
          .read(authRepositoryProvider)
          .completeSocialSignup(
            signupToken: args.signup.signupToken,
            name: args.name,
          ),
      method: args.signup.provider.loginMethod,
      // 가입 토큰은 10분이라 지나면 로그인부터 다시 해야 한다.
      backToLogin: const {ApiErrorCode.authInvalidSignupToken},
    ),
  );
}

/// 약관 동의 화면 본문. 이메일 가입과 소셜 가입이 같이 쓴다.
class SignupTermsView extends StatefulWidget {
  const SignupTermsView({super.key, required this.onAgree});

  /// 가입 호출. 실패 처리는 호출한 화면이 맡는다.
  final Future<void> Function() onAgree;

  @override
  State<SignupTermsView> createState() => _SignupTermsViewState();
}

class _SignupTermsViewState extends State<SignupTermsView> {
  final _agreed = <TermsTab>{};
  bool _busy = false;

  /// 필수를 빼고 가입을 눌렀을 때 켜짐. 다 체크하면 저절로 사라진다.
  bool _showMissing = false;

  bool get _allAgreed => _agreed.length == TermsTab.values.length;

  void _toggleAll() => setState(() {
    if (_allAgreed) {
      _agreed.clear();
    } else {
      _agreed.addAll(TermsTab.values);
    }
  });

  void _toggle(TermsTab tab) => setState(() {
    if (!_agreed.remove(tab)) _agreed.add(tab);
  });

  Future<void> _submit() async {
    if (!_allAgreed) {
      setState(() => _showMissing = true);
      return;
    }
    setState(() => _busy = true);
    try {
      await widget.onAgree();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: AppColors.bgSurface,
      appBar: const AppHeader(title: '약관 동의'),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.only(top: AppSpacing.s24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: AppSpacing.s24,
                    children: [
                      Text('이용약관에 동의해 주세요', style: textTheme.headlineSmall),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.s16,
                          vertical: AppSpacing.s8,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.brandSurface,
                          borderRadius: BorderRadius.circular(AppRadius.md),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _AgreeRow(
                              label: '모두 동의',
                              checked: _allAgreed,
                              bold: true,
                              onTap: _busy ? null : _toggleAll,
                            ),
                            const Divider(
                              height: AppSpacing.s8,
                              color: AppColors.lineDefault,
                            ),
                            for (final tab in TermsTab.values)
                              _AgreeRow(
                                label: '${tab.label} (필수)',
                                checked: _agreed.contains(tab),
                                onTap: _busy ? null : () => _toggle(tab),
                                onView: () =>
                                    context.pushNamed(Routes.terms, extra: tab),
                              ),
                          ],
                        ),
                      ),
                      // 입력 오류라서 토스트 대신 화면 안 문구로(app_toast.dart 규칙).
                      if (_showMissing && !_allAgreed)
                        const AppErrorText('필수 약관에 모두 동의해야 가입할 수 있어요.'),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.s12),
              AppButton(
                label: '동의하고 가입하기',
                loading: _busy,
                onPressed: _submit,
              ),
              const SizedBox(height: AppSpacing.s16),
            ],
          ),
        ),
      ),
    );
  }
}

/// 체크 아이콘 + 문구 + 「보기」. 줄 전체를 눌러 체크한다(터치 높이 48).
class _AgreeRow extends StatelessWidget {
  const _AgreeRow({
    required this.label,
    required this.checked,
    required this.onTap,
    this.bold = false,
    this.onView,
  });

  final String label;
  final bool checked;
  final bool bold;
  final VoidCallback? onTap;
  final VoidCallback? onView;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      children: [
        Expanded(
          child: Semantics(
            checked: checked,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(AppRadius.sm),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Row(
                  spacing: AppSpacing.s12,
                  children: [
                    // 체크 여부는 색과 함께 모양(채운 원 + 흰 체크 / 빈 원)으로도 구분한다.
                    Icon(
                      checked ? Icons.check_circle : Icons.check_circle_outline,
                      size: 24,
                      color: checked ? AppColors.primary : AppColors.iconMuted,
                    ),
                    Expanded(
                      child: Text(
                        label,
                        style: bold
                            ? textTheme.labelMedium?.copyWith(fontSize: 17)
                            : textTheme.bodyMedium?.copyWith(fontSize: 16),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (onView != null)
          TextButton(
            onPressed: onView,
            style: TextButton.styleFrom(
              minimumSize: const Size(44, 44),
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s4),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              '보기',
              style: textTheme.bodySmall?.copyWith(
                fontSize: 14,
                color: AppColors.primary,
                decoration: TextDecoration.underline,
                decorationColor: AppColors.primary,
              ),
            ),
          ),
      ],
    );
  }
}
