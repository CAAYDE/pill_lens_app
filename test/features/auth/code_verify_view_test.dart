import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pilllens/app/theme/app_theme.dart';
import 'package:pilllens/core/network/api_error.dart';
import 'package:pilllens/features/auth/domain/auth_models.dart';
import 'package:pilllens/features/auth/presentation/widgets/code_verify_view.dart';

import '../../support/fakes.dart';

class _Clock {
  DateTime current = DateTime(2026, 11, 9, 12);

  DateTime call() => current;
}

const _sent = CodeSent(expiresInSeconds: 600);

Future<_Clock> _pump(
  WidgetTester tester, {
  CodeSent? initial = _sent,
  Future<void> Function(String code)? onVerify,
  Future<CodeSent> Function()? onResend,
}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final clock = _Clock();
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: CodeVerifyView(
        headerTitle: '이메일 인증',
        badge: '이메일 확인',
        email: 'haneul@email.com',
        submitLabel: '인증하고 다음으로',
        note: '안내',
        initialCode: initial,
        onVerify: onVerify ?? (_) async {},
        onResend: onResend ?? () async => _sent,
        now: clock.call,
      ),
    ),
  );
  return clock;
}

Future<void> _tick(WidgetTester tester, _Clock clock, Duration by) async {
  clock.current = clock.current.add(by);
  await tester.pump(const Duration(seconds: 1));
}

Future<void> _enterAndSubmit(WidgetTester tester) async {
  await tester.enterText(find.byType(TextField), '481927');
  await tester.pump();
  await tester.tap(find.text('인증하고 다음으로'));
  await tester.pump();
}

void main() {
  testWidgets('6자리를 다 넣어야 버튼이 켜지고 숫자만 들어간다', (tester) async {
    await _pump(tester);
    FilledButton button() =>
        tester.widget<FilledButton>(find.byType(FilledButton));

    await tester.enterText(find.byType(TextField), '12a3');
    await tester.pump();
    expect(button().onPressed, isNull);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('a'), findsNothing);

    await tester.enterText(find.byType(TextField), '123456');
    await tester.pump();
    expect(button().onPressed, isNotNull);
  });

  testWidgets('남은 시간과 다시 받기 대기 시간을 보여 준다', (tester) async {
    final clock = await _pump(tester);
    expect(find.text('남은 시간 10:00'), findsOneWidget);
    expect(find.text('1:00 뒤에 인증번호를 다시 받을 수 있어요'), findsOneWidget);

    await _tick(tester, clock, const Duration(seconds: 18));
    expect(find.text('남은 시간 09:42'), findsOneWidget);
    expect(find.text('0:42 뒤에 인증번호를 다시 받을 수 있어요'), findsOneWidget);

    await _tick(tester, clock, const Duration(seconds: 42));
    expect(find.text('인증번호 다시 받기'), findsOneWidget);
  });

  testWidgets('틀리면 오류를 보여 주고 다시 입력하면 지운다 (03-D-1)', (tester) async {
    await _pump(
      tester,
      onVerify: (_) async => throw apiError(ApiErrorCode.emailCodeMismatch),
    );

    await _enterAndSubmit(tester);
    expect(find.text('인증번호가 맞지 않아요. 다시 확인해 주세요.'), findsOneWidget);
    expect(find.textContaining('5번 틀리면 새로 받아야 해요'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '48192');
    await tester.pump();
    expect(find.text('인증번호가 맞지 않아요. 다시 확인해 주세요.'), findsNothing);
  });

  testWidgets('시간이 지나면 다시 받기만 할 수 있고 받으면 처음으로 돌아간다 (03-D-2)', (tester) async {
    final clock = await _pump(tester);

    await _tick(tester, clock, const Duration(minutes: 10));
    expect(find.text('인증 시간이 지났어요. 새 인증번호를 받아 주세요.'), findsOneWidget);
    expect(find.text('남은 시간 00:00'), findsOneWidget);
    expect(find.text('인증하고 다음으로'), findsNothing);

    await tester.tap(find.text('인증번호 다시 받기'));
    await tester.pump();
    expect(find.text('남은 시간 10:00'), findsOneWidget);
    expect(find.text('인증하고 다음으로'), findsOneWidget);
  });

  testWidgets('5번 틀리면 서버 문구를 보여 주고 다시 받게 한다', (tester) async {
    await _pump(
      tester,
      onVerify: (_) async =>
          throw apiError(ApiErrorCode.emailTooManyAttempts, '너무 많이 틀렸어요'),
    );

    await _enterAndSubmit(tester);
    expect(find.text('너무 많이 틀렸어요'), findsOneWidget);
    expect(find.text('인증하고 다음으로'), findsNothing);
  });

  testWidgets('발송 한도에 걸리면 버튼이 꺼진다 (03-D-3)', (tester) async {
    await _pump(tester, initial: null);

    expect(find.text('오늘은 인증번호를 더 받을 수 없어요.'), findsOneWidget);
    expect(find.text('인증번호는 하루 5번까지 받을 수 있어요'), findsOneWidget);
    final button = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(button.onPressed, isNull);
    expect(find.text('내일 다시 받을 수 있어요'), findsOneWidget);
  });

  testWidgets('다시 받다가 한도에 걸리면 한도 화면으로 바뀐다', (tester) async {
    final clock = await _pump(
      tester,
      onResend: () async => throw apiError(ApiErrorCode.emailSendLimitExceeded),
    );

    await _tick(tester, clock, const Duration(seconds: 60));
    await tester.tap(find.text('인증번호 다시 받기'));
    await tester.pump();

    expect(find.text('오늘은 인증번호를 더 받을 수 없어요.'), findsOneWidget);
  });
}
