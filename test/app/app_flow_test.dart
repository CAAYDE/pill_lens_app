import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pilllens/app/app.dart';
import 'package:pilllens/app/providers.dart';
import 'package:pilllens/core/network/api_error.dart';
import 'package:pilllens/features/auth/presentation/email/email_code_page.dart';
import 'package:pilllens/core/storage/app_prefs.dart';
import 'package:pilllens/features/auth/domain/auth_models.dart';
import 'package:pilllens/features/auth/presentation/login_page.dart';
import 'package:pilllens/features/auth/presentation/profile_setup_view.dart';
import 'package:pilllens/features/auth/presentation/signup_terms_page.dart';
import 'package:pilllens/features/auth/presentation/widgets/social_login_buttons.dart';
import 'package:pilllens/features/home/presentation/home_page.dart';
import 'package:pilllens/features/onboarding/presentation/start_page.dart';
import 'package:pilllens/features/prescription/presentation/prescription_import_choice_page.dart';
import 'package:pilllens/features/prescription/presentation/prescription_providers.dart';
import 'package:pilllens/features/records/presentation/record_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fakes.dart';
import '../support/record_fakes.dart';
import '../support/prescription_fakes.dart';

const _password = 'test1234';

Future<FakeAuthRepository> _pumpApp(
  WidgetTester tester, {
  String? refresh,
  Map<String, Object> prefs = const {},
}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues(prefs);
  final instance = await SharedPreferences.getInstance();
  final repository = FakeAuthRepository();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        splashMinDurationProvider.overrideWithValue(Duration.zero),
        sharedPreferencesProvider.overrideWithValue(instance),
        tokenStorageProvider.overrideWithValue(
          MemoryTokenStorage(refresh: refresh),
        ),
        socialSignInClientProvider.overrideWithValue(FakeSocialClient()),
        authRepositoryProvider.overrideWithValue(repository),
        medicationRecordRepositoryProvider.overrideWithValue(
          MemoryMedicationRecordRepository(),
        ),
        prescriptionRepositoryProvider.overrideWithValue(
          MemoryPrescriptionRepository(),
        ),
      ],
      child: const PillLensApp(),
    ),
  );
  await tester.pump();
  await tester.pumpAndSettle();
  return repository;
}

Future<void> _tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text));
  await tester.pump();
  await tester.tap(find.text(text));
  // 인증번호 화면의 1초 타이머 때문에 pumpAndSettle 대신 시간을 지정한다.
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> _fill(WidgetTester tester, String label, String text) =>
    tester.enterText(
      find.descendant(
        of: find
            .ancestor(of: find.text(label), matching: find.byType(Column))
            .first,
        matching: find.byType(TextField),
      ),
      text,
    );

