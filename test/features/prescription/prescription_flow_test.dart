import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pilllens/app/app.dart';
import 'package:pilllens/app/providers.dart';
import 'package:pilllens/features/home/presentation/home_page.dart';
import 'package:pilllens/features/mypage/presentation/my_page.dart';
import 'package:pilllens/features/prescription/data/fake_prescription_repository.dart';
import 'package:pilllens/features/prescription/presentation/drug_detail_page.dart';
import 'package:pilllens/features/prescription/presentation/prescription_detail_page.dart';
import 'package:pilllens/features/prescription/presentation/prescription_import_choice_page.dart';
import 'package:pilllens/features/prescription/presentation/prescription_providers.dart';
import 'package:pilllens/features/records/presentation/records_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fakes.dart';

/// 로그인된 채로 홈에서 시작한다.
Future<void> _pumpApp(
  WidgetTester tester, {
  PrescriptionScenario scenario = PrescriptionScenario.imported,
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({'lastLoginMethod': 'email'});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        splashMinDurationProvider.overrideWithValue(Duration.zero),
        sharedPreferencesProvider.overrideWithValue(prefs),
        tokenStorageProvider.overrideWithValue(
          MemoryTokenStorage(refresh: 'r'),
        ),
        socialSignInClientProvider.overrideWithValue(FakeSocialClient()),
        authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
        prescriptionRepositoryProvider.overrideWithValue(
          FakePrescriptionRepository(scenario: scenario),
        ),
      ],
      child: const PillLensApp(),
    ),
  );
  await tester.pump();
  await tester.pumpAndSettle();
  expect(find.byType(HomePage), findsOneWidget);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  for (final size in const [Size(390, 844), Size(360, 640)]) {
    testWidgets('확인 기록 탭에서 처방 내역을 달마다 보인다 (1-2) '
        '${size.width.toInt()}', (tester) async {
      await _pumpApp(tester, size: size);
      await _tap(tester, find.bySemanticsLabel('확인 기록'));
      expect(find.byType(RecordsPage), findsOneWidget);

      // 탭으로 들어오면 촬영 기록이 먼저 보이고 아직 자리만 있다.
      expect(find.text('촬영 기록은 준비 중이에요'), findsOneWidget);

      await _tap(tester, find.text('처방 내역'));
      expect(find.text('2026년 9월'), findsOneWidget);
      expect(find.text('2건'), findsOneWidget);
      expect(find.text('2026년 8월'), findsOneWidget);
      expect(find.text('희남약국, 헥토의원'), findsOneWidget);
      expect(find.text('1회 0.5정, 하루 1회, 3일'), findsOneWidget);
    });
  }

  testWidgets('처방이 없으면 등록 안내가 뜨고 05-M으로 간다 (1-2-e)', (tester) async {
    await _pumpApp(tester, scenario: PrescriptionScenario.empty);
    await _tap(tester, find.bySemanticsLabel('확인 기록'));
    await _tap(tester, find.text('처방 내역'));

    expect(find.text('등록된 처방이 없어요'), findsOneWidget);
    await _tap(tester, find.widgetWithText(FilledButton, '처방 등록하기'));

    final page = tester.widget<PrescriptionImportChoicePage>(
      find.byType(PrescriptionImportChoicePage),
    );
    expect(page.adding, isTrue);
    expect(find.text('아무것도 없어요'), findsNothing);
    expect(find.text('이미 등록된 약은 한 번만 남겨요.'), findsOneWidget);
  });

  testWidgets('홈 처방 카드에서 처방 상세와 약품 상세로 들어간다 (1-2-C, 1-2-A)', (tester) async {
    await _pumpApp(tester);
    await _tap(tester, find.text('희남약국\n헥토의원'));
    expect(find.byType(PrescriptionDetailPage), findsOneWidget);
    expect(find.text('처방일 2026.09.30, 약 3개'), findsOneWidget);
    expect(find.text('처방 약 3개'), findsOneWidget);

    await _tap(tester, find.text('[약 이름 C]'));
    expect(find.byType(DrugDetailPage), findsOneWidget);
    expect(find.text('해열, 진통'), findsOneWidget);
    expect(find.text('아세트아미노펜 500mg'), findsOneWidget);
    expect(find.text('희남약국'), findsOneWidget);
  });

  testWidgets('촬영으로 등록한 처방은 등록일과 등록 방식을 보인다', (tester) async {
    await _pumpApp(tester, scenario: PrescriptionScenario.registered);
    await _tap(tester, find.text('처방전 촬영'));

    expect(find.text('등록일 2026.10.29, 약 3개'), findsOneWidget);
    // 약국과 병원 정보가 없으면 그 줄은 비운다.
    expect(find.textContaining('약국,'), findsNothing);
  });

  testWidgets('마이페이지 처방 내역에 마지막 처방일이 붙고 처방 내역 탭으로 간다', (tester) async {
    await _pumpApp(tester);
    await _tap(tester, find.bySemanticsLabel('마이페이지'));
    expect(find.byType(MyPage), findsOneWidget);
    expect(find.text('마지막 9월 30일'), findsOneWidget);

    await _tap(tester, find.text('처방 내역'));
    expect(find.byType(RecordsPage), findsOneWidget);
    expect(find.text('희남약국, 헥토의원'), findsOneWidget);

    // 마이페이지에서 쌓여 들어왔으면 뒤로 가면 마이페이지로 돌아간다.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(MyPage), findsOneWidget);
  });

  testWidgets('확인 기록 탭에서 뒤로 가면 홈으로 돌아간다', (tester) async {
    await _pumpApp(tester);
    await _tap(tester, find.bySemanticsLabel('확인 기록'));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(HomePage), findsOneWidget);
  });
}
