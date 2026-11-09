import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';

/// 온보딩 맨 위의 단계 표시.
class StepBar extends StatelessWidget {
  const StepBar({super.key, required this.filled, required this.total});

  final int filled;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: AppSpacing.s4,
      children: [
        for (var step = 0; step < total; step++)
          Expanded(
            child: Container(
              height: 4,
              decoration: BoxDecoration(
                color: step < filled
                    ? AppColors.primary
                    : AppColors.lineDefault,
                borderRadius: BorderRadius.circular(AppRadius.full),
              ),
            ),
          ),
      ],
    );
  }
}
