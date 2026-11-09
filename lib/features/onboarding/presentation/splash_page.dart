// 화면 00-S 스플래시 (자리만 있음)
import 'package:flutter/material.dart';

import '../../../core/widgets/screen_placeholder.dart';

class SplashPage extends StatelessWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const ScreenPlaceholder(screenId: '00-S', title: '스플래시');
  }
}
