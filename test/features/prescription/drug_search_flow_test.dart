import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pilllens/app/app.dart';
import 'package:pilllens/app/providers.dart';
import 'package:pilllens/app/router.dart';
import 'package:pilllens/core/network/api_error.dart';
import 'package:pilllens/features/catalog/data/api_catalog_repository.dart';
import 'package:pilllens/features/catalog/domain/catalog_models.dart';
import 'package:pilllens/features/catalog/domain/catalog_repository.dart';
import 'package:pilllens/features/catalog/presentation/catalog_providers.dart';
import 'package:pilllens/features/home/presentation/home_page.dart';
import 'package:pilllens/features/prescription/domain/manual_registration.dart';
import 'package:pilllens/features/prescription/domain/prescription_models.dart';
import 'package:pilllens/features/prescription/presentation/easy_auth/easy_auth_flow.dart';
import 'package:pilllens/features/prescription/presentation/easy_auth/easy_auth_result_pages.dart';
import 'package:pilllens/features/prescription/presentation/manual/drug_search_page.dart';
import 'package:pilllens/features/prescription/presentation/prescription_detail_page.dart';
import 'package:pilllens/features/prescription/presentation/prescription_providers.dart';
import 'package:pilllens/features/records/presentation/record_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fakes.dart';
import '../../support/record_fakes.dart';
import '../../support/prescription_fakes.dart';

const _tylenol = CatalogSearchItem(
  itemSeq: '202106092',
  name: '타이레놀정500밀리그람(아세트아미노펜)',
  company: '한국존슨앤드존슨',
  formLabel: '정제',
  pill: true,
  ingredients: ['아세트아미노펜'],
);

const _syrup = CatalogSearchItem(
  itemSeq: '201900001',
  name: '판콜아이시럽(덱시부프로펜)',
  company: '동화약품',
  formLabel: '시럽/물약',
  saleStatus: SaleStatus.exportOnly,
);

class _FakeCatalog implements CatalogRepository {
  final queries = <String>[];

  @override
  Future<List<CatalogSearchItem>> search(String name, {int size = 20}) async {
    queries.add(name);
    if (name == '오류') throw apiError(ApiErrorCode.commonInternalError, '서버 문구');
    if (name.startsWith('타이')) return const [_tylenol, _syrup];
    return const [];
  }

  @override
  Future<CatalogDrug> fetchDrug(String itemSeq) async =>
      throw apiError(ApiErrorCode.catalogNotFound);
}

Future<(ProviderContainer, _FakeCatalog, MemoryPrescriptionRepository)>
_pumpApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({'lastLoginMethod': 'email'});
  final prefs = await SharedPreferences.getInstance();
  final catalog = _FakeCatalog();
  final prescriptions = MemoryPrescriptionRepository(
    SamplePrescriptions.imported,
  );
  final container = ProviderContainer(
    overrides: [
      splashMinDurationProvider.overrideWithValue(Duration.zero),
      sharedPreferencesProvider.overrideWithValue(prefs),
      tokenStorageProvider.overrideWithValue(MemoryTokenStorage(refresh: 'r')),
      socialSignInClientProvider.overrideWithValue(FakeSocialClient()),
      authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
      medicationRecordRepositoryProvider.overrideWithValue(
        MemoryMedicationRecordRepository(),
      ),
      prescriptionRepositoryProvider.overrideWithValue(prescriptions),
      catalogRepositoryProvider.overrideWithValue(catalog),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const PillLensApp()),
  );
  await tester.pump();
  await tester.pumpAndSettle();
  return (container, catalog, prescriptions);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// 05-M 처방 추가 → 「직접 검색해서 추가하기」 → 05-C.
Future<void> _openDrugSearch(
  WidgetTester tester,
  ProviderContainer container,
) async {
  container.read(routerProvider).pushNamed(Routes.prescriptionAdd);
  await tester.pumpAndSettle();
  await _tap(tester, find.text('직접 검색해서 추가하기'));
  await _tap(tester, find.text('다음'));
  expect(find.byType(DrugSearchPage), findsOneWidget);
}

Future<void> _search(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField), text);
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pumpAndSettle();
}

FilledButton _registerButton(WidgetTester tester) => tester
    .widget<FilledButton>(find.widgetWithText(FilledButton, '이 약들로 처방 등록'));

