import 'package:flutter/material.dart';

/// 사진과 결과 목록이 입력란과 하단 버튼을 제외한 공간을 나눠 쓴다.
class DrugSelectionPanel extends StatelessWidget {
  const DrugSelectionPanel({
    super.key,
    required this.preview,
    required this.input,
    required this.results,
    required this.footer,
    required this.searching,
  });

  final Widget Function(bool showControls) preview;
  final Widget input;
  final Widget results;
  final Widget footer;
  final bool searching;

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    return LayoutBuilder(
      builder: (context, bounds) {
        final minHeight = keyboard ? 280.0 : 320.0;
        final content = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!keyboard) ...[
              Expanded(
                flex: searching ? 46 : 66,
                child: LayoutBuilder(
                  builder: (_, area) => preview(area.maxHeight >= 144),
                ),
              ),
              const SizedBox(height: 8),
            ],
            input,
            const SizedBox(height: 8),
            Expanded(
              flex: searching ? 54 : 34,
              // ListTile의 테두리와 선택 배경도 목록 안에서만 그린다.
              child: Material(
                type: MaterialType.transparency,
                clipBehavior: Clip.hardEdge,
                child: results,
              ),
            ),
            const SizedBox(height: 8),
            footer,
            const SizedBox(height: 12),
          ],
        );
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: bounds.maxHeight < minHeight
              ? SingleChildScrollView(
                  child: SizedBox(height: minHeight, child: content),
                )
              : content,
        );
      },
    );
  }
}
