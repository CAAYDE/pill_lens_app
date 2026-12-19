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
import 'package:pilllens/features/prescription/data/prescription_json.dart';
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

/// 오늘 직접 입력으로 타이레놀을 이미 등록해 둔다(같은 날 같은 약 = 겹침, 12/9 회의).
Future<void> _registerTylenolToday(
  MemoryPrescriptionRepository prescriptions,
) async {
  await prescriptions.savePrescriptions(const [
    Prescription(
      id: 'today',
      source: PrescriptionSource.manual,
      date: null,
      drugs: [PrescribedDrug(name: '타이레놀정500밀리그람', itemSeq: '202106092')],
    ),
  ]);
  prescriptions.saveRequests.clear();
}

/// 09-E 「이미 추가된 약이 있어요」에서 [button]을 누른다.
Future<void> _answerDuplicate(WidgetTester tester, String button) async {
  expect(find.text('이미 추가된 약이 있어요'), findsOneWidget);
  await _tap(
    tester,
    find.descendant(of: find.byType(Dialog), matching: find.text(button)),
  );
}

String _today() {
  final now = DateTime.now();
  return '${now.month}월 ${now.day}일';
}

Future<void> _search(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField), text);
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pumpAndSettle();
}

FilledButton _registerButton(WidgetTester tester) => tester
    .widget<FilledButton>(find.widgetWithText(FilledButton, '이 약들로 처방 등록'));