void main() {
  testWidgets('검색해서 담고 등록하면 09를 거쳐 09-D에서 이미 등록된 약은 건너뛴다', (tester) async {
    final (container, catalog, prescriptions) = await _pumpApp(tester);
    await _openDrugSearch(tester, container);
    expect(_registerButton(tester).onPressed, isNull);

    await _search(tester, '타이레놀');
    // 입력이 멈춘 뒤 한 번만 부른다.
    expect(catalog.queries, ['타이레놀']);
    expect(find.text('타이레놀정500밀리그람(아세트아미노펜)'), findsOneWidget);
    expect(find.text('한국존슨앤드존슨'), findsOneWidget);
    expect(find.text('정제'), findsOneWidget);
    expect(find.text('시럽/물약'), findsOneWidget);
    expect(find.text('수출용'), findsOneWidget);
    // 「판매 중」은 태그로 보이지 않는다(#79).
    expect(find.text('판매 중'), findsNothing);

    await _tap(tester, find.bySemanticsLabel('타이레놀정500밀리그람(아세트아미노펜) 추가'));
    await _tap(tester, find.bySemanticsLabel('판콜아이시럽(덱시부프로펜) 추가'));
    expect(find.text('추가한 약 2개'), findsOneWidget);
    expect(find.text('추가됨'), findsNWidgets(2));
    // 「추가」와 「추가됨」은 같은 폭이라 눌러도 카드가 흔들리지 않는다.
    expect(tester.getSize(find.byType(FilledButton).first).width, 76);
    // 추가한 약 칩은 검색창 바로 밑, 결과보다 위에 있다.
    expect(
      tester.getTopLeft(find.byType(InputChip).first).dy,
      lessThan(tester.getTopLeft(find.text('한국존슨앤드존슨')).dy),
    );

    await _tap(tester, find.text('이 약들로 처방 등록'));
    expect(find.text('추가한 약을 확인해 주세요'), findsOneWidget);
    await _tap(tester, find.text('확인하고 다음으로'));

    expect(find.text('처방을 등록했어요'), findsOneWidget);
    expect(find.text('새로 추가한 약 1개'), findsOneWidget);
    expect(find.text('판콜아이시럽(덱시부프로펜)'), findsOneWidget);
    expect(find.text('이미 등록된 약 1개는 건너뛰었어요'), findsOneWidget);
    expect(
      find.text('타이레놀정500밀리그람(아세트아미노펜), 9월 30일 간편인증으로 등록'),
      findsOneWidget,
    );
    // 저장 직전에 서버 목록을 새로 읽어 비교하고, 건너뛴 약은 빼고 한 번만 보낸다.
    expect(prescriptions.fetchListCount, greaterThanOrEqualTo(1));
    expect(prescriptions.saveRequests, [
      [
        {
          'source': 'MANUAL',
          'drugs': [
            {'name': '판콜아이시럽(덱시부프로펜)', 'itemSeq': '201900001'},
          ],
        },
      ],
    ]);
    final saved = prescriptions.items.first;
    expect(saved.source, PrescriptionSource.manual);
    expect(saved.drugs.map((d) => d.itemSeq), ['201900001']);
    expect(container.read(prescriptionImportDraftProvider).results, isEmpty);

    // 「바로 확인하기」는 서버가 준 새 id로 처방 상세를 연다.
    await _tap(tester, find.text('바로 확인하기'));
    expect(find.byType(PrescriptionDetailPage), findsOneWidget);
    expect(
      tester
          .widget<PrescriptionDetailPage>(find.byType(PrescriptionDetailPage))
          .id,
      saved.id,
    );
    expect(find.text('판콜아이시럽(덱시부프로펜)'), findsOneWidget);
    await _tap(tester, find.byTooltip('뒤로 가기'));
    expect(find.byType(HomePage), findsOneWidget);
  });

  testWidgets('담은 약은 칩이나 「추가됨」으로 다시 뺄 수 있다', (tester) async {
    final (container, _, _) = await _pumpApp(tester);
    await _openDrugSearch(tester, container);
    await _search(tester, '타이레놀');

    await _tap(tester, find.bySemanticsLabel('판콜아이시럽(덱시부프로펜) 추가'));
    await _tap(tester, find.bySemanticsLabel('판콜아이시럽(덱시부프로펜) 빼기'));
    expect(find.text('추가한 약 0개'), findsOneWidget);

    await _tap(tester, find.bySemanticsLabel('판콜아이시럽(덱시부프로펜) 추가'));
    await _tap(tester, find.byTooltip('빼기'));
    expect(find.text('추가한 약 0개'), findsOneWidget);
    expect(_registerButton(tester).onPressed, isNull);
  });

  testWidgets('담은 약이 있으면 뒤로 가기 전에 묻고, 없으면 바로 나간다 (12/3)', (tester) async {
    final (container, _, _) = await _pumpApp(tester);
    await _openDrugSearch(tester, container);

    // 담은 약이 없으면 묻지 않는다.
    await _tap(tester, find.byTooltip('뒤로 가기'));
    expect(find.byType(DrugSearchPage), findsNothing);
    await _tap(tester, find.text('다음'));
    await _search(tester, '타이레놀');
    await _tap(tester, find.bySemanticsLabel('판콜아이시럽(덱시부프로펜) 추가'));

    // 헤더 ‹: 취소하면 그대로 남는다.
    await _tap(tester, find.byTooltip('뒤로 가기'));
    expect(find.text('추가한 약을 두고 나갈까요?'), findsOneWidget);
    expect(find.text('지금 나가면 추가한 약 1개가 사라져요.'), findsOneWidget);
    await _tap(tester, find.text('취소'));
    expect(find.byType(DrugSearchPage), findsOneWidget);
    expect(find.text('추가한 약 1개'), findsOneWidget);

    // 시스템 뒤로 가기도 같은 팝업, 「나가기」면 나간다.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('추가한 약을 두고 나갈까요?'), findsOneWidget);
    await _tap(tester, find.text('나가기'));
    expect(find.byType(DrugSearchPage), findsNothing);
  });

  testWidgets('끌거나 빈 곳, 「추가」를 누르면 키보드가 내려간다 (11/25)', (tester) async {
    final (container, _, _) = await _pumpApp(tester);
    await _openDrugSearch(tester, container);
    Future<void> focus() async {
      await tester.showKeyboard(find.byType(TextField));
      await tester.pump();
      expect(tester.testTextInput.isVisible, isTrue);
    }

    // 결과가 화면에 다 들어와 스크롤이 안 될 때도 끌면 내려간다.
    await _search(tester, '타이레놀');
    await focus();
    await tester.drag(find.text('한국존슨앤드존슨'), const Offset(0, -150));
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isFalse);

    await focus();
    await tester.tap(find.text('추가한 약 0개'));
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isFalse);

    await focus();
    await _tap(tester, find.bySemanticsLabel('판콜아이시럽(덱시부프로펜) 추가'));
    expect(tester.testTextInput.isVisible, isFalse);
  });

  testWidgets('결과가 없으면 05-C-1, 실패하면 서버 문구와 다시 시도', (tester) async {
    final (container, catalog, _) = await _pumpApp(tester);
    await _openDrugSearch(tester, container);

    await _search(tester, '없는약');
    expect(find.text('검색 결과가 없어요.'), findsOneWidget);

    await _search(tester, '오류');
    expect(find.text('서버 문구'), findsOneWidget);
    await _tap(tester, find.text('다시 시도'));
    expect(catalog.queries.where((q) => q == '오류'), hasLength(2));
  });

  testWidgets('모두 이미 등록된 약이면 저장 API를 부르지 않는다', (tester) async {
    final (container, _, prescriptions) = await _pumpApp(tester);
    await _openDrugSearch(tester, container);
    await _search(tester, '타이레놀');
    await _tap(tester, find.bySemanticsLabel('타이레놀정500밀리그람(아세트아미노펜) 추가'));
    await _tap(tester, find.text('이 약들로 처방 등록'));
    await _tap(tester, find.text('확인하고 다음으로'));

    expect(find.text('이미 등록된 약이에요'), findsOneWidget);
    expect(find.text('새로 추가한 약 0개'), findsOneWidget);
    expect(prescriptions.saveRequests, isEmpty);
  });

  testWidgets('중복은 저장 직전 서버 목록과 비교한다 (05-M, #55)', (tester) async {
    final (container, _, prescriptions) = await _pumpApp(tester);
    await _openDrugSearch(tester, container);
    await _search(tester, '타이레놀');
    await _tap(tester, find.bySemanticsLabel('판콜아이시럽(덱시부프로펜) 추가'));
    await _tap(tester, find.text('이 약들로 처방 등록'));

    // 앱이 목록을 읽은 뒤 다른 기기에서 같은 약을 등록했다.
    await prescriptions.savePrescriptions(const [
      Prescription(
        id: 'other-device',
        source: PrescriptionSource.manual,
        date: null,
        drugs: [PrescribedDrug(name: '판콜아이시럽', itemSeq: '201900001')],
      ),
    ]);
    prescriptions.saveRequests.clear();

    await _tap(tester, find.text('확인하고 다음으로'));
    expect(find.text('이미 등록된 약이에요'), findsOneWidget);
    expect(prescriptions.saveRequests, isEmpty);
  });

  testWidgets('저장 중에는 버튼이 막히고, 실패하면 09에 그대로 남아 서버 문구를 보인다', (tester) async {
    final (container, _, prescriptions) = await _pumpApp(tester);
    await _openDrugSearch(tester, container);
    await _search(tester, '타이레놀');
    await _tap(tester, find.bySemanticsLabel('판콜아이시럽(덱시부프로펜) 추가'));
    await _tap(tester, find.text('이 약들로 처방 등록'));

    prescriptions
      ..saveGate = Completer<void>()
      ..saveError = apiError(ApiErrorCode.commonInternalError, '서버 오류 문구');
    await tester.tap(find.text('확인하고 다음으로'));
    await tester.pump();

    // 저장 중: 버튼이 눌리지 않아 두 번 보내지 않는다.
    final button = tester.widget<FilledButton>(find.byType(FilledButton).last);
    expect(button.onPressed, isNull);
    await tester.tap(find.byType(FilledButton).last, warnIfMissed: false);
    await tester.pump();
    expect(prescriptions.saveRequests, hasLength(1));

    prescriptions.saveGate!.complete();
    await tester.pumpAndSettle();

    expect(find.byType(ImportReviewPage), findsOneWidget);
    expect(find.text('처방을 저장하지 못했어요.\n서버 오류 문구'), findsOneWidget);
    expect(find.text('판콜아이시럽(덱시부프로펜)'), findsOneWidget);
    expect(container.read(prescriptionImportDraftProvider).results, isNotEmpty);

    // 다시 누르면 저장되고 09-D로 간다.
    prescriptions
      ..saveGate = null
      ..saveError = null;
    await _tap(tester, find.text('확인하고 다음으로'));
    expect(find.text('처방을 등록했어요'), findsOneWidget);
    expect(prescriptions.saveRequests, hasLength(2));
  });

  group('검색 응답과 등록 계산', () {
    test('검색 응답을 읽고 판매 상태 태그는 묶는다', () {
      final item = catalogSearchItemFromJson({
        'itemSeq': '1',
        'itemName': '어떤약',
        'entpName': ' ',
        'formLabel': '정제',
        'saleStatus': 'WITHDRAWN',
        'saleStatusLabel': '허가 취하',
        'pill': true,
        'ingredients': ['가', ''],
      });
      expect(item.company, isNull);
      expect(item.ingredients, ['가']);
      expect(item.saleStatus.tagLabel, '판매 중단');
      for (final (wire, label) in [
        ('NORMAL', null),
        ('EXPIRED', '판매 중단'),
        ('DISCONTINUED', '판매 중단'),
        ('CANCELLED', '판매 중단'),
        ('EXPORT_ONLY', '수출용'),
        ('UNKNOWN', '허가 정보 없음'),
        ('NEW_VALUE', '허가 정보 없음'),
      ]) {
        expect(SaleStatus.fromWire(wire).tagLabel, label, reason: wire);
      }
    });

    test('같은 품목기준코드는 한 번만, 코드가 없는 약은 그대로 넣는다', () {
      final draft = Prescription(
        id: 'manual-1',
        source: PrescriptionSource.manual,
        date: DateTime(2026, 11, 24),
        drugs: const [
          PrescribedDrug(name: '이미 있음', itemSeq: '202106092'),
          PrescribedDrug(name: '새 약', itemSeq: '9'),
          PrescribedDrug(name: '새 약 중복', itemSeq: '9'),
          PrescribedDrug(name: '코드 없음'),
        ],
      );
      final result = registerSkippingDuplicates(
        [draft],
        registered: [SamplePrescriptions.sep30],
      );
      expect(result.addedDrugs.map((d) => d.name), ['새 약', '코드 없음']);
      expect(result.skipped.single.drug.name, '이미 있음');
      expect(result.skipped.single.registeredIn.id, 'rx-20260930');
    });

    test('09에 처방이 여러 건이어도 약을 모아 한 번에 등록하고, 비어 있으면 아무것도 안 만든다', () {
      Prescription entered(String id, List<PrescribedDrug> drugs) =>
          Prescription(
            id: id,
            source: PrescriptionSource.manual,
            date: DateTime(2026, 11, 24),
            drugs: drugs,
          );
      final result = registerSkippingDuplicates([
        entered('manual-1', const [PrescribedDrug(name: '가', itemSeq: '1')]),
        entered('manual-2', const [
          PrescribedDrug(name: '가 중복', itemSeq: '1'),
          PrescribedDrug(name: '나', itemSeq: '2'),
        ]),
      ], registered: const []);
      expect(result.added?.id, 'manual-1');
      expect(result.addedDrugs.map((d) => d.name), ['가', '나']);

      final empty = registerSkippingDuplicates(const [], registered: const []);
      expect(empty.added, isNull);
      expect(empty.skipped, isEmpty);
    });
  });
}
