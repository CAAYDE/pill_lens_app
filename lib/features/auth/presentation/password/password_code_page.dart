// 화면 02-F-1 인증번호 입력 (자리만 있음)
import 'package:flutter/material.dart';

import '../../../../core/widgets/screen_placeholder.dart';

class PasswordCodePage extends StatelessWidget {
  const PasswordCodePage({super.key});

  @override
  Widget build(BuildContext context) {
    return const ScreenPlaceholder(screenId: '02-F-1', title: '인증번호 입력');
  }
}
