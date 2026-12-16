// 화면 05-A 서비스 연동 동의, 06 인증 수단 선택
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'package:go_router/go_router.dart';

import '../../../../app/router.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/policy_text.dart';
import '../../domain/prescription_import.dart';
import 'easy_auth_consent_text.dart';
import 'easy_auth_flow.dart';
import 'easy_auth_layout.dart';

/// 05-A. 필수 동의 두 개를 모두 체크해야 다음으로 간다.
class EasyAuthConsentPage extends ConsumerStatefulWidget {
  const EasyAuthConsentPage({super.key});

  @override
  ConsumerState<EasyAuthConsentPage> createState() =>
      _EasyAuthConsentPageState();
}

class _EasyAuthConsentPageState extends ConsumerState<EasyAuthConsentPage> {
  bool _lookup = false;
  bool _sensitive = false;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: AppColors.textSecondary);
    return EasyAuthLayout(
      headerTitle: '서비스 연동',
      title: '처방 내역으로\n약 후보를 좁혀볼까요?',
      description: '처방 정보를 조회하려면 본인 확인이 필요해요.',
      bottom: [
        AppButton(
          label: '간편인증하고 처방 불러오기',
          onPressed: _lookup && _sensitive
              ? () => context.pushNamed(Routes.easyAuthApp)
              : null,
        ),
        AppButton(
          label: '나중에 하기',
          kind: AppButtonKind.text,
          onPressed: () => leaveEasyAuth(context, ref),
        ),
        Text(
          '연동하지 않아도 알약 촬영과 식별을 이용할 수 있어요.',
          textAlign: TextAlign.center,
          style: muted,
        ),
      ],
      children: [
        const ServiceInfoBox(
          title: '내가 먹는 약! 한눈에',
          message: '본인 확인과 조회 동의 후 처방 정보를 불러와\n알약 식별 후보를 좁히는 데 활용해요.',
        ),
        const SizedBox(height: AppSpacing.s16),
        _ConsentRow(
          checked: _lookup,
          title: '(필수) 처방 정보 조회와 이용 동의',
          detail: '조회 정보: 처방받은 약과 처방 일자\n이용 목적: 알약 식별 후보 좁히기',
          articles: prescriptionLookupConsent,
          onChanged: (value) => setState(() => _lookup = value),
        ),
        const SizedBox(height: AppSpacing.s12),
        _ConsentRow(
          checked: _sensitive,
          title: '(필수) 민감정보 처리 동의',
          detail: '주민등록번호는 저장하지 않아요.\n처방은 지우거나 탈퇴할 때까지 보관해요.',
          articles: sensitiveInfoConsent,
          onChanged: (value) => setState(() => _sensitive = value),
        ),
        const SizedBox(height: AppSpacing.s16),
        Text(
          '인증 수단과 조회 가능 범위는 연결 과정에서 안내돼요. '
          '조회 결과는 제공 범위에 따라 달라요.',
          style: muted,
        ),
      ],
    );
  }
}

class _ConsentRow extends StatelessWidget {
  const _ConsentRow({
    required this.checked,
    required this.title,
    required this.detail,
    required this.articles,
    required this.onChanged,
  });

  final bool checked;
  final String title;
  final String detail;

  /// 화살표를 누르면 여는 동의 전문.
  final List<PolicyArticle> articles;
  final ValueChanged<bool> onChanged;

