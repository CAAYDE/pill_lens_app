import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/widgets/app_header.dart';
import '../../../../core/widgets/step_bar.dart';
import 'easy_auth_flow.dart';

/// 간편인증 화면(05-A, 06, 07, 08, 09, 10)의 공통 틀.
/// 가입 직후 흐름이면 맨 위에 단계 표시(3/3)를 둔다.
class EasyAuthLayout extends ConsumerWidget {
  const EasyAuthLayout({
    super.key,
    required this.headerTitle,
    required this.title,
    required this.description,
    required this.children,
    this.badge,
    this.bottom = const [],
    this.stepFilled = 3,
    this.keypad,
  });

  final String headerTitle;
  final String? badge;
  final String title;
  final String description;
  final List<Widget> children;

  /// 화면 아래에 붙는 버튼과 안내.
  final List<Widget> bottom;

  /// 06-A 보안 키패드처럼 화면 아래에 붙는 앱 키패드. 있으면 [bottom] 대신 보인다.
  final Widget? keypad;

  /// 08-a처럼 단계 표시를 덜 채울 때.
  final int stepFilled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final fromOnboarding = ref.watch(
      prescriptionImportDraftProvider.select((draft) => draft.fromOnboarding),
    );
    return Scaffold(
      backgroundColor: AppColors.bgSurface,
      appBar: AppHeader(title: headerTitle),
      // 키패드는 화면 맨 아래에 붙고 본문은 그 위로 줄어든다.
      bottomNavigationBar: keypad,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.only(
                    top: AppSpacing.s12,
                    bottom: AppSpacing.s16,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (fromOnboarding) ...[
                        StepBar(filled: stepFilled, total: 3),
                        const SizedBox(height: AppSpacing.s20),
                      ],
                      if (badge != null) ...[
                        Text(
                          badge!,
                          style: textTheme.labelMedium?.copyWith(
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.s8),
                      ],
                      Text(title, style: textTheme.headlineSmall),
                      const SizedBox(height: AppSpacing.s8),
                      Text(
                        description,
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.s20),
                      ...children,
                    ],
                  ),
                ),
              ),
              if (keypad == null) ...bottom,
              if (keypad == null && bottom.isNotEmpty)
                const SizedBox(height: AppSpacing.s16),
            ],
          ),
        ),
      ),
    );
  }
}

/// 「내가 먹는 약! 한눈에」 안내 상자.
class ServiceInfoBox extends StatelessWidget {
  const ServiceInfoBox({
    super.key,
    required this.title,
    this.message,
    this.children = const [],
  });

  final String title;
  final String? message;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.s16),
      decoration: BoxDecoration(
        color: AppColors.brandSurface,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Row(
            spacing: 10,
            children: [
              SvgPicture.asset(
                'assets/icons/clipboard_list_22.svg',
                width: 22,
                height: 22,
                excludeFromSemantics: true,
              ),
              Expanded(
                child: Text(
                  title,
                  style: textTheme.bodyMedium?.copyWith(
                    color: AppColors.primaryPressed,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          if (message != null)
            Text(
              message!,
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.primaryPressed,
              ),
            ),
          ...children,
        ],
      ),
    );
  }
}

/// 간편인증 흐름을 그만두고 나간다.
/// 가입 직후면 1 홈으로, 05-M 처방 추가에서 왔으면 05-M을 연 화면으로 돌아간다.
void leaveEasyAuth(BuildContext context, WidgetRef ref) {
  final fromOnboarding = ref
      .read(prescriptionImportDraftProvider)
      .fromOnboarding;
  ref.read(prescriptionImportDraftProvider.notifier).clear();
  if (fromOnboarding) {
    context.goNamed(Routes.home);
    return;
  }
  final navigator = Navigator.of(context);
  navigator.popUntil(
    (route) => route.settings.name == Routes.prescriptionAdd || route.isFirst,
  );
  if (navigator.canPop()) navigator.pop();
}

/// 07-D에서 다른 등록 방법으로 갈아탄다. 간편인증 흐름을 접고 [routeName](05-B 처방전 촬영,
/// 05-C 약 직접 입력)으로 간다.
/// 처방 불러오기(05)나 처방 추가(05-M) 화면까지 돌아간 뒤 새 화면을 올려서, 거기서 뒤로 가면
/// 간편인증 화면이 아니라 고르던 화면이 나온다.
void switchEasyAuthTo(BuildContext context, WidgetRef ref, String routeName) {
  final fromOnboarding = ref
      .read(prescriptionImportDraftProvider)
      .fromOnboarding;
  ref.read(prescriptionImportDraftProvider.notifier).clear();
  final router = GoRouter.of(context);
  Navigator.of(context).popUntil(
    (route) =>
        route.settings.name == Routes.prescriptionAdd ||
        route.settings.name == Routes.prescriptionImport ||
        route.isFirst,
  );
  router.pushNamed(routeName, extra: fromOnboarding);
}
