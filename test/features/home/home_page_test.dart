import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pilllens/app/providers.dart';
import 'package:pilllens/app/theme/app_theme.dart';
import 'package:pilllens/core/network/api_error.dart';
import 'package:pilllens/features/home/presentation/home_page.dart';
import 'package:pilllens/features/home/presentation/widgets/home_sections.dart';
import 'package:pilllens/features/prescription/domain/prescription_models.dart';
import 'package:pilllens/features/prescription/presentation/prescription_providers.dart';
import 'package:pilllens/features/records/domain/medication_record.dart';
import 'package:pilllens/features/records/presentation/record_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fakes.dart';
import '../../support/prescription_fakes.dart';
import '../../support/record_fakes.dart';

/// 처방 카드는 서버 처방 목록([prescriptions]), 최근 촬영 내역은 복용 기록 목록([records]).
Future<ProviderContainer> _pumpHome(
  WidgetTester tester, {
  List<Prescription> prescriptions = const [],
  List<MedicationRecord> records = const [],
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
      medicationRecordRepositoryProvider.overrideWithValue(
        MemoryMedicationRecordRepository(records),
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
        expect(find.text('등록 내역'), findsOneWidget);
        expect(find.byType(HomeRegisterPrescriptionCard), findsOneWidget);
        expect(find.byType(HomePrescriptionCard), findsNothing);
        expect(find.text('최근 촬영 내역'), findsNothing);
      });

      testWidgets('1 간편인증 처방은 약국과 병원, 처방일을 보인다', (tester) async {
        await _pumpHome(
          tester,
          prescriptions: SamplePrescriptions.imported,
          size: size,
        );

        expect(find.text('등록 내역'), findsOneWidget);
        expect(find.text('약 3개'), findsOneWidget);
        expect(find.text('희남약국\n헥토의원'), findsOneWidget);
        expect(find.text('2026.09.30 처방'), findsOneWidget);
        expect(find.byType(HomeAddPrescriptionCard), findsOneWidget);
        expect(find.byType(HomeRegisterPrescriptionCard), findsNothing);
      });

      testWidgets('1-c 촬영으로 등록해도 등록 내역으로 표시한다', (tester) async {
        await _pumpHome(
          tester,
          prescriptions: SamplePrescriptions.registered,
          size: size,
        );

        expect(find.text('등록한 약'), findsNothing);
        expect(find.text('등록 내역'), findsOneWidget);
        expect(find.text('처방전 촬영'), findsOneWidget);
        expect(find.text('10월 29일 등록'), findsOneWidget);
        expect(find.byType(HomeAddPrescriptionCard), findsOneWidget);
      });

      testWidgets('1-d 기록이 있으면 최근 촬영 내역이 등록 내역 위에 보인다', (tester) async {
        await _pumpHome(
          tester,
          prescriptions: SamplePrescriptions.imported,
          records: SampleRecords.all,
          size: size,
        );

        expect(find.byType(HomeCheckRecordCard), findsNWidgets(3));
        expect(find.text('2026년 12월 18일\n10:59'), findsOneWidget);
        // 기록에는 확인한 약만 있어 그 수만 보인다(#103).
        final cards = find.byType(HomeCheckRecordCard);
        expect(
          find.descendant(of: cards, matching: find.text('약 3개')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: cards, matching: find.text('약 1개')),
          findsNWidgets(2),
        );

        final records = tester.getTopLeft(find.text('최근 촬영 내역'));
        final prescriptions = tester.getTopLeft(find.text('등록 내역'));
        expect(records.dy, lessThan(prescriptions.dy));
      });
    });
  }

  testWidgets('최근 촬영 내역은 최신 5건까지만 보인다', (tester) async {
    final many = [
      for (var day = 20; day > 12; day--)
        MedicationRecord(
          id: '$day',
          takenAt: DateTime(2026, 12, day, 9),
          drugs: SampleRecords.dec11.drugs,
        ),
    ];
    await _pumpHome(tester, records: many);

    final ids = tester
        .widgetList<HomeCheckRecordCard>(find.byType(HomeCheckRecordCard))
        .map((card) => card.record.id)
        .toList();
    expect(ids, ['20', '19', '18', '17', '16']);
  });

  testWidgets('제목을 바꾼 기록은 그 제목으로 보인다', (tester) async {
    await _pumpHome(tester, records: [SampleRecords.dec11.withTitle('아침 약')]);

    expect(find.text('아침 약'), findsOneWidget);
  });

  testWidgets('홈 탭을 누르면 아무 일도 없다', (tester) async {
    await _pumpHome(tester);

    await tester.tap(find.bySemanticsLabel('홈'));
    await tester.pump();

    expect(find.text('준비 중이에요'), findsNothing);
  });

  testWidgets('처방 카드는 서버에 저장된 목록을 서버 순서대로 보인다', (tester) async {
    final repository = MemoryPrescriptionRepository([
      ...SamplePrescriptions.imported,
      SamplePrescriptions.oct29Photo,
    ]);
    await _pumpHome(tester, repository: repository);

    expect(repository.fetchListCount, 1);
    expect(find.text('약 추가하기'), findsOneWidget);
    expect(
      tester.getTopRight(find.byType(HomeAddPrescriptionCard)).dx,
      lessThan(tester.getTopLeft(find.byType(HomePrescriptionCard).first).dx),
    );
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
