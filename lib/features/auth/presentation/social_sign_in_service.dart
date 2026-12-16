import '../../../core/storage/app_prefs.dart';
import '../data/social_sign_in_client.dart';
import '../domain/auth_models.dart';
import '../domain/auth_repository.dart';
import 'session_controller.dart';

sealed class SocialSignInOutcome {
  const SocialSignInOutcome();
}

class SocialSignInCompleted extends SocialSignInOutcome {
  const SocialSignInCompleted();
}

class SocialSignInNeedsProfile extends SocialSignInOutcome {
  const SocialSignInNeedsProfile(this.args);

  final SocialSignupArgs args;
}

class SocialSignInIgnored extends SocialSignInOutcome {
  const SocialSignInIgnored();
}

/// 04 프로필 설정으로 넘기는 값.
class SocialSignupArgs {
  const SocialSignupArgs({
    required this.provider,
    required this.signupToken,
    this.suggestedName,
    this.profileImageUrl,
  });

  final SocialProvider provider;
  final String signupToken;
  final String? suggestedName;
  final String? profileImageUrl;
}

class SocialSignInService {
  SocialSignInService({
    required this._client,
    required this._repository,
    required this._session,
    required this._prefs,
  });

  final SocialSignInClient _client;
  final AuthRepository _repository;
  final SessionController _session;
  final AppPrefs _prefs;

  bool _running = false;

  /// 실패는 SocialSignInCancelled, SocialSignInFailed, ApiException으로 던진다.
  /// 이미 진행 중이면 [SocialSignInIgnored]를 돌려준다.
  Future<SocialSignInOutcome> signIn(SocialProvider provider) async {
    if (_running) return const SocialSignInIgnored();
    _running = true;
    try {
      return await _signIn(provider);
    } finally {
      _running = false;
    }
  }

  Future<SocialSignInOutcome> _signIn(SocialProvider provider) async {
    await _prefs.setPendingSocialLogin(provider.loginMethod);
    final String sdkToken;
    try {
      sdkToken = await _client.signIn(provider);
    } finally {
      await _prefs.clearPendingSocialLogin();
    }

    final result = await _repository.loginWithSocial(provider, sdkToken);
    switch (result) {
      case SocialLoggedIn(:final tokens):
        await _session.establish(tokens, provider.loginMethod);
        return const SocialSignInCompleted();
      case SocialSignupRequired(
        :final signupToken,
        :final suggestedName,
        :final profileImageUrl,
      ):
        return SocialSignInNeedsProfile(
          SocialSignupArgs(
            provider: provider,
            signupToken: signupToken,
            suggestedName: suggestedName,
            profileImageUrl: profileImageUrl,
          ),
        );
    }
  }
}
