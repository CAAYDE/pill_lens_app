import '../../../core/network/api_client.dart';
import '../../../core/network/api_error.dart';
import '../domain/prescription_models.dart';
import '../domain/prescription_repository.dart';
import 'prescription_json.dart';

/// 처방 저장, 목록, 상세, 삭제 API(🔒, 백엔드 #96, #98).
class ApiPrescriptionRepository implements PrescriptionRepository {
  ApiPrescriptionRepository(this._client);

  final ApiClient _client;

  static const _path = '/api/prescriptions';

  @override
  Future<List<Prescription>> fetchPrescriptions() =>
      _client.get(_path, decode: _decodeList);

  @override
  Future<Prescription?> fetchPrescription(String id) async {
    try {
      return await _client.get(
        '$_path/${Uri.encodeComponent(id)}',
        decode: (data) =>
            savedPrescriptionFromJson(data! as Map<String, dynamic>),
      );
    } on ApiException catch (error) {
      if (error.code == ApiErrorCode.prescriptionNotFound) return null;
      rethrow;
    }
  }

  @override
  Future<List<Prescription>> savePrescriptions(
    List<Prescription> prescriptions,
  ) => _client.post(
    _path,
    body: {
      'prescriptions': [
        for (final prescription in prescriptions)
          prescriptionSaveJson(prescription),
      ],
    },
    decode: _decodeList,
  );

  @override
  Future<void> deletePrescription(String id) =>
      _client.delete('$_path/${Uri.encodeComponent(id)}', decode: (_) {});

  static List<Prescription> _decodeList(Object? data) => [
    for (final item in data! as List<dynamic>)
      savedPrescriptionFromJson(item as Map<String, dynamic>),
  ];
}
