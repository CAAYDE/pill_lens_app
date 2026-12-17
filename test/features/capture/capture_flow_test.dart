import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pilllens/app/app.dart';
import 'package:pilllens/app/providers.dart';
import 'package:pilllens/app/router.dart';
import 'package:pilllens/core/image/image_bytes.dart';
import 'package:pilllens/core/image/photo_normalizer.dart';
import 'package:pilllens/core/network/api_error.dart';
import 'package:pilllens/features/capture/domain/identify_models.dart';
import 'package:pilllens/features/capture/domain/identify_repository.dart';
import 'package:pilllens/features/capture/presentation/capture_page.dart';
import 'package:pilllens/features/capture/presentation/capture_providers.dart';
import 'package:pilllens/features/capture/presentation/identifying_page.dart';
import 'package:pilllens/features/capture/presentation/save_record.dart';
import 'package:pilllens/features/catalog/domain/catalog_models.dart';
import 'package:pilllens/features/catalog/domain/catalog_repository.dart';
import 'package:pilllens/features/catalog/domain/combination_repository.dart';
import 'package:pilllens/features/catalog/presentation/catalog_providers.dart';
import 'package:pilllens/features/prescription/presentation/prescription_providers.dart';
import 'package:pilllens/features/records/domain/medication_record.dart';
import 'package:pilllens/features/records/presentation/record_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fakes.dart';
import '../../support/record_fakes.dart';
import '../../support/prescription_fakes.dart';

/// 1x1 PNG. 화면에 그리기만 하면 돼서 형식은 상관없다.
final _pixel = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

final _photo = NormalizedPhoto(
  bytes: Uint8List.fromList(_pixel),
  width: 2000,
  height: 1500,
  sourceKind: ImageKind.jpeg,
);

class _FakeNormalizer implements PhotoNormalizer {
  @override
  JpegEncoder get encoder => throw UnimplementedError();

  @override
  Future<NormalizedPhoto> normalize(
    String path, {
    bool cropToSquare = false,
  }) async => _photo;
}

class _FakeIdentify implements IdentifyRepository {
  _FakeIdentify(this.responses);

  /// 차례로 돌려줄 결과나 예외.
  final List<Object> responses;
  final sentCandidates = <List<String>>[];

  @override
  Future<IdentifyResult> identify(
    NormalizedPhoto photo, {
    List<String> candidates = const [],
  }) async {
    sentCandidates.add(candidates);
    final next = responses.removeAt(0);
    if (next is ApiException) throw next;
    return next as IdentifyResult;
  }
}

/// 후보 타일의 효능 줄(약 상세의 className)을 채운다.
class _Catalog implements CatalogRepository {
  @override
  Future<CatalogDrug> fetchDrug(String itemSeq) async =>
      CatalogDrug(itemSeq: itemSeq, name: '약', className: '해열.진통.소염제');

  /// 촬영 흐름에서는 검색을 쓰지 않는다(#13에서 인터페이스에 추가됨).
  @override
  Future<List<CatalogSearchItem>> search(String name, {int size = 20}) async =>
      const [];
}

/// 같이 찍힌 약 확인. [pairs]를 돌려주고 보낸 코드를 남긴다.
class _Combination implements CombinationRepository {
  _Combination([this.pairs = const []]);

  List<(String, String)> pairs;
  Object? error;
  final sent = <List<String>>[];

  @override
  Future<List<(String, String)>> checkTogether(List<String> itemSeqs) async {
    sent.add(itemSeqs);
    if (error case final error?) throw error;
    return [
      for (final (a, b) in pairs)
        if (itemSeqs.contains(a) && itemSeqs.contains(b)) (a, b),
    ];
  }
}

CandidateDrug _drug(String seq, String name) =>
    CandidateDrug(itemSeq: seq, name: name, printFront: 'AB');

