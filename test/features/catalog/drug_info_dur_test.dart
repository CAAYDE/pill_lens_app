import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pilllens/app/app.dart';
import 'package:pilllens/app/providers.dart';
import 'package:pilllens/core/network/api_error.dart';
import 'package:pilllens/features/catalog/data/api_catalog_repository.dart';
import 'package:pilllens/features/catalog/domain/catalog_models.dart';
import 'package:pilllens/features/catalog/domain/catalog_repository.dart';
import 'package:pilllens/features/catalog/presentation/catalog_providers.dart';
import 'package:pilllens/features/catalog/presentation/drug_info_page.dart';
import 'package:pilllens/features/catalog/presentation/dur_detail_page.dart';
import 'package:pilllens/features/prescription/data/fake_prescription_repository.dart';
import 'package:pilllens/features/prescription/domain/prescription_models.dart';
import 'package:pilllens/features/prescription/domain/prescription_repository.dart';
import 'package:pilllens/features/prescription/presentation/prescription_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fakes.dart';

/// 서버 응답 모양 그대로 만든 예시(문구는 식약처 원문 형식).
final _withDur = catalogDrugFromJson({
  'itemSeq': '200808876',
  'itemName': '타이레놀정500밀리그람',
  'entpName': '한국존슨앤드존슨판매',
  'etcOtc': '일반의약품',
  'className': '해열.진통.소염제',
  'saleStatus': 'NORMAL',
  'saleStatusLabel': '판매 중',
  'ingredients': [
    {'name': '아세트아미노펜', 'amount': '500', 'unit': '밀리그램'},
  ],
  'dur': [
    {
      'type': 'PREGNANCY',
      'title': '임부금기 2등급',
      'detail': '임신 2기 및 3기에 투여시 태아 및 신생아에 저혈압 관련됨.',
    },
    {
      'type': 'COMBINATION',
      'title': '병용금기 2개',
      'detail': null,
      'partners': [
        {'ingredient': 'ketorolac tromethamine', 'reason': '중증의 위장관계 이상반응'},
        {'ingredient': 'methotrexate', 'reason': null},
      ],
    },
    {'type': 'ELDERLY', 'title': '노인주의', 'detail': '노인에게 투여 시 주의.'},
  ],
});

final _noDur = catalogDrugFromJson({
  'itemSeq': '200000002',
  'itemName': '[제품명 D]',
  'saleStatus': 'EXPORT_ONLY',
  'saleStatusLabel': '수출용',
  'dur': [],
});

/// Fake 9월 30일 처방에 카탈로그 코드를 붙인 것. C는 DUR 있음, E는 DUR 없음, F는 연결 안 됨.
class _LinkedPrescriptions implements PrescriptionRepository {
  final _base = FakePrescriptionRepository(
    scenario: PrescriptionScenario.imported,
  );

  Prescription _link(Prescription item) {
    if (item.id != FakePrescriptionRepository.sep30.id) return item;
    final codes = [_withDur.itemSeq, _noDur.itemSeq];
    return Prescription(
      id: item.id,
      source: item.source,
      date: item.date,
      pharmacyName: item.pharmacyName,
      clinicName: item.clinicName,
      drugs: [
        for (final (index, drug) in item.drugs.indexed)
          PrescribedDrug(
            name: drug.name,
            effect: drug.effect,
            dosePerTime: drug.dosePerTime,
            timesPerDay: drug.timesPerDay,
            days: drug.days,
            ingredients: drug.ingredients,
            itemSeq: index < codes.length ? codes[index] : null,
          ),
      ],
    );
  }

  @override
  Future<List<Prescription>> fetchPrescriptions() async =>
      (await _base.fetchPrescriptions()).map(_link).toList();

  @override
  Future<Prescription?> fetchPrescription(String id) async {
    final item = await _base.fetchPrescription(id);
    return item == null ? null : _link(item);
  }

  @override
  Future<List<Prescription>> savePrescriptions(List<Prescription> items) =>
      throw UnimplementedError();

