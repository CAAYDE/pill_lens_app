import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pilllens/app/app.dart';
import 'package:pilllens/app/providers.dart';
import 'package:pilllens/app/router.dart';
import 'package:pilllens/core/network/api_error.dart';
import 'package:pilllens/features/home/presentation/home_page.dart';
import 'package:pilllens/features/prescription/domain/prescription_models.dart';
import 'package:pilllens/features/prescription/presentation/drug_detail_page.dart';
import 'package:pilllens/features/prescription/presentation/prescription_detail_page.dart';
import 'package:pilllens/features/prescription/presentation/prescription_import_choice_page.dart';
import 'package:pilllens/features/prescription/presentation/prescription_providers.dart';
import 'package:pilllens/features/records/presentation/record_providers.dart';
import 'package:pilllens/features/records/presentation/records_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fakes.dart';
import '../../support/record_fakes.dart';
import '../../support/prescription_fakes.dart';

/// 로그인된 채로 홈에서 시작한다.
Future<void> _pumpApp(
  WidgetTester tester, {
  List<Prescription>? prescriptions,
  MemoryPrescriptionRepository? repository,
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
        medicationRecordRepositoryProvider.overrideWithValue(
          MemoryMedicationRecordRepository(),
        ),
        prescriptionRepositoryProvider.overrideWithValue(
          repository ??
              MemoryPrescriptionRepository(
                prescriptions ?? SamplePrescriptions.imported,
              ),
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
    testWidgets('확인 기록 탭에서 등록 내역을 달마다 보인다 (1-2) '
        '${size.width.toInt()}', (tester) async {
      await _pumpApp(tester, size: size);
      await _tap(tester, find.bySemanticsLabel('확인 기록'));
      expect(find.byType(RecordsPage), findsOneWidget);

      // 탭으로 들어오면 촬영 기록이 먼저 보인다(기록이 없으면 2-2-e1).
      expect(find.text('아직 촬영 기록이 없어요'), findsOneWidget);

      await _tap(tester, find.text('등록 내역'));
      expect(find.text('2026년 9월'), findsOneWidget);
      expect(find.text('2건'), findsOneWidget);
      expect(find.text('2026년 8월'), findsOneWidget);
      expect(find.text('희남약국, 헥토의원'), findsOneWidget);
      expect(find.text('1회 0.5정, 하루 1회, 3일'), findsOneWidget);
    });
  }

  testWidgets('등록 내역은 최근 1년부터 보이고 기간 시트로 줄인다 (2-2-f)', (tester) async {
    final now = DateTime.now();
    Prescription at(String id, DateTime? date) => Prescription(
      id: id,
      source: PrescriptionSource.manual,
      date: date,
      drugs: [PrescribedDrug(name: '[약 $id]')],
    );
    await _pumpApp(
      tester,
      prescriptions: [
        at('recent', DateTime(now.year, now.month, now.day - 3)),
        at('half', DateTime(now.year, now.month - 3, 15)),
        at('old', DateTime(now.year - 2, now.month, 1)),
        at('nodate', null),
      ],
    );
    await _tap(tester, find.bySemanticsLabel('확인 기록'));
    await _tap(tester, find.text('등록 내역'));

    expect(find.text('최근 1년'), findsOneWidget);
    expect(find.text('[약 recent]'), findsOneWidget);
    expect(find.text('[약 half]'), findsOneWidget);
    expect(find.text('[약 old]'), findsNothing);
    // 날짜가 없는 처방은 기간과 상관없이 보인다.
    expect(find.text('[약 nodate]'), findsOneWidget);

    await _tap(tester, find.text('최근 1년'));
    await _tap(tester, find.text('최근 1개월').last);
    expect(find.text('최근 1개월'), findsOneWidget);
    expect(find.text('[약 recent]'), findsOneWidget);
    expect(find.text('[약 half]'), findsNothing);
  });

  testWidgets('고른 기간에 처방이 없으면 기록 없음만 보인다', (tester) async {
    final now = DateTime.now();
    await _pumpApp(
      tester,
      prescriptions: [
        Prescription(
          id: 'half',
          source: PrescriptionSource.manual,
          date: DateTime(now.year, now.month - 3, 15),
          drugs: const [PrescribedDrug(name: '[약 half]')],
        ),
      ],
    );
    await _tap(tester, find.bySemanticsLabel('확인 기록'));
    await _tap(tester, find.text('등록 내역'));
    await _tap(tester, find.text('최근 1년'));
    await _tap(tester, find.text('최근 1개월').last);

    expect(find.text('기록 없음'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, '약 등록하기'), findsNothing);
  });

  testWidgets('처방이 없으면 등록 안내가 뜨고 05-M으로 간다 (1-2-e)', (tester) async {
    await _pumpApp(tester, prescriptions: const []);
    await _tap(tester, find.bySemanticsLabel('확인 기록'));
    await _tap(tester, find.text('등록 내역'));

    expect(find.text('아직 등록한 약이 없어요'), findsOneWidget);
    await _tap(tester, find.widgetWithText(FilledButton, '약 등록하기'));

    final page = tester.widget<PrescriptionImportChoicePage>(
      find.byType(PrescriptionImportChoicePage),
    );
    expect(page.adding, isTrue);
    expect(find.text('처방 내역 추가하기'), findsOneWidget);
    expect(find.text('아무것도 없어요'), findsNothing);
    // 「나중에도 추가할 수 있어요.」는 가입 직후 05에만 있다.
    expect(find.text('나중에도 추가할 수 있어요.'), findsNothing);
  });

  testWidgets('홈 등록 내역의 약 추가하기로 등록 방법을 선택한다', (tester) async {
    await _pumpApp(tester);
    await _tap(tester, find.text('약 추가하기'));
    expect(
      tester
          .widget<PrescriptionImportChoicePage>(
            find.byType(PrescriptionImportChoicePage),
          )
          .adding,
      isTrue,
    );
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
    await _pumpApp(tester, prescriptions: SamplePrescriptions.registered);
    await _tap(tester, find.text('처방전 촬영'));

    expect(find.text('등록일 2026.10.29, 약 3개'), findsOneWidget);
    // 약국과 병원 정보가 없으면 그 줄은 비운다.
    expect(find.textContaining('약국,'), findsNothing);
  });

  testWidgets('처방 카드의 약 줄은 누를 수 없고, 목록에 정렬 표시가 없다 (1-2, 11/25)', (
    tester,
  ) async {
    await _pumpApp(tester);
    await _tap(tester, find.bySemanticsLabel('확인 기록'));
    await _tap(tester, find.text('등록 내역'));
    expect(find.byType(RecordsPage), findsOneWidget);
    expect(find.text('희남약국, 헥토의원'), findsOneWidget);
    expect(find.text('최신순'), findsNothing);

    await tester.tap(find.text('[약 이름 C]'));
    await tester.pumpAndSettle();
    expect(find.byType(DrugDetailPage), findsNothing);
    expect(find.byType(RecordsPage), findsOneWidget);
  });

  testWidgets('홈의 등록 내역 제목은 눌러도 확인 기록으로 가지 않는다 (11/25)', (tester) async {
    await _pumpApp(tester);
    await tester.tap(find.text('등록 내역').first);
    await tester.pumpAndSettle();
    expect(find.byType(HomePage), findsOneWidget);
    expect(find.byType(RecordsPage), findsNothing);
  });

  testWidgets('확인 기록 탭에서 뒤로 가면 홈으로 돌아간다', (tester) async {
    await _pumpApp(tester);
    await _tap(tester, find.bySemanticsLabel('확인 기록'));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(HomePage), findsOneWidget);
  });

  testWidgets('다시 저장해 없어진 옛 처방 id로 들어가면 찾지 못했다고 보인다 (#99)', (tester) async {
    await _pumpApp(tester);
    GoRouter.of(tester.element(find.byType(HomePage)))
        .pushNamed(Routes.prescriptionDetail, pathParameters: {'id': '999'});
    await tester.pumpAndSettle();
    expect(find.byType(PrescriptionDetailPage), findsOneWidget);
    expect(find.text('처방을 찾지 못했어요.'), findsOneWidget);
  });

  group('처방 지우기 (1-2-C 맨 아래, 1-2-g, 12/11 C′)', () {
    /// 확인 기록 > 등록 내역 > 9월 30일 카드 「자세히 보기」 > 맨 아래 「이 처방 지우기」 > 1-2-g.
    Future<MemoryPrescriptionRepository> openConfirm(
      WidgetTester tester,
    ) async {
      final repository = MemoryPrescriptionRepository(
        SamplePrescriptions.imported,
      );
      await _pumpApp(tester, repository: repository);
      await _tap(tester, find.bySemanticsLabel('확인 기록'));
      await _tap(tester, find.text('등록 내역'));
      // 카드에는 「···」가 없다. 목록에서 잘못 눌러 지우는 길을 없앴다.
      expect(find.bySemanticsLabel('처방 더 보기'), findsNothing);
      await _tap(tester, find.text('자세히 보기').first);
      expect(find.byType(PrescriptionDetailPage), findsOneWidget);
      await _tap(tester, find.text('이 처방 지우기'));
      expect(find.text('이 처방을 지울까요?'), findsOneWidget);
      // 팝업 안 요약 상자: 날짜와 출처, 약국과 병원, 약 수.
      final dialog = find.byType(Dialog);
      expect(
        find.descendant(of: dialog, matching: find.text('2026년 9월 30일 처방')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: dialog, matching: find.text('희남약국, 헥토의원')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: dialog, matching: find.text('간편인증, 약 3개')),
        findsOneWidget,
      );
      return repository;
    }

    testWidgets('확인하면 처방을 지우고 상세를 닫아 목록으로 돌아간다', (tester) async {
      final repository = await openConfirm(tester);
      await _tap(tester, find.text('지우기'));
      expect(repository.deleted, ['rx-20260930']);
      expect(find.byType(PrescriptionDetailPage), findsNothing);
      expect(find.text('처방을 지웠어요'), findsOneWidget);
      expect(find.text('희남약국, 헥토의원'), findsNothing);
      expect(find.text('가온약국, 한빛의원'), findsOneWidget);
      expect(find.text('1건'), findsNWidgets(2));
    });

    testWidgets('취소하면 지우지 않고 상세에 남는다', (tester) async {
      final repository = await openConfirm(tester);
      await _tap(tester, find.text('취소'));
      expect(repository.deleted, isEmpty);
      expect(find.byType(PrescriptionDetailPage), findsOneWidget);
    });

    testWidgets('이미 없는 처방(PRESCRIPTION_NOT_FOUND)은 지운 것으로 보고 목록을 새로 읽는다', (
      tester,
    ) async {
      final repository = await openConfirm(tester);
      // 확인 팝업이 떠 있는 사이 다른 곳에서 지워진 경우.
      await repository.deletePrescription('rx-20260930');
      await _tap(tester, find.text('지우기'));
      expect(find.byType(PrescriptionDetailPage), findsNothing);
      expect(find.text('처방을 지웠어요'), findsOneWidget);
      expect(find.text('희남약국, 헥토의원'), findsNothing);
    });

    testWidgets('다른 오류면 서버 문구를 보이고 상세에 남는다', (tester) async {
      final repository = await openConfirm(tester);
      repository.deleteError = apiError(
        ApiErrorCode.commonInternalError,
        '잠시 후 다시 시도해 주세요',
      );
      await _tap(tester, find.text('지우기'));
      expect(repository.deleted, isEmpty);
      expect(find.byType(PrescriptionDetailPage), findsOneWidget);
      expect(find.text('잠시 후 다시 시도해 주세요'), findsOneWidget);
    });

    testWidgets('홈 처방 카드로 들어와 지우면 홈으로 돌아간다', (tester) async {
      final repository = MemoryPrescriptionRepository(
        SamplePrescriptions.imported,
      );
      await _pumpApp(tester, repository: repository);
      await _tap(tester, find.text('희남약국\n헥토의원'));
      await _tap(tester, find.text('이 처방 지우기'));
      await _tap(tester, find.text('지우기'));
      expect(repository.deleted, ['rx-20260930']);
      expect(find.byType(PrescriptionDetailPage), findsNothing);
      expect(find.byType(HomePage), findsOneWidget);
      expect(find.text('희남약국\n헥토의원'), findsNothing);
    });
  });
}
