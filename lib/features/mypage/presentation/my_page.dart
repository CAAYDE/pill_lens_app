// 화면 3 마이페이지, 3-2 로그아웃 확인, 3-3 회원 탈퇴 확인
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/network/api_error.dart';
import '../../../core/storage/app_prefs.dart';
import '../../../core/widgets/app_confirm_dialog.dart';
import '../../../core/widgets/app_header.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../dev/ocr_lab/ocr_lab_page.dart';
import '../../auth/domain/auth_models.dart';
import '../../auth/presentation/session_controller.dart';
import '../../prescription/presentation/prescription_providers.dart';

extension LoginMethodLabel on LoginMethod {
  String get label => switch (this) {
    LoginMethod.email => '이메일',
    LoginMethod.kakao => '카카오',
    LoginMethod.naver => '네이버',
  };
}

class MyPage extends ConsumerStatefulWidget {
  const MyPage({super.key});

  @override
  ConsumerState<MyPage> createState() => _MyPageState();
}

class _MyPageState extends ConsumerState<MyPage> {
  bool _busy = false;

  Future<void> _logout() async {
    final confirmed = await showAppConfirmDialog(
      context,
      title: '로그아웃할까요?',
      message: '로그아웃하면 시작 화면으로 돌아가요.\n기록을 보려면 다시 로그인해 주세요.',
      confirmLabel: '로그아웃',
    );
    if (!confirmed || !mounted) return;
    // 로그아웃하면 이 화면이 사라지므로 토스트를 띄울 곳을 미리 받아 둔다.
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    await ref.read(sessionProvider.notifier).logout();
    showAppToastOn(messenger, '로그아웃했어요');
  }

