import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/widgets/web_phone_frame.dart';
import 'providers.dart';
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
      builder: (context, child) => Consumer(
        builder: (context, ref, _) {
          final percent = ref.watch(textPercentProvider);
          final media = MediaQuery.of(context);
          return MediaQuery(
            data: media.copyWith(
              textScaler: percent == 100
                  ? media.textScaler
                  : _AppTextScaler(media.textScaler, percent / 100),
            ),
            child: kIsWeb ? WebPhoneFrame(child: child!) : child!,
          );
        },
      ),
    );
  }
}

/// 기기의 비선형 접근성 배율을 적용한 뒤 앱에서 선택한 만큼 확대한다.
class _AppTextScaler extends TextScaler {
  const _AppTextScaler(this.system, this.factor);
  final TextScaler system;
  final double factor;

  @override
  double scale(double fontSize) => system.scale(fontSize) * factor;

  @override
  double get textScaleFactor => scale(14) / 14;
}
