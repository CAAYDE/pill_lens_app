import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';

/// 입력 오류 문구. 색만으로 구분하지 않도록 경고 아이콘을 함께 보여 준다.
class AppErrorText extends StatelessWidget {
  const AppErrorText(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 3),
          child: Icon(
            Icons.error_outline,
            size: 16,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            message,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}