/// 같은 문구가 제목에도 있는 버튼(「로그인」 등)은 버튼으로 찾아 누른다.
Future<void> _tapButton(WidgetTester tester, String label) async {
  final button = find.widgetWithText(FilledButton, label);
  await tester.ensureVisible(button);
  await tester.pump();
  await tester.tap(button);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

FilledButton _button(WidgetTester tester, String label) =>
    tester.widget<FilledButton>(find.widgetWithText(FilledButton, label));

/// 01 시작 → 「시작하기」 → 02-E 로그인.
Future<void> _openLogin(WidgetTester tester) async {
  await _tapText(tester, '시작하기');
  await tester.pumpAndSettle();
}

Future<void> _openEmailSignup(WidgetTester tester) async {
  await _openLogin(tester);
  await _tapText(tester, '이메일로 회원가입');
  await tester.pumpAndSettle();
  await _fill(tester, '이메일 주소', 'haneul@email.com');
  await _fill(tester, '비밀번호', _password);
  await tester.pump();
}

void main() {
  testWidgets('첫 실행은 01 시작으로 간다', (tester) async {
    await _pumpApp(tester);
    expect(find.byType(StartPage), findsOneWidget);
  });

  testWidgets('토큰이 있으면 홈으로 간다', (tester) async {
    await _pumpApp(tester, refresh: 'r');
    expect(find.byType(HomePage), findsOneWidget);
  });

  testWidgets('시작 화면은 시작하기만 있고 누르면 로그인으로 간다 (01)', (tester) async {
    await _pumpApp(tester);
    expect(find.text('촬영 한번으로 알약 검색'), findsOneWidget);
    expect(find.text('가입 없이 둘러보기'), findsNothing);
    // 동의는 가입 마지막 약관 동의 단계에서 받는다.
    expect(find.textContaining('동의한 것으로 봐요'), findsNothing);
    expect(find.byType(KakaoLoginButton), findsNothing);

    await _openLogin(tester);

    expect(find.byType(LoginPage), findsOneWidget);
    expect(find.byType(KakaoLoginButton), findsOneWidget);
    expect(find.byType(NaverLoginButton), findsOneWidget);
    expect(find.text('비밀번호 찾기'), findsOneWidget);
    expect(find.text('이메일로 회원가입'), findsOneWidget);
    expect(find.text('최근 로그인'), findsNothing);
  });

  testWidgets('로그인 중 앱이 정리됐으면 시작 화면에 다시 시도 안내가 뜬다 (01-b)', (tester) async {
    await _pumpApp(tester, prefs: {'pendingSocialLogin': 'kakao'});
    expect(find.byType(StartPage), findsOneWidget);
    expect(find.text('로그인을 마치지 못했어요'), findsOneWidget);
    expect(find.text('다시 시도'), findsOneWidget);
  });

  group('최근 로그인 배지 (01-a)', () {
    Finder badgeOn(Finder button) => find.descendant(
      of: find.ancestor(of: button, matching: find.byType(LastLoginBadge)),
      matching: find.text('최근 로그인'),
    );

    testWidgets('네이버로 로그인했으면 네이버 버튼에 붙는다', (tester) async {
      await _pumpApp(tester, prefs: {'lastLoginMethod': 'naver'});
      await _openLogin(tester);
      expect(find.text('최근 로그인'), findsOneWidget);
      expect(badgeOn(find.byType(NaverLoginButton)), findsOneWidget);
    });

    testWidgets('카카오로 로그인했으면 카카오 버튼에 붙는다', (tester) async {
      await _pumpApp(tester, prefs: {'lastLoginMethod': 'kakao'});
      await _openLogin(tester);
      expect(find.text('최근 로그인'), findsOneWidget);
      expect(badgeOn(find.byType(KakaoLoginButton)), findsOneWidget);
    });

    testWidgets('이메일로 로그인했으면 로그인 버튼에 붙는다', (tester) async {
      await _pumpApp(tester, prefs: {'lastLoginMethod': 'email'});
      await _openLogin(tester);
      expect(find.text('최근 로그인'), findsOneWidget);
      expect(badgeOn(find.widgetWithText(FilledButton, '로그인')), findsOneWidget);
    });
  });

  testWidgets('프로필 설정은 이름이 비면 버튼이 꺼진다 (04)', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ProfileSetupView(
          description: '설명',
          helper: '안내',
          onSubmit: (_) async {},
        ),
      ),
    );

    FilledButton button() =>
        tester.widget<FilledButton>(find.byType(FilledButton));
    expect(button().onPressed, isNull);

    await tester.enterText(find.byType(TextField), '하늘');
    await tester.pump();
    expect(button().onPressed, isNotNull);
    expect(find.text('2 / 20'), findsOneWidget);
  });

  group('이메일 가입', () {
    testWidgets('입력, 인증번호, 이름을 거쳐 가입하면 05를 지나 홈으로 간다', (tester) async {
      final repository = await _pumpApp(tester);

      await _openEmailSignup(tester);
      await _tapText(tester, '인증번호 받기');
      expect(find.byType(EmailCodePage), findsOneWidget);
      expect(find.text('haneul@email.com'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '481927');
      await tester.pump();
      await _tapText(tester, '인증하고 다음으로');
      expect(find.byType(ProfileSetupView), findsOneWidget);

      await tester.enterText(find.byType(TextField), '하늘');
      await tester.pump();
      await _tapButton(tester, '다음');
      expect(find.byType(SignupTermsView), findsOneWidget);

      // 필수 항목이 빠진 채 누르면 이유를 보여 주고 가입은 부르지 않는다.
      const missing = '필수 약관에 모두 동의해야 가입할 수 있어요.';
      expect(_button(tester, '동의하고 가입하기').onPressed, isNotNull);
      expect(find.text(missing), findsNothing);
      await _tapButton(tester, '동의하고 가입하기');
      expect(find.text(missing), findsOneWidget);
      await _tapText(tester, '이용약관 (필수)');
      await _tapButton(tester, '동의하고 가입하기');
      expect(find.text(missing), findsOneWidget);
      expect(repository.lastSignup, isNull);
      // 다 체크하면 문구는 저절로 사라진다.
      await _tapText(tester, '개인정보 처리방침 (필수)');
      expect(find.text(missing), findsNothing);
      expect(repository.lastSignup, isNull);

      await _tapButton(tester, '동의하고 가입하기');
      await tester.pumpAndSettle();

      expect(find.byType(PrescriptionImportChoicePage), findsOneWidget);
      expect(repository.lastSignup, {
        'email': 'haneul@email.com',
        'password': _password,
        'name': '하늘',
        'token': 'verified',
      });

      await _tapText(tester, '아무것도 없어요');
      await _tapText(tester, '다음');
      await tester.pumpAndSettle();
      expect(find.byType(HomePage), findsOneWidget);
    });

    testWidgets('형식이 틀리면 서버에 보내지 않고 알려 준다', (tester) async {
      await _pumpApp(tester);
      await _openLogin(tester);
      await _tapText(tester, '이메일로 회원가입');
      await tester.pumpAndSettle();
      await _fill(tester, '이메일 주소', 'haneul');
      await _fill(tester, '비밀번호', 'short');
      await tester.pump();

      await _tapText(tester, '인증번호 받기');

      expect(find.text('이메일 형식을 확인해 주세요.'), findsOneWidget);
      expect(find.text('영문과 숫자를 섞어 8자 이상 입력해 주세요.'), findsOneWidget);
      expect(find.byType(EmailCodePage), findsNothing);
    });

    testWidgets('이미 가입된 이메일이면 로그인 화면으로 돌아가 이메일을 채운다 (02-D-1)', (tester) async {
      final repository = await _pumpApp(tester);
      repository.sendCodeError = apiError(ApiErrorCode.authEmailAlreadyExists);

      await _openEmailSignup(tester);
      await _tapText(tester, '인증번호 받기');
      expect(find.text('이미 가입된 이메일이에요. 로그인해 주세요.'), findsOneWidget);

      await _tapText(tester, '이 이메일로 로그인하기');
      await tester.pumpAndSettle();
      expect(find.byType(LoginPage), findsOneWidget);
      expect(find.text('haneul@email.com'), findsOneWidget);
    });

    testWidgets('발송 한도면 인증번호 화면에서 한도를 보여 준다 (03-D-3)', (tester) async {
      final repository = await _pumpApp(tester);
      repository.sendCodeError = apiError(ApiErrorCode.emailSendLimitExceeded);

      await _openEmailSignup(tester);
      await _tapText(tester, '인증번호 받기');

      expect(find.text('오늘은 인증번호를 더 받을 수 없어요.'), findsOneWidget);
    });

    testWidgets('인증 토큰이 만료되면 처음부터 다시 하게 한다', (tester) async {
      final repository = await _pumpApp(tester);
      repository.signupError = apiError(ApiErrorCode.emailVerificationInvalid);

      await _openEmailSignup(tester);
      await _tapText(tester, '인증번호 받기');
      await tester.enterText(find.byType(TextField), '481927');
      await tester.pump();
      await _tapText(tester, '인증하고 다음으로');
      await tester.enterText(find.byType(TextField), '하늘');
      await tester.pump();
      await _tapButton(tester, '다음');
      await _tapText(tester, '모두 동의');
      await _tapButton(tester, '동의하고 가입하기');
      await tester.pumpAndSettle();

      expect(find.byType(LoginPage), findsOneWidget);
    });
  });

  group('소셜 가입', () {
    testWidgets('신규면 프로필, 약관 동의를 거쳐 가입하고 05로 간다', (tester) async {
      final repository = await _pumpApp(tester);
      repository.socialResult = const SocialSignupRequired(
        signupToken: 'signup',
        suggestedName: '하늘',
      );

      await _openLogin(tester);
      await _tapText(tester, '카카오 로그인');
      await tester.pumpAndSettle();
      expect(find.byType(ProfileSetupView), findsOneWidget);
      expect(find.text('하늘'), findsOneWidget);

      await _tapButton(tester, '다음');
      await tester.pumpAndSettle();
      expect(find.byType(SignupTermsView), findsOneWidget);
      const missing = '필수 약관에 모두 동의해야 가입할 수 있어요.';

      // 모두 동의는 다시 누르면 모두 풀리고, 풀린 채 누르면 가입하지 않는다.
      await _tapText(tester, '모두 동의');
      await _tapText(tester, '모두 동의');
      await _tapButton(tester, '동의하고 가입하기');
      expect(find.text(missing), findsOneWidget);
      expect(repository.lastSocialSignup, isNull);
      await _tapText(tester, '모두 동의');
      expect(find.text(missing), findsNothing);
      expect(repository.lastSocialSignup, isNull);

      await _tapButton(tester, '동의하고 가입하기');
      await tester.pumpAndSettle();

      expect(find.byType(PrescriptionImportChoicePage), findsOneWidget);
      expect(repository.lastSocialSignup, {'token': 'signup', 'name': '하늘'});
      final context = tester.element(find.byType(PrescriptionImportChoicePage));
      final prefs = ProviderScope.containerOf(context).read(appPrefsProvider);
      expect(prefs.lastLoginMethod, LoginMethod.kakao);
    });

    testWidgets('약관 보기는 누른 문서의 탭으로 열린다 (00-T)', (tester) async {
      final repository = await _pumpApp(tester);
      repository.socialResult = const SocialSignupRequired(
        signupToken: 'signup',
        suggestedName: '하늘',
      );
      await _openLogin(tester);
      await _tapText(tester, '네이버 로그인');
      await tester.pumpAndSettle();
      await _tapButton(tester, '다음');
      await tester.pumpAndSettle();

      await tester.tap(find.text('보기').last);
      await tester.pumpAndSettle();
      final chip = tester.widget<ChoiceChip>(
        find.widgetWithText(ChoiceChip, '개인정보 처리방침'),
      );
      expect(chip.selected, isTrue);
      expect(find.text('1. 처리하는 개인정보'), findsOneWidget);
      expect(find.text('제1조 (목적)'), findsNothing);
    });

    testWidgets('가입 토큰이 만료되면 로그인 화면으로 돌아간다', (tester) async {
      final repository = await _pumpApp(tester);
      repository
        ..socialResult = const SocialSignupRequired(signupToken: 'signup')
        ..socialSignupError = apiError(ApiErrorCode.authInvalidSignupToken);
      await _openLogin(tester);
      await _tapText(tester, '카카오 로그인');
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '하늘');
      await tester.pump();
      await _tapButton(tester, '다음');
      await tester.pumpAndSettle();
      await _tapText(tester, '모두 동의');
      await _tapButton(tester, '동의하고 가입하기');
      await tester.pumpAndSettle();

      expect(find.byType(LoginPage), findsOneWidget);
    });

    testWidgets('이미 가입한 계정이면 바로 홈으로 간다', (tester) async {
      await _pumpApp(tester);
      await _openLogin(tester);
      await _tapText(tester, '카카오 로그인');
      await tester.pumpAndSettle();

      expect(find.byType(HomePage), findsOneWidget);
    });
  });

  group('이메일 로그인과 재설정', () {
    Future<void> openLogin(WidgetTester tester) => _openLogin(tester);

    testWidgets('로그인하면 홈으로 간다', (tester) async {
      await _pumpApp(tester);
      await openLogin(tester);

      await _fill(tester, '이메일', 'haneul@email.com');
      await _fill(tester, '비밀번호', _password);
      await tester.pump();
      await _tapButton(tester, '로그인');
      await tester.pumpAndSettle();

      expect(find.byType(HomePage), findsOneWidget);
      final context = tester.element(find.byType(HomePage));
      final prefs = ProviderScope.containerOf(context).read(appPrefsProvider);
      expect(prefs.lastLoginMethod, LoginMethod.email);
    });

    testWidgets('실패하면 어느 쪽이 틀렸는지 구분하지 않고 알려 준다 (02-E-1)', (tester) async {
      final repository = await _pumpApp(tester);
      repository.loginError = apiError(ApiErrorCode.authInvalidCredentials);
      await openLogin(tester);

      await _fill(tester, '이메일', 'haneul@email.com');
      await _fill(tester, '비밀번호', _password);
      await tester.pump();
      await _tapButton(tester, '로그인');

      expect(find.text('이메일 또는 비밀번호가 맞지 않아요.'), findsOneWidget);
      expect(find.byType(LoginPage), findsOneWidget);
    });

    Future<void> openNewPassword(WidgetTester tester) async {
      await openLogin(tester);
      await _tapText(tester, '비밀번호 찾기');
      await tester.pumpAndSettle();
      await _fill(tester, '이메일 주소', 'haneul@email.com');
      await tester.pump();
      await _tapText(tester, '인증번호 받기');
      await tester.enterText(find.byType(TextField), '481927');
      await tester.pump();
      await _tapText(tester, '확인하고 새 비밀번호 정하기');
    }

    testWidgets('가입 정보가 없으면 그것만 알려 준다 (02-F-3)', (tester) async {
      final repository = await _pumpApp(tester);
      repository.sendCodeError = apiError(ApiErrorCode.authEmailNotFound);
      await openLogin(tester);
      await _tapText(tester, '비밀번호 찾기');
      await tester.pumpAndSettle();

      await _fill(tester, '이메일 주소', 'haneul@email.com');
      await tester.pump();
      await _tapText(tester, '인증번호 받기');

      expect(find.text('이 이메일로 가입한 정보가 없어요.'), findsOneWidget);
    });

    testWidgets('두 비밀번호가 다르면 보내지 않는다 (02-F-2)', (tester) async {
      final repository = await _pumpApp(tester);
      await openNewPassword(tester);

      await _fill(tester, '새 비밀번호', _password);
      await _fill(tester, '새 비밀번호 확인', 'other1234');
      await tester.pump();
      await _tapText(tester, '비밀번호 바꾸기');

      expect(find.text('비밀번호가 서로 달라요.'), findsOneWidget);
      expect(repository.lastReset, isNull);
    });

    testWidgets('재설정이 끝나면 바로 로그인되어 홈으로 가고 토스트가 뜬다', (tester) async {
      final repository = await _pumpApp(tester);
      await openNewPassword(tester);

      await _fill(tester, '새 비밀번호', _password);
      await _fill(tester, '새 비밀번호 확인', _password);
      await tester.pump();
      await _tapText(tester, '비밀번호 바꾸기');
      await tester.pumpAndSettle();

      expect(find.byType(HomePage), findsOneWidget);
      expect(find.text('비밀번호를 바꿨어요'), findsOneWidget);
      expect(repository.lastReset, {
        'email': 'haneul@email.com',
        'password': _password,
        'token': 'verified',
      });
    });
  });
}
