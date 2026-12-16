import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pilllens/app/app.dart';
import 'package:pilllens/app/providers.dart';
import 'package:pilllens/app/router.dart';
import 'package:pilllens/core/network/api_error.dart';
import 'package:pilllens/core/widgets/number_keypad.dart';
import 'package:pilllens/features/home/presentation/home_page.dart';
import 'package:pilllens/features/mypage/presentation/my_page.dart';
import 'package:pilllens/features/prescription/data/prescription_json.dart';
import 'package:pilllens/features/prescription/domain/prescription_import.dart';
import 'package:pilllens/features/prescription/domain/prescription_models.dart';
import 'package:pilllens/features/prescription/presentation/easy_auth/easy_auth_flow.dart';
import 'package:pilllens/features/prescription/presentation/easy_auth/easy_auth_identity_page.dart';
import 'package:pilllens/features/prescription/presentation/easy_auth/easy_auth_result_pages.dart';
import 'package:pilllens/features/prescription/presentation/easy_auth/identity_number_field.dart';
import 'package:pilllens/features/prescription/presentation/manual/drug_search_page.dart';
import 'package:pilllens/features/prescription/presentation/prescription_providers.dart';
import 'package:pilllens/features/prescription/presentation/prescription_photo_page.dart';
import 'package:pilllens/features/records/presentation/record_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fakes.dart';
import '../../support/record_fakes.dart';
import '../../support/prescription_fakes.dart';

class FakeImportRepository implements PrescriptionImportRepository {
  /// 완료 호출마다 앞에서부터 하나씩 꺼낸다. ApiException이면 던지고, 목록이면 돌려준다.
  /// 비면 마지막 값을 계속 쓴다.
  final completeAnswers = <Object>[];
  ApiException? startError;
  int expiresInSeconds = 270;

  int startCount = 0;
  int completeCount = 0;
  String? lastIdentity;
  String? lastPhone;

  @override
  Future<EasyAuthStarted> start({
    required EasyAuthApp app,
    required String userName,
    required String identity,
    required String phoneNumber,
  }) async {
    startCount++;
    lastIdentity = identity;
    lastPhone = phoneNumber;
    if (startError != null) throw startError!;
    return EasyAuthStarted(
      importId: 'imp$startCount',
      expiresInSeconds: expiresInSeconds,
    );
  }

  @override
  Future<List<Prescription>> complete({
    required String importId,
    required String identity,
  }) async {
    completeCount++;
    final answer = completeAnswers.length > 1
        ? completeAnswers.removeAt(0)
        : completeAnswers.first;
    if (answer is ApiException) throw answer;
    return answer as List<Prescription>;
  }
}

final _imported = [
  importedPrescriptionFromJson({
    'dispensedDate': '2026-10-02',
    'pharmacy': '우성약국',
    'prescriber': '화성유일병원',
    'drugs': [
      {
        'name': '모노로바정5밀리그램',
        'content': '1정',
        'oneDose': '1',
        'dailyDoses': '1',
        'totalDosingDays': '84',
        'effect': '동맥경화용제',
        'itemSeq': '201300001',
      },
      {
        'name': '텔미텐션플러스정80/12.5밀리그램',
        'content': '1정',
        'oneDose': '1',
        'dailyDoses': '1',
        'totalDosingDays': '84',
      },
    ],
  }, id: 'import-a'),
  importedPrescriptionFromJson({
    'dispensedDate': '2026-08-14',
    'pharmacy': '다산메가약국',
    'drugs': [
      {'name': '로바르탄정5/80밀리그램', 'oneDose': '0.50', 'content': '1정'},
    ],
  }, id: 'import-b'),
];

Future<FakeImportRepository> _pumpApp(
  WidgetTester tester, {
  MemoryPrescriptionRepository? prescriptions,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({'lastLoginMethod': 'email'});
  final prefs = await SharedPreferences.getInstance();
  final repository = FakeImportRepository()..completeAnswers.add(_imported);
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
        prescriptionImportRepositoryProvider.overrideWithValue(repository),
        medicationRecordRepositoryProvider.overrideWithValue(
          MemoryMedicationRecordRepository(),
        ),
        prescriptionRepositoryProvider.overrideWithValue(
          prescriptions ?? MemoryPrescriptionRepository(),
        ),
      ],
      child: const PillLensApp(),
    ),
  );
  await tester.pump();
  await tester.pumpAndSettle();
  return repository;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _fill(WidgetTester tester, String label, String text) async {
  await tester.enterText(
    find.descendant(
      of: find
          .ancestor(of: find.text(label), matching: find.byType(Column))
          .first,
      matching: find.byType(TextField),
    ),
    text,
  );
  await tester.pump();
}