  @override
  Future<void> deletePrescription(String id) => throw UnimplementedError();
}

class _FakeCatalog implements CatalogRepository {
  final drugs = <String, CatalogDrug>{
    _withDur.itemSeq: _withDur,
    _noDur.itemSeq: _noDur,
  };
  ApiException? error;

  @override
  Future<CatalogDrug> fetchDrug(String itemSeq) async {
    if (error != null) throw error!;
    final drug = drugs[itemSeq];
    if (drug == null) throw apiError(ApiErrorCode.catalogNotFound);
    return drug;
  }

  @override
  Future<List<CatalogSearchItem>> search(String name, {int size = 20}) async =>
      const [];
}

Future<_FakeCatalog> _pumpApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({'lastLoginMethod': 'email'});
  final prefs = await SharedPreferences.getInstance();
  final catalog = _FakeCatalog();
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
          _LinkedPrescriptions(),
        ),
        catalogRepositoryProvider.overrideWithValue(catalog),
      ],
      child: const PillLensApp(),
    ),
  );
  await tester.pump();
  await tester.pumpAndSettle();
  return catalog;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// 확인 기록 → 처방 내역 → 9월 30일 처방 상세 → 약 줄 하나(1-2-A).
Future<void> _openDrug(WidgetTester tester, String name) async {
  await _tap(tester, find.bySemanticsLabel('확인 기록'));
  await _tap(tester, find.text('처방 내역'));
  await _tap(tester, find.text('자세히 보기').first);
  await _tap(tester, find.text(name));
}

