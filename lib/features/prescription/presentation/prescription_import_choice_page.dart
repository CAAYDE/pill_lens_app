// 화면 05 처방 내역 불러오기 (분기, 가입 직후), 05-M 처방 추가 (마이페이지, 홈, 확인 기록에서)
// 간편인증(05-A)과 직접 입력(05-C)으로 갈라 보낸다. 처방전 촬영(05-B)은 아직 「준비 중이에요」.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_header.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/step_bar.dart';
import 'easy_auth/easy_auth_flow.dart';

enum PrescriptionImportMethod {
  easyAuth('간편인증으로 불러오기', '‘내가 먹는 약! 한눈에’ 처방 내역을 가져와요'),
  photo('처방전 사진 찍기', '처방전이나 약봉투를 찍으면 약 목록을 읽어요'),
  search('약 이름 직접 입력', '약품명으로 검색해서 추가해요'),
  none('아무것도 없어요', '처방 등록 없이 다음 단계로 가요');

  const PrescriptionImportMethod(this.title, this.description);

  final String title;
  final String description;
}

class PrescriptionImportChoicePage extends ConsumerStatefulWidget {
  const PrescriptionImportChoicePage({super.key, this.adding = false});

  /// true면 05-M 처방 추가. 단계 표시와 「아무것도 없어요」가 없고, 골라도 이 화면에 머문다.
  final bool adding;

  @override
  ConsumerState<PrescriptionImportChoicePage> createState() =>
      _PrescriptionImportChoicePageState();
}

class _PrescriptionImportChoicePageState
    extends ConsumerState<PrescriptionImportChoicePage> {
  PrescriptionImportMethod _selected = PrescriptionImportMethod.easyAuth;

  bool get _adding => widget.adding;

  List<PrescriptionImportMethod> get _methods => _adding
      ? PrescriptionImportMethod.values
            .where((method) => method != PrescriptionImportMethod.none)
            .toList()
      : PrescriptionImportMethod.values;

  void _next() {
    switch (_selected) {
      case PrescriptionImportMethod.easyAuth:
        ref
            .read(prescriptionImportDraftProvider.notifier)
            .begin(fromOnboarding: !_adding);
        context.pushNamed(Routes.easyAuthConsent);
      case PrescriptionImportMethod.none:
        context.goNamed(Routes.home);
      case PrescriptionImportMethod.search:
        context.pushNamed(Routes.drugSearch, extra: !_adding);
      // TODO(05-B): 처방전 촬영(OCR, 앱 온디바이스) 화면이 생기면 연결한다.
      case PrescriptionImportMethod.photo:
        showAppToast(context, '준비 중이에요');
        if (!_adding) context.goNamed(Routes.home);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final muted = textTheme.bodySmall?.copyWith(color: AppColors.textSecondary);

    return Scaffold(
      backgroundColor: AppColors.bgSurface,
      appBar: AppHeader(title: _adding ? '처방 추가' : '처방 내역 불러오기'),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: AppSpacing.s12),
                      if (!_adding) ...[
                        const StepBar(filled: 3, total: 3),
                        const SizedBox(height: AppSpacing.s20),
                      ],
                      Text(
                        _adding ? '처방을 어떻게\n추가할까요?' : '처방 내역은\n어떻게 불러올까요?',
                        style: textTheme.headlineSmall,
                      ),
                      const SizedBox(height: AppSpacing.s8),
                      Text(
                        _adding
                            ? '병원에서 받은 처방 약을 등록해요.\n약국에서 산 약은 알약 촬영으로 확인해요.'
                            : '편한 방법을 하나 골라 주세요.\n어떤 방법이든 처방 약 확인으로 이어져요.',
                        style: muted,
                      ),
                      const SizedBox(height: AppSpacing.s20),
                      RadioGroup<PrescriptionImportMethod>(
                        groupValue: _selected,
                        onChanged: (method) {
                          if (method != null) {
                            setState(() => _selected = method);
                          }
                        },
                        child: Column(
                          spacing: 10,
                          children: [
                            for (final method in _methods)
                              _MethodCard(
                                method: method,
                                selected: method == _selected,
                                onTap: () => setState(() => _selected = method),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.s16),
                    ],
                  ),
                ),
              ),
              AppButton(label: '다음', onPressed: _next),
              const SizedBox(height: AppSpacing.s12),
              Text(
                _adding ? '이미 등록된 약은 한 번만 남겨요.' : '처방은 나중에 마이페이지에서도 추가할 수 있어요.',
                textAlign: TextAlign.center,
                style: muted,
              ),
              const SizedBox(height: AppSpacing.s16),
            ],
          ),
        ),
      ),
    );
  }
}

/// 고른 카드는 테두리 굵기와 바탕, 라디오 표시가 함께 바뀐다(색만으로 구분하지 않음).
class _MethodCard extends StatelessWidget {
  const _MethodCard({
    required this.method,
    required this.selected,
    required this.onTap,
  });

  final PrescriptionImportMethod method;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final radius = BorderRadius.circular(AppRadius.md);
    return Material(
      color: selected ? AppColors.brandSurface : AppColors.bgSurface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: selected
            ? const BorderSide(color: AppColors.primary, width: 2)
            : const BorderSide(color: AppColors.lineDefault),
      ),
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.s16),
          child: Row(
            spacing: AppSpacing.s12,
            children: [
              ExcludeSemantics(
                child: IgnorePointer(
                  child: SizedBox.square(
                    dimension: 22,
                    child: Radio<PrescriptionImportMethod>(
                      value: method,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: Semantics(
                  inMutuallyExclusiveGroup: true,
                  checked: selected,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: AppSpacing.s4,
                    children: [
                      Text(method.title, style: textTheme.labelMedium),
                      Text(
                        method.description,
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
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
