import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../app/router.dart';
import '../../../core/network/api_error.dart';
import '../../../core/widgets/app_toast.dart';
import '../data/social_sign_in_client.dart';
import '../domain/auth_models.dart';
import 'social_sign_in_service.dart';

const _retryLabel = '다시 시도';
const _notFinished = '로그인을 마치지 못했어요';

/// 카카오, 네이버 버튼에서 부른다. 02-E 로그인 화면과 01-b 다시 시도 안내가 쓴다.
Future<void> startSocialSignIn(
  BuildContext context,
  WidgetRef ref,
  SocialProvider provider,
) async {
  final service = ref.read(socialSignInServiceProvider);
  try {
    final outcome = await service.signIn(provider);
    if (outcome is SocialSignInNeedsProfile && context.mounted) {
      await context.pushNamed(Routes.socialProfile, extra: outcome.args);
    }
  } on SocialSignInCancelled {
    if (context.mounted) showAppToast(context, '로그인을 취소했어요');
  } on SocialSignInFailed {
    if (context.mounted) _showRetry(context, ref, provider);
  } on ApiException catch (exception) {
    if (context.mounted) showAppToast(context, exception.message);
  }
}

void _showRetry(BuildContext context, WidgetRef ref, SocialProvider provider) =>
    showAppToast(
      context,
      _notFinished,
      actionLabel: _retryLabel,
      onAction: () => startSocialSignIn(context, ref, provider),
    );

/// 화면 01-b. 로그인하러 나간 사이 앱이 정리됐다가 다시 켜진 경우 안내한다.
/// 01 시작 화면 전체를 이 위젯으로 감싼다.
class SocialLoginRetryHost extends ConsumerStatefulWidget {
  const SocialLoginRetryHost({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<SocialLoginRetryHost> createState() =>
      _SocialLoginRetryHostState();
}

class _SocialLoginRetryHostState extends ConsumerState<SocialLoginRetryHost> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _showIfInterrupted());
  }

  Future<void> _showIfInterrupted() async {
    final prefs = ref.read(appPrefsProvider);
    final provider = SocialProvider.fromLoginMethod(prefs.pendingSocialLogin);
    if (provider == null) return;
    await prefs.clearPendingSocialLogin();
    if (mounted) _showRetry(context, ref, provider);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
