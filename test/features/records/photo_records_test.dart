import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pilllens/app/app.dart';
import 'package:pilllens/app/providers.dart';
import 'package:pilllens/app/router.dart';
import 'package:pilllens/core/network/api_error.dart';
import 'package:pilllens/features/capture/presentation/capture_page.dart';
import 'package:pilllens/features/catalog/domain/catalog_models.dart';
import 'package:pilllens/features/catalog/domain/catalog_repository.dart';
import 'package:pilllens/features/catalog/presentation/catalog_providers.dart';
import 'package:pilllens/features/home/presentation/home_page.dart';
import 'package:pilllens/features/prescription/presentation/prescription_providers.dart';
import 'package:pilllens/features/records/domain/medication_record.dart';
import 'package:pilllens/features/records/presentation/record_detail_page.dart';
import 'package:pilllens/features/records/presentation/record_period.dart';
import 'package:pilllens/features/records/presentation/record_providers.dart';
import 'package:pilllens/features/records/presentation/record_warnings.dart';
import 'package:pilllens/features/records/presentation/records_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fakes.dart';
import '../../support/prescription_fakes.dart';
import '../../support/record_fakes.dart';

class _Catalog implements CatalogRepository {
  @override
  Future<CatalogDrug> fetchDrug(String itemSeq) async =>
      CatalogDrug(itemSeq: itemSeq, name: '약');

  @override
  Future<List<CatalogSearchItem>> search(String name, {int size = 20}) async =>
      const [];
}

/// 사흘 전, 석 달 전, 아홉 달 전, 두 해 전 기록 하나씩(기간 거르기는 오늘 기준이라 날짜도 오늘에서 만든다).
List<MedicationRecord> _recordsAroundNow() {
  final now = DateTime.now();
  return [
    MedicationRecord(
      id: 'this',
      takenAt: DateTime(now.year, now.month, now.day - 3, 10, 59),
      drugs: SampleRecords.dec18.drugs,
    ),
    MedicationRecord(
      id: 'last',
      takenAt: DateTime(now.year, now.month - 3, 15, 8, 5),
      drugs: SampleRecords.dec11.drugs,
    ),
    MedicationRecord(
      id: 'old',
      takenAt: DateTime(now.year, now.month - 9, 10, 21),
      drugs: SampleRecords.nov20.drugs,
    ),
    MedicationRecord(
      id: 'ancient',
      takenAt: DateTime(now.year - 2, now.month, 1, 9),
      drugs: SampleRecords.nov20.drugs,
    ),
  ];
}

String _dayHeader(DateTime at, DateTime now) => at.year == now.year
    ? '${at.month}월 ${at.day}일'
    : '${at.year}년 ${at.month}월 ${at.day}일';

