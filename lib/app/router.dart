import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/presentation/email/email_code_page.dart';
import '../features/auth/presentation/login_page.dart';
import '../features/auth/presentation/email/email_name_page.dart';
import '../features/auth/presentation/email/email_signup_page.dart';
import '../features/auth/presentation/password/password_code_page.dart';
import '../features/auth/presentation/password/password_email_page.dart';
import '../features/auth/presentation/password/password_new_page.dart';
import '../features/auth/presentation/session_controller.dart';
import '../features/auth/presentation/signup_terms_page.dart';
import '../features/auth/presentation/social_profile_page.dart';
import '../features/auth/presentation/social_sign_in_service.dart';
import '../features/capture/presentation/capture_page.dart';
import '../features/capture/presentation/captured_pill_page.dart';
import '../features/capture/presentation/detection_page.dart';
import '../features/capture/presentation/identifying_page.dart';
import '../features/capture/presentation/result_page.dart';
import '../features/capture/presentation/same_shot_check.dart';
import '../features/catalog/presentation/drug_info_page.dart';
import '../features/home/presentation/home_page.dart';
import '../features/mypage/presentation/my_page.dart';
import '../features/mypage/presentation/password_change_page.dart';
import '../features/mypage/presentation/profile_edit_page.dart';
import '../features/onboarding/presentation/splash_page.dart';
import '../features/onboarding/presentation/start_page.dart';
import '../features/onboarding/presentation/terms_page.dart';
import '../features/prescription/domain/manual_registration.dart';
import '../features/prescription/presentation/drug_detail_page.dart';
import '../features/prescription/presentation/easy_auth/easy_auth_identity_page.dart';
import '../features/prescription/presentation/easy_auth/easy_auth_result_pages.dart';
import '../features/prescription/presentation/easy_auth/easy_auth_start_pages.dart';
import '../features/prescription/presentation/easy_auth/easy_auth_wait_page.dart';
import '../features/prescription/presentation/manual/drug_search_page.dart';
import '../features/prescription/presentation/manual/prescription_added_page.dart';
import '../features/prescription/presentation/prescription_detail_page.dart';
import '../features/prescription/presentation/prescription_photo_page.dart';
import '../features/prescription/presentation/prescription_import_choice_page.dart';
import '../features/records/presentation/record_detail_page.dart';
import '../features/records/presentation/records_page.dart';
import 'main_tabs.dart';
import 'providers.dart';

/// 라우트 이름 = Figma V1.4.2 화면 번호.
abstract final class Routes {
  static const splash = '00-S';
  static const terms = '00-T';
  static const start = '01';
  static const emailSignup = '02-D';
  static const emailCode = '03-D';
  static const emailName = '04-b';

  /// 로그인 후보 2(11/24): 이메일 로그인과 간편 로그인을 한 화면에 둔다.
  static const login = '02-E';
  static const passwordEmail = '02-F';
  static const passwordCode = '02-F-1';
  static const passwordNew = '02-F-2';
  static const socialProfile = '04';

  /// 가입 마지막 단계 약관 동의. Figma에 번호가 없어 04, 04-b 뒤에 -T를 붙였다.
  static const socialTerms = '04-T';
  static const emailTerms = '04-b-T';
  static const prescriptionImport = '05';
  static const prescriptionAdd = '05-M';
  static const easyAuthConsent = '05-A';
  static const easyAuthApp = '06';
  static const easyAuthIdentity = '06-A';
  static const easyAuthWait = '07';
  static const easyAuthFailed = '07-D';

  /// 11/25부터 옛 09-B 처방 상세(약 빼기)도 이 화면 카드 안에서 한다.
  static const importReview = '09';
  static const shootingGuide = '10';
  static const prescriptionPhoto = '05-B';
  static const drugSearch = '05-C';
  static const prescriptionAdded = '09-D';
  static const home = '1';
  static const records = '2';
  static const recordDetail = '2-2-c';
  static const prescriptionDetail = '1-2-C';
  static const drugDetail = '1-2-A';
  static const drugInfo = '1-1-3';
  static const capture = '1-1';
  static const identifying = '1-1-1b';
  static const detection = '1-1-1';
  static const captureResult = '1-1-2';
  static const capturedPill = '1-1-2a';
  static const myPage = '3';
  static const profileEdit = '3-1';
  static const passwordChange = '3-1-1';
}

