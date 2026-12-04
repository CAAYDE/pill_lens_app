// 화면 2-2-c 촬영 기록 상세(1건)
// 상세 API가 없어 목록(#103)에서 찾는다. 확인한 약만 있고 모르는 약 카드는 없다(서버에 저장하지 않음).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/main_tabs.dart';
import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/widgets/app_bottom_nav.dart';
import '../../../core/widgets/app_header.dart';
import '../../capture/domain/identify_models.dart';
import '../../capture/presentation/result_page.dart';
import '../../capture/presentation/widgets/pill_photo.dart';
import '../domain/medication_record.dart';
import 'photo_records_view.dart';
import 'record_actions.dart';
import 'record_providers.dart';

class RecordDetailPage extends ConsumerWidget {
  const RecordDetailPage({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final record = ref.watch(medicationRecordProvider(id));
    return Scaffold(
      backgroundColor: AppColors.bgPage,
      extendBody: true,
      appBar: const AppHeader(title: '촬영 기록 상세', bordered: true),
      bottomNavigationBar: AppBottomNav(
        current: AppTab.history,
        // 상세 화면에서 확인 기록 탭을 누르면 촬영 기록 목록으로 간다.
        onTap: (tab) => tab == AppTab.history
            ? context.goNamed(Routes.records)
            : openAppTab(context, tab, current: AppTab.history),
      ),
      body: switch (record) {
        AsyncData(:final value?) => _Body(record: value),
        AsyncData() => const _Message('기록을 찾지 못했어요.'),
        AsyncError() => _Message(
          '기록을 불러오지 못했어요.',
          onRetry: () => ref.invalidate(medicationRecordsProvider),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _Body extends StatefulWidget {
  const _Body({required this.record});

  final MedicationRecord record;

  @override
  State<_Body> createState() => _BodyState();
}

class _BodyState extends State<_Body> {
  bool _editing = false;

  @override
  Widget build(BuildContext context) {
    final record = widget.record;
    final textTheme = Theme.of(context).textTheme;
    final muted = textTheme.bodySmall?.copyWith(color: AppColors.textSecondary);
    final identified = record.drugs
        .where((d) => d.method == ConfirmMethod.identified)
        .length;
    final selected = record.drugs.length - identified;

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
          if (_editing)
            RecordTitleEditor(
              record: record,
              onDone: () => setState(() => _editing = false),
              onDeleted: () => context.pop(),
            )
          else
            Row(
              children: [
                Flexible(
                  child: Semantics(
                    header: true,
                    child: Text(
                      recordTitle(record),
                      style: textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: '이름 바꾸기와 지우기',
                  onPressed: () => setState(() => _editing = true),
                  icon: const Icon(
                    Icons.edit_outlined,
                    size: 20,
                    color: AppColors.iconMuted,
                  ),
                ),
              ],
            ),
          Container(
            padding: const EdgeInsets.all(AppSpacing.s16),
            decoration: BoxDecoration(
              color: AppColors.bgSurface,
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(color: AppColors.lineDefault),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.s4,
              children: [
                Text(
                  '확인한 약 ${record.drugs.length}개를 저장했어요.',
                  style: textTheme.titleMedium,
                ),
                // 안전 규칙 5: 기록에 없는 알약이 있을 수 있다는 것을 숨기지 않는다.
                Text('모르는 약과 후보를 고르지 않은 약은 기록에 남지 않아요.', style: muted),
              ],
            ),
          ),
          Wrap(
            spacing: AppSpacing.s8,
            runSpacing: AppSpacing.s8,
            children: [
              if (identified > 0)
                StatusTag(status: PillStatus.found, text: '찾았어요 $identified'),
              if (selected > 0)
                StatusTag(
                  status: PillStatus.candidates,
                  text: '직접 고름 $selected',
                ),
            ],
          ),
          for (final (index, drug) in record.drugs.indexed)
            _DrugCard(number: index + 1, item: drug),
          Text(
            '카드를 누르면 약 정보를 볼 수 있어요.',
            textAlign: TextAlign.center,
            style: muted,
          ),
        ],
      ),
    );
  }
}

class _DrugCard extends StatelessWidget {
  const _DrugCard({required this.number, required this.item});

  final int number;
  final MedicationRecordDrug item;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final drug = item.drug;
    final subtitle = recordDrugSubtitle(item);
    final radius = BorderRadius.circular(AppRadius.lg);
    final content = Padding(
      padding: const EdgeInsets.all(AppSpacing.s12),
      child: Row(
        spacing: AppSpacing.s12,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              DrugThumb(url: drug?.imageUrl, size: 60),
              Positioned(
                left: -6,
                top: -6,
                child: PillNumberBadge(number: number),
              ),
            ],
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  drug?.name ?? '이름 없는 약',
                  style: AppTextStyles.pillName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if (subtitle != null)
                  Text(
                    subtitle,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              StatusTag(
                status: item.method == ConfirmMethod.identified
                    ? PillStatus.found
                    : PillStatus.candidates,
                text: confirmMethodLabel(item.method),
              ),
              if (drug != null) ...[
                const SizedBox(height: AppSpacing.s4),
                const Icon(Icons.chevron_right, color: AppColors.iconMuted),
              ],
            ],
          ),
        ],
      ),
    );
    return Semantics(
      label: '$number번 약, ${confirmMethodLabel(item.method)}',
      child: Material(
        color: AppColors.bgSurface,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: const BorderSide(color: AppColors.lineDefault),
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: drug == null
              ? null
              : () => context.pushNamed(
                  Routes.drugInfo,
                  pathParameters: {'itemSeq': item.itemSeq},
                ),
          child: content,
        ),
      ),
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