  Future<void> _openFull(BuildContext context) async {
    final agreed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.bgSurface,
      barrierColor: AppColors.scrim,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (context) => ConsentFullSheet(title: title, articles: articles),
    );
    if (agreed ?? false) onChanged(true);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Material(
      color: AppColors.bgSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: const BorderSide(color: AppColors.lineDefault),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: () => onChanged(!checked),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.s12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Checkbox(
                value: checked,
                onChanged: (value) => onChanged(value ?? false),
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
              ),
              const SizedBox(width: AppSpacing.s8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: AppSpacing.s4,
                  children: [
                    Text(title, style: textTheme.labelMedium),
                    Text(
                      detail,
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Semantics(
                button: true,
                label: '$title 전문 보기',
                child: InkResponse(
                  radius: 22,
                  onTap: () => _openFull(context),
                  child: const SizedBox.square(
                    dimension: 44,
                    child: Icon(
                      Icons.chevron_right,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 05-A 동의 전문. 「동의하기」를 누르면 그 항목을 체크하고 닫는다. 닫기만 하면 그대로 둔다.
class ConsentFullSheet extends StatelessWidget {
  const ConsentFullSheet({
    super.key,
    required this.title,
    required this.articles,
  });

  final String title;
  final List<PolicyArticle> articles;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.85,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.s20,
              AppSpacing.s16,
              AppSpacing.s8,
              AppSpacing.s8,
            ),
            child: Row(
              children: [
                Expanded(child: Text(title, style: textTheme.titleMedium)),
                IconButton(
                  tooltip: '닫기',
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(false),
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.s20,
                AppSpacing.s8,
                AppSpacing.s20,
                AppSpacing.s16,
              ),
              child: PolicyArticleList(articles: articles),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.s20,
              AppSpacing.s8,
              AppSpacing.s20,
              AppSpacing.s20,
            ),
            child: AppButton(
              label: '동의하기',
              onPressed: () => Navigator.of(context).pop(true),
            ),
          ),
        ],
      ),
    );
  }
}

/// 06. 카카오, 토스, 네이버 중 하나를 고르면 06-A 본인 정보 입력으로 간다.
class EasyAuthAppPage extends ConsumerWidget {
  const EasyAuthAppPage({super.key});

  static const _kakaoYellow = Color(0xFFFEE500);
  static const _naverGreen = Color(0xFF03C75A);
  static const _border = Color(0xFFC9CED5);

  void _choose(BuildContext context, WidgetRef ref, EasyAuthApp app) {
    ref.read(prescriptionImportDraftProvider.notifier).chooseApp(app);
    context.pushNamed(Routes.easyAuthIdentity);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    Widget button(EasyAuthApp app, Color color, Color border, Widget icon) =>
        OutlinedButton(
          clipBehavior: Clip.none,
          onPressed: () => _choose(context, ref, app),
          style: OutlinedButton.styleFrom(
            backgroundColor: color,
            foregroundColor: AppColors.textPrimary,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            textStyle: textTheme.labelMedium,
            side: BorderSide(color: border),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Align(alignment: Alignment.centerLeft, child: icon),
              Text('${app.label} 간편인증'),
            ],
          ),
        );

    return EasyAuthLayout(
      headerTitle: '인증 수단 선택',
      title: '처방 정보를 불러오기 위해\n간편인증을 진행해 주세요',
      description:
          '카카오, 토스, 네이버 중 하나를 선택해 주세요.\n'
          '인증 후에는 불러온 처방 내역을 확인하고 홈으로 넘어가요.',
      children: [
        const ServiceInfoBox(
          title: '내가 먹는 약! 한눈에',
          message: '본인 확인 후 연동 동의한 서비스에서\n처방 정보를 불러와 알약 식별 후보를 좁혀요.',
        ),
        const SizedBox(height: AppSpacing.s20),
        button(
          EasyAuthApp.kakao,
          _kakaoYellow,
          _kakaoYellow,
          SvgPicture.asset(
            'assets/icons/kakao_symbol.svg',
            width: 26,
            height: 26,
            excludeFromSemantics: true,
          ),
        ),
        const SizedBox(height: AppSpacing.s12),
        button(
          EasyAuthApp.toss,
          AppColors.bgSurface,
          _border,
          // 토스 공식 심볼(brand.toss.im Toss_Symbol_Primary). 크기만 줄이고 모양, 색은 그대로 쓴다(토스 로고 사용 규정).
          Image.asset(
            'assets/icons/toss_symbol.png',
            width: 26,
            height: 26,
            excludeFromSemantics: true,
          ),
        ),
        const SizedBox(height: AppSpacing.s12),
        button(
          EasyAuthApp.naver,
          AppColors.bgSurface,
          _border,
          Text(
            'N',
            style: textTheme.headlineSmall?.copyWith(color: _naverGreen),
          ),
        ),
      ],
    );
  }
}
