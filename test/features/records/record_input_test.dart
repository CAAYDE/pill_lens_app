import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pilllens/core/image/image_bytes.dart';
import 'package:pilllens/core/image/photo_normalizer.dart';
import 'package:pilllens/features/capture/domain/identify_models.dart';
import 'package:pilllens/features/capture/presentation/capture_providers.dart';
import 'package:pilllens/features/records/domain/medication_record.dart';
import 'package:pilllens/features/records/presentation/record_providers.dart';

final _photo = NormalizedPhoto(
  bytes: Uint8List(1),
  width: 100,
  height: 100,
  sourceKind: ImageKind.jpeg,
);

/// [chosen]이 있으면 후보 확인에서 그 약을 고른 알약, 없으면 [itemSeq]로 확정된 알약.
CapturedPill _pill(
  int number, {
  String itemSeq = '1',
  String? chosen,
  IdentifyVerdict? verdict,
  PillSource? source,
}) => CapturedPill(
  number: number,
  photo: _photo,
  chosenItemSeq: chosen,
  pill: DetectedPill(
    index: number - 1,
    box: const PillBox(x1: 0, y1: 0, x2: 10, y2: 10),
    verdict:
        verdict ??
        (chosen == null
            ? IdentifyVerdict.identified
            : IdentifyVerdict.multiCandidate),
    candidates: [
      CandidateDrug(itemSeq: itemSeq, name: '약'),
      if (chosen != null && chosen != itemSeq)
        CandidateDrug(itemSeq: chosen, name: '고른 약'),
    ],
    source: source,
  ),
);

void main() {
  test('확정한 약과 고른 약만 사진 속 알약 번호와 함께 넣는다', () {
    final input = recordInputFrom([
      _pill(1, source: (identifyId: 'a', index: 0)),
      _pill(2, chosen: '22', source: (identifyId: 'a', index: 1)),
      // 고르지 않은 후보와 모르는 약은 넣지 않는다.
      _pill(
        3,
        verdict: IdentifyVerdict.multiCandidate,
        source: (identifyId: 'a', index: 2),
      ),
      _pill(
        4,
        verdict: IdentifyVerdict.retake,
        source: (identifyId: 'a', index: 3),
      ),
    ]);

    expect(input.identifyId, 'a');
    expect(input.drugs, [
      (itemSeq: '1', method: ConfirmMethod.identified, pillIndex: 0),
      (itemSeq: '22', method: ConfirmMethod.selected, pillIndex: 1),
    ]);
  });

  test('식별이 여럿이면 약이 가장 많은 하나만 연결하고, 다른 식별의 알약은 번호를 뺀다', () {
    final input = recordInputFrom([
      _pill(1, itemSeq: '1', source: (identifyId: 'first', index: 0)),
      _pill(2, itemSeq: '2', source: (identifyId: 'second', index: 5)),
      _pill(3, itemSeq: '3', source: (identifyId: 'second', index: 0)),
    ]);

    expect(input.identifyId, 'second');
    expect([for (final d in input.drugs) d.pillIndex], [null, 5, 0]);
    expect([for (final d in input.drugs) d.itemSeq], ['1', '2', '3']);
  });

  test('직접 고른 약이 있는 식별을 확정 약이 많은 식별보다 먼저 연결한다 (#106)', () {
    final input = recordInputFrom([
      _pill(1, itemSeq: '1', source: (identifyId: 'first', index: 0)),
      _pill(2, itemSeq: '2', source: (identifyId: 'first', index: 1)),
      _pill(3, chosen: '22', source: (identifyId: 'second', index: 4)),
    ]);

    expect(input.identifyId, 'second');
    expect([for (final d in input.drugs) d.pillIndex], [null, null, 4]);
  });

  test('약 수가 같으면 앞 알약의 식별을 쓴다', () {
    final input = recordInputFrom([
      _pill(1, source: (identifyId: 'first', index: 0)),
      _pill(2, source: (identifyId: 'retake', index: 0)),
    ]);
    expect(input.identifyId, 'first');
    expect([for (final d in input.drugs) d.pillIndex], [0, null]);
  });

  test('모르는 약만 있던 식별은 고르지 않고, 식별 ID가 없으면 비운다', () {
    final input = recordInputFrom([
      _pill(1),
      _pill(
        2,
        verdict: IdentifyVerdict.retake,
        source: (identifyId: 'a', index: 1),
      ),
    ]);
    expect(input.identifyId, isNull);
    expect(input.drugs.single.pillIndex, isNull);
  });

  test('서버 제한(50개)을 넘으면 연결을 빼고 약만 합쳐 저장은 되게 한다', () {
    final input = recordInputFrom([
      for (var i = 0; i < 50; i++)
        _pill(i + 1, source: (identifyId: 'a', index: i)),
      _pill(51, chosen: '1', source: (identifyId: 'a', index: 50)),
    ]);
    expect(input.identifyId, isNull);
    expect(input.drugs, [
      (itemSeq: '1', method: ConfirmMethod.selected, pillIndex: null),
    ]);
  });
}
