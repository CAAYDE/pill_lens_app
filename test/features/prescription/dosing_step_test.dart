import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pilllens/app/theme/app_theme.dart';
import 'package:pilllens/features/prescription/domain/dosing_input.dart';
import 'package:pilllens/features/prescription/presentation/dosing_step.dart';

void main() {
  test('투약 정보 한 줄 입력, OCR, 생략과 잘못된 값', () {
    expect(parseDosingInput('1정 3회 5일'), (dose: '1정', times: 3, days: 5));
    expect(parseDosingInput('0.5정씩2회5일분'), (dose: '0.5정', times: 2, days: 5));
    expect(parseDosingInput('1정3회14일'), (dose: '1정', times: 3, days: 14));
    expect(parseDosingInput('14일'), (dose: null, times: null, days: 14));
    expect(parseDosingInput('3회'), (dose: null, times: 3, days: null));
    expect(parseDosingInput(''), (dose: null, times: null, days: null));
    expect(parseDosingInput('1정 0회 5일'), isNull);
    expect(parseDosingInput('1정 3회 5일 2회'), isNull);
  });
  for (final (width, height, scale, inset) in [
    (390.0, 548.0, 1.0, 0.0),
    (320.0, 330.0, 1.5, 0.0),
    (320.0, 215.0, 1.5, 260.0),
  ]) {
    testWidgets('투약 정보 입력과 스크롤 $width × $height', (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      var saved = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Material(
            child: Center(
              child: SizedBox(
                width: width,
                height: height,
                child: MediaQuery(
                  data: MediaQueryData(
                    textScaler: TextScaler.linear(scale),
                    viewInsets: EdgeInsets.only(bottom: inset),
                  ),
                  child: StatefulBuilder(
                    builder: (context, update) => DosingStep(
                      preview: const Placeholder(),
                      message: null,
                      controller: controller,
                      onChanged: () => update(() {}),
                      busy: false,
                      error: null,
                      footerLabel: '단계 목록으로',
                      onSave: () => saved = true,
                      onSkip: () {},
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      expect(find.text('예: 1정 3회 5일'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
      expect(find.text('하루 횟수'), findsNothing);
      expect(controller.text, isEmpty);
      await tester.enterText(find.byType(TextField), '1정 2회 4일');
      await tester.pumpAndSettle();
      expect(parseDosingInput(controller.text), (
        dose: '1정',
        times: 2,
        days: 4,
      ));
      final save = find.text('단계 목록으로');
      await tester.ensureVisible(save);
      await tester.pumpAndSettle();
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(saved, isTrue);
      expect(tester.takeException(), isNull);
    });
  }
}
