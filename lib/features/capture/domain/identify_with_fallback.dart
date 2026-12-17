// 처방 밖 약도 찾게 하는 재요청(12/9 지호).
// 처방은 후보를 좁히는 도우미일 뿐이다. 찍은 약은 내가 등록한 약이 아니어도 결과로 나와야 한다.
// 처방을 넣어 보내면 AI가 처방 안에서만 판정해서, 처방에 없는 약은 「처방에 없음」이나
// 「다시 찍기」로 막힌다(12/9 개발 서버에서 확인: 같은 사진이 처방 없이는 찾았어요, 후보 확인).
// 그래서 그런 알약이 있으면 처방 없이 한 번 더 보내 그 알약 자리만 바꾼다. 판정은 계속 AI가 한다.
import '../../../core/image/photo_normalizer.dart';
import '../../../core/network/api_error.dart';
import 'identify_models.dart';
import 'identify_repository.dart';

/// 같은 알약으로 보는 겹침 기준(IoU). 같은 사진이라 검출이 거의 같게 나온다.
const _sameBoxIou = 0.5;

/// [candidates]로 먼저 식별하고, 처방 때문에 막힌 알약만 처방 없이 다시 식별한다.
/// 처방 안에서 다 찾으면 요청은 한 번이다. 재요청이 실패하면 첫 결과를 그대로 쓴다.
Future<IdentifyResult> identifyWithFallback(
  IdentifyRepository repository,
  NormalizedPhoto photo, {
  required List<String> candidates,
}) async {
  final first = await repository.identify(photo, candidates: candidates);
  if (candidates.isEmpty || !first.pills.any(_blockedByPrescription)) {
    return first;
  }
  final IdentifyResult second;
  try {
    second = await repository.identify(photo);
  } on ApiException {
    return first;
  }
  return IdentifyResult(
    imageWidth: first.imageWidth,
    imageHeight: first.imageHeight,
    pills: [
      for (final pill in first.pills)
        _blockedByPrescription(pill) ? _retried(pill, second.pills) : pill,
    ],
  );
}

/// 재요청 결과에서 같은 자리 알약의 판정으로 바꾼다. 번호와 박스는 첫 결과를 그대로 둔다
/// (검출 확인 화면 번호가 바뀌지 않게). 학습용 [DetectedPill.source]는 판정이 나온 재요청 것을 쓴다. 같은 자리를 못 찾으면 첫 결과를 둔다.
DetectedPill _retried(DetectedPill pill, List<DetectedPill> retried) {
  final same = _sameBox(pill.box, retried);
  if (same == null) return pill;
  return DetectedPill(
    index: pill.index,
    box: pill.box,
    verdict: same.verdict,
    candidates: same.candidates,
    source: same.source,
  );
}

/// 처방을 넣었을 때만 나오는 막힘. 「다시 찍기」에는 알약을 못 잘라 낸 경우도 섞여 있는데
/// 앱은 이유 값을 받지 않아 구분하지 못한다. 그 경우는 재요청에서도 다시 찍기로 나온다.
bool _blockedByPrescription(DetectedPill pill) =>
    pill.verdict == IdentifyVerdict.notInPrescription ||
    pill.verdict == IdentifyVerdict.retake;

/// 재요청 결과에서 같은 자리의 알약. 번호는 믿지 않고 위치로 맞춘다.
DetectedPill? _sameBox(PillBox box, List<DetectedPill> pills) {
  DetectedPill? best;
  var bestIou = _sameBoxIou;
  for (final pill in pills) {
    final iou = _iou(box, pill.box);
    if (iou >= bestIou) {
      best = pill;
      bestIou = iou;
    }
  }
  return best;
}

double _iou(PillBox a, PillBox b) {
  final w = (a.x2 < b.x2 ? a.x2 : b.x2) - (a.x1 > b.x1 ? a.x1 : b.x1);
  final h = (a.y2 < b.y2 ? a.y2 : b.y2) - (a.y1 > b.y1 ? a.y1 : b.y1);
  if (w <= 0 || h <= 0) return 0;
  final inter = w * h;
  return inter / (a.width * a.height + b.width * b.height - inter);
}
