// 화면 1-1-1b 식별 중, 1-1-1c 식별 실패
// 식별 API는 검출과 식별을 한 번에 돌려준다(#89). 그래서 Figma와 순서가 다르다:
// 촬영 → 여기(사진 맞추기, 보내기, 식별) → 1-1-1 검출 확인 → 1-1-2 결과(바로 나옴).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/image/photo_normalizer.dart';
import '../../../core/network/api_error.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_toast.dart';
import '../domain/identify_models.dart';
import '../domain/identify_with_fallback.dart';
import '../../prescription/presentation/prescription_providers.dart';
import 'capture_providers.dart';
import 'widgets/capture_layout.dart';
import 'widgets/pill_photo.dart';

class IdentifyArgs {
  const IdentifyArgs({
    required this.path,
    required this.deleteAfterRead,
    this.cropToSquare = false,
    this.retakeNumber,
  });

  final String path;

  /// 카메라로 찍어 앱 캐시에 생긴 파일이면 읽은 뒤 지운다. 앨범 원본은 지우지 않는다.
  final bool deleteAfterRead;

  /// 1-1 촬영 화면에서 찍었으면 네모(가운데 정사각형)만 남긴다. 앨범 사진은 그대로.
  final bool cropToSquare;

  /// 「이 알만 다시 찍기」면 바꿀 알약 번호.
  final int? retakeNumber;
}

enum _Step { preparing, sending, done }

/// 실패 화면에 보일 내용.
class _Failure {
  const _Failure({
    required this.title,
    required this.message,
    this.canRetry = true,
  });

  final String title;
  final String message;

  /// 같은 사진으로 다시 보내 볼 수 있는지. 사진이 문제면 다시 찍어야 한다.
  final bool canRetry;
}

class IdentifyingPage extends ConsumerStatefulWidget {
  const IdentifyingPage({super.key, required this.args});

  final IdentifyArgs args;

  @override
  ConsumerState<IdentifyingPage> createState() => _IdentifyingPageState();
}

class _IdentifyingPageState extends ConsumerState<IdentifyingPage> {
  _Step _step = _Step.preparing;
  NormalizedPhoto? _photo;
  _Failure? _failure;

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    setState(() {
      _failure = null;
      _step = _photo == null ? _Step.preparing : _Step.sending;
    });

    // 처방 목록은 사진 변환과 동시에 받기 시작한다(식별 요청 앞에 기다리는 시간을 줄임).
    final candidates = _candidates();

    var photo = _photo;
    if (photo == null) {
      try {
        photo = await ref
            .read(photoNormalizerProvider)
            .normalize(
              widget.args.path,
              cropToSquare: widget.args.cropToSquare,
            );
      } on PhotoNormalizeException catch (error) {
        _fail(_photoFailure(error.failure));
        return;
      } finally {
        if (widget.args.deleteAfterRead) _deleteQuietly(widget.args.path);
      }
      if (!mounted) return;
      setState(() {
        _photo = photo;
        _step = _Step.sending;
      });
    }

