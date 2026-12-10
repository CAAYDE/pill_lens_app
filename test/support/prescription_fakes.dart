import 'dart:async';

import 'package:pilllens/core/network/api_error.dart';
import 'package:pilllens/features/prescription/data/prescription_json.dart';
import 'package:pilllens/features/prescription/domain/prescription_models.dart';
import 'package:pilllens/features/prescription/domain/prescription_repository.dart';

/// Figma 1-2, 1-2-C, 1-2-A 예시 처방. 약 이름은 Figma처럼 자리 표시로 둔다.
abstract final class SamplePrescriptions {
  static final sep30 = Prescription(
    id: 'rx-20260930',
    source: PrescriptionSource.easyAuth,
    date: DateTime(2026, 9, 30),
    pharmacyName: '희남약국',
    clinicName: '헥토의원',
    drugs: const [
      PrescribedDrug(
        name: '[약 이름 C]',
        effect: '해열, 진통',
        dosePerTime: '1정',
        timesPerDay: 3,
        days: 3,
        ingredients: '아세트아미노펜 500mg',
        itemSeq: '202200407',
      ),
      PrescribedDrug(
        name: '[약 이름 E]',
        itemSeq: '202106092',
        dosePerTime: '1정',
        timesPerDay: 2,
        days: 3,
      ),
      PrescribedDrug(
        name: '[약 이름 F]',
        dosePerTime: '0.5정',
        timesPerDay: 1,
        days: 3,
      ),
    ],
  );

  static final sep12 = Prescription(
    id: 'rx-20260912',
    source: PrescriptionSource.easyAuth,
    date: DateTime(2026, 9, 12),
    pharmacyName: '가온약국',
    clinicName: '한빛의원',
    drugs: const [
      PrescribedDrug(
        name: '[약 이름 G]',
        dosePerTime: '1정',
        timesPerDay: 3,
        days: 5,
      ),
    ],
  );

  static final aug21 = Prescription(
    id: 'rx-20260821',
    source: PrescriptionSource.easyAuth,
    date: DateTime(2026, 8, 21),
    pharmacyName: '늘봄약국',
    clinicName: '온유의원',
    drugs: const [
      PrescribedDrug(
        name: '[약 이름 H]',
        dosePerTime: '1정',
        timesPerDay: 2,
        days: 7,
      ),
    ],
  );

  static final oct29Photo = Prescription(
    id: 'rx-20261029',
    source: PrescriptionSource.photo,
    date: DateTime(2026, 10, 29),
    drugs: const [
      PrescribedDrug(
        name: '[약 이름 A]',
        dosePerTime: '1정',
        timesPerDay: 3,
        days: 5,
      ),
      PrescribedDrug(
        name: '[약 이름 B]',
        dosePerTime: '1정',
        timesPerDay: 3,
        days: 5,
      ),
      PrescribedDrug(name: '[약 이름 D]'),
    ],
  );

  /// 간편인증으로 불러와 저장한 사람(홈 1, 1-2).
  static List<Prescription> get imported => [sep30, sep12, aug21];

  /// 처방전 촬영으로 등록한 사람(홈 1-c).
  static List<Prescription> get registered => [oct29Photo];
}

/// 서버 처방 저장 API를 흉내 내는 메모리 저장소(백엔드 PrescriptionService 규칙).
///
/// - 간편인증 저장: [now] - 1년부터의(또는 조제일 모르는) 간편인증 처방을 지우고 새로 넣는다. id가 바뀐다
/// - 촬영, 직접 입력: 추가만, 중복 확인 없음
/// - 목록: 날짜 최신순, 같으면 나중에 저장한 것 먼저. 날짜 모르는 간편인증은 맨 뒤
class MemoryPrescriptionRepository implements PrescriptionRepository {
  MemoryPrescriptionRepository([
    List<Prescription> initial = const [],
    DateTime Function()? now,
  ]) : _now = now ?? DateTime.now {
    for (final item in initial) {
      _items.add((order: _nextOrder++, prescription: item));
    }
  }

  final DateTime Function() _now;
  final _items = <({int order, Prescription prescription})>[];
  int _nextOrder = 0;
  int _nextId = 101;

  /// 저장 요청 본문(앱이 보낸 JSON 그대로)을 차례로 남긴다.
  final saveRequests = <List<Map<String, Object?>>>[];
  int fetchListCount = 0;
  final deleted = <String>[];

  /// 값을 넣으면 그 호출이 이 예외로 실패한다.
  ApiException? listError;
  ApiException? saveError;
  ApiException? deleteError;

  /// 값을 넣으면 저장이 이 Future가 끝날 때까지 기다린다(저장 중 화면 확인용).
  Completer<void>? saveGate;

  List<Prescription> get items => _sorted();

  @override
  Future<List<Prescription>> fetchPrescriptions() async {
    fetchListCount++;
    if (listError != null) throw listError!;
    return _sorted();
  }

  @override
  Future<Prescription?> fetchPrescription(String id) async =>
      _items.where((e) => e.prescription.id == id).firstOrNull?.prescription;

  @override
  Future<List<Prescription>> savePrescriptions(
    List<Prescription> prescriptions,
  ) async {
    saveRequests.add(prescriptions.map(prescriptionSaveJson).toList());
    await saveGate?.future;
    if (saveError != null) throw saveError!;
    if (prescriptions.any((p) => p.source == PrescriptionSource.easyAuth)) {
      final now = _now();
      final start = DateTime(now.year - 1, now.month, now.day);
      _items.removeWhere((e) {
        final p = e.prescription;
        return p.source == PrescriptionSource.easyAuth &&
            (p.date == null || !p.date!.isBefore(start));
      });
    }
    final saved = [
      for (final item in prescriptions)
        Prescription(
          id: '${_nextId++}',
          source: item.source,
          date: item.hasPrescribedDate
              ? item.date
              : (item.source == PrescriptionSource.easyAuth ? null : _now()),
          dispensed: item.hasPrescribedDate && item.date != null,
          pharmacyName: item.pharmacyName,
          clinicName: item.clinicName,
          drugs: [
            for (final drug in item.drugs)
              PrescribedDrug(
                name: drug.name,
                effect: drug.effect,
                dosePerTime: drug.dosePerTime,
                timesPerDay: drug.timesPerDay,
                days: drug.days,
                ingredients: drug.ingredients,
                itemSeq: drug.itemSeq,
              ),
          ],
        ),
    ];
    for (final item in saved) {
      _items.add((order: _nextOrder++, prescription: item));
    }
    return saved;
  }

  @override
  Future<void> deletePrescription(String id) async {
    if (deleteError != null) throw deleteError!;
    final before = _items.length;
    _items.removeWhere((e) => e.prescription.id == id);
    if (_items.length == before) {
      throw const ApiException(
        code: ApiErrorCode.prescriptionNotFound,
        message: '처방을 찾을 수 없습니다.',
        statusCode: 404,
      );
    }
    deleted.add(id);
  }

  List<Prescription> _sorted() {
    final list = [..._items]
      ..sort((a, b) {
        final byDate = comparePrescriptionDates(
          a.prescription.date,
          b.prescription.date,
        );
        return byDate != 0 ? byDate : b.order.compareTo(a.order);
      });
    return [for (final e in list) e.prescription];
  }
}
