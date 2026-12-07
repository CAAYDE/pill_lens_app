import 'prescription_models.dart';

/// 이미 등록된 약이라 건너뛴 것(09-D 「이미 등록된 약 N개는 건너뛰었어요」).
class SkippedDrug {
  const SkippedDrug({required this.drug, required this.registeredIn});

  final PrescribedDrug drug;

  /// 그 약이 들어 있는 기존 처방(날짜와 등록 방식을 보여 준다).
  final Prescription registeredIn;
}

/// 직접 입력(05-C)이나 처방전 촬영(05-B)으로 처방을 등록한 결과(09-D).
class PrescriptionAddResult {
  const PrescriptionAddResult({
    required this.source,
    required this.registeredAt,
    this.added,
    this.skipped = const [],
  });

  final PrescriptionSource source;
  final DateTime registeredAt;

  /// 새로 등록한 처방. 모두 이미 등록된 약이면 null.
  final Prescription? added;
  final List<SkippedDrug> skipped;

  List<PrescribedDrug> get addedDrugs => added?.drugs ?? const [];
}

/// [entered]에서 이미 등록된 약(같은 품목기준코드)을 빼고 새 처방 1건을 만든다.
/// 「이미 등록된 약은 한 번만 남겨요」(05-M). 품목기준코드가 없는 약은 비교할 수 없어 그대로 넣는다.
///
/// 09에 올라온 처방이 몇 건이든 한 번의 등록으로 보고 약을 모두 모은다.
/// 새 처방의 아이디, 등록 방식, 날짜는 첫 처방을 따른다. 비어 있으면 등록할 것이 없다.
PrescriptionAddResult registerSkippingDuplicates(
  List<Prescription> entered, {
  required List<Prescription> registered,
}) {
  final first = entered.firstOrNull;
  if (first == null) {
    return PrescriptionAddResult(
      source: PrescriptionSource.manual,
      registeredAt: DateTime.now(),
    );
  }
  final added = <PrescribedDrug>[];
  final skipped = <SkippedDrug>[];
  for (final drug in entered.expand((item) => item.drugs)) {
    final seq = drug.itemSeq;
    final owner = seq == null
        ? null
        : registered
              .where((p) => p.drugs.any((d) => d.itemSeq == seq))
              .firstOrNull;
    if (owner != null) {
      skipped.add(SkippedDrug(drug: drug, registeredIn: owner));
    } else if (!added.any((d) => seq != null && d.itemSeq == seq)) {
      added.add(drug);
    }
  }
  return PrescriptionAddResult(
    source: first.source,
    registeredAt: first.source == PrescriptionSource.photo
        ? DateTime.now()
        : first.date ?? DateTime.now(),
    skipped: skipped,
    added: added.isEmpty
        ? null
        : Prescription(
            id: first.id,
            source: first.source,
            date: first.date,
            drugs: added,
          ),
  );
}
