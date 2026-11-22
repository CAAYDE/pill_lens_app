import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/widgets/web_phone_frame.dart';
import 'router.dart';
import 'theme/app_theme.dart';

class PillLensApp extends ConsumerWidget {
  const PillLensApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: '알약렌즈',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      routerConfig: ref.watch(routerProvider),
      // 웹에서는 아이폰 크기 틀 안에 보인다(개발용 확인).
      builder: (context, child) =>
          kIsWeb ? WebPhoneFrame(child: child!) : child!,
    );
  }
}
