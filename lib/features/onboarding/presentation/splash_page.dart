// 화면 00-S 스플래시. 「연구용 프로토타입」 안내는 안전 규칙이라 빼지 않는다.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/app_colors.dart';

class SplashPage extends ConsumerStatefulWidget {
  const SplashPage({super.key});

  @override
  ConsumerState<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends ConsumerState<SplashPage> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    unawaited(_holdThenFinish());
  }

  Future<void> _holdThenFinish() async {
    final duration = ref.read(splashMinDurationProvider);
    // 앱 시작 직후에는 첫 화면이 그려지기까지 오래 걸리므로, 화면에 실제로 나온 뒤부터 잰다.
    if (duration > Duration.zero) {
      await WidgetsBinding.instance.waitUntilFirstFrameRasterized;
    }
    if (!mounted) return;
    _timer = Timer(duration, ref.read(splashFinishedProvider.notifier).finish);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: AppColors.bgSurface,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 아래 안내와 상관없이 로고 묶음이 화면 정가운데에 오도록 겹쳐 둔다.
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset('assets/images/app_logo.png', width: 112),
                const SizedBox(height: AppSpacing.s20),
                Text(
                  '알약렌즈',
                  style: textTheme.displaySmall?.copyWith(
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: AppSpacing.s4),
                Text(
                  '약통 한 칸을 한 번에 찍어요',
                  style: textTheme.bodyMedium?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.s32),
                SizedBox(
                  width: 160,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.full),
                    child: const LinearProgressIndicator(
                      minHeight: 4,
                      color: AppColors.primary,
                      backgroundColor: AppColors.lineDefault,
                    ),
                  ),
                ),
              ],
            ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.s20,
                  0,
                  AppSpacing.s20,
                  AppSpacing.s24,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.s12,
                        vertical: AppSpacing.s4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.brandSurface,
                        border: Border.all(color: AppColors.lineDefault),
                        borderRadius: BorderRadius.circular(AppRadius.full),
                      ),
                      child: Text('연구용 프로토타입', style: textTheme.labelMedium),
                    ),
                    const SizedBox(height: AppSpacing.s8),
                    Text(
                      '식별 결과는 참고용이에요.\n궁금한 점은 약사에게 확인하세요.',
                      textAlign: TextAlign.center,
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
