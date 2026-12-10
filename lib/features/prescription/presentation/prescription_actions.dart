// 1-2-f 처방 더 보기 시트, 1-2-g 처방 지우기 확인(12/10). 처방 내역 카드의 「···」에서 연다.
// 지우기만 두고 수정은 없다(12/10 지호). 촬영 기록의 2-2-d와 같은 확인 팝업을 쓴다.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/network/api_error.dart';
import '../../../core/widgets/app_confirm_dialog.dart';
import '../../../core/widgets/app_toast.dart';
import '../domain/prescription_models.dart';
import 'prescription_providers.dart';

enum _PrescriptionMenuAction { delete }

/// 1-2-f 시트를 열고, 「처방 지우기」를 고르면 1-2-g 확인 뒤 지운다. 지웠으면 true.
Future<bool> openPrescriptionMenu(
  BuildContext context,
  WidgetRef ref,
  Prescription prescription,
) async {
  final action = await showModalBottomSheet<_PrescriptionMenuAction>(
    context: context,
    backgroundColor: AppColors.bgSurface,
    barrierColor: AppColors.scrim,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
    ),
    builder: (context) => _PrescriptionMenuSheet(prescription: prescription),
  );
  if (action != _PrescriptionMenuAction.delete || !context.mounted) {
    return false;
  }
  return confirmDeletePrescription(context, ref, prescription.id);
}

/// 1-2-g 확인 뒤 처방을 지운다. 지웠으면 true.
///
/// 이미 없는 처방(PRESCRIPTION_NOT_FOUND)은 다른 기기에서 지웠거나 간편인증을 다시 불러와
/// id가 바뀐 경우라 지운 것과 같게 보고 목록만 새로 읽는다.
Future<bool> confirmDeletePrescription(
  BuildContext context,
  WidgetRef ref,
  String prescriptionId,
) async {
  final confirmed = await showAppConfirmDialog(
    context,
    title: '이 처방을 지울까요?',
    message: '처방에 담긴 약 목록이 지워지고 되돌릴 수 없어요.',
    confirmLabel: '지우기',
    destructive: true,
  );
  if (!confirmed || !context.mounted) return false;
  try {
    await ref
        .read(prescriptionRepositoryProvider)
        .deletePrescription(prescriptionId);
  } on ApiException catch (error) {
    if (error.code != ApiErrorCode.prescriptionNotFound) {
      if (context.mounted) showAppToast(context, error.message);
      return false;
    }
  }
  ref.invalidate(prescriptionsProvider);
  if (context.mounted) showAppToast(context, '처방을 지웠어요');
  return true;
}

/// 「디카본500정」, 「펜잘500정 외 1개」. 약국, 병원이 있으면 앞에 붙인다.
String _summary(Prescription prescription) {
  final drugs = prescription.drugs;
  final names = drugs.isEmpty
      ? '약 없음'
      : drugs.length == 1
      ? drugs.first.name
      : '${drugs.first.name} 외 ${drugs.length - 1}개';
  final place = prescription.placeLine;
  return place == null ? names : '$place, $names';
}

class _PrescriptionMenuSheet extends StatelessWidget {
  const _PrescriptionMenuSheet({required this.prescription});

  final Prescription prescription;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.s24,
          AppSpacing.s12,
          AppSpacing.s24,
          AppSpacing.s16,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.lineDefault,
                  borderRadius: BorderRadius.circular(AppRadius.full),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.s20),
            Semantics(
              header: true,
              child: Text(
                '${formatKoreanDate(prescription.date)} 처방',
                style: textTheme.titleMedium,
              ),
            ),
            const SizedBox(height: AppSpacing.s4),
            // 같은 날 처방이 여럿이면 제목만으로는 어느 처방인지 몰라서 약 이름을 붙인다(12/10 에뮬레이터 확인).
            Text(
              _summary(prescription),
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: AppSpacing.s8),
            InkWell(
              onTap: () =>
                  Navigator.of(context).pop(_PrescriptionMenuAction.delete),
              child: SizedBox(
                height: 52,
                child: Row(
                  spacing: AppSpacing.s12,
                  children: [
                    const Icon(
                      Icons.delete_outline,
                      color: AppColors.iconMuted,
                    ),
                    Text('처방 지우기', style: textTheme.bodyLarge),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