/// 마이페이지 「처방 추가」(05-M)에서 06-A 본인 정보 입력까지 간다.
Future<void> _openIdentityFromMyPage(WidgetTester tester) async {
  await _tap(tester, find.bySemanticsLabel('마이페이지'));
  await _tap(tester, find.text('처방 추가'));
  await _tap(tester, find.text('다음'));
  await _tap(tester, find.text('(필수) 처방 정보 조회와 이용 동의'));
  await _tap(tester, find.text('(필수) 민감정보 처리 동의'));
  await _tap(tester, find.text('간편인증하고 처방 불러오기'));
  await _tap(tester, find.text('카카오 간편인증'));
  expect(find.byType(EasyAuthIdentityPage), findsOneWidget);
}

/// 보안 키패드에서 숫자를 누른다. 뒷자리는 섞여 있어서 글자가 아니라 키로 찾는다.
Future<void> _typeKeypad(WidgetTester tester, String digits) async {
  for (final digit in digits.split('')) {
    await tester.tap(find.byKey(NumberKeypad.digitKey(int.parse(digit))));
    await tester.pump();
  }
}

/// 주민번호 칸을 눌러 키패드를 연다.
Future<void> _openKeypad(WidgetTester tester, Key box) async {
  await _tap(tester, find.byKey(box));
  await tester.pumpAndSettle();
}

Finder _inBox(Key box, Finder finder) =>
    find.descendant(of: find.byKey(box), matching: finder);

bool _cursorIn(Key box) => _inBox(
  box,
  find.byKey(IdentityNumberField.cursorKey),
).evaluate().isNotEmpty;

