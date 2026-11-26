import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/image/photo_normalizer.dart';
import '../../prescription/presentation/easy_auth/easy_auth_flow.dart';
import '../data/api_identify_repository.dart';
import '../domain/identify_models.dart';
import '../domain/identify_repository.dart';

final identifyRepositoryProvider = Provider<IdentifyRepository>(
  (ref) => ApiIdentifyRepository(ref.watch(apiClientProvider)),
);

final photoNormalizerProvider = Provider<PhotoNormalizer>(
  (ref) => const PhotoNormalizer(),
);

/// 식별 요청에 같이 보낼 내 처방 약 코드(#89 「candidates는 꼭 보내 주세요」).
///
/// 간편인증으로 실제로 불러온 처방만 쓴다. Fake 처방의 코드를 보내면 실제 사진의 판정이
/// 엉뚱한 후보 안에서 나온다. 처방 저장 API(#86)가 생기면 저장된 처방도 합친다.
final prescriptionCandidatesProvider = Provider<List<String>>(
  (ref) => [
    for (final prescription in ref.watch(sessionPrescriptionsProvider))
      for (final drug in prescription.drugs) ?drug.itemSeq,
  ],
);

/// 결과 화면의 알약 하나. 「이 알만 다시 찍기」를 했으면 [photo]가 새 사진이다.
class CapturedPill {
  const CapturedPill({
    required this.number,
    required this.pill,
    required this.photo,
    this.chosenItemSeq,
  });

  /// 처음 사진 기준 번호(1부터). 다시 찍어도 바뀌지 않는다.
  final int number;
  final DetectedPill pill;
  final NormalizedPhoto photo;

  /// 후보 중 사용자가 약봉투를 보고 고른 약(1-1-2a-1). 고르지 않았으면 null.
  final String? chosenItemSeq;

  PillStatus get status => pill.status;

  CandidateDrug? get chosenDrug => chosenItemSeq == null
      ? null
      : pill.candidates
            .where((drug) => drug.itemSeq == chosenItemSeq)
            .firstOrNull;

  /// 화면에 이름을 보여 줄 약. 모르는 약이거나 후보를 고르지 않았으면 null.
  CandidateDrug? get shownDrug => pill.identifiedDrug ?? chosenDrug;
}

/// 촬영 한 번의 상태. 결과 화면을 떠나 홈으로 가면 지운다(저장 API 전이라 기기에도 남기지 않음).
class CaptureSession {
  const CaptureSession({
    this.photo,
    this.result,
    this.retakes = const {},
    this.choices = const {},
  });

  /// 처음 찍은 사진과 결과.
  final NormalizedPhoto? photo;
  final IdentifyResult? result;

  /// 「이 알만 다시 찍기」로 바뀐 알약(처음 번호 → 새 사진과 결과).
  final Map<int, (NormalizedPhoto, DetectedPill)> retakes;

  /// 후보 중 고른 약(번호 → itemSeq).
  final Map<int, String> choices;

  List<CapturedPill> get pills {
    final photo = this.photo;
    final result = this.result;
    if (photo == null || result == null) return const [];
    return [
      for (final (i, pill) in result.pills.indexed)
        _pill(number: i + 1, photo: photo, pill: pill),
    ];
  }

  CapturedPill? pillAt(int number) =>
      pills.where((pill) => pill.number == number).firstOrNull;

  CapturedPill _pill({
    required int number,
    required NormalizedPhoto photo,
    required DetectedPill pill,
  }) {
    final retake = retakes[number];
    return CapturedPill(
      number: number,
      pill: retake?.$2 ?? pill,
      photo: retake?.$1 ?? photo,
      chosenItemSeq: choices[number],
    );
  }
}

final captureSessionProvider =
    NotifierProvider<CaptureSessionController, CaptureSession>(
      CaptureSessionController.new,
    );

class CaptureSessionController extends Notifier<CaptureSession> {
  @override
  CaptureSession build() => const CaptureSession();

  void start(NormalizedPhoto photo, IdentifyResult result) =>
      state = CaptureSession(photo: photo, result: result);

  /// 한 알만 다시 찍은 결과로 바꾼다. 고른 후보는 지운다.
  void replace(int number, NormalizedPhoto photo, DetectedPill pill) =>
      state = CaptureSession(
        photo: state.photo,
        result: state.result,
        retakes: {...state.retakes, number: (photo, pill)},
        choices: {...state.choices}..remove(number),
      );

  /// [itemSeq]가 null이면 고른 것을 지우고 후보를 모두 남긴다.
  void choose(int number, String? itemSeq) => state = CaptureSession(
    photo: state.photo,
    result: state.result,
    retakes: state.retakes,
    choices: itemSeq == null
        ? ({...state.choices}..remove(number))
        : {...state.choices, number: itemSeq},
  );

  void clear() => state = const CaptureSession();
}

/// 알약 잘라 보기(썸네일)에 쓰는 디코딩된 사진.
final decodedPhotoProvider = FutureProvider.autoDispose
    .family<ui.Image, NormalizedPhoto>((ref, photo) async {
      final image = await decodeImageFromList(photo.bytes);
      ref.onDispose(image.dispose);
      return image;
    });
