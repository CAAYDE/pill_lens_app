import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/image/photo_normalizer.dart';
import '../../domain/identify_models.dart';
import '../capture_providers.dart';

/// 찍은 사진 위에 알약 테두리와 번호를 그린다(1-1-1, 1-1-1b, 1-1-1c).
/// 사진은 회전이 픽셀에 적용된 JPEG라 서버의 box를 그대로 비율만 맞춰 그리면 된다(#89).
class PillPhotoView extends StatelessWidget {
  const PillPhotoView({
    super.key,
    required this.photo,
    this.pills = const [],
    this.maxHeight = 360,
  });

  final NormalizedPhoto photo;
  final List<DetectedPill> pills;
  final double maxHeight;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: ColoredBox(
        color: const Color(0xFFC9CED5),
        child: SizedBox(
          height: maxHeight,
          width: double.infinity,
          child: Center(
            child: AspectRatio(
              aspectRatio: photo.width / photo.height,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final scale = constraints.maxWidth / photo.width;
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.memory(
                        photo.bytes,
                        fit: BoxFit.fill,
                        gaplessPlayback: true,
                        semanticLabel: '찍은 사진',
                      ),
                      for (final (i, pill) in pills.indexed)
                        _PillOutline(pill: pill, number: i + 1, scale: scale),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PillOutline extends StatelessWidget {
  const _PillOutline({
    required this.pill,
    required this.number,
    required this.scale,
  });

  final DetectedPill pill;
  final int number;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final box = pill.box;
    return Positioned(
      left: box.x1 * scale,
      top: box.y1 * scale,
      width: math.max(box.width * scale, 4),
      height: math.max(box.height * scale, 4),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.primary, width: 2),
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
            ),
          ),
          Positioned(
            left: -10,
            top: -10,
            child: PillNumberBadge(number: number),
          ),
        ],
      ),
    );
  }
}

/// 인디고 원 안의 알약 번호.
class PillNumberBadge extends StatelessWidget {
  const PillNumberBadge({super.key, required this.number, this.size = 24});

  final int number;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: AppColors.primary,
        shape: BoxShape.circle,
      ),
      child: Text(
        '$number',
        style: TextStyle(
          color: AppColors.onBrand,
          fontSize: size * 0.58,
          fontWeight: FontWeight.w700,
          height: 1,
        ),
      ),
    );
  }
}

/// 사진에서 알약 하나만 잘라 보여 준다(결과 카드, 1-1-2b).
class PillCrop extends ConsumerWidget {
  const PillCrop({
    super.key,
    required this.photo,
    required this.box,
    this.size = 64,
  });

  final NormalizedPhoto photo;
  final PillBox box;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final image = ref.watch(decodedPhotoProvider(photo)).value;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: SizedBox.square(
        dimension: size,
        child: ColoredBox(
          color: AppColors.bgPage,
          child: image == null
              ? null
              : CustomPaint(painter: _CropPainter(image, _paddedSquare())),
        ),
      ),
    );
  }

  /// 테두리를 조금 넓힌 정사각형. 알약이 잘리지 않게 한다.
  Rect _paddedSquare() {
    final side = math.max(box.width, box.height) * 1.2;
    final center = Offset((box.x1 + box.x2) / 2, (box.y1 + box.y2) / 2);
    return Rect.fromCenter(center: center, width: side, height: side);
  }
}

class _CropPainter extends CustomPainter {
  _CropPainter(this.image, this.source);

  final ui.Image image;
  final Rect source;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawImageRect(
      image,
      source,
      Offset.zero & size,
      Paint()..filterQuality = FilterQuality.medium,
    );
  }

  @override
  bool shouldRepaint(_CropPainter old) =>
      old.image != image || old.source != source;
}

/// 카탈로그 약 사진. 없거나 못 읽으면 약 아이콘.
class DrugThumb extends StatelessWidget {
  const DrugThumb({super.key, required this.url, this.size = 48});

  final String? url;
  final double size;

  @override
  Widget build(BuildContext context) {
    const placeholder = Icon(
      Icons.medication_outlined,
      color: AppColors.iconMuted,
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: SizedBox.square(
        dimension: size,
        child: ColoredBox(
          color: AppColors.bgPage,
          child: url == null
              ? placeholder
              : Image.network(
                  url!,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stack) => placeholder,
                ),
        ),
      ),
    );
  }
}
