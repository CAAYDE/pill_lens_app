import '../../../core/network/api_client.dart';
import '../domain/prescription_import.dart';
import '../domain/prescription_models.dart';
import 'prescription_json.dart';

export 'prescription_json.dart' show importedPrescriptionFromJson;

class ApiPrescriptionImportRepository implements PrescriptionImportRepository {
  ApiPrescriptionImportRepository(this._client);

  final ApiClient _client;

  /// 1차 요청. 서버가 CODEF 응답을 기다려 수십 초 걸릴 수 있다(백엔드 권장 60초 이상).
  static const _startTimeout = Duration(seconds: 75);

  /// 완료 요청. 서버가 CODEF 응답을 최대 310초까지 기다리므로 그보다 길게 둔다(#93).
  /// 앱이 먼저 포기하면 재호출이 서버에서 처리 중인 요청과 겹친다.
  static const _completeTimeout = Duration(seconds: 330);

  @override
  Future<EasyAuthStarted> start({
    required EasyAuthApp app,
    required String userName,
    required String identity,
    required String phoneNumber,
  }) => _client.post(
    '/api/prescriptions/import',
    body: {
      'authApp': app.wire,
      'userName': userName,
      'identity': identity,
      'phoneNumber': phoneNumber,
    },
    receiveTimeout: _startTimeout,
    decode: (data) {
      final json = data! as Map<String, dynamic>;
      return EasyAuthStarted(
        importId: json['importId'] as String,
        expiresInSeconds: (json['expiresInSeconds'] as num).toInt(),
      );
    },
  );

  @override
  Future<List<Prescription>> complete({
    required String importId,
    required String identity,
  }) => _client.post(
    '/api/prescriptions/import/$importId/complete',
    body: {'identity': identity},
    receiveTimeout: _completeTimeout,
    decode: (data) {
      final items = data! as List<dynamic>;
      return [
        for (final (index, item) in items.indexed)
          importedPrescriptionFromJson(
            item as Map<String, dynamic>,
            id: 'import-$importId-$index',
          ),
      ];
    },
  );
}
