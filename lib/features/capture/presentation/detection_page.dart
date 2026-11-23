// 화면 1-1-1 검출 확인, 1-1-1a 알약 0개
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/image/photo_normalizer.dart';
import '../../../core/widgets/app_button.dart';
import 'capture_providers.dart';
import 'identifying_page.dart';
import 'widgets/capture_layout.dart';
import 'widgets/pill_photo.dart';

class DetectionPage extends ConsumerWidget {
  const DetectionPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(captureSessionProvider);
    final photo = session.photo;
    final result = session.result;
    if (photo == null || result == null) return const NoCaptureResult();

    final count = result.pills.length;
    if (count == 0) return _NoPills(photo: photo);

    return CaptureLayout(
      headerTitle: '검출 확인',
      title: CaptureLayout.highlightTitle(context, '알약 ', '$count개', '를 찾았어요'),
      description: '사진의 번호와 실제 알약 개수가 맞는지 확인해 주세요.',
      bottom: [
        AppButton(
          label: '맞아요, $count개 모두 식별하기',
          onPressed: () => context.pushNamed(Routes.captureResult),
        ),
        AppButton(
          label: '잘못 잡혔어요, 다시 촬영',
          kind: AppButtonKind.secondary,
          onPressed: () => Navigator.maybePop(context),
        ),
      ],
      children: [
        PillPhotoView(photo: photo, pills: result.pills),
        const SizedBox(height: AppSpacing.s16),
        const CaptureNote(
          '번호가 안 붙은 알약이 있거나, 알약이 아닌 게 잡혔다면 다시 찍어 주세요.',
          center: false,
        ),
      ],
    );
  }
}

class _NoPills extends StatelessWidget {
  const _NoPills({required this.photo});

  final NormalizedPhoto photo;

  Future<void> _pickAnother(BuildContext context) async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (file == null || !context.mounted) return;
    context.pushReplacementNamed(
      Routes.identifying,
      extra: IdentifyArgs(path: file.path, deleteAfterRead: false),
    );
  }

  @override
  Widget build(BuildContext context) {
    return CaptureLayout(
      headerTitle: '검출 확인',
      title: CaptureLayout.plainTitle(context, '알약을 찾지 못했어요'),
      description: '약통 한 칸이 화면에 가득 차게 다시 찍어 주세요.',
      bottom: [
        AppButton(label: '다시 찍기', onPressed: () => Navigator.maybePop(context)),
        AppButton(
          label: '앨범에서 다른 사진 고르기',
          kind: AppButtonKind.secondary,
          onPressed: () => _pickAnother(context),
        ),
      ],
      children: [
        Stack(
          children: [
            PillPhotoView(photo: photo),
            Positioned(
              left: AppSpacing.s12,
              top: AppSpacing.s12,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.s8,
                  vertical: AppSpacing.s4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.bgSurface,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  border: Border.all(color: AppColors.lineInteractive),
                ),
                child: Text(
                  '찾은 알약 0개',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.s16),
        const CaptureNote(
          '알약끼리 겹치지 않게 펼쳐 주세요.\n'
          '빛 반사가 없는 밝은 곳에서 찍어 주세요.\n'
          '알약이 아닌 것만 있다면 그대로 0개로 보여요.',
          center: false,
        ),
      ],
    );
  }
}

/// 앱을 다시 띄워 촬영 결과가 사라진 채 이 화면에 왔을 때.
class NoCaptureResult extends StatelessWidget {
  const NoCaptureResult({super.key});

  @override
  Widget build(BuildContext context) {
    return CaptureLayout(
      headerTitle: '식별 결과',
      title: CaptureLayout.plainTitle(context, '촬영 결과가 없어요'),
      description: '저장하지 않은 결과는 앱을 닫으면 사라져요. 다시 찍어 주세요.',
      bottom: [
        AppButton(label: '홈으로', onPressed: () => context.goNamed(Routes.home)),
      ],
      children: const [],
    );
  }
}
