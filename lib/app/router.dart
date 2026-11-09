import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/presentation/email/email_code_page.dart';
import '../features/auth/presentation/email/email_login_page.dart';
import '../features/auth/presentation/email/email_name_page.dart';
import '../features/auth/presentation/email/email_signup_page.dart';
import '../features/auth/presentation/password/password_code_page.dart';
import '../features/auth/presentation/password/password_email_page.dart';
import '../features/auth/presentation/password/password_new_page.dart';
import '../features/auth/presentation/session_controller.dart';
import '../features/auth/presentation/social_profile_page.dart';
import '../features/auth/presentation/social_sign_in_service.dart';
import '../features/home/presentation/home_page.dart';
import '../features/onboarding/presentation/splash_page.dart';
import '../features/onboarding/presentation/start_page.dart';
import '../features/onboarding/presentation/terms_page.dart';
import 'providers.dart';

/// 라우트 이름 = Figma V1.4.2 화면 번호.
abstract final class Routes {
  static const splash = '00-S';
  static const terms = '00-T';
  static const start = '01';
  static const emailSignup = '02-D';
  static const emailCode = '03-D';
  static const emailName = '04-b';
  static const emailLogin = '02-E';
  static const passwordEmail = '02-F';
  static const passwordCode = '02-F-1';
  static const passwordNew = '02-F-2';
  static const socialProfile = '04';
  static const home = '1';
}

abstract final class RoutePaths {
  static const splash = '/splash';
  static const terms = '/terms';
  static const start = '/start';
  static const emailSignup = '/signup/email';
  static const emailCode = '/signup/email/code';
  static const emailName = '/signup/email/name';
  static const emailLogin = '/login/email';
  static const passwordEmail = '/password';
  static const passwordCode = '/password/code';
  static const passwordNew = '/password/new';
  static const socialProfile = '/signup/social';
  static const home = '/home';

  /// 로그인하면 더 볼 일이 없는 화면들.
  static const guestOnly = {
    start,
    emailSignup,
    emailCode,
    emailName,
    emailLogin,
    passwordEmail,
    passwordCode,
    passwordNew,
    socialProfile,
  };
}

/// 로그인이나 가입이 끝난 뒤 가는 곳. 온보딩 구성이 정해지면 여기만 05로 바꾼다.
const afterAuthLocation = RoutePaths.home;

/// 이동 전에 검사해서 보낼 곳을 돌려준다. null이면 그대로 진행한다.
String? resolveRedirect({
  required SessionStatus status,
  required String location,
  required bool startSeen,
  required bool hasInterruptedLogin,
  required bool splashFinished,
}) {
  if (status == SessionStatus.restoring) {
    return location == RoutePaths.splash ? null : RoutePaths.splash;
  }
  final authenticated = status == SessionStatus.authenticated;
  if (location == RoutePaths.splash) {
    if (!splashFinished) return null;
    if (authenticated) return RoutePaths.home;
    return startSeen && !hasInterruptedLogin
        ? RoutePaths.home
        : RoutePaths.start;
  }
  if (authenticated && RoutePaths.guestOnly.contains(location)) {
    return afterAuthLocation;
  }
  return null;
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier(0);
  ref.listen(sessionProvider, (_, _) => refresh.value++);
  ref.listen(splashFinishedProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: RoutePaths.splash,
    refreshListenable: refresh,
    redirect: (context, state) {
      final prefs = ref.read(appPrefsProvider);
      return resolveRedirect(
        status: ref.read(sessionProvider),
        location: state.matchedLocation,
        startSeen: prefs.startSeen,
        hasInterruptedLogin: prefs.pendingSocialLogin != null,
        splashFinished: ref.read(splashFinishedProvider),
      );
    },
    routes: [
      GoRoute(
        name: Routes.splash,
        path: RoutePaths.splash,
        builder: (context, state) => const SplashPage(),
      ),
      GoRoute(
        name: Routes.terms,
        path: RoutePaths.terms,
        builder: (context, state) =>
            TermsPage(initialTab: state.extra as TermsTab? ?? TermsTab.service),
      ),
      GoRoute(
        name: Routes.start,
        path: RoutePaths.start,
        builder: (context, state) => const StartPage(),
      ),
      GoRoute(
        name: Routes.emailSignup,
        path: RoutePaths.emailSignup,
        builder: (context, state) => const EmailSignupPage(),
      ),
      GoRoute(
        name: Routes.emailCode,
        path: RoutePaths.emailCode,
        builder: (context, state) => const EmailCodePage(),
      ),
      GoRoute(
        name: Routes.emailName,
        path: RoutePaths.emailName,
        builder: (context, state) => const EmailNamePage(),
      ),
      GoRoute(
        name: Routes.emailLogin,
        path: RoutePaths.emailLogin,
        builder: (context, state) =>
            EmailLoginPage(initialEmail: state.extra as String?),
      ),
      GoRoute(
        name: Routes.passwordEmail,
        path: RoutePaths.passwordEmail,
        builder: (context, state) => const PasswordEmailPage(),
      ),
      GoRoute(
        name: Routes.passwordCode,
        path: RoutePaths.passwordCode,
        builder: (context, state) => const PasswordCodePage(),
      ),
      GoRoute(
        name: Routes.passwordNew,
        path: RoutePaths.passwordNew,
        builder: (context, state) => const PasswordNewPage(),
      ),
      GoRoute(
        name: Routes.socialProfile,
        path: RoutePaths.socialProfile,
        // 가입 토큰 없이 들어오면 시작으로 돌려보낸다.
        redirect: (context, state) =>
            state.extra is SocialSignupArgs ? null : RoutePaths.start,
        builder: (context, state) =>
            SocialProfilePage(args: state.extra! as SocialSignupArgs),
      ),
      GoRoute(
        name: Routes.home,
        path: RoutePaths.home,
        builder: (context, state) => const HomePage(),
      ),
    ],
  );
});
