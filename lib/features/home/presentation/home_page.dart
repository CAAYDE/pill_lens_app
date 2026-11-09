// 화면 1 홈 (임시). 로그인 뒤 도착 확인용이고 실제 홈은 처방 구간이 정해진 뒤 만든다.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_toast.dart';
import '../../auth/presentation/session_controller.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    await ref.read(sessionProvider.notifier).logout();
    if (context.mounted) showAppToast(context, '로그아웃했어요');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authenticated =
        ref.watch(sessionProvider) == SessionStatus.authenticated;
    final name = ref.watch(meProvider).value?.name;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.s20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.s16,
            children: [
              Text(
                authenticated ? '${name ?? ''} 로그인됨' : '둘러보는 중',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              if (authenticated)
                AppButton(
                  label: '로그아웃',
                  kind: AppButtonKind.secondary,
                  onPressed: () => _logout(context, ref),
                )
              else
                AppButton(
                  label: '로그인',
                  onPressed: () => context.goNamed(Routes.start),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