/// 로그인된 채로 확인 기록 탭(2)에서 시작한다.
Future<ProviderContainer> _pumpRecords(
  WidgetTester tester,
  MemoryMedicationRecordRepository records, {
  int textPercent = 100,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({
    'lastLoginMethod': 'email',
    'textPercent': textPercent,
  });
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [
      splashMinDurationProvider.overrideWithValue(Duration.zero),
      sharedPreferencesProvider.overrideWithValue(prefs),
      tokenStorageProvider.overrideWithValue(MemoryTokenStorage(refresh: 'r')),
      socialSignInClientProvider.overrideWithValue(FakeSocialClient()),
      authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
      catalogRepositoryProvider.overrideWithValue(_Catalog()),
      availableCamerasProvider.overrideWithValue(() async => []),
      medicationRecordRepositoryProvider.overrideWithValue(records),
      prescriptionRepositoryProvider.overrideWithValue(
        MemoryPrescriptionRepository(),
      ),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const PillLensApp()),
  );
  await tester.pump();
  await tester.pumpAndSettle();
  expect(find.byType(HomePage), findsOneWidget);
  await _tap(tester, find.bySemanticsLabel('확인 기록'));
  return container;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

String _title(DateTime at) =>
    '${at.year}년 ${at.month}월 ${at.day}일 ${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}';

void main() {
  test('기본 제목은 시와 분을 두 자리로 표시한다', () {
    expect(formatTakenAt(DateTime(2026, 12, 16, 9, 5)), '2026년 12월 16일 09:05');
  });

  testWidgets('기록 목록만 스크롤되고 상단 선택 표시가 늘어났다가 새 탭에 맞춰진다', (tester) async {
    final sample = _recordsAroundNow().first;
    await _pumpRecords(
      tester,
      MemoryMedicationRecordRepository([
        for (var i = 0; i < 12; i++)
          MedicationRecord(
            id: 'item$i',
            takenAt: sample.takenAt.subtract(Duration(minutes: i)),
            drugs: sample.drugs,
          ),
      ]),
    );
    final pill = find.byKey(const ValueKey('records-tab-pill'));
    final initial = tester.getRect(pill);
    final list = find.byKey(const PageStorageKey(RecordsTab.photo));
    final period = find.text('최근 1개월');
    final before = tester.getTopLeft(period).dy;
    await tester.drag(list, const Offset(0, -250));
    await tester.pumpAndSettle();
    final after = tester.getTopLeft(period).dy;
    expect(after, lessThan(before));
    expect(tester.getRect(pill), initial);
    await tester.tap(find.text('등록 내역'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.getRect(pill).width, greaterThan(initial.width));
    await tester.pumpAndSettle();
    expect(
      tester.getCenter(pill).dx,
      closeTo(tester.getCenter(find.text('등록 내역')).dx, 0.1),
    );
    await tester.tap(find.text('촬영 기록'));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(period).dy, closeTo(after, 1));
  });

  testWidgets('처음에는 최근 1개월 기록만 날짜별로 약 목록만 보인다 (2)', (tester) async {
    final items = _recordsAroundNow();
    await _pumpRecords(tester, MemoryMedicationRecordRepository(items));
    final now = DateTime.now();

    expect(find.text('최근 1개월'), findsOneWidget);
    expect(find.text(_dayHeader(items[0].takenAt, now)), findsOneWidget);
    expect(find.text(_title(items[0].takenAt)), findsOneWidget);
    expect(find.text(_title(items[1].takenAt)), findsNothing);
    expect(find.text('[제품명 A]'), findsOneWidget);
    expect(find.text('각인 ABC'), findsOneWidget);
    // 개수와 확인 방식은 카드에 쓰지 않는다(12/5 문구).
    expect(find.textContaining('확인한 약'), findsNothing);
    expect(find.text('찾았어요'), findsNothing);
    expect(find.text('직접 고름'), findsNothing);
    // 모르는 약은 서버에 없으므로 「N개 중 M개 식별」을 지어내지 않는다.
    expect(find.textContaining('식별'), findsNothing);
  });

  testWidgets('목록의 약 줄은 눌러도 약 상세로 가지 않는다', (tester) async {
    final container = await _pumpRecords(
      tester,
      MemoryMedicationRecordRepository(_recordsAroundNow()),
    );

    await _tap(tester, find.text('[제품명 A]'));
    expect(container.read(routerProvider).state.name, Routes.records);
  });

  testWidgets('기간 드롭다운은 최근 1개월, 6개월, 1년만 있고 누르면 바로 바뀐다 (2-2-f)', (
    tester,
  ) async {
    final items = _recordsAroundNow();
    await _pumpRecords(tester, MemoryMedicationRecordRepository(items));

    await _tap(tester, find.text('최근 1개월'));
    // 드롭다운이 열려 칩과 메뉴에 같은 글자가 둘 보인다.
    expect(find.text('최근 1개월'), findsNWidgets(2));
    expect(find.text('최근 6개월'), findsOneWidget);
    expect(find.text('최근 1년'), findsOneWidget);
    expect(find.text('전체 기간'), findsNothing);
    expect(find.textContaining('직접'), findsNothing);
    await _tap(tester, find.text('최근 6개월').last);

    expect(find.text('최근 6개월'), findsOneWidget);
    expect(find.text(_title(items[0].takenAt)), findsOneWidget);
    expect(find.text(_title(items[1].takenAt)), findsOneWidget);
    expect(find.text(_title(items[2].takenAt)), findsNothing);

    await _tap(tester, find.text('최근 6개월'));
    await _tap(tester, find.text('최근 1년').last);
    expect(find.text(_title(items[2].takenAt)), findsOneWidget);
    expect(find.text(_title(items[3].takenAt)), findsNothing);

    // 바깥을 누르면 바뀌지 않고 닫힌다.
    await _tap(tester, find.text('최근 1년'));
    await tester.tapAt(const Offset(10, 800));
    await tester.pumpAndSettle();
    expect(find.text('최근 1년'), findsOneWidget);
    expect(find.text('최근 1개월'), findsNothing);
  });

  test('기간은 오늘에서 N달 전 같은 날부터다', () {
    final now = DateTime(2026, 12, 13, 15);
    const month = RecordPeriod(RecordPeriodKind.last1Month);
    expect(month.contains(DateTime(2026, 11, 13), now), isTrue);
    expect(month.contains(DateTime(2026, 11, 12, 23, 59), now), isFalse);

    const half = RecordPeriod(RecordPeriodKind.last6Months);
    expect(half.contains(DateTime(2026, 6, 13), now), isTrue);
    expect(half.contains(DateTime(2026, 6, 12), now), isFalse);

    const year = RecordPeriod(RecordPeriodKind.last1Year);
    expect(year.contains(DateTime(2025, 12, 13), now), isTrue);
    expect(year.contains(DateTime(2025, 12, 12), now), isFalse);

    // 그달에 같은 날이 없으면 마지막 날부터 센다.
    expect(
      month.contains(DateTime(2027, 2, 28), DateTime(2027, 3, 31)),
      isTrue,
    );
    expect(
      month.contains(DateTime(2027, 2, 27), DateTime(2027, 3, 31)),
      isFalse,
    );
  });

  testWidgets('기록이 없으면 촬영 안내가 뜨고 1-1로 간다 (2-2-e1)', (tester) async {
    final container = await _pumpRecords(
      tester,
      MemoryMedicationRecordRepository(),
    );

    expect(find.text('아직 촬영 기록이 없어요'), findsOneWidget);
    await _tap(tester, find.widgetWithText(FilledButton, '알약 촬영하기'));
    expect(container.read(routerProvider).state.name, Routes.capture);
  });

  testWidgets('최근 1개월에 기록이 없으면 기록 없음만 보인다', (tester) async {
    final old = _recordsAroundNow().sublist(1);
    await _pumpRecords(tester, MemoryMedicationRecordRepository(old));

    expect(find.text('기록 없음'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, '알약 촬영하기'), findsNothing);
  });

  group('제목 편집과 지우기 (2-2-a, 2-2-d)', () {
    testWidgets('··· 를 누르면 제목을 바꿀 수 있다', (tester) async {
      final records = MemoryMedicationRecordRepository(_recordsAroundNow());
      await _pumpRecords(tester, records);

      await _tap(tester, find.bySemanticsLabel('이름 바꾸기와 지우기'));
      await tester.enterText(find.byType(TextField), '  아침 약  ');
      await _tap(tester, find.text('저장'));

      expect(records.renamed, [('this', '아침 약')]);
      expect(find.text('아침 약'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('지우기는 확인 뒤 목록에서 뺀다', (tester) async {
      final records = MemoryMedicationRecordRepository(_recordsAroundNow());
      await _pumpRecords(tester, records);

      await _tap(tester, find.bySemanticsLabel('이름 바꾸기와 지우기'));
      await _tap(tester, find.byTooltip('기록 지우기'));
      expect(find.text('이 기록을 지울까요?'), findsOneWidget);
      // 모르는 약 사진은 저장하지 않으므로 그 말을 쓰지 않는다.
      expect(find.textContaining('사진'), findsNothing);
      await _tap(tester, find.text('지우기'));

      expect(records.deleted, ['this']);
      expect(find.text('기록 없음'), findsOneWidget);
    });

    testWidgets('제목을 비우고 저장하면 제목을 지워 확인 시각으로 돌아간다', (tester) async {
      final records = MemoryMedicationRecordRepository([
        for (final record in _recordsAroundNow())
          record.id == 'this' ? record.withTitle('아침 약') : record,
      ]);
      await _pumpRecords(tester, records);
      expect(find.text('아침 약'), findsOneWidget);

      await _tap(tester, find.bySemanticsLabel('이름 바꾸기와 지우기'));
      await tester.enterText(find.byType(TextField), '   ');
      await _tap(tester, find.text('저장'));

      expect(records.renamed, [('this', null)]);
      expect(find.text('아침 약'), findsNothing);
      expect(find.text(_title(records.items.first.takenAt)), findsOneWidget);
    });

    testWidgets('제목을 바꾸지 않고 저장하면 서버를 부르지 않는다', (tester) async {
      final records = MemoryMedicationRecordRepository(_recordsAroundNow());
      await _pumpRecords(tester, records);

      await _tap(tester, find.bySemanticsLabel('이름 바꾸기와 지우기'));
      await _tap(tester, find.text('저장'));
      await _tap(tester, find.bySemanticsLabel('이름 바꾸기와 지우기'));
      await tester.enterText(find.byType(TextField), '');
      await _tap(tester, find.text('저장'));

      expect(records.renamed, isEmpty);
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('제목 바꾸기가 실패하면 서버 문구를 보이고 제목은 그대로다', (tester) async {
      final records = MemoryMedicationRecordRepository(_recordsAroundNow())
        ..editError = const ApiException(
          code: ApiErrorCode.medicationRecordNotFound,
          message: '복용 기록을 찾을 수 없습니다.',
        );
      await _pumpRecords(tester, records);
      final title = _title(records.items.first.takenAt);
      final fetchesBefore = records.fetchCount;

      await _tap(tester, find.bySemanticsLabel('이름 바꾸기와 지우기'));
      await tester.enterText(find.byType(TextField), '아침 약');
      await _tap(tester, find.text('저장'));

      expect(find.text('복용 기록을 찾을 수 없습니다.'), findsOneWidget);
      expect(find.text(title), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      // 다른 기기에서 지운 기록이면 목록을 새로 읽는다.
      expect(records.fetchCount, greaterThan(fetchesBefore));
    });

    testWidgets('이미 지워진 기록(MEDICATION_RECORD_NOT_FOUND)은 지운 것으로 본다', (
      tester,
    ) async {
      final records = MemoryMedicationRecordRepository(_recordsAroundNow())
        ..editError = const ApiException(
          code: ApiErrorCode.medicationRecordNotFound,
          message: '복용 기록을 찾을 수 없습니다.',
        );
      await _pumpRecords(tester, records);

      await _tap(tester, find.bySemanticsLabel('이름 바꾸기와 지우기'));
      await _tap(tester, find.byTooltip('기록 지우기'));
      await _tap(tester, find.text('지우기'));

      expect(find.text('기록을 지웠어요'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('다른 오류로 지우기가 실패하면 서버 문구를 보이고 기록은 남는다', (tester) async {
      final records = MemoryMedicationRecordRepository(_recordsAroundNow())
        ..editError = const ApiException(
          code: ApiErrorCode.unknown,
          message: '잠시 후 다시 시도해 주세요.',
        );
      await _pumpRecords(tester, records);

      await _tap(tester, find.bySemanticsLabel('이름 바꾸기와 지우기'));
      await _tap(tester, find.byTooltip('기록 지우기'));
      await _tap(tester, find.text('지우기'));

      expect(find.text('잠시 후 다시 시도해 주세요.'), findsOneWidget);
      expect(find.text('기록을 지웠어요'), findsNothing);
      // 편집 칸이 그대로 열려 있어 다시 시도하거나 저장으로 닫을 수 있다.
      expect(find.byType(TextField), findsOneWidget);
      expect(records.items, hasLength(_recordsAroundNow().length));
    });
  });

  testWidgets('저장된 150% 배율로 홈부터 촬영 기록 상세까지 접근한다', (tester) async {
    await _pumpRecords(
      tester,
      MemoryMedicationRecordRepository(_recordsAroundNow()),
      textPercent: 150,
    );
    await _tap(tester, find.text('상세보기'));
    final name = find.text('[제품명 A]');
    expect(MediaQuery.textScalerOf(tester.element(name)).scale(20), 30);
    expect(tester.widget<Text>(name).maxLines, isNull);
    expect(tester.takeException(), isNull);
  });

  group('기록 상세 (2-2-c)', () {
    testWidgets('상세보기로 들어가 약 카드를 누르면 약 정보로 간다', (tester) async {
      final container = await _pumpRecords(
        tester,
        MemoryMedicationRecordRepository(_recordsAroundNow()),
      );

      await _tap(tester, find.text('상세보기'));
      expect(find.byType(RecordDetailPage), findsOneWidget);
      expect(find.text('촬영 기록 상세'), findsOneWidget);
      expect(find.textContaining('개를 저장했어요.'), findsNothing);
      expect(find.text('찾았어요 2'), findsNothing);
      // 확인 방법(찾았어요, 직접 고름) 태그는 상세에도 붙이지 않는다(12/5 지호).
      expect(find.text('찾았어요'), findsNothing);
      expect(find.text('직접 고름'), findsNothing);

      await _tap(tester, find.text('[제품명 B]'));
      final router = container.read(routerProvider);
      expect(router.state.name, Routes.drugInfo);
      expect(router.state.pathParameters['itemSeq'], '200000002');
    });

    testWidgets('병용금기 상대 약과 출처가 약 카드에 바로 보인다 (#108)', (tester) async {
      final records = MemoryMedicationRecordRepository(_recordsAroundNow())
        ..warnings = RecordWarnings(
          byDrug: {
            SampleRecords.drugA.itemSeq: const DrugWarnings(
              combinations: [
                RelatedDrug(
                  itemSeq: '1',
                  name: '[상대 약 1]',
                  source: WarningSource.sameRecord,
                ),
                RelatedDrug(
                  itemSeq: '2',
                  name: '[상대 약 2]',
                  source: WarningSource.prescription,
                ),
                RelatedDrug(
                  itemSeq: '3',
                  source: WarningSource.medicationRecord,
                ),
              ],
            ),
            SampleRecords.drugB.itemSeq: const DrugWarnings(),
          },
        );
      await _pumpRecords(tester, records);
      await _tap(tester, find.text('상세보기'));

      expect(find.text('약 1개에 병용금기로 등록된 조합이 있어요.'), findsOneWidget);
      expect(find.text('병용금기'), findsNWidgets(3));
      expect(find.text('[상대 약 1]'), findsOneWidget);
      expect(find.text('이 기록에 있는 약'), findsOneWidget);
      expect(find.text('[상대 약 2]'), findsOneWidget);
      expect(find.text('처방 내역에 있는 약'), findsOneWidget);
      expect(find.text('이름 없는 약'), findsOneWidget);
      expect(find.text('다른 촬영 기록에 있는 약'), findsOneWidget);
      expect(find.textContaining('확인되지 않아요'), findsOneWidget);
      // 확인 범위와 출처는 약 목록 아래에 있다(12/17). 위에 있으면 약이 밀려 안 보인다.
      expect(
        tester.getTopLeft(find.byType(RecordWarningNotes)).dy,
        greaterThan(
          tester.getBottomLeft(find.byType(RecordDrugWarnings).last).dy,
        ),
      );
    });

    testWidgets('성분이 같은 약은 병용금기와 다른 칩으로 보인다 (#111)', (tester) async {
      final records = MemoryMedicationRecordRepository(_recordsAroundNow())
        ..warnings = RecordWarnings(
          byDrug: {
            SampleRecords.drugA.itemSeq: const DrugWarnings(
              duplicates: [
                RelatedDrug(
                  itemSeq: '1',
                  name: '[같은 성분 약]',
                  source: WarningSource.prescription,
                ),
              ],
            ),
          },
        );
      await _pumpRecords(tester, records);
      await _tap(tester, find.text('상세보기'));

      expect(find.text('약 1개에 같은 성분으로 등록된 다른 약이 있어요.'), findsOneWidget);
      expect(find.text('병용금기로 등록된 조합은 없어요.'), findsOneWidget);
      expect(find.text('같은 성분'), findsOneWidget);
      expect(find.text('[같은 성분 약]'), findsOneWidget);
      expect(find.text('처방 내역에 있는 약'), findsOneWidget);
      expect(find.text('병용금기'), findsNothing);
      expect(find.byIcon(Icons.warning_amber_rounded), findsNothing);
    });

    testWidgets('기간을 몰라 대조 못 한 처방 약은 이름까지 보이고 「없어요」로 끝내지 않는다', (tester) async {
      final records = MemoryMedicationRecordRepository(_recordsAroundNow())
        ..warnings = RecordWarnings(
          unchecked: [
            UncheckedDrug(
              itemSeq: '7',
              name: '[기간 모르는 약]',
              combinationWith: [
                SampleRecords.drugA.itemSeq,
                SampleRecords.drugB.itemSeq,
              ],
            ),
            UncheckedDrug(
              itemSeq: '8',
              duplicateWith: [SampleRecords.drugD.itemSeq],
            ),
          ],
        );
      await _pumpRecords(tester, records);
      await _tap(tester, find.text('상세보기'));

      expect(find.text('복용 기간을 몰라 확인하지 못한 처방 약 2개'), findsOneWidget);
      expect(find.text('[기간 모르는 약]'), findsOneWidget);
      expect(find.text('병용금기로 등록된 이 기록의 약: [제품명 A], [제품명 B]'), findsOneWidget);
      expect(find.text('이름 없는 약'), findsOneWidget);
      expect(find.text('성분이 같은 이 기록의 약: [제품명 D]'), findsOneWidget);
      expect(find.text('확인한 약 중에는 병용금기로 등록된 조합이 없어요.'), findsOneWidget);
      expect(find.text('병용금기로 등록된 조합은 없어요.'), findsNothing);
      expect(find.text('확인한 약 중에는 같은 성분으로 등록된 다른 약이 없어요.'), findsOneWidget);
      // 겹치는지 모르므로 약 카드에 걸린 것처럼 칩을 붙이지 않는다.
      expect(find.text('병용금기'), findsNothing);
      expect(find.text('같은 성분'), findsNothing);
    });

    testWidgets('걸린 것이 없으면 등록된 조합이 없다고만 하고 빠지는 약을 알린다', (tester) async {
      await _pumpRecords(
        tester,
        MemoryMedicationRecordRepository(_recordsAroundNow()),
      );
      await _tap(tester, find.text('상세보기'));

      expect(find.text('병용금기로 등록된 조합은 없어요.'), findsOneWidget);
      expect(find.text('같은 성분으로 등록된 다른 약은 없어요.'), findsOneWidget);
      expect(find.textContaining('원료 형태가 다르게'), findsOneWidget);
      expect(find.textContaining('확인하지 못한 처방 약'), findsNothing);
      expect(find.textContaining('모르는 약'), findsOneWidget);
      expect(find.textContaining('확인되지 않아요'), findsOneWidget);
      expect(find.textContaining('안전'), findsNothing);
      expect(find.text('병용금기'), findsNothing);
    });

    testWidgets('확인에 실패하면 없음으로 보이지 않고 다시 시도할 수 있다', (tester) async {
      final records = MemoryMedicationRecordRepository(_recordsAroundNow())
        ..warningsError = const ApiException(
          code: ApiErrorCode.unknown,
          message: '서버 오류',
        );
      await _pumpRecords(tester, records);
      await _tap(tester, find.text('상세보기'));

      expect(find.text('병용금기와 같은 성분 확인을 하지 못했어요.'), findsOneWidget);
      expect(find.textContaining('조합은 없어요'), findsNothing);
      // 기록 자체는 그대로 보인다.
      expect(find.text('[제품명 A]'), findsOneWidget);

      records.warningsError = null;
      await _tap(tester, find.text('다시 시도'));
      expect(records.warningsFetchCount, 2);
      expect(find.text('병용금기로 등록된 조합은 없어요.'), findsOneWidget);
    });

    testWidgets('상세에서 지우면 목록으로 돌아간다', (tester) async {
      final records = MemoryMedicationRecordRepository(_recordsAroundNow());
      final container = await _pumpRecords(tester, records);
      await _tap(tester, find.text('상세보기'));

      await _tap(tester, find.byTooltip('이름 바꾸기와 지우기'));
      await _tap(tester, find.byTooltip('기록 지우기'));
      await _tap(tester, find.text('지우기'));

      expect(records.deleted, ['this']);
      expect(
        container.read(routerProvider).state.matchedLocation,
        RoutePaths.records,
      );
    });

    testWidgets('홈 최근 촬영 내역 카드도 상세로 간다 (1-d)', (tester) async {
      final container = await _pumpRecords(
        tester,
        MemoryMedicationRecordRepository(_recordsAroundNow()),
      );
      await _tap(tester, find.bySemanticsLabel('홈'));

      await _tap(tester, find.text('약 1개').first);
      final router = container.read(routerProvider);
      expect(router.state.name, Routes.recordDetail);
      expect(router.state.pathParameters['id'], 'last');
    });

    testWidgets('없는 기록이면 찾지 못했다고 한다', (tester) async {
      final container = await _pumpRecords(
        tester,
        MemoryMedicationRecordRepository(_recordsAroundNow()),
      );
      container
          .read(routerProvider)
          .pushNamed(Routes.recordDetail, pathParameters: {'id': 'gone'});
      await tester.pumpAndSettle();

      expect(find.text('기록을 찾지 못했어요.'), findsOneWidget);
    });
  });
}
