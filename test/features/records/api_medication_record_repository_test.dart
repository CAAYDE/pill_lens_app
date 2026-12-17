import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pilllens/core/network/api_client.dart';
import 'package:pilllens/core/network/api_error.dart';
import 'package:pilllens/features/records/data/api_medication_record_repository.dart';
import 'package:pilllens/features/records/domain/medication_record.dart';

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.respond);

  final ResponseBody Function(RequestOptions options) respond;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return respond(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _reply(int status, Map<String, Object?> body) =>
    ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

ResponseBody _ok(Object? data) =>
    _reply(200, {'success': true, 'data': data, 'error': null});

(ApiMedicationRecordRepository, _FakeAdapter) _repository(
  ResponseBody Function(RequestOptions options) respond,
) {
  final dio = createDio('http://test');
  final adapter = _FakeAdapter(respond);
  dio.httpClientAdapter = adapter;
  return (ApiMedicationRecordRepository(ApiClient(dio)), adapter);
}

void main() {
  test('저장은 POST /api/medication-records에 확인 시각과 약을 보내고 id를 읽는다', () async {
    final (repository, adapter) = _repository((_) => _ok({'id': 15}));

    final id = await repository.saveRecord(
      takenAt: DateTime(2026, 12, 3, 10, 59, 7, 123),
      input: const (
        identifyId: null,
        drugs: [
          (
            itemSeq: '202106092',
            method: ConfirmMethod.identified,
            pillIndex: null,
          ),
          (
            itemSeq: '200003092',
            method: ConfirmMethod.selected,
            pillIndex: null,
          ),
        ],
      ),
    );

    expect(id, '15');
    final request = adapter.requests.single;
    expect(request.method, 'POST');
    expect(request.path, '/api/medication-records');
    // 기간, 복용 방법은 보내지 않아 서버가 처방에서 채운다(#101 전).
    expect(request.data, {
      'takenAt': '2026-12-03T10:59:07',
      'drugs': [
        {'itemSeq': '202106092', 'method': 'IDENTIFIED'},
        {'itemSeq': '200003092', 'method': 'SELECTED'},
      ],
    });
  });

  test('식별 ID가 있으면 알약 번호와 같이 보내고, 번호를 모르는 약은 번호만 뺀다 (#112)', () async {
    final (repository, adapter) = _repository((_) => _ok({'id': 16}));

    await repository.saveRecord(
      takenAt: DateTime(2026, 12, 17, 9),
      input: const (
        identifyId: 'id-1',
        drugs: [
          (itemSeq: '1', method: ConfirmMethod.identified, pillIndex: 0),
          (itemSeq: '2', method: ConfirmMethod.selected, pillIndex: null),
        ],
      ),
    );

    expect(adapter.requests.single.data, {
      'takenAt': '2026-12-17T09:00:00',
      'drugs': [
        {'itemSeq': '1', 'method': 'IDENTIFIED', 'pillIndex': 0},
        {'itemSeq': '2', 'method': 'SELECTED'},
      ],
      'identifyId': 'id-1',
    });
  });

  test('목록은 기록과 약 정보를 읽고, 카탈로그에서 빠진 약은 drug 없이 둔다', () async {
    final (repository, adapter) = _repository(
      (_) => _ok([
        {
          'id': 15,
          'takenAt': '2026-12-03T10:59:00',
          'registeredAt': '2026-12-03T11:00:12',
          'drugs': [
            {
              'itemSeq': '202106092',
              'method': 'IDENTIFIED',
              'startDate': '2026-12-03',
              'endDate': '2026-12-09',
              'oneDose': '1',
              'dailyDoses': '3',
              'drug': {
                'itemSeq': '202106092',
                'itemName': '타이레놀정500밀리그람(아세트아미노펜)',
                'entpName': '한국존슨앤드존슨판매(유)',
                'formLabel': '정제',
              },
            },
            {
              'itemSeq': '199999999',
              'method': 'SOMETHING_NEW',
              'startDate': '2026-12-03',
              'endDate': null,
              'oneDose': null,
              'dailyDoses': null,
              'drug': null,
            },
          ],
        },
      ]),
    );

    final records = await repository.fetchRecords();

    expect(adapter.requests.single.method, 'GET');
    expect(adapter.requests.single.path, '/api/medication-records');
    final record = records.single;
    expect(record.id, '15');
    expect(record.takenAt, DateTime(2026, 12, 3, 10, 59));
    // title이 없으면(#105 전 응답, 저장 직후) null이라 화면이 확인 시각을 보인다.
    expect(record.title, isNull);
    final [first, second] = record.drugs;
    expect(first.method, ConfirmMethod.identified);
    expect(first.startDate, DateTime(2026, 12, 3));
    expect(first.endDate, DateTime(2026, 12, 9));
    expect(first.oneDose, '1');
    expect(first.drug?.name, '타이레놀정500밀리그람(아세트아미노펜)');
    expect(first.drug?.formLabel, '정제');
    // 모르는 method는 사용자가 확인한 약으로 보고, 끝나는 날이 없으면 계속 먹는 것.
    expect(second.method, ConfirmMethod.selected);
    expect(second.endDate, isNull);
    expect(second.drug, isNull);
  });

  test('실패는 서버 코드와 문구를 그대로 던진다', () async {
    final (repository, _) = _repository(
      (_) => _reply(400, {
        'success': false,
        'data': null,
        'error': {
          'code': 'COMMON_INVALID_INPUT',
          'message': '카탈로그에 없는 약이에요: 1',
        },
      }),
    );
    await expectLater(
      repository.saveRecord(
        takenAt: DateTime(2026, 12, 3),
        input: const (
          identifyId: null,
          drugs: [
            (itemSeq: '1', method: ConfirmMethod.identified, pillIndex: null),
          ],
        ),
      ),
      throwsA(
        isA<ApiException>()
            .having((e) => e.code, 'code', ApiErrorCode.commonInvalidInput)
            .having((e) => e.message, 'message', '카탈로그에 없는 약이에요: 1'),
      ),
    );
  });

  test('목록의 title을 읽고, 공백뿐이면 제목 없음으로 본다 (#105)', () async {
    Map<String, Object?> record(int id, Object? title) => {
      'id': id,
      'takenAt': '2026-12-03T10:59:00',
      'title': title,
      'drugs': <Object?>[],
    };
    final (repository, _) = _repository(
      (_) => _ok([record(1, '아침 약'), record(2, '  '), record(3, null)]),
    );

    final records = await repository.fetchRecords();

    expect([for (final r in records) r.title], ['아침 약', null, null]);
  });

  group('상세의 확인 결과 (#108, #111)', () {
    Map<String, Object?> detail() => {
      'id': 15,
      'takenAt': '2026-12-05T15:25:00',
      'drugs': [
        {
          'itemSeq': '1',
          'combinationWarnings': [
            {
              'itemSeq': '200301285',
              'itemName': '스포라녹스캡슐(이트라코나졸)',
              'source': 'PRESCRIPTION',
              'sourceId': 12,
              'startDate': '2026-12-01',
              'endDate': '2026-12-07',
            },
            // 카탈로그에서 빠진 약, 앱이 모르는 출처도 버리지 않는다.
            {'itemSeq': '9', 'itemName': null, 'source': 'SOMETHING_NEW'},
          ],
          'duplicateWarnings': [
            {'itemSeq': '3', 'itemName': '게보린정', 'source': 'SAME_RECORD'},
          ],
        },
        {
          'itemSeq': '2',
          'combinationWarnings': <Object?>[],
          'duplicateWarnings': <Object?>[],
        },
      ],
      'uncheckedDrugs': [
        {
          'itemSeq': '7',
          'itemName': '이트라코나졸정',
          'prescriptionId': 30,
          'combinationWith': ['1'],
          'duplicateWith': <Object?>[],
        },
      ],
    };

    test(
      'GET /api/medication-records/{id}에서 상대 약, 출처, 대조 못 한 약을 읽는다',
      () async {
        final (repository, adapter) = _repository((_) => _ok(detail()));

        final warnings = await repository.fetchWarnings('15');

        expect(adapter.requests.single.method, 'GET');
        expect(adapter.requests.single.path, '/api/medication-records/15');
        final [first, second] = warnings.byDrug['1']!.combinations;
        expect(first.itemSeq, '200301285');
        expect(first.name, '스포라녹스캡슐(이트라코나졸)');
        expect(first.source, WarningSource.prescription);
        expect(second.name, isNull);
        expect(second.source, WarningSource.unknown);
        final duplicate = warnings.byDrug['1']!.duplicates.single;
        expect(duplicate.name, '게보린정');
        expect(duplicate.source, WarningSource.sameRecord);
        expect(warnings.byDrug['2']!.combinations, isEmpty);
        expect(warnings.byDrug['2']!.duplicates, isEmpty);
        final unchecked = warnings.unchecked.single;
        expect(unchecked.name, '이트라코나졸정');
        expect(unchecked.combinationWith, ['1']);
        expect(unchecked.duplicateWith, isEmpty);
      },
    );

    for (final field in ['combinationWarnings', 'duplicateWarnings']) {
      test('$field가 없는 응답은 「없음」이 아니라 실패다', () async {
        final json = detail();
        ((json['drugs']! as List).first as Map).remove(field);
        final (repository, _) = _repository((_) => _ok(json));
        await expectLater(repository.fetchWarnings('15'), throwsA(anything));
      });
    }

    test('uncheckedDrugs가 없는 응답도 실패다', () async {
      final (repository, _) = _repository(
        (_) => _ok(detail()..remove('uncheckedDrugs')),
      );
      await expectLater(repository.fetchWarnings('15'), throwsA(anything));
    });
  });

  test('제목 수정은 PATCH /api/medication-records/{id}에 title을 보낸다', () async {
    final (repository, adapter) = _repository((_) => _ok(null));

    await repository.renameRecord('15', '아침 약');
    await repository.renameRecord('15', null);

    final [rename, clear] = adapter.requests;
    expect(rename.method, 'PATCH');
    expect(rename.path, '/api/medication-records/15');
    expect(rename.data, {'title': '아침 약'});
    // null을 보내면 서버가 제목을 지운다.
    expect(clear.data, {'title': null});
  });

  test(
    '삭제는 DELETE /api/medication-records/{id}, 없으면 MEDICATION_RECORD_NOT_FOUND',
    () async {
      final (repository, adapter) = _repository(
        (options) => options.path.endsWith('/15')
            ? _ok(null)
            : _reply(404, {
                'success': false,
                'data': null,
                'error': {
                  'code': 'MEDICATION_RECORD_NOT_FOUND',
                  'message': '복용 기록을 찾을 수 없습니다.',
                },
              }),
      );

      await repository.deleteRecord('15');
      expect(adapter.requests.single.method, 'DELETE');
      expect(adapter.requests.single.path, '/api/medication-records/15');

      await expectLater(
        repository.deleteRecord('16'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.code,
            'code',
            ApiErrorCode.medicationRecordNotFound,
          ),
        ),
      );
    },
  );
}
