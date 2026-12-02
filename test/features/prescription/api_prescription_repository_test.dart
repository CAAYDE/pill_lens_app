import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pilllens/core/network/api_client.dart';
import 'package:pilllens/core/network/api_error.dart';
import 'package:pilllens/features/prescription/data/api_prescription_repository.dart';
import 'package:pilllens/features/prescription/data/prescription_json.dart';
import 'package:pilllens/features/prescription/domain/prescription_models.dart';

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

ResponseBody _fail(int status, String code, String message) => _reply(status, {
  'success': false,
  'data': null,
  'error': {'code': code, 'message': message},
});

/// 백엔드 SavedPrescription 응답 예시(#99).
Map<String, Object?> _saved(int id, {String source = 'EASY_AUTH'}) => {
  'id': id,
  'source': source,
  'dispensedDate': source == 'EASY_AUTH' ? '2026-09-30' : null,
  'pharmacy': source == 'EASY_AUTH' ? '희남약국' : null,
  'prescriber': source == 'EASY_AUTH' ? '헥토의원' : null,
  'registeredAt': '2026-11-30T21:10:00',
  'drugs': [
    {
      'drugCode': '645301220',
      'name': '타이레놀정500밀리그람',
      'ingredients': null,
      'content': '1정',
      'oneDose': '1',
      'dailyDoses': '3',
      'totalDosingDays': '3',
      'effect': '해열.진통.소염제',
      'atcCode': null,
      'formula': null,
      'itemSeq': '202106092',
      'matchedBy': 'CODE',
      'pill': true,
      'formType': 'TABLET',
      'formLabel': '정제',
      'saleStatus': 'NORMAL',
      'saleStatusLabel': '판매 중',
    },
  ],
};

(ApiPrescriptionRepository, _FakeAdapter) _repository(
  ResponseBody Function(RequestOptions options) respond,
) {
  final dio = createDio('http://test');
  final adapter = _FakeAdapter(respond);
  dio.httpClientAdapter = adapter;
  return (ApiPrescriptionRepository(ApiClient(dio)), adapter);
}

void main() {
  test('저장은 POST /api/prescriptions에 prescriptions 배열로 보내고 응답을 읽는다', () async {
    final (repository, adapter) = _repository(
      (_) => _ok([_saved(31), _saved(32, source: 'MANUAL')]),
    );
    final imported = importedPrescriptionFromJson({
      'dispensedDate': '2026-09-30',
      'pharmacy': '희남약국',
      'prescriber': '헥토의원',
      'drugs': [
        {
          'drugCode': '645301220',
          'name': '타이레놀정500밀리그람',
          'content': '1정',
          'oneDose': '1',
          'dailyDoses': '3',
          'totalDosingDays': '3',
          'effect': '해열.진통.소염제',
          'itemSeq': '202106092',
        },
      ],
    }, id: 'import-1-0');
    const manual = Prescription(
      id: 'manual-1',
      source: PrescriptionSource.manual,
      date: null,
      drugs: [PrescribedDrug(name: '베포탄정', itemSeq: '199900001')],
    );

    final saved = await repository.savePrescriptions([imported, manual]);

    final request = adapter.requests.single;
    expect(request.method, 'POST');
    expect(request.path, '/api/prescriptions');
    // #99 요청 예시와 같은 모양: 간편인증은 응답 원본 + source, 직접 입력은 name과 itemSeq만.
    expect(jsonDecode(jsonEncode(request.data)), {
      'prescriptions': [
        {
          'dispensedDate': '2026-09-30',
          'pharmacy': '희남약국',
          'prescriber': '헥토의원',
          'source': 'EASY_AUTH',
          'drugs': [
            {
              'drugCode': '645301220',
              'name': '타이레놀정500밀리그람',
              'content': '1정',
              'oneDose': '1',
              'dailyDoses': '3',
              'totalDosingDays': '3',
              'effect': '해열.진통.소염제',
              'itemSeq': '202106092',
            },
          ],
        },
        {
          'source': 'MANUAL',
          'drugs': [
            {'name': '베포탄정', 'itemSeq': '199900001'},
          ],
        },
      ],
    });
    expect(saved.map((item) => item.id), ['31', '32']);
    expect(saved.map((item) => item.source), [
      PrescriptionSource.easyAuth,
      PrescriptionSource.manual,
    ]);
    // 직접 입력은 조제일이 없어 등록일을 보인다.
    expect(saved[1].date, DateTime(2026, 11, 30, 21, 10));
  });

  test('목록은 서버가 준 순서 그대로 읽는다', () async {
    final (repository, adapter) = _repository(
      (_) => _ok([_saved(2, source: 'MANUAL'), _saved(1)]),
    );
    final items = await repository.fetchPrescriptions();
    expect(adapter.requests.single.method, 'GET');
    expect(adapter.requests.single.path, '/api/prescriptions');
    expect(items.map((item) => item.id), ['2', '1']);
    expect(items[1].drugs.single.doseLine, '1회 1정, 하루 3회, 3일');
  });

  test('상세는 id로 부르고, 없으면 PRESCRIPTION_NOT_FOUND를 null로 바꾼다', () async {
    final (repository, adapter) = _repository(
      (options) => options.path.endsWith('/12')
          ? _ok(_saved(12))
          : _fail(404, 'PRESCRIPTION_NOT_FOUND', '처방을 찾을 수 없습니다.'),
    );
    final found = await repository.fetchPrescription('12');
    expect(found?.id, '12');
    expect(found?.placeLine, '희남약국, 헥토의원');

    // 간편인증을 다시 저장하면 옛 id는 404가 된다.
    expect(await repository.fetchPrescription('11'), isNull);
    expect(adapter.requests.map((r) => r.path), [
      '/api/prescriptions/12',
      '/api/prescriptions/11',
    ]);
  });

  test('상세의 다른 오류는 그대로 던진다', () async {
    final (repository, _) = _repository(
      (_) => _fail(500, 'COMMON_INTERNAL_ERROR', '서버 오류'),
    );
    expect(
      repository.fetchPrescription('12'),
      throwsA(
        isA<ApiException>().having(
          (e) => e.code,
          'code',
          ApiErrorCode.commonInternalError,
        ),
      ),
    );
  });

  test('저장 실패는 서버 코드와 문구를 그대로 던진다', () async {
    final (repository, _) = _repository(
      (_) => _fail(400, 'COMMON_INVALID_INPUT', '입력값이 올바르지 않습니다.'),
    );
    await expectLater(
      repository.savePrescriptions(const [
        Prescription(
          id: 'manual-1',
          source: PrescriptionSource.manual,
          date: null,
          drugs: [PrescribedDrug(name: '약')],
        ),
      ]),
      throwsA(
        isA<ApiException>()
            .having((e) => e.code, 'code', ApiErrorCode.commonInvalidInput)
            .having((e) => e.message, 'message', '입력값이 올바르지 않습니다.'),
      ),
    );
  });

  test(
    '삭제는 DELETE /api/prescriptions/{id}, 없으면 PRESCRIPTION_NOT_FOUND',
    () async {
      final (repository, adapter) = _repository(
        (options) => options.path.endsWith('/12')
            ? _ok(null)
            : _fail(404, 'PRESCRIPTION_NOT_FOUND', '처방을 찾을 수 없습니다.'),
      );
      await repository.deletePrescription('12');
      expect(adapter.requests.single.method, 'DELETE');
      expect(adapter.requests.single.path, '/api/prescriptions/12');

      await expectLater(
        repository.deletePrescription('11'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.code,
            'code',
            ApiErrorCode.prescriptionNotFound,
          ),
        ),
      );
    },
  );
}
