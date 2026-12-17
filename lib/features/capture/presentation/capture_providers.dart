import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/image/photo_normalizer.dart';
import '../../prescription/presentation/prescription_providers.dart';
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
/// 서버에 저장된 처방 목록의 itemSeq에서 나온다(#99). 카탈로그에 연결 안 된 약은 코드가 없어 빠진다.
/// 앱이 약품명으로 코드를 추측해 채우지 않는다. 틀린 코드를 후보로 보내면 판정이 엉뚱한 약 쪽으로 기운다.
/// 중복은 식별 저장소가 거른다.
final prescriptionCandidatesProvider = FutureProvider<List<String>>(
  (ref) async {
    final prescriptions = await ref.watch(prescriptionsProvider.future);
    return [
      for (final prescription in prescriptions)
        for (final drug in prescription.drugs) ?drug.itemSeq,
    ];
  },
  // 처방 목록이 실패하면 식별을 기다리게 하지 않고 바로 후보 없이 보낸다.
  retry: (retryCount, error) => null,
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

/// 촬영 한 번의 상태. 결과 화면을 떠나 홈으로 가면 지운다(사진은 기기에 남기지 않음).
/// 서버는 식별한 사진을 잠시 보관하고, 기록에 저장하지 않으면 1시간쯤 뒤 지운다(#112).
/// 「기록에 저장」은 확인한 약의 코드와 식별 ID, 알약 번호를 보낸다(#102, #112).
class CaptureSession {
  const CaptureSession({
    this.photo,
    this.result,
    this.takenAt,
    this.retakes = const {},
    this.choices = const {},
  });

  /// 처음 찍은 사진과 결과.
  final NormalizedPhoto? photo;
  final IdentifyResult? result;

  /// 처음 식별 결과를 받은 시각. 복용 기록의 「확인한 시각」(takenAt)으로 보낸다.
  /// 한 알만 다시 찍어도 바뀌지 않는다.
  /// 「저장」을 누른 시각은 쓰지 않는다. 결과 화면에서 후보를 고르다 몇 분 지나도 약을 확인한
  /// 시각은 그대로다. 기록 이름도 이 시각이라(10/28 회의), 찍은 때와 맞아야 사용자가 찾는다.
  final DateTime? takenAt;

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

  /// [takenAt]은 테스트에서만 넣는다. 기본은 지금 시각.
  void start(
    NormalizedPhoto photo,
    IdentifyResult result, {
    DateTime? takenAt,
  }) => state = CaptureSession(
    photo: photo,
    result: result,
    takenAt: takenAt ?? DateTime.now(),
  );

  /// 한 알만 다시 찍은 결과로 바꾼다. 고른 후보는 지운다.
  void replace(int number, NormalizedPhoto photo, DetectedPill pill) =>
      state = CaptureSession(
        photo: state.photo,
        result: state.result,
        takenAt: state.takenAt,
        retakes: {...state.retakes, number: (photo, pill)},
        choices: {...state.choices}..remove(number),
      );

  /// [itemSeq]가 null이면 고른 것을 지우고 후보를 모두 남긴다.
  void choose(int number, String? itemSeq) => state = CaptureSession(
    photo: state.photo,
    result: state.result,
    takenAt: state.takenAt,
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
