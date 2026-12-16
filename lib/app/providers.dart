import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/config/env.dart';
import '../core/network/api_client.dart';
import '../core/network/auth_interceptor.dart';
import '../core/storage/app_prefs.dart';
import '../core/storage/token_storage.dart';
import '../features/auth/data/api_auth_repository.dart';
import '../features/auth/data/social_sign_in_client.dart';
import '../features/auth/domain/auth_repository.dart';
import '../features/auth/presentation/session_controller.dart';
import '../features/auth/presentation/social_sign_in_service.dart';

/// 스플래시 화면의 최소 표시 시간.
final splashMinDurationProvider = Provider<Duration>(
  (ref) => const Duration(seconds: 2),
);

final splashFinishedProvider = NotifierProvider<SplashFinished, bool>(
  SplashFinished.new,
);

class SplashFinished extends Notifier<bool> {
  @override
  bool build() => false;

  void finish() => state = true;
}

/// main에서 값을 넣어 준다.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('main에서 override 해야 합니다'),
);

final appPrefsProvider = Provider<AppPrefs>(
  (ref) => AppPrefs(ref.watch(sharedPreferencesProvider)),
);

final textPercentProvider = NotifierProvider<TextPercent, int>(TextPercent.new);

class TextPercent extends Notifier<int> {
  static const min = 100;
  static const max = 150;

  @override
  int build() => ref.watch(appPrefsProvider).textPercent.clamp(min, max);

  void preview(int value) => state = value.clamp(min, max);

  Future<void> save() => ref.read(appPrefsProvider).setTextPercent(state);
}

final tokenStorageProvider = Provider<TokenStorage>(
  (ref) => SecureTokenStorage(),
);

final apiClientProvider = Provider<ApiClient>((ref) {
  final dio = createDio(Env.apiBaseUrl);
  dio.interceptors.add(
    AuthInterceptor(
      dio: dio,
      refreshDio: createDio(Env.apiBaseUrl),
      storage: ref.watch(tokenStorageProvider),
      onSessionExpired: () => ref.read(sessionProvider.notifier).expire(),
    ),
  );
  return ApiClient(dio);
});

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => ApiAuthRepository(ref.watch(apiClientProvider)),
);

final socialSignInClientProvider = Provider<SocialSignInClient>(
  (ref) => SdkSocialSignInClient(),
);

final socialSignInServiceProvider = Provider<SocialSignInService>(
  (ref) => SocialSignInService(
    client: ref.watch(socialSignInClientProvider),
    repository: ref.watch(authRepositoryProvider),
    session: ref.read(sessionProvider.notifier),
    prefs: ref.watch(appPrefsProvider),
  ),
);