void main() {
  testWidgets('검색해서 담고 등록하면 09를 거쳐, 같은 날 이미 등록한 약은 09-E에서 빼고 09-D에 보인다', (
    tester,
  ) async {
    final (container, catalog, prescriptions) = await _pumpApp(tester);
    await _registerTylenolToday(prescriptions);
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
    expect(
      find.textContaining('타이레놀정500밀리그람(아세트아미노펜)'),
      findsNWidgets(2), // 09 카드와 팝업 목록
    );
    await _answerDuplicate(tester, '빼고 저장하기');

    expect(find.text('처방을 등록했어요'), findsOneWidget);
    expect(find.text('새로 추가한 약 1개'), findsOneWidget);
    expect(find.text('판콜아이시럽(덱시부프로펜)'), findsOneWidget);
    expect(find.text('이미 등록된 약 1개는 건너뛰었어요'), findsOneWidget);
    expect(
      find.text('타이레놀정500밀리그람(아세트아미노펜), ${_today()} 직접 입력으로 등록'),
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
    final saved = prescriptions.items.firstWhere(
      (p) => p.drugs.any((d) => d.itemSeq == '201900001'),
    );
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
    await _registerTylenolToday(prescriptions);
    await _openDrugSearch(tester, container);
    await _search(tester, '타이레놀');
    await _tap(tester, find.bySemanticsLabel('타이레놀정500밀리그람(아세트아미노펜) 추가'));
    await _tap(tester, find.text('이 약들로 처방 등록'));
    await _tap(tester, find.text('확인하고 다음으로'));
    await _answerDuplicate(tester, '빼고 저장하기');

    expect(find.text('이미 등록된 약이에요'), findsOneWidget);
    expect(find.text('새로 추가한 약 0개'), findsOneWidget);
    expect(prescriptions.saveRequests, isEmpty);
  });

  testWidgets('09에 들어올 때 서버 목록을 새로 읽어 비교한다 (12/10 방법 3, #55)', (tester) async {
    final (container, _, prescriptions) = await _pumpApp(tester);
    await _openDrugSearch(tester, container);
    await _search(tester, '타이레놀');
    await _tap(tester, find.bySemanticsLabel('판콜아이시럽(덱시부프로펜) 추가'));

    // 홈이 목록을 읽은 뒤, 05-C에 있는 동안 다른 기기에서 같은 약을 등록했다.
    await prescriptions.savePrescriptions(const [
      Prescription(
        id: 'other-device',
        source: PrescriptionSource.manual,
        date: null,
        drugs: [PrescribedDrug(name: '판콜아이시럽', itemSeq: '201900001')],
      ),
    ]);
    prescriptions.saveRequests.clear();
    final before = prescriptions.fetchListCount;

    await _tap(tester, find.text('이 약들로 처방 등록'));
    // 09에 들어오면서 한 번 읽고, 버튼을 누를 때는 다시 읽지 않는다.
    expect(prescriptions.fetchListCount, before + 1);
    await _tap(tester, find.text('확인하고 다음으로'));
    await _answerDuplicate(tester, '빼고 저장하기');
    expect(find.text('이미 등록된 약이에요'), findsOneWidget);
    expect(prescriptions.saveRequests, isEmpty);
  });

  testWidgets('09-E에서 취소하면 저장하지 않고 09에 그대로 남는다', (tester) async {
    final (container, _, prescriptions) = await _pumpApp(tester);
    await _registerTylenolToday(prescriptions);
    await _openDrugSearch(tester, container);
    await _search(tester, '타이레놀');
    await _tap(tester, find.bySemanticsLabel('타이레놀정500밀리그람(아세트아미노펜) 추가'));
    await _tap(tester, find.bySemanticsLabel('판콜아이시럽(덱시부프로펜) 추가'));
    await _tap(tester, find.text('이 약들로 처방 등록'));
    await _tap(tester, find.text('확인하고 다음으로'));
    await _answerDuplicate(tester, '취소');

    expect(find.byType(ImportReviewPage), findsOneWidget);
    expect(find.text('추가한 약을 확인해 주세요'), findsOneWidget);
    expect(prescriptions.saveRequests, isEmpty);
    // 다시 누르면 다시 묻는다.
    await _tap(tester, find.text('확인하고 다음으로'));
    expect(find.text('이미 추가된 약이 있어요'), findsOneWidget);
  });

  testWidgets('직접 입력은 날짜와 상관없이 이미 등록한 약이면 묻는다 (12/10 B)', (tester) async {
    // 타이레놀은 9월 30일 간편인증 처방에 있다. 직접 입력에는 조제일이 없어 날짜를 보지 않는다.
    final (container, _, prescriptions) = await _pumpApp(tester);
    await _openDrugSearch(tester, container);
    await _search(tester, '타이레놀');
    await _tap(tester, find.bySemanticsLabel('타이레놀정500밀리그람(아세트아미노펜) 추가'));
    await _tap(tester, find.text('이 약들로 처방 등록'));
    await _tap(tester, find.text('확인하고 다음으로'));
    await _answerDuplicate(tester, '빼고 저장하기');

    expect(find.text('이미 등록된 약이에요'), findsOneWidget);
    expect(
      find.text('타이레놀정500밀리그람(아세트아미노펜), 9월 30일 간편인증으로 등록'),
      findsOneWidget,
    );
    expect(prescriptions.saveRequests, isEmpty);
  });

  testWidgets('「그대로 저장」을 체크하면 겹친 약도 빼지 않고 저장한다', (tester) async {
    final (container, _, prescriptions) = await _pumpApp(tester);
    await _openDrugSearch(tester, container);
    await _search(tester, '타이레놀');
    await _tap(tester, find.bySemanticsLabel('타이레놀정500밀리그람(아세트아미노펜) 추가'));
    await _tap(tester, find.bySemanticsLabel('판콜아이시럽(덱시부프로펜) 추가'));
    await _tap(tester, find.text('이 약들로 처방 등록'));
    await _tap(tester, find.text('확인하고 다음으로'));
    expect(find.text('이미 추가된 약이 있어요'), findsOneWidget);

    await _tap(tester, find.text('그대로 저장'));
    // 체크하면 빼지 않으므로 버튼 문구가 바뀐다.
    expect(find.text('빼고 저장하기'), findsNothing);
    await _answerDuplicate(tester, '저장하기');

    expect(find.text('새로 추가한 약 2개'), findsOneWidget);
    expect(find.textContaining('건너뛰었어요'), findsNothing);
    expect(
      (prescriptions.saveRequests.single.single['drugs']! as List).length,
      2,
    );
  });

  testWidgets('09에 들어올 때 목록 읽기가 실패하면 누를 때 알리고, 다시 누르면 다시 읽는다', (tester) async {
    final (container, _, prescriptions) = await _pumpApp(tester);
    await _openDrugSearch(tester, container);
    await _search(tester, '타이레놀');
    await _tap(tester, find.bySemanticsLabel('판콜아이시럽(덱시부프로펜) 추가'));
    prescriptions.listError = apiError(ApiErrorCode.network, '인터넷 연결을 확인해 주세요');
    await _tap(tester, find.text('이 약들로 처방 등록'));

    await _tap(tester, find.text('확인하고 다음으로'));
    expect(find.text('처방을 저장하지 못했어요.\n인터넷 연결을 확인해 주세요'), findsOneWidget);
    expect(prescriptions.saveRequests, isEmpty);

    prescriptions.listError = null;
    await _tap(tester, find.text('확인하고 다음으로'));
    expect(find.text('처방을 등록했어요'), findsOneWidget);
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

    test('촬영 후 확인한 처방일을 저장 요청에 담고 등록일보다 우선해 읽는다', () {
      final date = DateTime(2025, 2, 3);
      final result = mergeManualEntries([
        Prescription(
          id: 'photo-1',
          source: PrescriptionSource.photo,
          date: date,
          dispensed: true,
          drugs: const [PrescribedDrug(name: '테스트약')],
        ),
      ], source: PrescriptionSource.photo);
      final request = prescriptionSaveJson(result.added!);
      expect(request['dispensedDate'], '2025-02-03');
      final saved = savedPrescriptionFromJson({
        ...request,
        'id': 1,
        'registeredAt': '2026-12-17T12:00:00',
      });
      expect(saved.date, date);
      expect(saved.hasPrescribedDate, isTrue);
    });

    test('직접 입력을 모을 때 같은 품목기준코드는 한 번만, 코드가 없는 약은 그대로 넣는다', () {
      final skipped = SkippedDrug(
        drug: const PrescribedDrug(name: '이미 있음', itemSeq: '202106092'),
        registeredIn: SamplePrescriptions.sep30,
      );
      final result = mergeManualEntries(
        [
          Prescription(
            id: 'manual-1',
            source: PrescriptionSource.manual,
            date: DateTime(2026, 11, 24),
            drugs: const [
              PrescribedDrug(name: '새 약', itemSeq: '9'),
              PrescribedDrug(name: '새 약 중복', itemSeq: '9'),
              PrescribedDrug(name: '코드 없음'),
            ],
          ),
        ],
        source: PrescriptionSource.manual,
        skipped: [skipped],
      );
      expect(result.addedDrugs.map((d) => d.name), ['새 약', '코드 없음']);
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
      final result = mergeManualEntries([
        entered('manual-1', const [PrescribedDrug(name: '가', itemSeq: '1')]),
        entered('manual-2', const [
          PrescribedDrug(name: '가 중복', itemSeq: '1'),
          PrescribedDrug(name: '나', itemSeq: '2'),
        ]),
      ], source: PrescriptionSource.manual);
      expect(result.added?.id, 'manual-1');
      expect(result.addedDrugs.map((d) => d.name), ['가', '나']);

      final empty = mergeManualEntries(
        const [],
        source: PrescriptionSource.manual,
      );
      expect(empty.added, isNull);
      expect(empty.source, PrescriptionSource.manual);
      expect(empty.skipped, isEmpty);
    });
  });

  group('09-E 겹친 약 찾기 (12/9 회의)', () {
    Prescription rx(
      String id,
      PrescriptionSource source,
      DateTime? date,
      List<PrescribedDrug> drugs,
    ) => Prescription(
      id: id,
      source: source,
      date: date,
      drugs: drugs,
      // 촬영은 조제일을 읽은 것으로 본다(서우님 #18은 날짜 필수).
      dispensed: source == PrescriptionSource.photo ? true : null,
    );
    final oct2 = DateTime(2026, 10, 2);

    test('조제일이 있으면 같은 날 같은 약만, 직접 입력은 날짜 상관없이 같은 약이면 겹친다', () {
      final registered = [
        rx('photo', PrescriptionSource.photo, DateTime(2026, 10, 2, 15), const [
          PrescribedDrug(name: '가나정', itemSeq: '1'),
          PrescribedDrug(name: '다라 정'),
          PrescribedDrug(name: '마바정', itemSeq: '3'),
        ]),
      ];
      final entered = [
        rx('new', PrescriptionSource.photo, oct2, const [
          PrescribedDrug(name: '다른 이름', itemSeq: '1'), // 코드 같음
          PrescribedDrug(name: '다라정', itemSeq: '2'), // 한쪽 코드 없음, 이름 같음
          PrescribedDrug(name: '마바정', itemSeq: '4'), // 이름만 같고 코드 다름(#22)
          PrescribedDrug(name: '새 약'),
        ]),
        rx('other-day', PrescriptionSource.photo, DateTime(2026, 10, 3), const [
          PrescribedDrug(name: '가나정', itemSeq: '1'),
        ]),
        // 직접 입력은 날짜가 등록일이라 날짜를 보지 않는다(12/10 지호 B).
        rx('manual', PrescriptionSource.manual, DateTime(2026, 12, 10), const [
          PrescribedDrug(name: '가나정', itemSeq: '1'),
        ]),
        rx('no-date', PrescriptionSource.easyAuth, null, const [
          PrescribedDrug(name: '가나정', itemSeq: '1'),
        ]),
      ];
      final duplicates = findDuplicateDrugs(entered, registered: registered);
      expect(duplicates.map((d) => d.drug.name), ['다른 이름', '다라정', '가나정']);
      expect(duplicates.last.prescriptionIndex, 2);
      expect(duplicates.first.registeredIn.id, 'photo');

      final left = withoutDuplicates(entered, duplicates);
      expect(left.first.drugs.map((d) => d.name), ['마바정', '새 약']);
      // 약이 다 빠진 직접 입력 처방은 목록에서도 빠진다.
      expect(left.map((p) => p.id), ['new', 'other-day', 'no-date']);
    });

    test('간편인증끼리는 비교하지 않고, 약이 다 빠진 처방은 목록에서 뺀다', () {
      final registered = [
        rx('old-easy', PrescriptionSource.easyAuth, oct2, const [
          PrescribedDrug(name: '가나정', itemSeq: '1'),
        ]),
        rx('photo', PrescriptionSource.photo, oct2, const [
          PrescribedDrug(name: '다라정', itemSeq: '2'),
        ]),
      ];
      final entered = [
        rx('easy-1', PrescriptionSource.easyAuth, oct2, const [
          PrescribedDrug(name: '가나정', itemSeq: '1'),
        ]),
        rx('easy-2', PrescriptionSource.easyAuth, oct2, const [
          PrescribedDrug(name: '다라정', itemSeq: '2'),
        ]),
      ];
      final duplicates = findDuplicateDrugs(entered, registered: registered);
      expect(duplicates.single.prescriptionIndex, 1);
      expect(withoutDuplicates(entered, duplicates).map((p) => p.id), [
        'easy-1',
      ]);
    });
  });
}
