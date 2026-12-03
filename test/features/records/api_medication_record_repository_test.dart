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
      drugs: const [
        (itemSeq: '202106092', method: ConfirmMethod.identified),
        (itemSeq: '200003092', method: ConfirmMethod.selected),
      ],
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
        drugs: const [(itemSeq: '1', method: ConfirmMethod.identified)],
      ),
      throwsA(
        isA<ApiException>()
            .having((e) => e.code, 'code', ApiErrorCode.commonInvalidInput)
            .having((e) => e.message, 'message', '카탈로그에 없는 약이에요: 1'),
      ),
    );
  });
}