abstract final class RoutePaths {
  static const splash = '/splash';
  static const terms = '/terms';
  static const start = '/start';
  static const emailSignup = '/signup/email';
  static const emailCode = '/signup/email/code';
  static const emailName = '/signup/email/name';
  static const login = '/login';
  static const passwordEmail = '/password';
  static const passwordCode = '/password/code';
  static const passwordNew = '/password/new';
  static const socialProfile = '/signup/social';

  /// extra로 SocialSignupTermsArgs를 받는다.
  static const socialTerms = '/signup/social/terms';

  /// extra로 04-b에서 정한 이름(String)을 받는다.
  static const emailTerms = '/signup/email/terms';
  static const prescriptionImport = '/prescriptions/import';
  static const prescriptionAdd = '/prescriptions/add';
  static const easyAuthConsent = '/prescriptions/easy-auth';
  static const easyAuthApp = '/prescriptions/easy-auth/app';
  static const easyAuthIdentity = '/prescriptions/easy-auth/identity';
  static const easyAuthWait = '/prescriptions/easy-auth/wait';
  static const easyAuthFailed = '/prescriptions/easy-auth/failed';
  static const importReview = '/prescriptions/import/review';
  static const shootingGuide = '/prescriptions/import/done';

  static const prescriptionPhoto = '/prescriptions/add/photo';

  /// extra로 가입 직후 흐름인지(bool)를 받는다.
  static const drugSearch = '/prescriptions/add/search';

  /// extra로 등록 결과(PrescriptionAddResult)를 받는다.
  static const prescriptionAdded = '/prescriptions/add/done';

  /// `?tab=prescription`이면 처방 내역 탭을 연다.
  static const records = '/records';
  static const recordDetail = '/records/:id';
  static const prescriptionDetail = '/prescriptions/:id';
  static const drugDetail = '/prescriptions/:id/drugs/:index';
  static const drugInfo = '/drugs/:itemSeq';

  /// extra로 다시 찍을 알약 번호(int)를 주면 「이 알만 다시 찍기」(1-1-2c).
  static const capture = '/capture';
  static const identifying = '/capture/identify';
  static const detection = '/capture/detection';
  static const captureResult = '/capture/result';

  /// 1-1-2a 후보 목록, 1-1-2b 모르는 약. 번호는 1부터.
  static const capturedPill = '/capture/result/pills/:number';
  static const home = '/home';
  static const myPage = '/mypage';
  static const profileEdit = '/mypage/profile';
  static const passwordChange = '/mypage/password';

  /// 로그인하지 않아도 볼 수 있는 화면. 나머지는 모두 로그인이 필요하다(11/9 회의).
  static const public = {splash, terms, ...guestOnly, ...passwordReset};

  /// 로그인하면 더 볼 일이 없는 화면들.
  static const guestOnly = {
    start,
    emailSignup,
    emailCode,
    emailName,
    emailTerms,
    login,
    socialProfile,
    socialTerms,
  };

  /// 비밀번호 찾기(02-F). 로그인 화면에서도, 로그인한 채로 3-1-1에서도 들어온다.
  static const passwordReset = {passwordEmail, passwordCode, passwordNew};
}

/// 로그인이나 가입이 끝난 뒤 가는 곳.
/// 약관 동의(04-T, 04-b-T)에서 방금 가입했으면 05 처방 내역 불러오기로, 로그인이면 1 홈으로 보낸다.
String afterAuthLocation({required bool justSignedUp}) =>
    justSignedUp ? RoutePaths.prescriptionImport : RoutePaths.home;

/// 쌓인 화면을 [routeName] 화면이 맨 위에 올 때까지 닫는다. 없으면 첫 화면에서 멈춘다.
void popUntilRoute(BuildContext context, String routeName) =>
    Navigator.of(context)
        .popUntil((route) => route.settings.name == routeName || route.isFirst);

