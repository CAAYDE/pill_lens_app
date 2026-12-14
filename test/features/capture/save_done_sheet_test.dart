import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pilllens/app/theme/app_theme.dart';
import 'package:pilllens/features/capture/presentation/save_record.dart';

/// 1-1-4 시트를 [names] 약 이름으로 띄우고 시트 높이를 돌려준다.
Future<double> _sheetHeight(WidgetTester tester, List<String> names) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => showSaveDoneSheet(
              context,
              SavedRecordSummary(
                takenAt: DateTime(2026, 12, 5, 7, 27),
                savedNames: names,
                unknownCount: 0,
                unchosenCount: 0,
              ),
            ),
            child: const Text('열기'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('열기'));
  await tester.pumpAndSettle();
  return tester.getSize(find.byType(SaveDoneSheet)).height;
}

void main() {
  testWidgets('약이 적으면 화면 절반 높이이고 홈으로는 맨 아래에 있다', (tester) async {
    final height = await _sheetHeight(tester, ['타이레놀정500밀리그람']);

    expect(height, 844 * SaveDoneSheet.minHeightFactor);
    final button = tester.getBottomLeft(find.text('홈으로'));
    expect(button.dy, greaterThan(844 - 100));
  });

  testWidgets('약이 많으면 안쪽만 스크롤하지 않고 시트가 커진다', (tester) async {
    final height = await _sheetHeight(tester, [
      for (var i = 0; i < 30; i++) '아주긴이름의약품$i정500밀리그람',
    ]);

    expect(height, greaterThan(844 * SaveDoneSheet.minHeightFactor));
    expect(height, lessThanOrEqualTo(844 * SaveDoneSheet.maxHeightFactor));
    expect(find.text('홈으로'), findsOneWidget);
  });
}
