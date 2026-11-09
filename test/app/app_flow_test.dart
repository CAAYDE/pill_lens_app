import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pilllens/app/app.dart';
import 'package:pilllens/app/providers.dart';
import 'package:pilllens/features/auth/presentation/profile_setup_view.dart';
import 'package:pilllens/features/home/presentation/home_page.dart';
import 'package:pilllens/features/onboarding/presentation/start_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fakes.dart';

Future<void> _pumpApp(
  WidgetTester tester, {
  String? refresh,
  Map<String, Object> prefs = const {},
}) async {
  SharedPreferences.setMockInitialValues(prefs);
  final instance = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(instance),
        tokenStorageProvider.overrideWithValue(
          MemoryTokenStorage(refresh: refresh),
        ),
        socialSignInClientProvider.overrideWithValue(FakeSocialClient()),
        authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
      ],
      child: const PillLensApp(),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('첫 실행은 01 시작으로 간다', (tester) async {
    await _pumpApp(tester);
    expect(find.byType(StartPage), findsOneWidget);
  });

  testWidgets('토큰이 있으면 홈으로 가서 이름을 보여 준다', (tester) async {
    await _pumpApp(tester, refresh: 'r');
    expect(find.byType(HomePage), findsOneWidget);
    expect(find.text('김하늘 로그인됨'), findsOneWidget);
  });

  testWidgets('가입 없이 둘러보기를 누르면 홈으로 간다', (tester) async {
    await _pumpApp(tester);
    await tester.tap(find.text('가입 없이 둘러보기'));
    await tester.pumpAndSettle();
    expect(find.byType(HomePage), findsOneWidget);
    expect(find.text('둘러보는 중'), findsOneWidget);
  });

  testWidgets('로그인 중 앱이 정리됐으면 시작 화면에 다시 시도 안내가 뜬다 (01-b)', (tester) async {
    await _pumpApp(
      tester,
      prefs: {'startSeen': true, 'pendingSocialLogin': 'kakao'},
    );
    expect(find.byType(StartPage), findsOneWidget);
    expect(find.text('로그인을 마치지 못했어요'), findsOneWidget);
    expect(find.text('다시 시도'), findsOneWidget);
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
}
