import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pilllens/app/app.dart';
import 'package:pilllens/app/providers.dart';
import 'package:pilllens/core/network/api_error.dart';
import 'package:pilllens/features/auth/presentation/email/email_code_page.dart';
import 'package:pilllens/features/auth/presentation/email/email_login_page.dart';
import 'package:pilllens/features/auth/presentation/profile_setup_view.dart';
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

Future<void> _openEmailSignup(WidgetTester tester) async {
  await _tapText(tester, '이메일로 시작하기');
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

  testWidgets('시작 화면에 둘러보기가 없고 약관 동의 안내가 있다 (01)', (tester) async {
    await _pumpApp(tester);
    expect(find.text('가입 없이 둘러보기'), findsNothing);
    expect(find.textContaining('동의한 것으로 봐요'), findsOneWidget);
  });

  testWidgets('로그인 중 앱이 정리됐으면 시작 화면에 다시 시도 안내가 뜬다 (01-b)', (tester) async {
    await _pumpApp(tester, prefs: {'pendingSocialLogin': 'kakao'});
    expect(find.byType(StartPage), findsOneWidget);
    expect(find.text('로그인을 마치지 못했어요'), findsOneWidget);
    expect(find.text('다시 시도'), findsOneWidget);
  });

  testWidgets('지난번 로그인 방법을 표시한다 (01-a)', (tester) async {
    await _pumpApp(tester, prefs: {'lastLoginMethod': 'naver'});
    expect(find.text('지난번에 이걸로 로그인했어요'), findsOneWidget);
  });

  testWidgets('약관 링크는 누른 문서의 탭으로 열린다 (00-T)', (tester) async {
    await _pumpApp(tester);
    await _tapText(tester, '개인정보 처리방침');
    await tester.pumpAndSettle();
    final chip = tester.widget<ChoiceChip>(
      find.widgetWithText(ChoiceChip, '개인정보 처리방침'),
    );
    expect(chip.selected, isTrue);
    expect(find.text('본문은 확정되면 넣어요'), findsOneWidget);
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
      await _tapText(tester, '저장하고 서비스 연동하기');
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
      await _tapText(tester, '이메일로 시작하기');
      await _fill(tester, '이메일 주소', 'haneul');
      await _fill(tester, '비밀번호', 'short');
      await tester.pump();

      await _tapText(tester, '인증번호 받기');

      expect(find.text('이메일 형식을 확인해 주세요.'), findsOneWidget);
      expect(find.text('영문과 숫자를 섞어 8자 이상 입력해 주세요.'), findsOneWidget);
      expect(find.byType(EmailCodePage), findsNothing);
    });

    testWidgets('이미 가입된 이메일이면 로그인으로 이메일을 넘긴다 (02-D-1)', (tester) async {
      final repository = await _pumpApp(tester);
      repository.sendCodeError = apiError(ApiErrorCode.authEmailAlreadyExists);

      await _openEmailSignup(tester);
      await _tapText(tester, '인증번호 받기');
      expect(find.text('이미 가입된 이메일이에요. 로그인해 주세요.'), findsOneWidget);

      await _tapText(tester, '이 이메일로 로그인하기');
      await tester.pumpAndSettle();
      expect(find.byType(EmailLoginPage), findsOneWidget);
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
      await _tapText(tester, '저장하고 서비스 연동하기');
      await tester.pumpAndSettle();

      expect(find.byType(StartPage), findsOneWidget);
    });
  });

  group('이메일 로그인과 재설정', () {
    Future<void> openLogin(WidgetTester tester) async {
      await _tapText(tester, '이메일로 시작하기');
      await _tapText(tester, '이미 계정이 있으면 로그인');
      await tester.pumpAndSettle();
    }

    testWidgets('로그인하면 홈으로 간다', (tester) async {
      await _pumpApp(tester);
      await openLogin(tester);

      await _fill(tester, '이메일 주소', 'haneul@email.com');
      await _fill(tester, '비밀번호', _password);
      await tester.pump();
      await _tapText(tester, '로그인');
      await tester.pumpAndSettle();

      expect(find.byType(HomePage), findsOneWidget);
    });

    testWidgets('실패하면 어느 쪽이 틀렸는지 구분하지 않고 알려 준다 (02-E-1)', (tester) async {
      final repository = await _pumpApp(tester);
      repository.loginError = apiError(ApiErrorCode.authInvalidCredentials);
      await openLogin(tester);

      await _fill(tester, '이메일 주소', 'haneul@email.com');
      await _fill(tester, '비밀번호', _password);
      await tester.pump();
      await _tapText(tester, '로그인');

      expect(find.text('이메일 또는 비밀번호가 맞지 않아요.'), findsOneWidget);
      expect(find.byType(EmailLoginPage), findsOneWidget);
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
