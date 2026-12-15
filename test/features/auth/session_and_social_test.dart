import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pilllens/app/providers.dart';
import 'package:pilllens/core/storage/app_prefs.dart';
import 'package:pilllens/core/storage/token_storage.dart';
import 'package:pilllens/features/auth/data/social_sign_in_client.dart';
import 'package:pilllens/features/auth/domain/auth_models.dart';
import 'package:pilllens/features/auth/presentation/session_controller.dart';
import 'package:pilllens/features/auth/presentation/social_sign_in_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fakes.dart';

class _Setup {
  _Setup(this.container, this.storage, this.social, this.repository);

  final ProviderContainer container;
  final MemoryTokenStorage storage;
  final FakeSocialClient social;
  final FakeAuthRepository repository;

  AppPrefs get prefs => container.read(appPrefsProvider);

  SocialSignInService get service =>
      container.read(socialSignInServiceProvider);

  SessionStatus get status => container.read(sessionProvider);
}

Future<_Setup> _setup({String? refresh}) async {
  SharedPreferences.setMockInitialValues({});
  final storage = MemoryTokenStorage(
    access: refresh == null ? null : 'a',
    refresh: refresh,
  );
  final social = FakeSocialClient();
  final repository = FakeAuthRepository();
  final container = ProviderContainer.test(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(
        await SharedPreferences.getInstance(),
      ),
      tokenStorageProvider.overrideWithValue(storage),
      socialSignInClientProvider.overrideWithValue(social),
      authRepositoryProvider.overrideWithValue(repository),
    ],
  );
  container.listen(sessionProvider, (_, _) {});
  await pumpEventQueue();
  return _Setup(container, storage, social, repository);
}

void main() {
  test('refresh 토큰이 있으면 로그인 상태로 복원한다', () async {
    final setup = await _setup(refresh: 'r');
    expect(setup.status, SessionStatus.authenticated);
  });

  test('토큰이 없으면 로그인 안 된 상태로 복원한다', () async {
    final setup = await _setup();
    expect(setup.status, SessionStatus.guest);
  });

  test('소셜 로그인에 성공하면 세션을 만들고 로그인 방법을 저장한다', () async {
    final setup = await _setup();

    final outcome = await setup.service.signIn(SocialProvider.kakao);

    expect(outcome, isA<SocialSignInCompleted>());
    expect(setup.status, SessionStatus.authenticated);
    expect(setup.storage.refresh, 'r');
    expect(setup.prefs.lastLoginMethod, LoginMethod.kakao);
    expect(setup.prefs.pendingSocialLogin, isNull);
  });

  test('가입이 필요하면 세션 없이 04로 넘길 값을 돌려준다', () async {
    final setup = await _setup();
    setup.repository.socialResult = const SocialSignupRequired(
      signupToken: 'signup',
      suggestedName: '하늘',
      profileImageUrl: 'https://example.org/k.jpg',
    );

    final outcome = await setup.service.signIn(SocialProvider.naver);

    final args = (outcome as SocialSignInNeedsProfile).args;
    expect(args.provider, SocialProvider.naver);
    expect(args.signupToken, 'signup');
    expect(args.suggestedName, '하늘');
    expect(args.profileImageUrl, 'https://example.org/k.jpg');
    expect(setup.status, SessionStatus.guest);
  });

  test('SDK 로그인 중에는 표시가 남고 앱이 살아 끝나면 지운다', () async {
    final setup = await _setup();
    final gate = Completer<String>();
    setup.social.onSignIn = (_) => gate.future;

    final running = setup.service.signIn(SocialProvider.kakao);
    await pumpEventQueue();
    expect(setup.prefs.pendingSocialLogin, LoginMethod.kakao);

    gate.complete('sdk-token');
    await running;
    expect(setup.prefs.pendingSocialLogin, isNull);
  });

  test('사용자가 취소해도 표시를 지운다', () async {
    final setup = await _setup();
    setup.social.onSignIn = (_) async => throw const SocialSignInCancelled();

    await expectLater(
      setup.service.signIn(SocialProvider.kakao),
      throwsA(isA<SocialSignInCancelled>()),
    );
    expect(setup.prefs.pendingSocialLogin, isNull);
  });

  test('진행 중에 다시 누르면 무시한다', () async {
    final setup = await _setup();
    final gate = Completer<String>();
    setup.social.onSignIn = (_) => gate.future;

    final first = setup.service.signIn(SocialProvider.kakao);
    final second = await setup.service.signIn(SocialProvider.kakao);

    expect(second, isA<SocialSignInIgnored>());
    gate.complete('sdk-token');
    await first;
  });

  test('로그아웃하면 토큰을 지우고 소셜 SDK도 로그아웃한다', () async {
    final setup = await _setup();
    await setup.container
        .read(sessionProvider.notifier)
        .establish(
          const TokenPair(accessToken: 'a', refreshToken: 'r'),
          LoginMethod.naver,
        );

    await setup.container.read(sessionProvider.notifier).logout();

    expect(setup.status, SessionStatus.guest);
    expect(setup.storage.refresh, isNull);
    expect(setup.social.signedOut, [SocialProvider.naver]);
  });
}
