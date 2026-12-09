import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pilllens/app/providers.dart';
import 'package:pilllens/app/theme/app_theme.dart';
import 'package:pilllens/core/network/api_error.dart';
import 'package:pilllens/features/home/data/fake_home_repository.dart';
import 'package:pilllens/features/home/domain/home_models.dart';
import 'package:pilllens/features/home/presentation/home_page.dart';
import 'package:pilllens/features/home/presentation/home_providers.dart';
import 'package:pilllens/features/home/presentation/widgets/home_sections.dart';
import 'package:pilllens/features/prescription/domain/prescription_models.dart';
import 'package:pilllens/features/prescription/presentation/prescription_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fakes.dart';
import '../../support/prescription_fakes.dart';

/// 처방 카드는 서버 처방 목록([prescriptions]), 최근 확인 기록은 Fake([records]).
Future<ProviderContainer> _pumpHome(
  WidgetTester tester, {
  List<Prescription> prescriptions = const [],
  bool records = false,
  MemoryPrescriptionRepository? repository,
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
        FakeHomeRepository(showRecords: records),
      ),
      prescriptionRepositoryProvider.overrideWithValue(
        repository ?? MemoryPrescriptionRepository(prescriptions),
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
        await _pumpHome(tester, size: size);

        expect(find.text('알약 촬영하기'), findsOneWidget);
        expect(find.text('처방 내역'), findsOneWidget);
        expect(find.byType(HomeRegisterPrescriptionCard), findsOneWidget);
        expect(find.byType(HomePrescriptionCard), findsNothing);
        expect(find.text('최근 확인 기록'), findsNothing);
      });

      testWidgets('1 간편인증 처방은 약국과 병원, 처방일을 보인다', (tester) async {
        await _pumpHome(
          tester,
          prescriptions: SamplePrescriptions.imported,
          size: size,
        );

        expect(find.text('처방 내역'), findsOneWidget);
        expect(find.text('약 3개'), findsOneWidget);
        expect(find.text('희남약국\n헥토의원'), findsOneWidget);
        expect(find.text('2026.09.30 처방'), findsOneWidget);
        expect(find.byType(HomeAddPrescriptionCard), findsOneWidget);
        expect(find.byType(HomeRegisterPrescriptionCard), findsNothing);
      });

      testWidgets('1-c 촬영으로 등록하면 섹션 이름이 등록한 약이다', (tester) async {
        await _pumpHome(
          tester,
          prescriptions: SamplePrescriptions.registered,
          size: size,
        );

        expect(find.text('등록한 약'), findsOneWidget);
        expect(find.text('처방 내역'), findsNothing);
        expect(find.text('처방전 촬영'), findsOneWidget);
        expect(find.text('10월 29일 등록'), findsOneWidget);
        expect(find.byType(HomeAddPrescriptionCard), findsOneWidget);
      });

      testWidgets('1-d 기록이 있으면 최근 확인 기록이 처방 내역 위에 보인다', (tester) async {
        await _pumpHome(
          tester,
          prescriptions: SamplePrescriptions.imported,
          records: true,
          size: size,
        );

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

  testWidgets('홈 탭을 누르면 아무 일도 없다', (tester) async {
    await _pumpHome(tester);

    await tester.tap(find.bySemanticsLabel('홈'));
    await tester.pump();

    expect(find.text(HomePage.pendingMessage), findsNothing);
  });

  testWidgets('디버그에서 로고를 길게 누르면 예시 확인 기록만 보이고 처방은 그대로다', (tester) async {
    await _pumpHome(tester, prescriptions: SamplePrescriptions.registered);
    expect(find.byType(HomeCheckRecordCard), findsNothing);

    await tester.longPress(find.byType(Image).first);
    await tester.pumpAndSettle();

    expect(find.byType(HomeCheckRecordCard), findsNWidgets(2));
    expect(find.byType(HomePrescriptionCard), findsOneWidget);
  });

  testWidgets('처방 카드는 서버에 저장된 목록을 서버 순서대로 보인다', (tester) async {
    final repository = MemoryPrescriptionRepository([
      ...SamplePrescriptions.imported,
      SamplePrescriptions.oct29Photo,
    ]);
    await _pumpHome(tester, repository: repository);

    expect(repository.fetchListCount, 1);
    final cards = tester
        .widgetList<HomePrescriptionCard>(find.byType(HomePrescriptionCard))
        .map((card) => card.prescription.id)
        .toList();
    expect(cards, [
      SamplePrescriptions.oct29Photo.id,
      SamplePrescriptions.sep30.id,
      SamplePrescriptions.sep12.id,
      SamplePrescriptions.aug21.id,
    ]);
  });

  testWidgets('목록을 못 읽으면 다시 시도로 서버에서 다시 읽는다', (tester) async {
    final repository = MemoryPrescriptionRepository(
      SamplePrescriptions.registered,
    )..listError = apiError(ApiErrorCode.network);
    await _pumpHome(tester, repository: repository);
    expect(find.text('다시 시도'), findsOneWidget);
    expect(find.byType(HomePrescriptionCard), findsNothing);

    repository.listError = null;
    await tester.tap(find.text('다시 시도'));
    await tester.pumpAndSettle();
    expect(find.byType(HomePrescriptionCard), findsOneWidget);
    expect(repository.fetchListCount, 2);
  });

  testWidgets('뒤로 가기를 누르면 바로 닫지 않고 종료할지 물어본다', (tester) async {
    await _pumpHome(tester);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('앱을 종료할까요?'), findsOneWidget);

    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(find.text('앱을 종료할까요?'), findsNothing);
    expect(find.byType(HomePage), findsOneWidget);
  });
}