Future<void> _fillIdentity(
  WidgetTester tester, {
  String phone = '010-1234-5678',
}) async {
  await _fill(tester, '이름', '테스트');
  await _fill(tester, '휴대폰 번호', phone);
  await _openKeypad(tester, IdentityNumberField.frontKey);
  await _typeKeypad(tester, '9001011234567');
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('05-A는 필수 동의 두 개를 모두 체크해야 넘어간다', (tester) async {
    await _pumpApp(tester);
    await _tap(tester, find.bySemanticsLabel('마이페이지'));
    await _tap(tester, find.text('처방 추가'));
    await _tap(tester, find.text('다음'));

    FilledButton next() => tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, '간편인증하고 처방 불러오기'),
    );
    expect(next().onPressed, isNull);
    await _tap(tester, find.text('(필수) 처방 정보 조회와 이용 동의'));
    expect(next().onPressed, isNull);
    await _tap(tester, find.text('(필수) 민감정보 처리 동의'));
    expect(next().onPressed, isNotNull);
  });

  testWidgets('05-A 화살표는 동의 전문을 열고, 동의하기를 누르면 체크된다', (tester) async {
    await _pumpApp(tester);
    await _tap(tester, find.bySemanticsLabel('마이페이지'));
    await _tap(tester, find.text('처방 추가'));
    await _tap(tester, find.text('다음'));

    Checkbox box(int i) => tester.widget<Checkbox>(find.byType(Checkbox).at(i));
    await _tap(tester, find.bySemanticsLabel('(필수) 민감정보 처리 동의 전문 보기'));
    expect(find.text('처리하는 민감정보'), findsOneWidget);
    // 닫기만 하면 체크하지 않는다.
    await _tap(tester, find.byTooltip('닫기'));
    expect(box(1).value, isFalse);

    await _tap(tester, find.bySemanticsLabel('(필수) 처방 정보 조회와 이용 동의 전문 보기'));
    expect(
      find.textContaining('주민등록번호는 조회 요청에 전달만 하고 저장하지 않아요'),
      findsOneWidget,
    );
    await _tap(tester, find.text('동의하기'));
    expect(box(0).value, isTrue);
    expect(box(1).value, isFalse);
  });

  testWidgets('처방 추가에서 불러오면 승인될 때까지 5초마다 다시 묻고, '
      '확인하면 처방 내역과 홈에 보인다', (tester) async {
    final repository = await _pumpApp(tester);
    repository.completeAnswers
      ..clear()
      ..addAll([
        apiError(ApiErrorCode.prescriptionAuthNotApproved),
        apiError(ApiErrorCode.prescriptionAuthNotApproved),
        _imported,
      ]);
    await _openIdentityFromMyPage(tester);
    await _fillIdentity(tester);
    await _tap(tester, find.text('인증 요청 보내기'));

    // 하이픈은 빼고 숫자만 보낸다.
    expect(repository.lastPhone, '01012345678');
    expect(repository.lastIdentity, '9001011234567');
    expect(find.text('카카오 간편인증을\n이용해 주세요'), findsOneWidget);
    expect(repository.completeCount, 1);

    // 간편인증 앱에 다녀오면 08 불러오는 중으로 바뀐다.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(find.text('본인 인증 후\n처방을 불러올게요'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    expect(repository.completeCount, 2);
    await tester.pump(const Duration(seconds: 5));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(repository.completeCount, 3);

    // 09 처방 내역 확인
    expect(find.byType(ImportReviewPage), findsOneWidget);
    expect(find.text('2026.10.02'), findsOneWidget);
    expect(find.text('약 2개'), findsOneWidget);
    expect(find.text('우성약국, 화성유일병원'), findsOneWidget);

    await _tap(tester, find.text('확인하고 다음으로'));
    await tester.pumpAndSettle();
    // 05-M을 연 마이페이지로 돌아온다.
    expect(find.byType(MyPage), findsOneWidget);
    expect(find.text('처방 2건을 불러왔어요'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(HomePage), findsOneWidget);
    expect(find.text('우성약국\n화성유일병원'), findsOneWidget);
  });

  testWidgets('가입 직후 흐름은 09 다음에 10 촬영 안내를 거쳐 홈으로 간다', (tester) async {
    await _pumpApp(tester);
    GoRouter.of(tester.element(find.byType(HomePage)))
        .goNamed(Routes.prescriptionImport);
    await tester.pumpAndSettle();
    await _tap(tester, find.text('다음'));
    await _tap(tester, find.text('(필수) 처방 정보 조회와 이용 동의'));
    await _tap(tester, find.text('(필수) 민감정보 처리 동의'));
    await _tap(tester, find.text('간편인증하고 처방 불러오기'));
    await _tap(tester, find.text('네이버 간편인증'));
    await _fillIdentity(tester);
    await _tap(tester, find.text('인증 요청 보내기'));
    await tester.pumpAndSettle();

    await _tap(tester, find.text('확인하고 다음으로'));
    await tester.pumpAndSettle();
    expect(find.byType(ShootingGuidePage), findsOneWidget);
    expect(find.text('불러온 처방 2건, 약 3개'), findsOneWidget);

    await _tap(tester, find.text('홈에서 촬영 시작하기'));
    await tester.pumpAndSettle();
    expect(find.byType(HomePage), findsOneWidget);
    expect(find.text('우성약국\n화성유일병원'), findsOneWidget);
  });

  testWidgets('09는 서버가 준 순서와 상관없이 최신순으로 보인다 (11/25)', (tester) async {
    final repository = await _pumpApp(tester);
    repository.completeAnswers
      ..clear()
      ..add(_imported.reversed.toList());
    await _openIdentityFromMyPage(tester);
    await _fillIdentity(tester);
    await _tap(tester, find.text('인증 요청 보내기'));
    await tester.pumpAndSettle();

    expect(find.byType(ImportReviewPage), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('2026.10.02')).dy,
      lessThan(tester.getTopLeft(find.text('2026.08.14')).dy),
    );
  });

  testWidgets('휴대폰 번호 형식이 틀리면 요청을 보내지 않는다 (06-A-1)', (tester) async {
    final repository = await _pumpApp(tester);
    await _openIdentityFromMyPage(tester);
    await _fillIdentity(tester, phone: '02-123-4567');
    await _tap(tester, find.text('인증 요청 보내기'));

    expect(find.text(invalidPhoneMessage), findsOneWidget);
    expect(repository.startCount, 0);
  });

  testWidgets('주민번호는 보안 키패드로만 받고, 앞 6자리를 채우면 뒷칸으로, '
      '뒤 7자리를 채우면 키패드가 닫힌다', (tester) async {
    final repository = await _pumpApp(tester);
    await _openIdentityFromMyPage(tester);
    await _fill(tester, '이름', '테스트');
    await _fill(tester, '휴대폰 번호', '010-1234-5678');

    // 주민번호 칸은 텍스트 필드가 아니라서 시스템 키보드, 복사, 붙여넣기가 없다.
    expect(find.widgetWithText(TextField, '앞 6자리'), findsNothing);
    expect(find.widgetWithText(TextField, '뒤 7자리'), findsNothing);
    expect(find.byType(NumberKeypad), findsNothing);

    await _openKeypad(tester, IdentityNumberField.frontKey);
    expect(find.byType(NumberKeypad), findsOneWidget);
    expect(tester.testTextInput.isVisible, isFalse);
    // 키패드가 떠 있는 동안은 아래 버튼 대신 키패드가 보인다.
    expect(find.text('인증 요청 보내기'), findsNothing);
    // 앞자리 키패드는 섞지 않고 가짜 눌림도 없다.
    var keypad = tester.widget<NumberKeypad>(find.byType(NumberKeypad));
    expect(keypad.shuffle, isFalse);
    expect(keypad.decoyPress, isFalse);
    // 주민번호 칸이 키패드 위로 보인다.
    expect(
      tester.getBottomLeft(find.byKey(IdentityNumberField.backKey)).dy,
      lessThanOrEqualTo(tester.getTopLeft(find.byType(NumberKeypad)).dy),
    );

    await _typeKeypad(tester, '900101');
    expect(
      _inBox(IdentityNumberField.frontKey, find.text('900101')),
      findsOneWidget,
    );
    expect(_cursorIn(IdentityNumberField.backKey), isTrue);
    keypad = tester.widget<NumberKeypad>(find.byType(NumberKeypad));
    expect(keypad.shuffle, isTrue);
    expect(keypad.decoyPress, isTrue);

    await _typeKeypad(tester, '123');
    // 뒷자리는 가리고 개수만 보인다.
    expect(
      _inBox(IdentityNumberField.backKey, find.text('•••')),
      findsOneWidget,
    );
    await _typeKeypad(tester, '4567');
    await tester.pumpAndSettle();
    expect(find.byType(NumberKeypad), findsNothing);
    expect(
      _inBox(IdentityNumberField.backKey, find.text('•••••••')),
      findsOneWidget,
    );

    await tester.tap(find.text('보기'));
    await tester.pump();
    expect(
      _inBox(IdentityNumberField.backKey, find.text('1234567')),
      findsOneWidget,
    );

    await _tap(tester, find.text('인증 요청 보내기'));
    expect(repository.lastIdentity, '9001011234567');
  });

  testWidgets('자리가 차면 더 받지 않고, 뒷칸이 빈 채로 지우면 앞칸 끝으로 간다', (tester) async {
    await _pumpApp(tester);
    await _openIdentityFromMyPage(tester);
    await _openKeypad(tester, IdentityNumberField.frontKey);
    await _typeKeypad(tester, '900101');
    expect(_cursorIn(IdentityNumberField.backKey), isTrue);

    await tester.tap(find.byKey(NumberKeypad.backspaceKey));
    await tester.pump();
    expect(_cursorIn(IdentityNumberField.frontKey), isTrue);
    // 앞칸 글자는 그대로.
    expect(
      _inBox(IdentityNumberField.frontKey, find.text('900101')),
      findsOneWidget,
    );

    // 앞칸에 그대로 있으면서 더 누르면 무시한다.
    await _typeKeypad(tester, '5');
    expect(
      _inBox(IdentityNumberField.frontKey, find.text('900101')),
      findsOneWidget,
    );
    expect(_cursorIn(IdentityNumberField.frontKey), isTrue);

    await tester.tap(find.byKey(NumberKeypad.backspaceKey));
    await tester.pump();
    expect(
      _inBox(IdentityNumberField.frontKey, find.text('90010')),
      findsOneWidget,
    );
    await _typeKeypad(tester, '2');
    expect(
      _inBox(IdentityNumberField.frontKey, find.text('900102')),
      findsOneWidget,
    );
    expect(_cursorIn(IdentityNumberField.backKey), isTrue);

    // 뒷칸도 7자리가 차면 닫히고, 다시 열어 눌러도 늘지 않는다.
    await _typeKeypad(tester, '1234567');
    await tester.pumpAndSettle();
    await _openKeypad(tester, IdentityNumberField.backKey);
    await _typeKeypad(tester, '8');
    expect(
      _inBox(IdentityNumberField.backKey, find.text('•••••••')),
      findsOneWidget,
    );

    // 전체 지우기는 키패드가 붙은 칸만 지운다.
    await tester.tap(find.byKey(NumberKeypad.clearKey));
    await tester.pump();
    expect(
      _inBox(IdentityNumberField.backKey, find.text('뒤 7자리')),
      findsOneWidget,
    );
    expect(
      _inBox(IdentityNumberField.frontKey, find.text('900102')),
      findsOneWidget,
    );
  });

  testWidgets('뒷자리 키패드는 열 때만 다시 섞고 누를 때는 그대로다', (tester) async {
    await _pumpApp(tester);
    await _openIdentityFromMyPage(tester);
    await _openKeypad(tester, IdentityNumberField.backKey);
    Key? keypadKey() =>
        tester.widget<NumberKeypad>(find.byType(NumberKeypad)).key;
    final opened = keypadKey();
    final element = tester.element(find.byType(NumberKeypad));

    await _typeKeypad(tester, '12');
    expect(keypadKey(), opened);
    // 같은 위젯 상태가 이어진다(섞인 배열이 그대로).
    expect(tester.element(find.byType(NumberKeypad)), same(element));

    // 이미 열린 칸을 다시 눌러도 그대로.
    await _tap(tester, find.byKey(IdentityNumberField.backKey));
    expect(keypadKey(), opened);

    await _tap(tester, find.text('닫기'));
    expect(find.byType(NumberKeypad), findsNothing);
    await _openKeypad(tester, IdentityNumberField.backKey);
    expect(keypadKey(), isNot(opened));
  });

  testWidgets('닫기, 칸 바깥 누르기, 뒤로 가기는 화면을 나가지 않고 키패드만 닫는다', (tester) async {
    await _pumpApp(tester);
    await _openIdentityFromMyPage(tester);

    await _openKeypad(tester, IdentityNumberField.frontKey);
    await _tap(tester, find.text('닫기'));
    expect(find.byType(NumberKeypad), findsNothing);
    expect(find.text('인증 요청 보내기'), findsOneWidget);

    await _openKeypad(tester, IdentityNumberField.frontKey);
    await _tap(tester, find.text('본인 정보를 입력해 주세요'));
    expect(find.byType(NumberKeypad), findsNothing);
    expect(find.byType(EasyAuthIdentityPage), findsOneWidget);

    await _openKeypad(tester, IdentityNumberField.backKey);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(NumberKeypad), findsNothing);
    expect(find.byType(EasyAuthIdentityPage), findsOneWidget);

    // 키패드가 닫혀 있으면 뒤로 가기로 화면을 나간다.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(EasyAuthIdentityPage), findsNothing);
  });

  testWidgets('휴대폰 번호에서 다음을 누르면 앞자리 키패드가 열린다', (tester) async {
    await _pumpApp(tester);
    await _openIdentityFromMyPage(tester);
    await _fill(tester, '휴대폰 번호', '010-1234-5678');
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pumpAndSettle();
    expect(find.byType(NumberKeypad), findsOneWidget);
    expect(_cursorIn(IdentityNumberField.frontKey), isTrue);
  });

  testWidgets('화면 낭독기는 뒷자리 값 대신 입력한 개수만 읽는다', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pumpApp(tester);
    await _openIdentityFromMyPage(tester);
    await _openKeypad(tester, IdentityNumberField.frontKey);
    await _typeKeypad(tester, '900101123');

    expect(
      tester.getSemantics(find.byKey(IdentityNumberField.backKey)),
      isSemantics(
        label: '주민등록번호 뒤 7자리',
        value: '뒤 7자리 중 3자리 입력됨',
        isTextField: true,
      ),
    );
    expect(
      tester.getSemantics(find.byKey(IdentityNumberField.frontKey)),
      isSemantics(label: '주민등록번호 앞 6자리', value: '900101'),
    );
    // 키는 숫자로 읽는다.
    expect(find.bySemanticsLabel(RegExp(r'^7$')), findsOneWidget);
    // 뒷자리 숫자는 어디에도 읽히지 않는다.
    expect(find.bySemanticsLabel(RegExp('123')), findsNothing);
    semantics.dispose();
  });

  testWidgets('뒷자리가 7자리가 아니면 요청을 보내지 않는다', (tester) async {
    final repository = await _pumpApp(tester);
    await _openIdentityFromMyPage(tester);
    await _fill(tester, '이름', '테스트');
    await _fill(tester, '휴대폰 번호', '010-1234-5678');
    await _openKeypad(tester, IdentityNumberField.frontKey);
    await _typeKeypad(tester, '900101123');
    await _tap(tester, find.text('닫기'));
    await _tap(tester, find.text('인증 요청 보내기'));

    expect(find.text(invalidIdentityMessage), findsOneWidget);
    expect(repository.startCount, 0);
  });

  testWidgets('정보가 인증서와 다르면 06-A로 돌아와 알린다 (06-A-2)', (tester) async {
    final repository = await _pumpApp(tester);
    repository.completeAnswers
      ..clear()
      ..add(apiError(ApiErrorCode.prescriptionIdentityMismatch));
    await _openIdentityFromMyPage(tester);
    await _fillIdentity(tester);
    await _tap(tester, find.text('인증 요청 보내기'));
    await tester.pumpAndSettle();

    expect(find.byType(EasyAuthIdentityPage), findsOneWidget);
    expect(find.text(EasyAuthIdentityPage.mismatchMessage), findsOneWidget);
  });

  testWidgets('하루 한도를 넘으면 서버 문구를 그대로 보인다 (06-A-3)', (tester) async {
    final repository = await _pumpApp(tester);
    repository.startError = apiError(
      ApiErrorCode.prescriptionImportLimitExceeded,
      '오늘 처방 내역 불러오기 횟수를 초과했습니다.',
    );
    await _openIdentityFromMyPage(tester);
    await _fillIdentity(tester);
    await _tap(tester, find.text('인증 요청 보내기'));

    expect(find.text('오늘 처방 내역 불러오기 횟수를 초과했습니다.'), findsOneWidget);
  });

  testWidgets('네트워크 오류는 5초 뒤 같은 인증 요청으로 다시 불러온다', (tester) async {
    final repository = await _pumpApp(tester);
    repository.completeAnswers
      ..clear()
      ..addAll([apiError(ApiErrorCode.network), _imported]);
    await _openIdentityFromMyPage(tester);
    await _fillIdentity(tester);
    await _tap(tester, find.text('인증 요청 보내기'));

    expect(repository.completeCount, 1);
    expect(find.byType(EasyAuthFailedPage), findsNothing);
    await tester.pump(const Duration(seconds: 4));
    expect(repository.completeCount, 1);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(repository.completeCount, 2);
    expect(repository.startCount, 1);
    expect(find.byType(ImportReviewPage), findsOneWidget);
  });

  testWidgets('네트워크 오류가 계속되어도 유효 시간이 지나면 재시도를 멈춘다', (tester) async {
    final repository = await _pumpApp(tester);
    repository
      ..expiresInSeconds = 12
      ..completeAnswers.clear()
      ..completeAnswers.add(apiError(ApiErrorCode.network));
    await _openIdentityFromMyPage(tester);
    await _fillIdentity(tester);
    await _tap(tester, find.text('인증 요청 보내기'));

    for (var i = 0; i < 14; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(repository.completeCount, greaterThan(1));
    expect(find.text('인증 시간이\n지났어요'), findsOneWidget);
    expect(find.byType(EasyAuthFailedPage), findsNothing);
    final polls = repository.completeCount;
    await tester.pump(const Duration(seconds: 10));
    expect(repository.completeCount, polls);
    expect(repository.startCount, 1);
  });

  testWidgets('유효 시간이 지나면 08-a가 뜨고 다시 요청할 수 있다', (tester) async {
    final repository = await _pumpApp(tester);
    repository
      ..expiresInSeconds = 12
      ..completeAnswers.clear()
      ..completeAnswers.add(apiError(ApiErrorCode.prescriptionAuthNotApproved));
    await _openIdentityFromMyPage(tester);
    await _fillIdentity(tester);
    await _tap(tester, find.text('인증 요청 보내기'));

    for (var i = 0; i < 14; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(find.text('인증 시간이\n지났어요'), findsOneWidget);
    final polls = repository.completeCount;

    // 만료 뒤에는 더 부르지 않는다.
    await tester.pump(const Duration(seconds: 10));
    expect(repository.completeCount, polls);

    repository.completeAnswers
      ..clear()
      ..add(_imported);
    await _tap(tester, find.text('다시 요청'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(repository.startCount, 2);
    expect(find.byType(ImportReviewPage), findsOneWidget);
  });

  testWidgets('07-D 약품명 직접 입력은 05-C로 가고 뒤로 가면 05-M이 나온다', (tester) async {
    final repository = await _pumpApp(tester);
    repository.completeAnswers
      ..clear()
      ..add(apiError(ApiErrorCode.prescriptionImportFailed));
    await _openIdentityFromMyPage(tester);
    await _fillIdentity(tester);
    await _tap(tester, find.text('인증 요청 보내기'));
    await tester.pumpAndSettle();

    expect(find.byType(EasyAuthFailedPage), findsOneWidget);
    await _tap(tester, find.text('약품명 직접 입력'));
    expect(find.byType(DrugSearchPage), findsOneWidget);
    expect(
      tester.widget<DrugSearchPage>(find.byType(DrugSearchPage)).fromOnboarding,
      isFalse,
    );

    final router = GoRouter.of(tester.element(find.byType(DrugSearchPage)));
    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('처방 내역 추가하기'), findsOneWidget);
  });

  testWidgets('07-D 처방전 사진 찍기는 05-B로 가고 뒤로 가면 05-M이 나온다', (tester) async {
    final repository = await _pumpApp(tester);
    repository.completeAnswers
      ..clear()
      ..add(apiError(ApiErrorCode.prescriptionImportFailed));
    await _openIdentityFromMyPage(tester);
    await _fillIdentity(tester);
    await _tap(tester, find.text('인증 요청 보내기'));
    await tester.pumpAndSettle();

    expect(find.byType(EasyAuthFailedPage), findsOneWidget);
    await _tap(tester, find.text('처방전 사진 찍기'));
    await tester.pumpAndSettle();
    final photoPage = find.byType(PrescriptionPhotoPage);
    expect(photoPage, findsOneWidget);
    expect(
      tester.widget<PrescriptionPhotoPage>(photoPage).fromOnboarding,
      isFalse,
    );

    GoRouter.of(tester.element(photoPage)).pop();
    await tester.pumpAndSettle();
    expect(find.text('처방 내역 추가하기'), findsOneWidget);
  });

  testWidgets('가입 직후 07-D에서 처방전 사진 찍기로 가고 뒤로 가면 05가 나온다', (tester) async {
    final repository = await _pumpApp(tester);
    repository.completeAnswers
      ..clear()
      ..add(apiError(ApiErrorCode.prescriptionImportFailed));
    final router = GoRouter.of(tester.element(find.byType(HomePage)))
      ..goNamed(Routes.prescriptionImport);
    await tester.pumpAndSettle();
    await _tap(tester, find.text('다음'));
    await _tap(tester, find.text('(필수) 처방 정보 조회와 이용 동의'));
    await _tap(tester, find.text('(필수) 민감정보 처리 동의'));
    await _tap(tester, find.text('간편인증하고 처방 불러오기'));
    await _tap(tester, find.text('카카오 간편인증'));
    await _fillIdentity(tester);
    await _tap(tester, find.text('인증 요청 보내기'));
    await tester.pumpAndSettle();

    expect(find.byType(EasyAuthFailedPage), findsOneWidget);
    await _tap(tester, find.text('처방전 사진 찍기'));
    await tester.pumpAndSettle();
    final photoPage = find.byType(PrescriptionPhotoPage);
    expect(photoPage, findsOneWidget);
    // 가입 직후 흐름이면 저장 뒤 10 촬영 안내로 가야 하므로 그 값이 이어져야 한다.
    expect(
      tester.widget<PrescriptionPhotoPage>(photoPage).fromOnboarding,
      isTrue,
    );

    router.pop();
    await tester.pumpAndSettle();
    expect(router.state.name, Routes.prescriptionImport);
  });

  testWidgets('불러오기에 실패하면 07-D가 뜨고 나중에 하기로 마이페이지에 돌아간다', (tester) async {
    final repository = await _pumpApp(tester);
    repository.completeAnswers
      ..clear()
      ..add(apiError(ApiErrorCode.prescriptionImportFailed));
    await _openIdentityFromMyPage(tester);
    await _fillIdentity(tester);
    await _tap(tester, find.text('인증 요청 보내기'));
    await tester.pumpAndSettle();

    expect(find.byType(EasyAuthFailedPage), findsOneWidget);
    // 시간 만료, 정보 불일치, 네트워크 세 가지를 모두 알린다(12/16 지호).
    expect(find.textContaining('인증 시간이 만료'), findsOneWidget);
    expect(find.textContaining('입력한 정보가 맞지 않을'), findsOneWidget);
    expect(find.textContaining('네트워크 연결도 확인'), findsOneWidget);
    await _tap(tester, find.text('나중에 하기'));
    await tester.pumpAndSettle();
    expect(find.byType(MyPage), findsOneWidget);
  });

  testWidgets('09 카드 안에서 바로 약을 보고 잘못 읽은 약을 뺄 수 있다 (09-C)', (tester) async {
    await _pumpApp(tester);
    await _openIdentityFromMyPage(tester);
    await _fillIdentity(tester);
    await _tap(tester, find.text('인증 요청 보내기'));
    await tester.pumpAndSettle();

    // 「처방 내역 상세보기」를 거치지 않고 카드에 약이 바로 펼쳐진다(11/25).
    expect(find.byType(ImportReviewPage), findsOneWidget);
    expect(find.text('처방 내역 상세보기'), findsNothing);
    expect(find.text('최신순'), findsNothing);
    expect(find.text('약 2개'), findsOneWidget);
    expect(find.text('1회 1정, 하루 1회, 84일'), findsWidgets);
    expect(find.bySemanticsLabel('모노로바정5밀리그램 상세'), findsOneWidget);

    await _tap(tester, find.bySemanticsLabel('모노로바정5밀리그램 빼기'));
    await tester.pumpAndSettle();
    expect(find.text('이 약을 뺄까요?'), findsOneWidget);
    await _tap(
      tester,
      find.descendant(of: find.byType(Dialog), matching: find.text('빼기')),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ImportReviewPage), findsOneWidget);
    expect(find.text('모노로바정5밀리그램'), findsNothing);
    expect(find.text('약 1개'), findsNWidgets(2));
  });

  group('09 서버 저장 (#99)', () {
    /// 마이페이지 「처방 추가」로 불러와 09까지 간다.
    Future<void> importToReview(WidgetTester tester) async {
      await _openIdentityFromMyPage(tester);
      await _fillIdentity(tester);
      await _tap(tester, find.text('인증 요청 보내기'));
      await tester.pumpAndSettle();
      expect(find.byType(ImportReviewPage), findsOneWidget);
    }

    testWidgets('불러오기 원본에 source만 붙여 보내고, 뺀 약은 보내지 않는다', (tester) async {
      final prescriptions = MemoryPrescriptionRepository();
      await _pumpApp(tester, prescriptions: prescriptions);
      await importToReview(tester);

      await _tap(tester, find.bySemanticsLabel('모노로바정5밀리그램 빼기'));
      await tester.pumpAndSettle();
      await _tap(
        tester,
        find.descendant(of: find.byType(Dialog), matching: find.text('빼기')),
      );
      await tester.pumpAndSettle();
      await _tap(tester, find.text('확인하고 다음으로'));
      await tester.pumpAndSettle();

      expect(prescriptions.saveRequests, [
        [
          {
            'dispensedDate': '2026-10-02',
            'pharmacy': '우성약국',
            'prescriber': '화성유일병원',
            'source': 'EASY_AUTH',
            'drugs': [
              // 화면은 「1회 1정」이지만 원본 값 그대로 보낸다.
              {
                'name': '텔미텐션플러스정80/12.5밀리그램',
                'content': '1정',
                'oneDose': '1',
                'dailyDoses': '1',
                'totalDosingDays': '84',
              },
            ],
          },
          {
            'dispensedDate': '2026-08-14',
            'pharmacy': '다산메가약국',
            'source': 'EASY_AUTH',
            'drugs': [
              {'name': '로바르탄정5/80밀리그램', 'oneDose': '0.50', 'content': '1정'},
            ],
          },
        ],
      ]);
      // 저장하면 불러온 값은 버린다.
      expect(find.byType(MyPage), findsOneWidget);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(MyPage)),
      );
      final draft = container.read(prescriptionImportDraftProvider);
      expect(draft.results, isEmpty);
      expect(draft.identity, isEmpty);

      // 홈은 서버에 저장된 목록을 보인다.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('우성약국\n화성유일병원'), findsOneWidget);
      expect(find.text('약 1개'), findsNWidgets(2));
    });

    testWidgets('같은 처방을 다시 불러와 저장해도 쌓이지 않고 id가 바뀐다', (tester) async {
      final prescriptions = MemoryPrescriptionRepository(
        const [],
        () => DateTime(2026, 12, 2),
      );
      await _pumpApp(tester, prescriptions: prescriptions);
      await importToReview(tester);
      await _tap(tester, find.text('확인하고 다음으로'));
      await tester.pumpAndSettle();
      final firstIds = prescriptions.items.map((p) => p.id).toList();
      expect(firstIds, hasLength(2));

      // 「처방 2건을 불러왔어요」 토스트가 버튼을 가리지 않게 사라질 때까지 기다린다.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await importToReview(tester);
      await _tap(tester, find.text('확인하고 다음으로'));
      await tester.pumpAndSettle();

      final secondIds = prescriptions.items.map((p) => p.id).toList();
      expect(secondIds, hasLength(2));
      expect(secondIds.toSet().intersection(firstIds.toSet()), isEmpty);
      // 저장 뒤 목록을 새로 읽어 홈 카드도 새 id를 가리킨다.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(HomePage), findsOneWidget);
      expect(find.text('우성약국\n화성유일병원'), findsOneWidget);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(HomePage)),
      );
      final listed = await container.read(prescriptionsProvider.future);
      expect(listed.map((p) => p.id), secondIds);
    });

    testWidgets('저장에 실패하면 09에 그대로 남고, 다시 누르면 저장된다', (tester) async {
      final prescriptions = MemoryPrescriptionRepository()
        ..saveError = apiError(ApiErrorCode.network, '인터넷 연결을 확인해 주세요');
      await _pumpApp(tester, prescriptions: prescriptions);
      await importToReview(tester);

      await _tap(tester, find.text('확인하고 다음으로'));
      await tester.pumpAndSettle();
      expect(find.byType(ImportReviewPage), findsOneWidget);
      expect(find.text('처방을 저장하지 못했어요.\n인터넷 연결을 확인해 주세요'), findsOneWidget);
      expect(find.text('약 2개'), findsOneWidget);
      expect(prescriptions.items, isEmpty);

      prescriptions.saveError = null;
      await _tap(tester, find.text('확인하고 다음으로'));
      await tester.pumpAndSettle();
      expect(find.byType(MyPage), findsOneWidget);
      expect(prescriptions.items, hasLength(2));
      expect(prescriptions.saveRequests, hasLength(2));
    });

    group('09-E는 간편인증에서 띄우지 않음 (12/10)', () {
      // 같은 날(10월 2일) 처방전 촬영으로 텔미텐션을 이미 등록해 둔 사람.
      MemoryPrescriptionRepository withPhoto() => MemoryPrescriptionRepository([
        Prescription(
          id: 'photo-1',
          source: PrescriptionSource.photo,
          date: DateTime(2026, 10, 2),
          dispensed: true,
          drugs: const [
            // 품목기준코드 없이 이름으로 겹친다(띄어쓰기는 무시).
            PrescribedDrug(name: '텔미텐션플러스정 80/12.5밀리그램'),
          ],
        ),
      ]);

      testWidgets('간편인증은 이미 있는 약이 있어도 묻지 않고 그대로 보낸다 (12/10 지호)', (
        tester,
      ) async {
        final prescriptions = withPhoto();
        await _pumpApp(tester, prescriptions: prescriptions);
        await importToReview(tester);
        await _tap(tester, find.text('확인하고 다음으로'));
        await tester.pumpAndSettle();

        expect(find.text('이미 추가된 약이 있어요'), findsNothing);
        final sent = prescriptions.saveRequests.single;
        expect((sent.first['drugs']! as List).map((d) => (d as Map)['name']), [
          '모노로바정5밀리그램',
          '텔미텐션플러스정80/12.5밀리그램',
        ]);
        expect(find.byType(MyPage), findsOneWidget);
      });
    });
  });

  test('응답의 투약량은 함량 단위를 붙이고 소수는 줄인다', () {
    final drug = _imported[1].drugs.single;
    expect(drug.doseLine, '1회 0.5정');
    expect(_imported[0].drugs.first.doseLine, '1회 1정, 하루 1회, 84일');
    expect(_imported[0].drugs.first.itemSeq, '201300001');
    expect(_imported[1].clinicName, isNull);
  });
}
