import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pilllens/core/widgets/web_phone_frame.dart';

Future<Size> _childSize(WidgetTester tester, Size window) async {
  tester.view.physicalSize = window;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  Size? seen;
  await tester.pumpWidget(
    MaterialApp(
      home: WebPhoneFrame(
        child: Builder(
          builder: (context) {
            seen = MediaQuery.sizeOf(context);
            return const SizedBox.expand();
          },
        ),
      ),
    ),
  );
  return seen!;
}

void main() {
  testWidgets('넓은 창에서는 아이폰 크기로 그린다', (tester) async {
    expect(
      await _childSize(tester, const Size(1600, 1000)),
      WebPhoneFrame.phoneSize,
    );
  });

  testWidgets('창이 낮으면 높이만 줄이고 폭은 390을 지킨다', (tester) async {
    final size = await _childSize(tester, const Size(1600, 600));
    expect(size.width, 390);
    expect(size.height, 568);
  });

  testWidgets('창이 폰 폭 이하면 틀 없이 꽉 채운다', (tester) async {
    expect(
      await _childSize(tester, const Size(414, 896)),
      const Size(414, 896),
    );
  });
}