DetectedPill _pill(
  int index,
  IdentifyVerdict verdict, [
  List<CandidateDrug> candidates = const [],
  PillSource? source,
]) => DetectedPill(
  index: index,
  box: PillBox(
    x1: 100.0 + index * 400,
    y1: 100,
    x2: 300.0 + index * 400,
    y2: 300,
  ),
  verdict: verdict,
  source: source,
  candidates: candidates,
);

final _fourPills = IdentifyResult(
  imageWidth: 2000,
  imageHeight: 1500,
  pills: [
    _pill(0, IdentifyVerdict.identified, [_drug('1', '타이레놀정500밀리그람')]),
    _pill(1, IdentifyVerdict.multiCandidate, [
      _drug('21', '후보약가정'),
      _drug('22', '후보약나정'),
      _drug('23', '후보약다정'),
    ]),
    _pill(2, IdentifyVerdict.notInPrescription),
    _pill(3, IdentifyVerdict.retake),
  ],
);

const _noPills = IdentifyResult(imageWidth: 2000, imageHeight: 1500, pills: []);

Future<ProviderContainer> _pumpApp(
  WidgetTester tester,
  _FakeIdentify identify, {
  MemoryPrescriptionRepository? prescriptions,
  MemoryMedicationRecordRepository? records,
  _Combination? combination,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({'lastLoginMethod': 'email'});
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [
      splashMinDurationProvider.overrideWithValue(Duration.zero),
      sharedPreferencesProvider.overrideWithValue(prefs),
      tokenStorageProvider.overrideWithValue(MemoryTokenStorage(refresh: 'r')),
      socialSignInClientProvider.overrideWithValue(FakeSocialClient()),
      authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
      catalogRepositoryProvider.overrideWithValue(_Catalog()),
      combinationRepositoryProvider.overrideWithValue(
        combination ?? _Combination(),
      ),
      photoNormalizerProvider.overrideWithValue(_FakeNormalizer()),
      identifyRepositoryProvider.overrideWithValue(identify),
      availableCamerasProvider.overrideWithValue(() async => []),
      medicationRecordRepositoryProvider.overrideWithValue(
        records ?? MemoryMedicationRecordRepository(),
      ),
      prescriptionRepositoryProvider.overrideWithValue(
        prescriptions ?? MemoryPrescriptionRepository(),
      ),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const PillLensApp()),
  );
  await tester.pump();
  await tester.pumpAndSettle();
  return container;
}

