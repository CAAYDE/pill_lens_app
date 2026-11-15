import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pilllens/app/providers.dart';
import 'package:pilllens/app/theme/app_theme.dart';
import 'package:pilllens/features/home/data/fake_home_repository.dart';
import 'package:pilllens/features/home/domain/home_models.dart';
import 'package:pilllens/features/home/presentation/home_page.dart';
import 'package:pilllens/features/home/presentation/home_providers.dart';
import 'package:pilllens/features/home/presentation/widgets/home_sections.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fakes.dart';

Future<ProviderContainer> _pumpHome(
  WidgetTester tester,
  HomeScenario scenario, {
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [
      homeRepositoryProvider.overrideWithValue(
        FakeHomeRepository(scenario: scenario),
      ),
      sharedPreferencesProvider.overrideWithValue(prefs),
      tokenStorageProvider.overrideWithValue(MemoryTokenStorage(refresh: 'r')),
      socialSignInClientProvider.overrideWithValue(FakeSocialClient()),
      authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(theme: AppTheme.light(), home: const HomePage()),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

void main() {
  const sizes = {'390x844': Size(390, 844), '360x640': Size(360, 640)};

  for (final MapEntry(key: name, value: size) in sizes.entries) {
    group('화면 크기 $name', () {
      testWidgets('1-b 처방이 없으면 처방 등록하기 카드 한 줄만 보인다', (tester) async {
        await _pumpHome(tester, HomeScenario.empty, size: size);

        expect(find.text('알약 촬영하기'), findsOneWidget);
        expect(find.text('처방 내역'), findsOneWidget);
        expect(find.byType(HomeRegisterPrescriptionCard), findsOneWidget);
        expect(find.byType(HomePrescriptionCard), findsNothing);
        expect(find.text('최근 확인 기록'), findsNothing);
      });

      testWidgets('1 간편인증 처방은 약국과 병원, 처방일을 보인다', (tester) async {
        await _pumpHome(tester, HomeScenario.imported, size: size);

        expect(find.text('처방 내역'), findsOneWidget);
        expect(find.text('약 3개'), findsOneWidget);
        expect(find.text('희남약국\n헥토의원'), findsOneWidget);
        expect(find.text('2026.09.30 처방'), findsOneWidget);
        expect(find.byType(HomeAddPrescriptionCard), findsOneWidget);
        expect(find.byType(HomeRegisterPrescriptionCard), findsNothing);
      });

      testWidgets('1-c 촬영으로 등록하면 섹션 이름이 등록한 약이다', (tester) async {
        await _pumpHome(tester, HomeScenario.registered, size: size);

        expect(find.text('등록한 약'), findsOneWidget);
        expect(find.text('처방 내역'), findsNothing);
        expect(find.text('처방전 촬영'), findsOneWidget);
        expect(find.text('10월 29일 등록'), findsOneWidget);
        expect(find.byType(HomeAddPrescriptionCard), findsOneWidget);
      });

      testWidgets('1-d 기록이 있으면 최근 확인 기록이 처방 내역 위에 보인다', (tester) async {
        await _pumpHome(tester, HomeScenario.withRecords, size: size);

        expect(find.byType(HomeCheckRecordCard), findsNWidgets(2));
        expect(find.text('2026년 12월 18일\n10시 59분'), findsOneWidget);
        // 모르는 약이 있으면 둘째 줄을 빼지 않는다(안전 규칙 5).
        expect(find.text('4개 중 3개 식별\n모르는 약 1개'), findsOneWidget);
        expect(find.text('3개 모두 식별'), findsOneWidget);

        final records = tester.getTopLeft(find.text('최근 확인 기록'));
        final prescriptions = tester.getTopLeft(find.text('처방 내역'));
        expect(records.dy, lessThan(prescriptions.dy));
      });
    });
  }

  testWidgets('모르는 약만 있는 기록도 모르는 약 개수를 알린다', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HomeCheckRecordCard(
            record: HomeCheckRecord(
              takenAt: DateTime(2026, 12, 1, 9, 5),
              detectedCount: 6,
              identifiedCount: 0,
            ),
            onTap: () {},
          ),
        ),
      ),
    );

    expect(find.text('6개 중 0개 식별\n모르는 약 6개'), findsOneWidget);
    expect(find.byType(Image), findsNWidgets(4));
  });

  testWidgets('연결할 화면이 없는 곳을 누르면 준비 중 토스트가 뜬다', (tester) async {
    await _pumpHome(tester, HomeScenario.empty);

    // 확인 기록 탭과 처방 카드는 화면이 생겨서 이동한다(prescription_flow_test).
    for (final target in [find.bySemanticsLabel('촬영'), find.text('알약 촬영하기')]) {
      await tester.tap(target);
      await tester.pump();
      expect(find.text(HomePage.pendingMessage), findsOneWidget);
      ScaffoldMessenger.of(tester.element(find.byType(HomePage)))
          .removeCurrentSnackBar();
      await tester.pump();
    }
  });

  testWidgets('홈 탭을 누르면 아무 일도 없다', (tester) async {
    await _pumpHome(tester, HomeScenario.empty);

    await tester.tap(find.bySemanticsLabel('홈'));
    await tester.pump();

    expect(find.text(HomePage.pendingMessage), findsNothing);
  });

  testWidgets('디버그에서 로고를 길게 누르면 다음 홈 상태로 바뀐다', (tester) async {
    await _pumpHome(tester, HomeScenario.empty);

    await tester.longPress(find.byType(Image).first);
    await tester.pumpAndSettle();

    // 1 간편인증 상태는 처방 내역과 같은 세 건을 보인다.
    expect(find.byType(HomePrescriptionCard), findsNWidgets(3));
  });

  testWidgets('뒤로 가기를 누르면 바로 닫지 않고 종료할지 물어본다', (tester) async {
    await _pumpHome(tester, HomeScenario.empty);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('앱을 종료할까요?'), findsOneWidget);

    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(find.text('앱을 종료할까요?'), findsNothing);
    expect(find.byType(HomePage), findsOneWidget);
  });
}