/// 이동 전에 검사해서 보낼 곳을 돌려준다. null이면 그대로 진행한다.
String? resolveRedirect({
  required SessionStatus status,
  required String location,
  required bool splashFinished,
  required bool justSignedUp,
}) {
  if (status == SessionStatus.restoring) {
    return location == RoutePaths.splash ? null : RoutePaths.splash;
  }
  final authenticated = status == SessionStatus.authenticated;
  if (location == RoutePaths.splash) {
    if (!splashFinished) return null;
    return authenticated ? RoutePaths.home : RoutePaths.start;
  }
  if (authenticated) {
    return RoutePaths.guestOnly.contains(location)
        ? afterAuthLocation(justSignedUp: justSignedUp)
        : null;
  }
  return RoutePaths.public.contains(location) ? null : RoutePaths.start;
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
      return resolveRedirect(
        status: ref.read(sessionProvider),
        location: state.matchedLocation,
        splashFinished: ref.read(splashFinishedProvider),
        justSignedUp: ref.read(sessionProvider.notifier).justSignedUp,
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
        name: Routes.emailTerms,
        path: RoutePaths.emailTerms,
        // 이름 없이 들어오면(앱을 다시 띄운 경우 등) 로그인부터 다시 한다.
        redirect: (context, state) =>
            state.extra is String ? null : RoutePaths.login,
        builder: (context, state) =>
            EmailSignupTermsPage(name: state.extra! as String),
      ),
      GoRoute(
        name: Routes.login,
        path: RoutePaths.login,
        builder: (context, state) => const LoginPage(),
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
        name: Routes.socialTerms,
        path: RoutePaths.socialTerms,
        redirect: (context, state) =>
            state.extra is SocialSignupTermsArgs ? null : RoutePaths.start,
        builder: (context, state) =>
            SocialSignupTermsPage(args: state.extra! as SocialSignupTermsArgs),
      ),
      GoRoute(
        name: Routes.prescriptionImport,
        path: RoutePaths.prescriptionImport,
        builder: (context, state) => const PrescriptionImportChoicePage(),
      ),
      GoRoute(
        name: Routes.prescriptionAdd,
        path: RoutePaths.prescriptionAdd,
        builder: (context, state) =>
            const PrescriptionImportChoicePage(adding: true),
      ),
      GoRoute(
        name: Routes.easyAuthConsent,
        path: RoutePaths.easyAuthConsent,
        builder: (context, state) => const EasyAuthConsentPage(),
      ),
      GoRoute(
        name: Routes.easyAuthApp,
        path: RoutePaths.easyAuthApp,
        builder: (context, state) => const EasyAuthAppPage(),
      ),
      GoRoute(
        name: Routes.easyAuthIdentity,
        path: RoutePaths.easyAuthIdentity,
        builder: (context, state) => const EasyAuthIdentityPage(),
      ),
      GoRoute(
        name: Routes.easyAuthWait,
        path: RoutePaths.easyAuthWait,
        builder: (context, state) => const EasyAuthWaitPage(),
      ),
      GoRoute(
        name: Routes.easyAuthFailed,
        path: RoutePaths.easyAuthFailed,
        builder: (context, state) => const EasyAuthFailedPage(),
      ),
      GoRoute(
        name: Routes.importReview,
        path: RoutePaths.importReview,
        builder: (context, state) => const ImportReviewPage(),
      ),
      GoRoute(
        name: Routes.shootingGuide,
        path: RoutePaths.shootingGuide,
        builder: (context, state) => const ShootingGuidePage(),
      ),
      GoRoute(
        name: Routes.prescriptionPhoto,
        path: RoutePaths.prescriptionPhoto,
        builder: (context, state) =>
            PrescriptionPhotoPage(fromOnboarding: state.extra == true),
      ),
      GoRoute(
        name: Routes.drugSearch,
        path: RoutePaths.drugSearch,
        builder: (context, state) =>
            DrugSearchPage(fromOnboarding: state.extra as bool? ?? false),
      ),
      GoRoute(
        name: Routes.prescriptionAdded,
        path: RoutePaths.prescriptionAdded,
        // 결과 없이 들어오면(앱을 다시 띄운 경우 등) 홈으로.
        redirect: (context, state) =>
            state.extra is PrescriptionAddResult ? null : RoutePaths.home,
        builder: (context, state) => PrescriptionAddedPage(
          result: state.extra! as PrescriptionAddResult,
        ),
      ),
      // 위의 처방 경로들보다 뒤에 둬야 :id가 그 경로를 가로채지 않는다.
      GoRoute(
        name: Routes.prescriptionDetail,
        path: RoutePaths.prescriptionDetail,
        builder: (context, state) =>
            PrescriptionDetailPage(id: state.pathParameters['id']!),
      ),
      GoRoute(
        name: Routes.drugDetail,
        path: RoutePaths.drugDetail,
        builder: (context, state) => DrugDetailPage(
          prescriptionId: state.pathParameters['id']!,
          index: int.tryParse(state.pathParameters['index']!) ?? -1,
        ),
      ),
      GoRoute(
        name: Routes.drugInfo,
        path: RoutePaths.drugInfo,
        builder: (context, state) {
          final itemSeq = state.pathParameters['itemSeq']!;
          // 촬영 결과에서 들어오면 extra로 알약 번호가 온다.
          final number = state.extra as int?;
          return DrugInfoPage(
            itemSeq: itemSeq,
            footer: number == null
                ? null
                : SameShotCheckSection(number: number, itemSeq: itemSeq),
          );
        },
      ),
      GoRoute(
        name: Routes.capture,
        path: RoutePaths.capture,
        builder: (context, state) =>
            CapturePage(retakeNumber: state.extra as int?),
      ),
      GoRoute(
        name: Routes.identifying,
        path: RoutePaths.identifying,
        // 사진 없이 들어오면(앱을 다시 띄운 경우 등) 촬영으로 돌려보낸다.
        redirect: (context, state) =>
            state.extra is IdentifyArgs ? null : RoutePaths.capture,
        builder: (context, state) =>
            IdentifyingPage(args: state.extra! as IdentifyArgs),
      ),
      GoRoute(
        name: Routes.detection,
        path: RoutePaths.detection,
        builder: (context, state) => const DetectionPage(),
      ),
      GoRoute(
        name: Routes.captureResult,
        path: RoutePaths.captureResult,
        builder: (context, state) => const CaptureResultPage(),
      ),
      GoRoute(
        name: Routes.capturedPill,
        path: RoutePaths.capturedPill,
        builder: (context, state) => CapturedPillPage(
          number: int.tryParse(state.pathParameters['number']!) ?? -1,
        ),
      ),
      GoRoute(
        name: Routes.records,
        path: RoutePaths.records,
        pageBuilder: (context, state) {
          final previous = previousAppTab(state.extra);
          final page = RecordsPage(
            initialTab: RecordsTab.fromQuery(state.uri.queryParameters['tab']),
            previousTab: previous,
          );
          return previous == null
              ? MaterialPage(key: state.pageKey, child: page)
              : NoTransitionPage(key: state.pageKey, child: page);
        },
      ),
      GoRoute(
        name: Routes.recordDetail,
        path: RoutePaths.recordDetail,
        builder: (context, state) =>
            RecordDetailPage(id: state.pathParameters['id']!),
      ),
      GoRoute(
        name: Routes.home,
        path: RoutePaths.home,
        pageBuilder: (context, state) {
          final previous = previousAppTab(state.extra);
          final page = HomePage(previousTab: previous);
          return previous == null
              ? MaterialPage(key: state.pageKey, child: page)
              : NoTransitionPage(key: state.pageKey, child: page);
        },
      ),
      GoRoute(
        name: Routes.myPage,
        path: RoutePaths.myPage,
        builder: (context, state) => const MyPage(),
      ),
      GoRoute(
        name: Routes.profileEdit,
        path: RoutePaths.profileEdit,
        builder: (context, state) => const ProfileEditPage(),
      ),
      GoRoute(
        name: Routes.passwordChange,
        path: RoutePaths.passwordChange,
        builder: (context, state) => const PasswordChangePage(),
      ),
    ],
  );
});
