import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pilllens/core/image/image_bytes.dart';
import 'package:pilllens/core/image/photo_normalizer.dart';
import 'package:pilllens/core/network/api_error.dart';
import 'package:pilllens/features/capture/domain/identify_models.dart';
import 'package:pilllens/features/capture/domain/identify_repository.dart';
import 'package:pilllens/features/capture/domain/identify_with_fallback.dart';

final _photo = NormalizedPhoto(
  bytes: Uint8List(1),
  width: 100,
  height: 100,
  sourceKind: ImageKind.jpeg,
);

const _tylenol = CandidateDrug(itemSeq: '202106092', name: '타이레놀정500');
const _other = CandidateDrug(itemSeq: '199102825', name: '무코스타정');

DetectedPill _pill(
  int index,
  IdentifyVerdict verdict, {
  double x = 0,
  List<CandidateDrug> candidates = const [],
  String? identifyId,
}) => DetectedPill(
  index: index,
  box: PillBox(x1: x, y1: 0, x2: x + 50, y2: 30),
  verdict: verdict,
  candidates: candidates,
  source: identifyId == null ? null : (identifyId: identifyId, index: index),
);

IdentifyResult _result(List<DetectedPill> pills) =>
    IdentifyResult(imageWidth: 100, imageHeight: 100, pills: pills);

class _Repo implements IdentifyRepository {
  _Repo(this.responses);

  final List<Object> responses;
  final sent = <List<String>>[];

  @override
  Future<IdentifyResult> identify(
    NormalizedPhoto photo, {
    List<String> candidates = const [],
  }) async {
    sent.add(candidates);
    final next = responses.removeAt(0);
    if (next is ApiException) throw next;
    return next as IdentifyResult;
  }
}

void main() {
  test('처방 안에서 다 찾으면 한 번만 보낸다', () async {
    final repo = _Repo([
      _result([
        _pill(0, IdentifyVerdict.identified, candidates: [_tylenol]),
      ]),
    ]);
    final result = await identifyWithFallback(
      repo,
      _photo,
      candidates: ['202106092'],
    );
    expect(repo.sent, [
      ['202106092'],
    ]);
    expect(result.pills.single.status, PillStatus.found);
  });

  test('처방에 없음, 다시 찍기 알약만 처방 없이 다시 물어 바꾼다', () async {
    final repo = _Repo([
      _result([
        _pill(0, IdentifyVerdict.identified, candidates: [_other]),
        _pill(1, IdentifyVerdict.notInPrescription, x: 60),
        _pill(2, IdentifyVerdict.retake, x: 120),
      ]),
      // 재요청은 번호가 달라도 위치로 맞춘다.
      _result([
        _pill(
          0,
          IdentifyVerdict.multiCandidate,
          x: 120,
          candidates: [_tylenol, _other],
        ),
        _pill(1, IdentifyVerdict.identified, candidates: [_tylenol]),
        _pill(2, IdentifyVerdict.identified, x: 60, candidates: [_tylenol]),
      ]),
    ]);
    final result = await identifyWithFallback(
      repo,
      _photo,
      candidates: ['199102825'],
    );
    expect(repo.sent, [
      ['199102825'],
      <String>[],
    ]);
    expect([for (final pill in result.pills) pill.index], [0, 1, 2]);
    // 처방 안에서 찾은 알약은 첫 결과 그대로.
    expect(result.pills[0].identifiedDrug?.itemSeq, '199102825');
    expect(result.pills[1].identifiedDrug?.itemSeq, '202106092');
    expect(result.pills[2].status, PillStatus.candidates);
  });

  test('학습용 식별 ID와 번호는 판정이 나온 식별 것을 쓴다 (#112)', () async {
    final repo = _Repo([
      _result([
        _pill(
          0,
          IdentifyVerdict.identified,
          candidates: [_other],
          identifyId: 'first',
        ),
        _pill(1, IdentifyVerdict.notInPrescription, x: 60, identifyId: 'first'),
      ]),
      _result([
        _pill(
          0,
          IdentifyVerdict.identified,
          x: 60,
          candidates: [_tylenol],
          identifyId: 'second',
        ),
        _pill(
          1,
          IdentifyVerdict.identified,
          candidates: [_other],
          identifyId: 'second',
        ),
      ]),
    ]);
    final result = await identifyWithFallback(
      repo,
      _photo,
      candidates: ['199102825'],
    );
    expect(result.pills[0].source, (identifyId: 'first', index: 0));
    expect(result.pills[1].index, 1);
    expect(result.pills[1].source, (identifyId: 'second', index: 0));
  });

  test('처방을 안 보냈으면 다시 묻지 않는다', () async {
    final repo = _Repo([
      _result([_pill(0, IdentifyVerdict.retake)]),
    ]);
    final result = await identifyWithFallback(repo, _photo, candidates: []);
    expect(repo.sent, hasLength(1));
    expect(result.pills.single.status, PillStatus.unknown);
  });

  test('재요청이 실패하거나 같은 자리를 못 찾으면 첫 결과를 쓴다', () async {
    final failing = _Repo([
      _result([_pill(0, IdentifyVerdict.notInPrescription)]),
      const ApiException(code: ApiErrorCode.identifyTimeout, message: '오래 걸려요'),
    ]);
    final kept = await identifyWithFallback(failing, _photo, candidates: ['1']);
    expect(kept.pills.single.verdict, IdentifyVerdict.notInPrescription);

    final moved = _Repo([
      _result([_pill(0, IdentifyVerdict.notInPrescription)]),
      _result([
        _pill(0, IdentifyVerdict.identified, x: 300, candidates: [_tylenol]),
      ]),
    ]);
    final result = await identifyWithFallback(moved, _photo, candidates: ['1']);
    expect(result.pills.single.verdict, IdentifyVerdict.notInPrescription);
  });
}
