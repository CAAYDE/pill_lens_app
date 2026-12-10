// 1-2-g 처방 지우기 확인(12/11 C′). 처방 상세(1-2-C) 맨 아래 「이 처방 지우기」에서 연다.
//
// 12/10에는 처방 카드 「···」 → 1-2-f 시트 → 1-2-g였다. 12/11 지호가 시안 넷(지금, A, B, C)을
// 비교해 C를 고치고(C′) 바꿨다. 이유는 docs/jh/devlog/2026-12-11-prescription-delete-c.md.
// 지우기만 두고 수정은 없다(12/10 지호, 처방 제목 수정 API도 없음).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/network/api_error.dart';
import '../../../core/widgets/app_confirm_dialog.dart';
import '../../../core/widgets/app_toast.dart';
import '../domain/prescription_models.dart';
import 'prescription_providers.dart';

/// 1-2-g 확인 뒤 처방을 지운다. 지웠으면 [onDeleted](처방 상세 닫기)를 부르고 true.
///
/// 이미 없는 처방(PRESCRIPTION_NOT_FOUND)은 다른 기기에서 지웠거나 간편인증을 다시 불러와
/// id가 바뀐 경우라 지운 것과 같게 보고 목록만 새로 읽는다.
///
/// 목록은 상세를 닫기 전에 새로 읽게 한다. 닫은 뒤에는 이 화면의 ref를 쓸 수 없다.
/// 처방 상세(prescriptionProvider)는 목록을 보지 않아서, 먼저 새로 읽어도 상세가 「찾지 못했어요」로
/// 바뀌지 않는다. 토스트는 닫힌 뒤 보이는 화면에 뜨도록 미리 받아 둔 ScaffoldMessenger로 띄운다.
Future<bool> confirmDeletePrescription(
  BuildContext context,
  WidgetRef ref,
  Prescription prescription, {
  VoidCallback? onDeleted,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final confirmed = await showAppConfirmDialog(
    context,
    title: '이 처방을 지울까요?',
    message: '약 목록이 지워지고 되돌릴 수 없어요.',
    // 맨 아래까지 내려서 누르면 위쪽 날짜와 출처가 화면 밖이라, 무엇을 지우는지 팝업 안에 다시 보인다.
    content: PrescriptionDeleteSummary(prescription: prescription),
    confirmLabel: '지우기',
    destructive: true,
  );
  if (!confirmed || !context.mounted) return false;
  try {
    await ref
        .read(prescriptionRepositoryProvider)
        .deletePrescription(prescription.id);
  } on ApiException catch (error) {
    if (error.code != ApiErrorCode.prescriptionNotFound) {
      if (context.mounted) showAppToast(context, error.message);
      return false;
    }
  }
  if (!context.mounted) return true;
  ref.invalidate(prescriptionsProvider);
  onDeleted?.call();
  showAppToastOn(messenger, '처방을 지웠어요');
  return true;
}

/// 1-2-g 팝업 안의 회색 요약 상자. 「2026년 9월 30일 처방」, 약국과 병원, 「간편인증, 약 3개」.
/// 출처를 첫 줄에 붙이면 좁은 팝업에서 「직접 입 / 력」처럼 단어 중간에서 줄이 바뀌어(12/11 에뮬레이터)
/// 아래 줄 약 수 앞으로 옮겼다.
class PrescriptionDeleteSummary extends StatelessWidget {
  const PrescriptionDeleteSummary({super.key, required this.prescription});

  final Prescription prescription;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final muted = textTheme.bodySmall?.copyWith(color: AppColors.textSecondary);
    final date = prescription.date;
    final source = prescription.source.label;
    final place = prescription.placeLine;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s16,
        vertical: 14,
      ),
      decoration: BoxDecoration(
        color: AppColors.brandSurface,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.s4,
        children: [
          Text(
            date == null ? '조제일 정보 없는 처방' : '${formatKoreanDate(date)} 처방',
            style: textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
          ),
          if (place != null) Text(place, style: muted),
          Text('$source, 약 ${prescription.drugs.length}개', style: muted),
        ],
      ),
    );
  }
}
