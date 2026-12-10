import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pilllens/features/home/presentation/widgets/home_sections.dart';

Future<void> _pumpCover(WidgetTester tester, int count) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Center(
        child: SizedBox.square(
          dimension: 150,
          child: RecordPhotoCover(
            // 사진 주소가 없으면 약 아이콘 칸이 된다(테스트에서 네트워크를 쓰지 않음).
            imageUrls: List.filled(count, null),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('약 1개면 사진 한 장이 표지를 채운다', (tester) async {
    await _pumpCover(tester, 1);
    expect(find.byIcon(Icons.medication_outlined), findsOneWidget);
  });

  testWidgets('약 2개면 좌우 반씩', (tester) async {
    await _pumpCover(tester, 2);
    expect(find.byIcon(Icons.medication_outlined), findsNWidgets(2));
  });

  testWidgets('약 4개면 2x2 사진 네 장', (tester) async {
    await _pumpCover(tester, 4);
    expect(find.byIcon(Icons.medication_outlined), findsNWidgets(4));
    expect(find.textContaining('+'), findsNothing);
  });

  testWidgets('약 6개면 사진 세 장과 +3', (tester) async {
    await _pumpCover(tester, 6);
    expect(find.byIcon(Icons.medication_outlined), findsNWidgets(3));
    expect(find.text('+3'), findsOneWidget);
  });
}
