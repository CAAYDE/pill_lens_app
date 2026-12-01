import 'package:flutter/foundation.dart';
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
    expect(find.text('흑백으로 바꾸기'), findsNothing);
    expect(find.text('그림자 보정 (적응형 이진화)'), findsNothing);
    expect(find.text('가로·세로 사진을 원본 컬러로 읽어요.'), findsOneWidget);
  }, variant: TargetPlatformVariant({TargetPlatform.iOS}));

  testWidgets('Android 시험 화면은 보정 설정 없이 사진을 선택할 수 있다', (tester) async {
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light(), home: const OcrLabPage()),
    );

    expect(find.text('앨범에서 고르기'), findsOneWidget);
    expect(find.text('찍기'), findsOneWidget);
    expect(find.text('설정'), findsNothing);
    expect(tester.takeException(), isNull);
  }, variant: TargetPlatformVariant({TargetPlatform.android}));
}