    final codes = await candidates;
    if (!mounted) return;
    final IdentifyResult result;
    try {
      result = await identifyWithFallback(
        ref.read(identifyRepositoryProvider),
        photo,
        candidates: codes,
      );
    } on ApiException catch (error) {
      _fail(_apiFailure(error));
      return;
    }
    if (!mounted) return;
    setState(() => _step = _Step.done);
    _finish(photo, result);
  }

  /// 서버에 저장된 처방의 약 코드. 처방 목록을 못 읽으면 후보 없이 식별한다
  /// (처방이 없는 사람과 같고, 판정 기준은 AI 서버가 그대로 지킨다).
  ///
  /// 처방 목록이 실패했다고 식별까지 막지는 않는다. 후보는 범위를 좁히는 보조 정보일 뿐이다.
  /// 후보가 없어도 확신이 낮으면 서버가 「모르는 약」으로 돌려주므로 안전 규칙 1은 깨지지 않는다.
  Future<List<String>> _candidates() async {
    // 앞서 목록 읽기가 실패해 있으면 이번 촬영에서 한 번 더 읽는다.
    if (ref.read(prescriptionsProvider).hasError) {
      ref.invalidate(prescriptionsProvider);
    }
    try {
      return await ref.read(prescriptionCandidatesProvider.future);
    } catch (_) {
      // 사진 변환이 실패하면 이 결과는 기다리지 않고 버려진다. 어떤 실패든 여기서 끝낸다.
      return const [];
    }
  }

  void _finish(NormalizedPhoto photo, IdentifyResult result) {
    final session = ref.read(captureSessionProvider.notifier);
    final number = widget.args.retakeNumber;
    if (number == null) {
      session.start(photo, result);
      context.pushReplacementNamed(Routes.detection);
      return;
    }
    // 한 알만 다시 찍었는데 여러 알이 잡히면 어느 것인지 알 수 없어 바꾸지 않는다.
    if (result.pills.length != 1) {
      _fail(
        _Failure(
          title: result.pills.isEmpty ? '알약을 찾지 못했어요' : '알약이 여러 개 찍혔어요',
          message: '$number번 알약 하나만 네모 안에 놓고 다시 찍어 주세요.',
          canRetry: false,
        ),
      );
      return;
    }
    session.replace(number, photo, result.pills.single);
    final messenger = ScaffoldMessenger.of(context);
    popUntilRoute(context, Routes.captureResult);
    showAppToastOn(messenger, '$number번 알약을 다시 확인했어요');
  }

  void _fail(_Failure failure) {
    if (mounted) setState(() => _failure = failure);
  }

  static void _deleteQuietly(String path) {
    File(path).delete().ignore();
  }

  static _Failure _photoFailure(PhotoNormalizeFailure failure) =>
      switch (failure) {
        PhotoNormalizeFailure.unreadable ||
        PhotoNormalizeFailure.unsupported => const _Failure(
          title: '이 사진은 읽을 수 없어요',
          message: '다시 찍거나 앨범에서 다른 사진을 골라 주세요.',
          canRetry: false,
        ),
        PhotoNormalizeFailure.tooLarge ||
        PhotoNormalizeFailure.encodeFailed => const _Failure(
          title: '사진을 준비하지 못했어요',
          message: '다시 찍어 주세요.',
          canRetry: false,
        ),
      };

  static _Failure _apiFailure(ApiException error) => switch (error.code) {
    ApiErrorCode.identifyImageInvalid ||
    ApiErrorCode.fileTooLarge ||
    ApiErrorCode.commonInvalidInput => _Failure(
      title: '이 사진으로는 확인할 수 없어요',
      message: error.message,
      canRetry: false,
    ),
    ApiErrorCode.network => const _Failure(
      title: '식별을 마치지 못했어요',
      message: '연결이 불안정하거나 서버가 응답하지 않아요.',
    ),
    _ => _Failure(title: '식별을 마치지 못했어요', message: error.message),
  };

  @override
  Widget build(BuildContext context) {
    final failure = _failure;
    final photo = _photo;
    if (failure != null) return _failed(context, failure, photo);
    return CaptureLayout(
      headerTitle: '식별 중',
      title: CaptureLayout.plainTitle(context, '알약을 확인하고 있어요'),
      description: '화면을 닫지 말고 잠시만 기다려 주세요.',
      bottom: [
        AppButton(
          label: '취소',
          kind: AppButtonKind.secondary,
          onPressed: () => Navigator.maybePop(context),
        ),
      ],
      children: [
        if (photo != null)
          PillPhotoView(photo: photo)
        else
          const SizedBox(
            height: 360,
            child: Center(child: CircularProgressIndicator()),
          ),
        const SizedBox(height: AppSpacing.s16),
        _StepCard(step: _step),
      ],
    );
  }

  Widget _failed(
    BuildContext context,
    _Failure failure,
    NormalizedPhoto? photo,
  ) {
    return CaptureLayout(
      headerTitle: '식별 결과',
      title: CaptureLayout.plainTitle(context, failure.title),
      description: '아직 식별 결과가 없어요.',
      bottom: [
        if (failure.canRetry)
          AppButton(label: '다시 시도', onPressed: _run)
        else
          AppButton(
            label: '다시 찍기',
            onPressed: () => Navigator.maybePop(context),
          ),
        if (failure.canRetry)
          AppButton(
            label: '처음부터 다시 찍기',
            kind: AppButtonKind.secondary,
            onPressed: () => Navigator.maybePop(context),
          ),
      ],
      children: [
        if (photo != null) ...[
          PillPhotoView(photo: photo),
          const SizedBox(height: AppSpacing.s16),
        ],
        _FailureBox(message: failure.message),
      ],
    );
  }
}

class _StepCard extends StatelessWidget {
  const _StepCard({required this.step});

  final _Step step;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.s16),
      decoration: BoxDecoration(
        color: AppColors.bgSurface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.lineDefault),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.s8,
        children: [
          _StepRow(label: '사진 준비하기', state: _stateOf(_Step.preparing)),
          _StepRow(label: '사진 보내고 알약 찾기', state: _stateOf(_Step.sending)),
          const SizedBox(height: AppSpacing.s4),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.full),
            child: const LinearProgressIndicator(
              minHeight: 8,
              color: AppColors.primary,
              backgroundColor: AppColors.lineDefault,
            ),
          ),
        ],
      ),
    );
  }

  _RowState _stateOf(_Step row) {
    if (step.index > row.index) return _RowState.done;
    if (step == row) return _RowState.active;
    return _RowState.waiting;
  }
}

enum _RowState { waiting, active, done }

class _StepRow extends StatelessWidget {
  const _StepRow({required this.label, required this.state});

  final String label;
  final _RowState state;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      spacing: AppSpacing.s8,
      children: [
        Icon(
          switch (state) {
            _RowState.done => Icons.check_circle,
            _RowState.active => Icons.radio_button_checked,
            _RowState.waiting => Icons.radio_button_unchecked,
          },
          size: 20,
          color: state == _RowState.waiting
              ? AppColors.iconMuted
              : AppColors.primary,
        ),
        Expanded(
          child: Text(
            label,
            style: state == _RowState.active
                ? textTheme.labelMedium
                : textTheme.bodySmall?.copyWith(color: AppColors.textSecondary),
          ),
        ),
      ],
    );
  }
}

class _FailureBox extends StatelessWidget {
  const _FailureBox({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.s16),
      decoration: BoxDecoration(
        color: AppColors.bgSurface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.lineDefault),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.s12,
        children: [
          const Icon(Icons.error_outline, color: AppColors.textPrimary),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.s4,
              children: [
                Text(message, style: textTheme.labelMedium),
                Text(
                  '결과가 나오기 전이라 어떤 약도 확인되지 않은 상태예요.',
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
