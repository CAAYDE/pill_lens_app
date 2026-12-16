import '../../../core/network/api_client.dart';
import '../domain/combination_repository.dart';

class ApiCombinationRepository implements CombinationRepository {
  ApiCombinationRepository(this._client);

  final ApiClient _client;

  @override
  Future<List<(String, String)>> checkTogether(List<String> itemSeqs) =>
      _client.post(
        '/api/catalog/combination-check',
        body: {
          'items': [
            for (final itemSeq in itemSeqs) {'itemSeq': itemSeq},
          ],
        },
        decode: (data) => [
          for (final pair
              in (data! as Map<String, dynamic>)['pairs'] as List<dynamic>? ??
                  const [])
            (
              (pair as Map<String, dynamic>)['itemSeqA'] as String,
              pair['itemSeqB'] as String,
            ),
        ],
      );
}
