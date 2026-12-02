import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pilllens/app/theme/app_colors.dart';
import 'package:pilllens/core/widgets/number_keypad.dart';

class _Log {
  final digits = <int>[];
  int backspace = 0;
  int clear = 0;
  int close = 0;
}

Future<_Log> _pump(
  WidgetTester tester, {
  bool shuffle = false,
  bool decoyPress = false,
  Random? random,
  Key? key,
  _Log? log,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final result = log ?? _Log();
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        bottomNavigationBar: NumberKeypad(
          key: key,
          shuffle: shuffle,
          decoyPress: decoyPress,
          random: random,
          onDigit: result.digits.add,
          onBackspace: () => result.backspace++,
          onClear: () => result.clear++,
          onClose: () => result.close++,
        ),
      ),
    ),
  );
  return result;
}

/// 화면에 보이는 숫자 칸 순서(위 줄 왼쪽부터). 마지막은 맨 아래 줄 가운데.
List<int> _layout(WidgetTester tester) {
  final positions = {
    for (var digit = 0; digit < 10; digit++)
      digit: tester.getCenter(find.byKey(NumberKeypad.digitKey(digit))),
  };
  return positions.keys.toList()..sort((a, b) {
    final pa = positions[a]!;
    final pb = positions[b]!;
    final dy = pa.dy.compareTo(pb.dy);
    return dy != 0 ? dy : pa.dx.compareTo(pb.dx);
  });
}

Color? _background(WidgetTester tester, Key key) {
  final box = tester.widget<DecoratedBox>(find.byKey(key));
  return (box.decoration as BoxDecoration).color;
}

List<int> _pressedDigits(WidgetTester tester) => [
  for (var digit = 0; digit < 10; digit++)
    if (_background(tester, NumberKeypad.digitKey(digit)) ==
        AppColors.primaryTint)
      digit,
];

void main() {
  testWidgets('섞지 않으면 전화 키패드 순서이고 누른 숫자를 그대로 넘긴다', (tester) async {
    final log = await _pump(tester);
    expect(_layout(tester), NumberKeypad.phoneOrder);

    for (final digit in [9, 0, 0, 1, 0, 1]) {
      await tester.tap(find.byKey(NumberKeypad.digitKey(digit)));
    }
    await tester.tap(find.byKey(NumberKeypad.backspaceKey));
    await tester.tap(find.byKey(NumberKeypad.clearKey));
    await tester.tap(find.text('닫기'));
    expect(log.digits, [9, 0, 0, 1, 0, 1]);
    expect(log.backspace, 1);
    expect(log.clear, 1);
    expect(log.close, 1);
  });

  testWidgets('지우기와 전체 지우기는 맨 아래 줄 양 끝에 고정된다', (tester) async {
    await _pump(tester, shuffle: true, random: Random(7));
    final clear = tester.getCenter(find.byKey(NumberKeypad.clearKey));
    final backspace = tester.getCenter(find.byKey(NumberKeypad.backspaceKey));
    final bottomDigit = _layout(tester).last;
    final bottomCenter = tester.getCenter(
      find.byKey(NumberKeypad.digitKey(bottomDigit)),
    );
    expect(clear.dy, bottomCenter.dy);
    expect(backspace.dy, bottomCenter.dy);
    expect(clear.dx, lessThan(bottomCenter.dx));
    expect(backspace.dx, greaterThan(bottomCenter.dx));
  });

  testWidgets('섞으면 0~9가 한 번씩 있고, 누르는 동안은 바뀌지 않고, 새로 열 때만 바뀐다', (tester) async {
    final random = Random(1125);
    final log = _Log();
    await _pump(
      tester,
      shuffle: true,
      random: random,
      key: const ValueKey(1),
      log: log,
    );
    final first = _layout(tester);
    expect(first.toSet(), {0, 1, 2, 3, 4, 5, 6, 7, 8, 9});
    expect(first, isNot(NumberKeypad.phoneOrder));

    for (var i = 0; i < 7; i++) {
      await tester.tap(find.byKey(NumberKeypad.digitKey(i)));
      await tester.pump();
      expect(_layout(tester), first);
    }
    expect(log.digits, [0, 1, 2, 3, 4, 5, 6]);

    // 부모가 같은 키로 다시 그리면 그대로.
    await _pump(
      tester,
      shuffle: true,
      random: random,
      key: const ValueKey(1),
      log: log,
    );
    expect(_layout(tester), first);

    // 새 키로 다시 열면 다시 섞인다.
    await _pump(
      tester,
      shuffle: true,
      random: random,
      key: const ValueKey(2),
      log: log,
    );
    final second = _layout(tester);
    expect(second.toSet(), {0, 1, 2, 3, 4, 5, 6, 7, 8, 9});
    expect(second, isNot(first));
  });

  testWidgets('가짜 눌림: 누르는 동안 다른 숫자 키 하나도 배경색만 바뀌고 입력은 하나만', (tester) async {
    final log = await _pump(
      tester,
      shuffle: true,
      decoyPress: true,
      random: Random(3),
    );
    expect(_pressedDigits(tester), isEmpty);

    final decoys = <int>{};
    for (var round = 0; round < 12; round++) {
      final digit = round % 10;
      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(NumberKeypad.digitKey(digit))),
      );
      await tester.pump();
      final pressed = _pressedDigits(tester);
      expect(pressed, hasLength(2));
      expect(pressed, contains(digit));
      decoys.add(pressed.firstWhere((d) => d != digit));

      // 테두리는 눌린 키와 안 눌린 키가 같다.
      final border =
          (tester
                      .widget<DecoratedBox>(
                        find.byKey(NumberKeypad.digitKey(digit)),
                      )
                      .decoration
                  as BoxDecoration)
              .border;
      expect(border, Border.all(color: AppColors.lineDefault));

      await gesture.up();
      await tester.pump();
      expect(_pressedDigits(tester), isEmpty);
    }
    // 입력은 누른 키만, 가짜 키는 누를 때마다 새로 고른다.
    expect(log.digits, [for (var r = 0; r < 12; r++) r % 10]);
    expect(decoys.length, greaterThan(1));
  });

  testWidgets('가짜 눌림이 꺼져 있으면 누른 키만 바뀐다', (tester) async {
    await _pump(tester);
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(NumberKeypad.digitKey(5))),
    );
    await tester.pump();
    expect(_pressedDigits(tester), [5]);
    await gesture.up();
  });

  testWidgets('화면 낭독기는 키를 숫자와 이름으로 읽는다', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, shuffle: true, random: Random(9));
    for (var digit = 0; digit < 10; digit++) {
      expect(
        find.bySemanticsLabel(RegExp('^$digit\$')),
        findsOneWidget,
        reason: '$digit',
      );
    }
    expect(find.bySemanticsLabel('지우기'), findsOneWidget);
    expect(find.bySemanticsLabel('전체 지우기'), findsOneWidget);
    semantics.dispose();
  });
}