void main() {
  testWidgets('처방 약 상세에 「약사에게 확인할 항목」과 DUR 종류가 보인다', (tester) async {
    await _pumpApp(tester);
    await _openDrug(tester, '[약 이름 C]');

    expect(find.text('약사에게 확인할 항목'), findsOneWidget);
    for (final title in ['임부금기 2등급', '병용금기 2개', '노인주의']) {
      expect(find.text(title), findsOneWidget);
    }
    expect(find.text('출처: 식약처 DUR'), findsOneWidget);
    // 「조심하세요」 같은 명령형이나 「안전」 표현을 쓰지 않는다.
    expect(find.textContaining('조심'), findsNothing);
    expect(find.textContaining('안전'), findsNothing);
  });

  testWidgets('DUR 종류를 누르면 원문 상세가 팝업으로 열린다 (1-1-3-1)', (tester) async {
    await _pumpApp(tester);
    await _openDrug(tester, '[약 이름 C]');

    await _tap(tester, find.text('임부금기 2등급'));
    expect(find.byType(DurDetailPage), findsOneWidget);
    expect(find.text('등록된 상세 설명'), findsOneWidget);
    expect(find.text('임신 2기 및 3기에 투여시 태아 및 신생아에 저혈압 관련됨.'), findsOneWidget);
    expect(find.text('타이레놀정500밀리그람 500mg'), findsOneWidget);
    expect(find.textContaining('개인 상황을 반영하지 않은 일반 안내예요'), findsOneWidget);

    await _tap(tester, find.text('닫기'));
    expect(find.byType(DurDetailPage), findsNothing);
  });

  testWidgets('병용금기 팝업은 같이 먹으면 안 되는 성분과 사유를 보인다 (1-1-3-1-b)', (tester) async {
    await _pumpApp(tester);
    await _openDrug(tester, '[약 이름 C]');
    await _tap(tester, find.text('병용금기 2개'));

    expect(find.text('같이 먹으면 안 되는 성분'), findsOneWidget);
    expect(find.text('ketorolac tromethamine'), findsOneWidget);
    expect(find.text('중증의 위장관계 이상반응'), findsOneWidget);
    expect(find.text('methotrexate'), findsOneWidget);
  });

  testWidgets('DUR이 없으면 사실만 알린다 (1-1-3-2)', (tester) async {
    await _pumpApp(tester);
    await _openDrug(tester, '[약 이름 E]');

    expect(find.text('등록된 DUR 주의사항이 없습니다'), findsOneWidget);
    expect(find.textContaining('안전'), findsNothing);
  });

  testWidgets('카탈로그와 연결되지 않은 약은 DUR을 확인하지 못했다고 알린다', (tester) async {
    await _pumpApp(tester);
    await _openDrug(tester, '[약 이름 F]');

    expect(find.textContaining('DUR 주의사항을 확인하지 못했어요'), findsOneWidget);
    expect(find.text('등록된 DUR 주의사항이 없습니다'), findsNothing);
  });

  testWidgets('불러오기에 실패해도 「없음」으로 보이지 않고 다시 시도할 수 있다', (tester) async {
    final catalog = await _pumpApp(tester);
    catalog.error = apiError(ApiErrorCode.network, '연결 실패');
    await _openDrug(tester, '[약 이름 C]');

    expect(find.textContaining('DUR 주의사항도 확인하지 못했어요'), findsOneWidget);
    expect(find.text('등록된 DUR 주의사항이 없습니다'), findsNothing);

    catalog.error = null;
    await _tap(tester, find.text('다시 시도'));
    expect(find.text('임부금기 2등급'), findsOneWidget);
  });

  testWidgets('1-2-A 한 화면에 카탈로그 약품 정보(효능 분류, 성분, 제조사)도 보인다', (tester) async {
    await _pumpApp(tester);
    await _openDrug(tester, '[약 이름 C]');

    // 1-1-3으로 넘어가는 「약품 정보 더 보기」는 없어졌다(11/25).
    expect(find.text('약품 정보 더 보기'), findsNothing);
    expect(find.byType(DrugInfoPage), findsNothing);
    expect(find.text('해열.진통.소염제'), findsOneWidget);
    expect(find.text('아세트아미노펜 500mg'), findsOneWidget);
    expect(find.text('한국존슨앤드존슨판매'), findsOneWidget);
  });

  testWidgets('1-2-A 카드에 전문/일반 태그, 판매 중이 아니면 회색 안내줄 (11/27)', (tester) async {
    await _pumpApp(tester);
    await _openDrug(tester, '[약 이름 C]');
    expect(find.text('일반의약품'), findsOneWidget);
    expect(find.textContaining('등록된 약이에요'), findsNothing);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await _tap(tester, find.text('[약 이름 E]'));
    expect(find.text('수출용으로 등록된 약이에요'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await _tap(tester, find.text('[약 이름 F]'));
    // 카탈로그와 연결되지 않은 약은 사진 자리 없이 알약 아이콘만.
    expect(find.bySemanticsLabel('낱알 사진'), findsNothing);
    expect(find.textContaining('등록된 약이에요'), findsNothing);
  });

  test('함량은 소수점 뒤 끝자리 0만 떼고 반올림하지 않는다 (11/27)', () {
    String strength(String? amount) =>
        DrugIngredient(name: '성분', amount: amount, unit: '밀리그램').strength ??
        'null';
    for (final (amount, expected) in [
      ('650.00', '650mg'),
      ('300.0', '300mg'),
      ('500', '500mg'),
      ('12.5', '12.5mg'),
      ('12.50', '12.5mg'),
      ('0.25', '0.25mg'),
      ('0.250', '0.25mg'),
      ('100', '100mg'),
      ('10', '10mg'),
      ('1/2', '1/2mg'),
      ('적량', '적량mg'),
    ]) {
      expect(strength(amount), expected, reason: amount);
    }
    expect(strength(null), 'null');
  });

  test('판매 중이 아니면 판매 상태 태그를 쓰고, DUR 종류를 모르면 other로 받는다', () {
    expect(_noDur.saleStatusNormal, isFalse);
    expect(_noDur.saleStatusLabel, '수출용');
    expect(DurType.fromWire('NEW_KIND'), DurType.other);
    expect(_withDur.dur[1].detail, isNull);
  });
}
