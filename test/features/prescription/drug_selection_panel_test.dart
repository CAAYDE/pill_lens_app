import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pilllens/app/theme/app_theme.dart';
import 'package:pilllens/core/widgets/app_button.dart';
import 'package:pilllens/features/prescription/presentation/drug_selection_panel.dart';

void main() {
  for (final (width, height, scale, keyboard) in [
    (361.0, 550.0, 1.0, false),
    (288.0, 330.0, 1.5, false),
    (288.0, 275.0, 1.5, false),
    (288.0, 235.0, 1.5, true),
  ]) {
    testWidgets('약품명 결과 영역과 스크롤 $height', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Material(
            child: Center(
              child: SizedBox(
                width: width + 32,
                height: height,
                child: MediaQuery(
                  data: MediaQueryData(
                    textScaler: TextScaler.linear(scale),
                    viewInsets: EdgeInsets.only(bottom: keyboard ? 300 : 0),
                  ),
                  child: DrugSelectionPanel(
                    searching: true,
                    preview: (_) => const Placeholder(),
                    input: const TextField(
                      decoration: InputDecoration(labelText: '약품명 검색'),
                    ),
                    results: ListView.builder(
                      itemCount: 20,
                      itemBuilder: (_, i) => ListTile(
                        selected: i == 1,
                        shape: const RoundedRectangleBorder(side: BorderSide()),
                        title: Text('약품명 긴 검색 결과 테스트 650밀리그램 ($i)'),
                      ),
                    ),
                    footer: AppButton(label: '4번 약 확정', onPressed: () {}),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      expect(
        find.byType(Placeholder),
        keyboard ? findsNothing : findsOneWidget,
      );
      final list = find.byType(ListView);
      final area = tester.getRect(list);
      expect(
        area.top,
        greaterThanOrEqualTo(tester.getBottomLeft(find.byType(TextField)).dy),
      );
      expect(
        area.bottom,
        lessThanOrEqualTo(tester.getTopLeft(find.byType(AppButton)).dy),
      );
      if (height == 550) expect(area.height, greaterThan(190));
      final surface = tester.widget<Material>(
        find.ancestor(of: list, matching: find.byType(Material)).first,
      );
      expect(surface.clipBehavior, Clip.hardEdge);
      await tester.drag(list, const Offset(0, -120));
      await tester.pumpAndSettle();
      expect(tester.getRect(list), area);
      expect(tester.takeException(), isNull);
    });
  }
}
