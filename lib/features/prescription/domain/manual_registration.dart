import 'prescription_models.dart';

/// 이미 등록된 약이라 뺀 것(09-E 팝업, 09-D 「이미 등록된 약 N개는 건너뛰었어요」).
class SkippedDrug {
  const SkippedDrug({required this.drug, required this.registeredIn});

  final PrescribedDrug drug;

  /// 그 약이 들어 있는 기존 처방(날짜와 등록 방식을 보여 준다).
  final Prescription registeredIn;
}

/// 09에 올라온 약 중 이미 저장된 처방에 있는 약 하나(09-E).
/// [prescriptionIndex], [drugIndex]는 09 목록 안 자리. 같은 약 값이 여러 처방에 있어도
/// 그 자리 하나만 빼려고 값이 아니라 자리로 가리킨다.
class DuplicateDrug {
  const DuplicateDrug({
    required this.prescriptionIndex,
    required this.drugIndex,
    required this.drug,
    required this.registeredIn,
  });

  final int prescriptionIndex;
  final int drugIndex;
  final PrescribedDrug drug;
  final Prescription registeredIn;

  SkippedDrug get skipped =>
      SkippedDrug(drug: drug, registeredIn: registeredIn);
}

/// 같은 약인지. 둘 다 품목기준코드가 있으면 코드로, 하나라도 없으면 띄어쓰기를 뺀 이름으로 본다.
/// 이름만 같고 코드가 다른 약(제조사만 다름, #22)은 다른 약으로 본다.
bool isSameDrug(PrescribedDrug a, PrescribedDrug b) {
  final seqA = a.itemSeq, seqB = b.itemSeq;
  if (seqA != null && seqB != null) return seqA == seqB;
  return _normalizedName(a.name) == _normalizedName(b.name);
}

String _normalizedName(String name) => name.replaceAll(RegExp(r'\s+'), '');

bool _isSameDay(DateTime? a, DateTime? b) =>
    a != null &&
    b != null &&
    a.year == b.year &&
    a.month == b.month &&
    a.day == b.day;

/// 09에 올라온 처방([entered])에서 이미 저장된 처방([registered])과 겹치는 약을 찾는다(12/9 회의).
///
/// 겹친다 = 같은 약([isSameDrug])이고,
/// - 조제일이 있는 처방(촬영 등)은 같은 날 처방에 있을 때
/// - 조제일이 없는 처방(직접 입력, 날짜는 등록일)은 날짜와 상관없이 이미 있을 때(12/10 지호, 서버 #55 초안
///   「조제일이 없는 약은 같은 약이 있으면 물어봄」과 같음)
/// 간편인증으로 불러온 처방은 09에서 이 비교를 부르지 않는다(12/10 지호, 사용자가 09에서 직접 뺌).
/// 함수 안에서도 간편인증끼리는 비교하지 않는다(서버가 1년치를 통째로 바꿔 저장, #99).
List<DuplicateDrug> findDuplicateDrugs(
  List<Prescription> entered, {
  required List<Prescription> registered,
}) {
  final duplicates = <DuplicateDrug>[];
  for (final (pIndex, prescription) in entered.indexed) {
    final candidates = registered.where(
      (other) =>
          (!prescription.hasPrescribedDate ||
              _isSameDay(prescription.date, other.date)) &&
          !(prescription.source == PrescriptionSource.easyAuth &&
              other.source == PrescriptionSource.easyAuth),
    );
    for (final (dIndex, drug) in prescription.drugs.indexed) {
      final owner = candidates
          .where((other) => other.drugs.any((d) => isSameDrug(d, drug)))
          .firstOrNull;
      if (owner != null) {
        duplicates.add(
          DuplicateDrug(
            prescriptionIndex: pIndex,
            drugIndex: dIndex,
            drug: drug,
            registeredIn: owner,
          ),
        );
      }
    }
  }
  return duplicates;
}

/// [duplicates]를 뺀 처방 목록. 약이 모두 빠진 처방은 목록에서도 뺀다(서버는 빈 처방을 받지 않음).
List<Prescription> withoutDuplicates(
  List<Prescription> entered,
  List<DuplicateDrug> duplicates,
) {
  final result = <Prescription>[];
  for (final (pIndex, prescription) in entered.indexed) {
    final drugs = [
      for (final (dIndex, drug) in prescription.drugs.indexed)
        if (!duplicates.any(
          (d) => d.prescriptionIndex == pIndex && d.drugIndex == dIndex,
        ))
          drug,
    ];
    if (drugs.isNotEmpty) result.add(prescription.withDrugs(drugs));
  }
  return result;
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

/// 직접 입력한 처방들을 처방 1건으로 모은다. 같은 품목기준코드 약은 한 번만 넣는다.
/// 이미 저장된 처방과 겹친 약은 09-E에서 이미 뺐고, 뺀 약은 [skipped]로 받아 09-D에 보인다.
///
/// 09에 올라온 처방이 몇 건이든 한 번의 등록으로 보고 약을 모두 모은다.
/// 새 처방의 아이디, 등록 방식, 날짜는 첫 처방을 따른다. 약이 없으면 등록할 것이 없다.
PrescriptionAddResult mergeManualEntries(
  List<Prescription> entered, {
  required PrescriptionSource source,
  List<SkippedDrug> skipped = const [],
}) {
  final first = entered.firstOrNull;
  final added = <PrescribedDrug>[];
  for (final drug in entered.expand((item) => item.drugs)) {
    final seq = drug.itemSeq;
    if (!added.any((d) => seq != null && d.itemSeq == seq)) added.add(drug);
  }
  return PrescriptionAddResult(
    source: first?.source ?? source,
    registeredAt: (first?.source ?? source) == PrescriptionSource.photo
        ? DateTime.now()
        : first?.date ?? DateTime.now(),
    skipped: skipped,
    added: first == null || added.isEmpty
        ? null
        : Prescription(
            id: first.id,
            source: first.source,
            date: first.date,
            drugs: added,
          ),
  );
}