/// 카메라는 테스트에서 못 쓰니 찍은 뒤(1-1-1b)부터 시작한다.
Future<void> _afterShot(
  WidgetTester tester,
  ProviderContainer container,
) async {
  container
      .read(routerProvider)
      .pushNamed(
        Routes.identifying,
        extra: const IdentifyArgs(path: 'shot.jpg', deleteAfterRead: false),
      );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('홈의 촬영 카드와 가운데 촬영 탭은 1-1 촬영을 연다', (tester) async {
    final container = await _pumpApp(tester, _FakeIdentify([]));
    final router = container.read(routerProvider);

    for (final target in [find.text('알약 촬영하기'), find.bySemanticsLabel('촬영')]) {
      await _tap(tester, target);
      expect(router.state.name, Routes.capture);
      // 테스트에는 카메라가 없어 앨범으로 고르는 길만 남는다(1-1-0).
      expect(find.text('카메라를 쓸 수 없어요'), findsOneWidget);
      expect(find.text('앨범에서 사진 고르기'), findsOneWidget);
      await _tap(tester, find.byTooltip('닫기'));
      expect(router.state.matchedLocation, RoutePaths.home);
    }
  });

  testWidgets('식별 후보(candidates)는 서버에 저장된 처방의 약 코드에서 나온다 (#99)', (
    tester,
  ) async {
    final identify = _FakeIdentify([_noPills]);
    final prescriptions = MemoryPrescriptionRepository([
      ...SamplePrescriptions.imported,
      SamplePrescriptions.oct29Photo,
    ]);
    final container = await _pumpApp(
      tester,
      identify,
      prescriptions: prescriptions,
    );
    await _afterShot(tester, container);

    // 예시 처방 중 카탈로그에 연결된(itemSeq 있는) 약만 보낸다.
    expect(identify.sentCandidates.single, ['202200407', '202106092']);
  });

  testWidgets('처방 목록을 못 읽으면 후보 없이 식별한다', (tester) async {
    final identify = _FakeIdentify([_noPills]);
    final prescriptions = MemoryPrescriptionRepository(
      SamplePrescriptions.imported,
    )..listError = apiError(ApiErrorCode.network);
    final container = await _pumpApp(
      tester,
      identify,
      prescriptions: prescriptions,
    );
    await _afterShot(tester, container);

    expect(identify.sentCandidates.single, isEmpty);
    // 실패해 있던 목록은 촬영할 때 한 번 더 읽는다.
    expect(prescriptions.fetchListCount, 2);
  });

  testWidgets('검출 확인을 거쳐 결과에 빠진 약을 숨기지 않고 보인다', (tester) async {
    final identify = _FakeIdentify([_fourPills]);
    final container = await _pumpApp(tester, identify);
    await _afterShot(tester, container);

    expect(find.textContaining('4개', findRichText: true), findsWidgets);
    await _tap(tester, find.text('4개 확인하기'));

    // 안전 규칙 5: 위쪽 요약 두 줄.
    expect(find.text('전체 4개 중 2개 식별'), findsOneWidget);
    expect(find.text('모르는 약 2개는 같이 찍힌 약 확인에서 빠졌어요'), findsOneWidget);
    expect(find.text('타이레놀정500밀리그람'), findsOneWidget);
    // 「찾았어요」는 태그로 쓰지 않고, 모르는 약은 태그로 남긴다(색만으로 구분하지 않기).
    expect(find.textContaining('찾았어요'), findsNothing);
    expect(find.text('모르는 약 2'), findsOneWidget);
    expect(
      find.text('AI 식별은 틀릴 수 있어요. 약봉투나 약사에게 한 번 더 확인해 주세요.'),
      findsOneWidget,
    );
    // 안전 규칙 3: 다후보는 점수 높은 후보 이름을 제목에 올리지 않는다.
    expect(find.text('비슷한 약 3개'), findsOneWidget);
    expect(find.text('후보약가정'), findsNothing);
    expect(find.text('처방에 없는 약일 수 있어요'), findsOneWidget);
    expect(find.text('짐작하지 않았어요'), findsOneWidget);
    // 안전 규칙 2: 모르는 약이 있으면 「이상 없음」류 문구가 없다.
    expect(find.textContaining('이상 없'), findsNothing);
    expect(find.textContaining('안전'), findsNothing);
  });

  testWidgets('후보는 고르지 않아도 되고, 약봉투를 보고 고르면 「직접 고름」으로 보인다', (tester) async {
    final container = await _pumpApp(tester, _FakeIdentify([_fourPills]));
    await _afterShot(tester, container);
    await _tap(tester, find.text('4개 확인하기'));
    await _tap(tester, find.text('비슷한 약 3개'));

    expect(find.text('비슷하게 생긴 후보 3개를 찾았어요'), findsOneWidget);
    expect(find.text('효능: 해열.진통.소염제'), findsNWidgets(3));
    await _tap(tester, find.text('약봉투 보고 고르기'));
    final confirm = find.widgetWithText(FilledButton, '이 약으로 정하기');
    expect(tester.widget<FilledButton>(confirm).onPressed, isNull);

    await _tap(tester, find.text('후보약나정'));
    await _tap(tester, confirm);

    expect(find.text('후보약나정'), findsOneWidget);
    expect(find.text('직접 고름'), findsOneWidget);
    expect(container.read(captureSessionProvider).choices, {2: '22'});

    // 다시 들어가 모두 남겨 두면 고른 것이 지워진다.
    await _tap(tester, find.text('후보약나정'));
    await _tap(tester, find.text('후보 3개 모두 남겨 두기'));
    expect(find.text('비슷한 약 3개'), findsOneWidget);
    expect(container.read(captureSessionProvider).choices, isEmpty);
  });

  group('같이 찍힌 약 확인 (#95)', () {
    testWidgets('모르는 약은 빼고 보내고, 걸린 약을 약 상세에 보인다', (tester) async {
      final combination = _Combination([('1', '22')]);
      final container = await _pumpApp(
        tester,
        _FakeIdentify([_fourPills]),
        combination: combination,
      );
      await _afterShot(tester, container);
      await _tap(tester, find.text('4개 확인하기'));

      // 확정 약 하나와 고르지 않은 후보 셋. 모르는 약 둘은 넣지 않는다(안전 규칙 1, 3).
      expect(combination.sent, [
        ['1', '21', '22', '23'],
      ]);
      // 결과 카드에는 「병용금기」 태그만 붙인다(12/14). 걸린 1번과 2번(후보) 카드 두 장.
      expect(find.text('병용금기'), findsNWidgets(2));
      expect(find.bySemanticsLabel(RegExp('같이 찍힌 약과 병용금기')), findsNWidgets(2));

      await _tap(tester, find.text('타이레놀정500밀리그람'));
      expect(find.text('같이 찍힌 약 확인'), findsOneWidget);
      expect(find.text('2번 알약 후보 후보약나정'), findsOneWidget);
      expect(find.text('이 약과 병용금기로 등록된 약이 같이 찍혀 있어요.'), findsOneWidget);
      expect(find.text('모르는 약 2개는 확인에서 빠졌어요.'), findsOneWidget);
      expect(find.textContaining('안전'), findsNothing);
    });

    testWidgets('후보마다 따로 보이고, 걸린 것이 없어도 「안전」이라 하지 않는다', (tester) async {
      final container = await _pumpApp(
        tester,
        _FakeIdentify([_fourPills]),
        combination: _Combination([('1', '22')]),
      );
      await _afterShot(tester, container);
      await _tap(tester, find.text('4개 확인하기'));
      await _tap(tester, find.text('비슷한 약 3개'));

      await _tap(tester, find.text('후보약가정'));
      expect(find.text('같이 찍힌 약 중에 이 약과 병용금기로 등록된 조합은 없어요.'), findsOneWidget);
      expect(find.text('병용금기 자료에 성분이 없는 약은 확인되지 않아요.'), findsOneWidget);
      await _tap(tester, find.byTooltip('뒤로 가기'));

      await _tap(tester, find.text('후보약나정'));
      expect(find.text('1번 타이레놀정500밀리그람'), findsOneWidget);
      expect(find.text('이 후보와 병용금기로 등록된 약이 같이 찍혀 있어요.'), findsOneWidget);
    });

    testWidgets('후보를 고르면 고른 약으로만 다시 확인한다', (tester) async {
      final combination = _Combination([('1', '22')]);
      final container = await _pumpApp(
        tester,
        _FakeIdentify([_fourPills]),
        combination: combination,
      );
      await _afterShot(tester, container);
      await _tap(tester, find.text('4개 확인하기'));
      await _tap(tester, find.text('비슷한 약 3개'));
      await _tap(tester, find.text('약봉투 보고 고르기'));
      await _tap(tester, find.text('후보약가정'));
      await _tap(tester, find.text('이 약으로 정하기'));

      expect(combination.sent.last, ['1', '21']);
      // 걸리지 않는 후보를 골랐으니 태그도 사라진다.
      expect(find.text('병용금기'), findsNothing);
      await _tap(tester, find.text('타이레놀정500밀리그람'));
      expect(find.text('같이 찍힌 약 중에 이 약과 병용금기로 등록된 조합은 없어요.'), findsOneWidget);
    });

    testWidgets('확인에 실패하면 없다고 하지 않고 다시 시도할 수 있다', (tester) async {
      final combination = _Combination([('1', '22')])
        ..error = apiError(ApiErrorCode.commonInternalError);
      final container = await _pumpApp(
        tester,
        _FakeIdentify([_fourPills]),
        combination: combination,
      );
      await _afterShot(tester, container);
      await _tap(tester, find.text('4개 확인하기'));
      await _tap(tester, find.text('타이레놀정500밀리그람'));

      expect(find.text('같이 찍힌 약 확인을 하지 못했어요.'), findsOneWidget);
      expect(find.textContaining('조합은 없어요'), findsNothing);

      combination.error = null;
      await _tap(tester, find.text('다시 시도'));
      expect(find.text('2번 알약 후보 후보약나정'), findsOneWidget);
    });

    testWidgets('같이 찍힌 다른 약이 모두 모르는 약이면 부르지 않는다', (tester) async {
      final combination = _Combination();
      final container = await _pumpApp(
        tester,
        _FakeIdentify([
          IdentifyResult(
            imageWidth: 2000,
            imageHeight: 1500,
            pills: [
              _pill(0, IdentifyVerdict.identified, [
                _drug('1', '타이레놀정500밀리그람'),
              ]),
              _pill(1, IdentifyVerdict.retake),
            ],
          ),
        ]),
        combination: combination,
      );
      await _afterShot(tester, container);
      await _tap(tester, find.text('2개 확인하기'));
      await _tap(tester, find.text('타이레놀정500밀리그람'));

      expect(combination.sent, isEmpty);
      expect(find.text('같이 찍힌 약 중에 이 약과 견줘 볼 약이 없어요.'), findsOneWidget);
      expect(find.text('모르는 약 1개는 확인에서 빠졌어요.'), findsOneWidget);
    });
  });

  testWidgets('서버가 실패하면 결과 없이 알리고, 같은 사진으로 다시 시도한다', (tester) async {
    final identify = _FakeIdentify([
      apiError(ApiErrorCode.identifyUnavailable, '잠시 후 다시 시도해 주세요'),
      _fourPills,
    ]);
    final container = await _pumpApp(tester, identify);
    await _afterShot(tester, container);

    expect(find.text('식별을 마치지 못했어요'), findsOneWidget);
    expect(find.text('잠시 후 다시 시도해 주세요'), findsOneWidget);
    await _tap(tester, find.text('다시 시도'));

    expect(find.text('4개 확인하기'), findsOneWidget);
    expect(identify.sentCandidates, hasLength(2));
  });

  testWidgets('알약을 못 찾으면 0개 화면', (tester) async {
    final container = await _pumpApp(tester, _FakeIdentify([_noPills]));
    await _afterShot(tester, container);

    expect(find.text('알약을 찾지 못했어요'), findsOneWidget);
    expect(find.text('찾은 알약 0개'), findsOneWidget);
  });

  testWidgets('저장하지 않고 끝내면 확인 뒤 홈으로 가고 결과를 지운다', (tester) async {
    final container = await _pumpApp(tester, _FakeIdentify([_fourPills]));
    await _afterShot(tester, container);
    await _tap(tester, find.text('4개 확인하기'));

    await _tap(tester, find.text('저장하지 않고 끝내기'));
    expect(find.text('저장하지 않고 끝낼까요?'), findsOneWidget);
    await _tap(tester, find.text('끝내기'));

    expect(container.read(captureSessionProvider).result, isNull);
    expect(
      container.read(routerProvider).state.matchedLocation,
      RoutePaths.home,
    );
  });

  testWidgets('모르는 약이 없어도 후보 확인이 남으면 「모두 찾았어요」라고 하지 않는다', (tester) async {
    final twoCandidates = IdentifyResult(
      imageWidth: 2000,
      imageHeight: 1500,
      pills: [
        for (final i in [0, 1])
          _pill(i, IdentifyVerdict.multiCandidate, [
            _drug('${i}1', '가약$i'),
            _drug('${i}2', '나약$i'),
          ]),
      ],
    );
    final container = await _pumpApp(tester, _FakeIdentify([twoCandidates]));
    await _afterShot(tester, container);
    await _tap(tester, find.text('2개 확인하기'));

    expect(find.text('후보 확인 2개는 눌러서 후보를 볼 수 있어요'), findsOneWidget);
    expect(find.textContaining('모두 찾았어요'), findsNothing);
    expect(find.text('비슷한 약 2개'), findsNWidgets(2));
  });

  group('기록에 저장 (#102, 1-1-4)', () {
    testWidgets('확인한 약만 저장하고, 저장하지 않은 알약 수를 시트에서 알린다', (tester) async {
      final records = MemoryMedicationRecordRepository();
      final container = await _pumpApp(
        tester,
        _FakeIdentify([_fourPills]),
        records: records,
      );
      await _afterShot(tester, container);
      final takenAt = container.read(captureSessionProvider).takenAt;
      expect(takenAt, isNotNull);
      await _tap(tester, find.text('4개 확인하기'));

      // 후보 하나를 고르면 「직접 고름」(SELECTED)으로 같이 저장된다.
      await _tap(tester, find.text('비슷한 약 3개'));
      await _tap(tester, find.text('약봉투 보고 고르기'));
      await _tap(tester, find.text('후보약다정'));
      await _tap(tester, find.widgetWithText(FilledButton, '이 약으로 정하기'));

      await _tap(tester, find.text('기록에 저장'));

      expect(records.saved, hasLength(1));
      expect(records.saved.single.takenAt, takenAt);
      expect(records.saved.single.input.drugs, [
        (itemSeq: '1', method: ConfirmMethod.identified, pillIndex: null),
        (itemSeq: '23', method: ConfirmMethod.selected, pillIndex: null),
      ]);
      expect(find.text('저장 완료'), findsOneWidget);
      expect(find.text('타이레놀정500밀리그람, 후보약다정'), findsOneWidget);
      // 안전 규칙 5: 기록에 남지 않은 알약을 숨기지 않는다.
      expect(find.text('• 모르는 약 2개는 저장하지 않았어요'), findsOneWidget);

      // 바깥을 눌러도 닫히지 않는다(두 번 저장 막기).
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();
      expect(find.text('저장 완료'), findsOneWidget);

      await _tap(tester, find.text('홈으로'));
      expect(
        container.read(routerProvider).state.matchedLocation,
        RoutePaths.home,
      );
      expect(container.read(captureSessionProvider).result, isNull);
      // 홈 최근 촬영 내역이 새 목록을 읽는다.
      expect(find.text('최근 촬영 내역'), findsOneWidget);
      expect(find.text('약 2개'), findsOneWidget);
    });

    testWidgets('후보를 고르지 않은 알약도 저장하지 않았다고 알린다', (tester) async {
      final records = MemoryMedicationRecordRepository();
      final container = await _pumpApp(
        tester,
        _FakeIdentify([_fourPills]),
        records: records,
      );
      await _afterShot(tester, container);
      await _tap(tester, find.text('4개 확인하기'));
      await _tap(tester, find.text('기록에 저장'));

      expect(records.saved.single.input.drugs, [
        (itemSeq: '1', method: ConfirmMethod.identified, pillIndex: null),
      ]);
      expect(find.text('• 모르는 약 2개는 저장하지 않았어요'), findsOneWidget);
      expect(find.text('• 후보를 고르지 않은 약 1개는 저장하지 않았어요'), findsOneWidget);
    });

    testWidgets('같은 약 여러 알은 알약마다 보내고(서버가 합침) 이름은 한 번만 보인다', (tester) async {
      final sameTwice = IdentifyResult(
        imageWidth: 2000,
        imageHeight: 1500,
        pills: [
          for (final i in [0, 1])
            _pill(
              i,
              IdentifyVerdict.identified,
              [_drug('1', '타이레놀정500밀리그람')],
              (identifyId: 'id-1', index: i),
            ),
        ],
      );
      final records = MemoryMedicationRecordRepository();
      final container = await _pumpApp(
        tester,
        _FakeIdentify([sameTwice]),
        records: records,
      );
      await _afterShot(tester, container);
      await _tap(tester, find.text('2개 확인하기'));
      await _tap(tester, find.text('기록에 저장'));

      // 학습용으로 알약마다 정답을 남긴다(#112). 기록에는 서버가 하나로 합친다(#102).
      final input = records.saved.single.input;
      expect(input.identifyId, 'id-1');
      expect(input.drugs, [
        (itemSeq: '1', method: ConfirmMethod.identified, pillIndex: 0),
        (itemSeq: '1', method: ConfirmMethod.identified, pillIndex: 1),
      ]);
      expect(
        find.descendant(
          of: find.byType(SaveDoneSheet),
          matching: find.text('타이레놀정500밀리그람'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('저장할 약이 없으면 팝업으로 알리고, 돌아가기와 끝내기를 고른다', (tester) async {
      final unknownOnly = IdentifyResult(
        imageWidth: 2000,
        imageHeight: 1500,
        pills: [_pill(0, IdentifyVerdict.retake)],
      );
      final records = MemoryMedicationRecordRepository();
      final container = await _pumpApp(
        tester,
        _FakeIdentify([unknownOnly]),
        records: records,
      );
      await _afterShot(tester, container);
      await _tap(tester, find.text('1개 확인하기'));

      await _tap(tester, find.text('기록에 저장'));
      expect(find.text('저장할 약이 없어요'), findsOneWidget);
      expect(find.text('모르는 약은 저장하지 않아요. 이번 결과는 기록에 남지 않아요.'), findsOneWidget);

      // 돌아가기는 결과 화면에 그대로 남는다.
      await _tap(tester, find.text('돌아가기'));
      expect(find.text('저장할 약이 없어요'), findsNothing);
      expect(container.read(captureSessionProvider).result, isNotNull);

      await _tap(tester, find.text('기록에 저장'));
      await _tap(tester, find.text('끝내기'));
      expect(records.saved, isEmpty);
      expect(container.read(captureSessionProvider).result, isNull);
      expect(
        container.read(routerProvider).state.matchedLocation,
        RoutePaths.home,
      );
    });

    testWidgets('후보만 남았으면 후보를 고르면 저장할 수 있다고 알린다', (tester) async {
      final candidatesOnly = IdentifyResult(
        imageWidth: 2000,
        imageHeight: 1500,
        pills: [
          _pill(0, IdentifyVerdict.multiCandidate, [
            _drug('01', '가약'),
            _drug('02', '나약'),
          ]),
        ],
      );
      final records = MemoryMedicationRecordRepository();
      final container = await _pumpApp(
        tester,
        _FakeIdentify([candidatesOnly]),
        records: records,
      );
      await _afterShot(tester, container);
      await _tap(tester, find.text('1개 확인하기'));
      await _tap(tester, find.text('기록에 저장'));

      expect(
        find.text('모르는 약은 저장하지 않아요. 후보 확인 약에서 후보를 고르면 그 약을 저장할 수 있어요.'),
        findsOneWidget,
      );
      expect(records.saved, isEmpty);
    });

    testWidgets('저장에 실패하면 결과 화면에 남아 서버 문구를 보인다', (tester) async {
      final records = MemoryMedicationRecordRepository()
        ..saveError = apiError(ApiErrorCode.network, '인터넷 연결을 확인해 주세요');
      final container = await _pumpApp(
        tester,
        _FakeIdentify([_fourPills]),
        records: records,
      );
      await _afterShot(tester, container);
      await _tap(tester, find.text('4개 확인하기'));
      await _tap(tester, find.text('기록에 저장'));

      expect(find.text('기록을 저장하지 못했어요.\n인터넷 연결을 확인해 주세요'), findsOneWidget);
      expect(find.text('저장 완료'), findsNothing);
      expect(container.read(captureSessionProvider).result, isNotNull);

      records.saveError = null;
      await _tap(tester, find.text('기록에 저장'));
      expect(find.text('저장 완료'), findsOneWidget);
    });
  });
}
