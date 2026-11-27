import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pilllens/app/theme/app_theme.dart';
import 'package:pilllens/dev/ocr_lab/ocr_lab_page.dart';

void main() {
  testWidgets('앱 테마에서 시험 화면이 레이아웃 오류 없이 그려진다', (tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light(), home: const OcrLabPage()),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('흑백으로 바꾸기'), findsOneWidget);
    expect(find.text('그림자 보정 (적응형 이진화)'), findsOneWidget);
  });
}
