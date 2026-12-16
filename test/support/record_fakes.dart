import 'package:pilllens/core/network/api_error.dart';
import 'package:pilllens/features/capture/domain/identify_models.dart';
import 'package:pilllens/features/records/domain/medication_record.dart';
import 'package:pilllens/features/records/domain/medication_record_repository.dart';

/// Figma 2, 2-2-c 예시 기록. 약 이름은 Figma처럼 자리 표시로 둔다.
abstract final class SampleRecords {
  static const drugA = CandidateDrug(
    itemSeq: '200000001',
    name: '[제품명 A]',
    printFront: 'ABC',
    formLabel: '정제',
  );
  static const drugB = CandidateDrug(
    itemSeq: '200000002',
    name: '[제품명 B]',
    formLabel: '정제',
  );
  static const drugD = CandidateDrug(
    itemSeq: '200000004',
    name: '[제품명 D]',
    printFront: 'XY',
    printBack: '10',
  );

  static MedicationRecordDrug _drug(CandidateDrug drug, ConfirmMethod method) =>
      MedicationRecordDrug(
        itemSeq: drug.itemSeq,
        method: method,
        startDate: DateTime(2026, 12, 1),
        drug: drug,
      );

  static final dec18 = MedicationRecord(
    id: '12',
    takenAt: DateTime(2026, 12, 18, 10, 59),
    drugs: [
      _drug(drugA, ConfirmMethod.identified),
      _drug(drugB, ConfirmMethod.selected),
      _drug(drugD, ConfirmMethod.identified),
    ],
  );

  static final dec11 = MedicationRecord(
    id: '11',
    takenAt: DateTime(2026, 12, 11, 8, 12),
    drugs: [_drug(drugA, ConfirmMethod.identified)],
  );

  static final nov20 = MedicationRecord(
    id: '10',
    takenAt: DateTime(2026, 11, 20, 21, 5),
    drugs: [_drug(drugD, ConfirmMethod.identified)],
  );

  /// 최신순.
  static final all = [dec18, dec11, nov20];
}

/// 메모리 복용 기록 저장소. [editError]를 넣으면 제목 수정, 삭제가 그 오류로 실패한다.
class MemoryMedicationRecordRepository implements MedicationRecordRepository {
  MemoryMedicationRecordRepository([List<MedicationRecord> initial = const []])
    : _items = [...initial];

  final List<MedicationRecord> _items;
  int _nextId = 100;

  int fetchCount = 0;
  final saved = <({DateTime takenAt, List<RecordDrugInput> drugs})>[];
  final renamed = <(String, String?)>[];
  final deleted = <String>[];

  /// 기록의 약(itemSeq)마다 병용금기 상대 약(상세 API).
  Map<String, List<CombinationWarning>> warnings = const {};
  ApiException? warningsError;
  int warningsFetchCount = 0;

  ApiException? listError;
  ApiException? saveError;
  ApiException? editError;

  List<MedicationRecord> get items => List.unmodifiable(_items);

  @override
  Future<List<MedicationRecord>> fetchRecords() async {
    fetchCount++;
    if (listError != null) throw listError!;
    return [..._items];
  }

  @override
  Future<Map<String, List<CombinationWarning>>> fetchCombinationWarnings(
    String id,
  ) async {
    warningsFetchCount++;
    if (warningsError != null) throw warningsError!;
    return warnings;
  }

  @override
  Future<String> saveRecord({
    required DateTime takenAt,
    required List<RecordDrugInput> drugs,
  }) async {
    if (saveError != null) throw saveError!;
    saved.add((takenAt: takenAt, drugs: drugs));
    final id = '${_nextId++}';
    _items.insert(
      0,
      MedicationRecord(
        id: id,
        takenAt: takenAt,
        drugs: [
          for (final drug in drugs)
            MedicationRecordDrug(
              itemSeq: drug.itemSeq,
              method: drug.method,
              startDate: takenAt,
            ),
        ],
      ),
    );
    return id;
  }

  @override
  Future<void> renameRecord(String id, String? title) async {
    if (editError != null) throw editError!;
    renamed.add((id, title));
    final index = _items.indexWhere((r) => r.id == id);
    _items[index] = _items[index].withTitle(title);
  }

  @override
  Future<void> deleteRecord(String id) async {
    if (editError != null) throw editError!;
    deleted.add(id);
    _items.removeWhere((r) => r.id == id);
  }
}