  Future<void> _withdraw() async {
    final confirmed = await showAppConfirmDialog(
      context,
      title: '회원 탈퇴할까요?',
      message:
          '촬영 기록, 처방 내역, 모르는 약 사진이 모두 지워지고 되돌릴 수 없어요. '
          '같은 계정으로 다시 가입하면 새 계정이 만들어져요.',
      confirmLabel: '탈퇴하기',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await ref.read(sessionProvider.notifier).withdraw();
      showAppToastOn(messenger, '탈퇴했어요');
    } on ApiException catch (exception) {
      showAppToastOn(messenger, exception.message);
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final muted = textTheme.bodySmall?.copyWith(color: AppColors.textSecondary);
    final me = ref.watch(meProvider);
    // 목록은 최신순이라 맨 앞이 마지막 처방이다.
    final latest = ref.watch(prescriptionsProvider).value?.firstOrNull?.date;

    return Scaffold(
      backgroundColor: AppColors.bgPage,
      appBar: const AppHeader(title: '마이페이지', bordered: true),
      body: SafeArea(
        child: AbsorbPointer(
          absorbing: _busy,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.s20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                switch (me) {
                  AsyncData(:final value?) => _ProfileCard(me: value),
                  AsyncError() => _ProfileLoadFailed(
                    onRetry: () => ref.invalidate(meProvider),
                  ),
                  _ => const _CardBox(
                    child: SizedBox(
                      height: 72,
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  ),
                },
                const SizedBox(height: AppSpacing.s16),
                _CardBox(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.s16,
                  ),
                  child: Column(
                    children: [
                      _MenuRow(
                        icon: 'assets/icons/user_round_pen.svg',
                        label: '프로필 수정',
                        onTap: () => context.pushNamed(Routes.profileEdit),
                      ),
                      const _MenuDivider(),
                      _MenuRow(
                        icon: 'assets/icons/clipboard_list.svg',
                        label: '처방 내역',
                        trailing: switch (latest) {
                          final date? => '마지막 ${date.month}월 ${date.day}일',
                          null => null,
                        },
                        onTap: () => context.pushNamed(
                          Routes.records,
                          queryParameters: {'tab': 'prescription'},
                        ),
                      ),
                      const _MenuDivider(),
                      _MenuRow(
                        icon: 'assets/icons/plus.svg',
                        label: '처방 추가',
                        onTap: () => context.pushNamed(Routes.prescriptionAdd),
                      ),
                      const _MenuDivider(thickness: 2),
                      _MenuRow(
                        icon: 'assets/icons/log_out.svg',
                        label: '로그아웃',
                        onTap: _logout,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.s16),
                Text('이름은 언제든 바꿀 수 있어요.', style: muted),
                const SizedBox(height: AppSpacing.s8),
                Row(
                  spacing: AppSpacing.s20,
                  children: [
                    _UnderlineLink(
                      label: '약관 및 정책',
                      onTap: () => context.pushNamed(Routes.terms),
                    ),
                    _UnderlineLink(label: '회원 탈퇴', onTap: _withdraw),
                  ],
                ),
                // 개발용 시험 화면. 릴리스 빌드에서는 kDebugMode가 false라 코드째 빠진다.
                if (kDebugMode) ...[
                  const SizedBox(height: AppSpacing.s32),
                  _UnderlineLink(
                    label: '개발: OCR 시험',
                    onTap: () => OcrLabPage.open(context),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CardBox extends StatelessWidget {
  const _CardBox({
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.s20),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.bgSurface,
        border: Border.all(color: AppColors.lineDefault),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: child,
    );
  }
}

/// 프로필 사진은 쓰지 않고 단색 사람 아이콘 하나만 보인다(11/6).
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    final iconSize = size * 34 / 72;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: AppColors.brandSurface,
        shape: BoxShape.circle,
      ),
      child: SvgPicture.asset(
        'assets/icons/user.svg',
        width: iconSize,
        height: iconSize,
        excludeFromSemantics: true,
      ),
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.me});

  final Me me;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final muted = textTheme.bodySmall?.copyWith(color: AppColors.textSecondary);
    return _CardBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            spacing: AppSpacing.s16,
            children: [
              const ProfileAvatar(size: 72),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: AppSpacing.s4,
                  children: [
                    if (me.name.isNotEmpty)
                      Text(me.name, style: textTheme.titleLarge),
                    Text('이름은 프로필 수정에서 바꿀 수 있어요', style: muted),
                  ],
                ),
              ),
            ],
          ),
          if (me.loginMethods.isNotEmpty) ...[
            const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.s20),
              child: Divider(height: 1, color: AppColors.lineDefault),
            ),
            Text('로그인 수단', style: muted),
            const SizedBox(height: 6),
            Text(
              me.loginMethods.map((method) => method.label).join(', '),
              style: textTheme.labelMedium,
            ),
          ],
        ],
      ),
    );
  }
}

class _ProfileLoadFailed extends StatelessWidget {
  const _ProfileLoadFailed({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return _CardBox(
      child: Column(
        children: [
          Text(
            '내 정보를 불러오지 못했어요.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          TextButton(onPressed: onRetry, child: const Text('다시 시도')),
        ],
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.trailing,
  });

  final String icon;
  final String label;
  final VoidCallback onTap;

  /// 화살표 앞의 회색 글자(「마지막 10월 28일」).
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        height: 56,
        child: Row(
          spacing: AppSpacing.s12,
          children: [
            SvgPicture.asset(
              icon,
              width: 20,
              height: 20,
              excludeFromSemantics: true,
            ),
            Expanded(
              child: Text(
                label,
                style: Theme.of(context).textTheme.labelMedium,
              ),
            ),
            if (trailing != null)
              Text(
                trailing!,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: AppColors.textSecondary),
              ),
            SvgPicture.asset(
              'assets/icons/chevron_right_22.svg',
              width: 22,
              height: 22,
              excludeFromSemantics: true,
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuDivider extends StatelessWidget {
  const _MenuDivider({this.thickness = 1});

  final double thickness;

  @override
  Widget build(BuildContext context) => Divider(
    height: thickness,
    thickness: thickness,
    color: AppColors.lineDefault,
  );
}

/// 밑줄 글자 링크. 터치 높이는 44.
class _UnderlineLink extends StatelessWidget {
  const _UnderlineLink({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        height: 44,
        child: Center(
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: AppColors.textSecondary,
              decoration: TextDecoration.underline,
            ),
          ),
        ),
      ),
    );
  }
}
