import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pilllens/features/home/presentation/widgets/home_sections.dart';

import '../../support/record_fakes.dart';

void main() {
  testWidgets('촬영 내역은 사진 대신 캡슐 아이콘과 개수를 표시하고 제목과 일시를 유지한다', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HomeCheckRecordCard(
            record: SampleRecords.dec18.withTitle('아침 약'),
            onTap: () => taps++,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsNothing);
    final icon = tester.widget<SvgPicture>(find.byType(SvgPicture));
    expect(
      (icon.bytesLoader as SvgAssetLoader).assetName,
      'assets/icons/pill.svg',
    );
    expect(find.text('약 3개'), findsOneWidget);
    expect(find.text('아침 약'), findsOneWidget);
    expect(find.text('2026년 12월 18일\n10:59'), findsOneWidget);
    await tester.tap(find.byType(SvgPicture));
    expect(taps, 1);
  });
}
