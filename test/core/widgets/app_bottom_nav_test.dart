import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pilllens/app/theme/app_colors.dart';
import 'package:pilllens/core/widgets/app_bottom_nav.dart';

Future<void> _pump(WidgetTester tester, double scale) async {
  tester.view.physicalSize = const Size(360, 740);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        bottomNavigationBar: AppBottomNav(current: AppTab.home, onTap: (_) {}),
      ),
    ),
  );
}

void main() {
  testWidgets('탭이 바뀌면 선택 캡슐의 앞쪽이 먼저 움직인다', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          bottomNavigationBar: AppBottomNav(
            current: AppTab.history,
            previousTab: AppTab.home,
            onTap: (_) {},
          ),
        ),
      ),
    );

    final pill = find.byWidgetPredicate(
      (widget) =>
          widget is DecoratedBox &&
          widget.decoration is BoxDecoration &&
          (widget.decoration as BoxDecoration).color == AppColors.primaryTint,
    );
    final initial = tester.getRect(pill);
    await tester.pump(const Duration(milliseconds: 50));
    final moving = tester.getRect(pill);
    expect(moving.left, greaterThan(initial.left));
    expect(moving.width, greaterThan(initial.width));
    await tester.pumpAndSettle();
    final settled = tester.getRect(pill);
    expect(settled.width, closeTo(initial.width, 0.1));
    expect(
      settled.center.dx,
      closeTo(tester.getCenter(find.text('확인 기록')).dx, 0.1),
    );
  });

  for (final (scale, barHeight) in const [
    (1.0, 68.0),
    (1.3, 74.0),
    (2.0, 74.0),
  ]) {
    testWidgets('시스템 글자 $scale배에서도 탭 바가 넘치지 않는다 (11/27)', (tester) async {
      await _pump(tester, scale);
      expect(tester.takeException(), isNull);
      final context = tester.element(find.byType(AppBottomNav));
      expect(AppBottomNav.barHeight(context), barHeight);
      // 탭 이름은 1.3배까지만 커진다.
      final label = tester.widget<Text>(find.text('촬영'));
      expect(
        label.textScaler!.scale(14),
        closeTo(14 * (scale > 1.3 ? 1.3 : scale), 0.01),
      );
    });
  }
}
