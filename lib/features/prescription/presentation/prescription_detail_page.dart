// 화면 1-2-C / 2-1-C 처방 상세 (1건). 맨 아래 「이 처방 지우기」 → 1-2-g(12/11 C′)
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/main_tabs.dart';
import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/widgets/app_bottom_nav.dart';
import '../../../core/widgets/app_header.dart';
import '../domain/prescription_models.dart';
import 'easy_auth/easy_auth_flow.dart';
import 'prescription_actions.dart';
import 'prescription_list_view.dart';
import 'prescription_providers.dart';

class PrescriptionDetailPage extends ConsumerWidget {
  const PrescriptionDetailPage({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prescription = ref.watch(prescriptionProvider(id));
    // 09에서 확인 중인(아직 저장 전) 처방은 서버에 없어서 지우기를 두지 않는다.
    final isDraft = ref.watch(
      prescriptionImportDraftProvider.select(
        (draft) => draft.results.any((item) => item.id == id),
      ),
    );
    return Scaffold(
      backgroundColor: AppColors.bgPage,
      extendBody: true,
      appBar: const AppHeader(title: '처방 상세', bordered: true),
      bottomNavigationBar: AppBottomNav(
        current: AppTab.history,
        // 상세 화면에서 확인 기록 탭을 누르면 처방 내역 목록으로 간다.
        onTap: (tab) => tab == AppTab.history
            ? context.goNamed(
                Routes.records,
                queryParameters: {'tab': 'prescription'},
              )
            : openAppTab(context, tab, current: AppTab.history),
      ),
      body: switch (prescription) {
        AsyncData(:final value?) => _Body(
          prescription: value,
          onDelete: isDraft
              ? null
              : () => confirmDeletePrescription(
                  context,
                  ref,
                  value,
                  // 목록, 홈, 09-D(홈 위에 올림) 어디서 왔든 닫으면 들어온 화면으로 돌아간다.
                  onDeleted: () => context.pop(),
                ),
        ),
        AsyncData() => const _Message('처방을 찾지 못했어요.'),
        AsyncError() => _Message(
          '처방을 불러오지 못했어요.',
          onRetry: () => ref.invalidate(prescriptionProvider(id)),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.prescription, required this.onDelete});

  final Prescription prescription;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final muted = textTheme.bodySmall?.copyWith(color: AppColors.textSecondary);
    final place = prescription.placeLine;
    final dateLabel = prescription.hasPrescribedDate ? '처방일' : '등록일';
    final drugs = prescription.drugs;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.s20,
        AppSpacing.s16,
        AppSpacing.s20,
        AppSpacing.s24 + AppBottomNav.occupiedHeight(context),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.s12,
        children: [
          _WhiteCard(
            padding: const EdgeInsets.all(AppSpacing.s16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.s8,
              children: [
                Row(
                  spacing: AppSpacing.s8,
                  children: [
                    Text(
                      formatDotDate(prescription.date),
                      style: textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    PrescriptionSourceBadge(
                      source: prescription.source,
                      outlined: true,
                    ),
                  ],
                ),
                if (place != null) Text(place, style: textTheme.bodySmall),
                Text(
                  '${prescription.date == null ? '조제일 정보 없음' : '$dateLabel ${formatDotDate(prescription.date)}'}, '
                  '약 ${drugs.length}개',
                  style: muted,
                ),
              ],
            ),
          ),
          Text('처방 약 ${drugs.length}개', style: textTheme.labelMedium),
          _WhiteCard(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.s16,
              vertical: AppSpacing.s4,
            ),
            child: Column(
              children: [
                for (final (index, drug) in drugs.indexed) ...[
                  if (index > 0)
                    const Divider(height: 1, color: AppColors.lineDefault),
                  DrugRow(
                    drug: drug,
                    verticalPadding: 12,
                    onTap: () => context.pushNamed(
                      Routes.drugDetail,
                      pathParameters: {
                        'id': prescription.id,
                        'index': '$index',
                      },
                    ),
                  ),
                ],
              ],
            ),
          ),
          Text('처방전 촬영이나 직접 입력으로 등록한 처방은 약국과 병원 정보가 없을 수 있어요.', style: muted),
          if (onDelete case final onDelete?) _DeleteRow(onTap: onDelete),
        ],
      ),
    );
  }
}

/// 맨 아래 「이 처방 지우기」. 테두리 없는 빨간 글자 줄(12/11 C′).
/// 테두리 두른 전체 폭 버튼은 약품 상세(1-2-A)의 주황 DUR 버튼과 모양이 거의 같아서 피했다.
/// 빨강은 09 「빼기」와 같은 AppColors.error. 누르는 높이 48.
class _DeleteRow extends StatelessWidget {
  const _DeleteRow({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      excludeSemantics: true,
      label: '이 처방 지우기',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: SizedBox(
          height: 48,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: AppSpacing.s8,
            children: [
              const Icon(Icons.delete_outline, color: AppColors.error),
              Text(
                '이 처방 지우기',
                style: textTheme.labelMedium?.copyWith(color: AppColors.error),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WhiteCard extends StatelessWidget {
  const _WhiteCard({required this.child, required this.padding});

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

class _Message extends StatelessWidget {
  const _Message(this.text, {this.onRetry});

  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(text, style: Theme.of(context).textTheme.bodySmall),
          if (onRetry != null)
            TextButton(onPressed: onRetry, child: const Text('다시 시도')),
        ],
      ),
    );
  }
}
