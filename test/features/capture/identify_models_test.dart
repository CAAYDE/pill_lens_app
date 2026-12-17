import 'package:flutter_test/flutter_test.dart';
import 'package:pilllens/features/capture/data/api_identify_repository.dart';
import 'package:pilllens/features/capture/domain/identify_models.dart';

Map<String, dynamic> _drug(String seq, [String name = '약']) => {
  'itemSeq': seq,
  'itemName': name,
  'printFront': 'AB',
  'printBack': ' ',
  'ingredients': ['아세트아미노펜'],
  'saleStatus': 'NORMAL',
};

Map<String, dynamic> _pill(
  int index,
  String result, [
  List<Map<String, dynamic>?> drugs = const [],
]) => {
  'index': index,
  'box': {'x1': 10, 'y1': 20, 'x2': 110, 'y2': 80},
  'detectionScore': 0.9,
  'result': result,
  'candidates': [
    for (final (i, drug) in drugs.indexed)
      {'itemSeq': '${900 + i}', 'score': 0.5, 'drug': drug},
  ],
  'outsideCandidates': [],
};

void main() {
  test('응답을 번호 순서로 읽고 박스 좌표를 그대로 둔다', () {
    final result = identifyResultFromJson({
      'imageWidth': 2000,
      'imageHeight': 1500,
      'pills': [
        _pill(1, 'RETAKE'),
        _pill(0, 'IDENTIFIED', [_drug('1')]),
      ],
      'unknownItemSeqs': [],
    });

    expect((result.imageWidth, result.imageHeight), (2000, 1500));
    expect(result.pills.map((p) => p.index), [0, 1]);
    final box = result.pills.first.box;
    expect((box.x1, box.y1, box.width, box.height), (10, 20, 100, 60));
    expect(result.pills.first.candidates.single.printLine, '각인 AB');
  });

  test('identifyId를 알약마다 번호와 함께 두고, 없으면 비운다 (#112)', () {
    IdentifyResult parse(Map<String, dynamic> extra) => identifyResultFromJson({
      ...extra,
      'imageWidth': 1,
      'imageHeight': 1,
      'pills': [_pill(0, 'RETAKE'), _pill(1, 'RETAKE')],
    });

    expect(parse({'identifyId': 'id-1'}).pills.last.source, (
      identifyId: 'id-1',
      index: 1,
    ));
    expect(parse({'identifyId': null}).pills.last.source, isNull);
    expect(parse({}).pills.last.source, isNull);
  });

  test('확정은 후보가 있을 때만, 모르는 판정 값은 다시 찍기로', () {
    DetectedPill parse(Map<String, dynamic> json) => identifyResultFromJson({
      'imageWidth': 1,
      'imageHeight': 1,
      'pills': [json],
    }).pills.single;

    expect(
      parse(_pill(0, 'IDENTIFIED', [_drug('1')])).status,
      PillStatus.found,
    );
    // 카탈로그에 없는 후보(drug null)만 있으면 이름을 모르니 모르는 약.
    expect(parse(_pill(0, 'IDENTIFIED', [null])).status, PillStatus.unknown);
    // 확정된 첫 약의 이름을 모르면 뒤 후보를 확정처럼 올리지 않는다.
    expect(
      parse(_pill(0, 'IDENTIFIED', [null, _drug('2')])).status,
      PillStatus.unknown,
    );
    expect(
      parse(_pill(0, 'MULTI_CANDIDATE', [_drug('1'), _drug('2')])).status,
      PillStatus.candidates,
    );
    expect(parse(_pill(0, 'MULTI_CANDIDATE')).status, PillStatus.unknown);
    expect(parse(_pill(0, 'NOT_IN_PRESCRIPTION')).status, PillStatus.unknown);
    final strange = parse(_pill(0, 'SOMETHING_NEW', [_drug('1')]));
    expect(strange.verdict, IdentifyVerdict.retake);
    expect(strange.status, PillStatus.unknown);
  });
}
