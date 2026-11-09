import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import 'app_header.dart';

/// 아직 안 만든 화면 자리. 라우터가 먼저 돌아가도록 임시로 둔다.
class ScreenPlaceholder extends StatelessWidget {
  const ScreenPlaceholder({
    super.key,
    required this.screenId,
    required this.title,
  });

  final String screenId;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgSurface,
      appBar: AppHeader(title: title),
      body: Center(child: Text('화면 $screenId 준비 중')),
    );
  }
}
