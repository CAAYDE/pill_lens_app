import 'package:flutter_test/flutter_test.dart';
import 'package:pilllens/features/prescription/data/api_prescription_import_repository.dart';
import 'package:pilllens/features/prescription/domain/prescription_models.dart';
import 'package:pilllens/features/prescription/presentation/prescription_providers.dart';

void main() {
  Prescription imported(String id, String? date) =>
      importedPrescriptionFromJson({
        'dispensedDate': date,
        'pharmacy': '같은약국',
        'drugs': <dynamic>[],
      }, id: id);

  test('missing or invalid dispensing dates stay unknown', () {
    for (final date in [null, '', 'invalid']) {
      final prescription = imported('unknown', date);
      expect(prescription.date, isNull);
      expect(formatDotDate(prescription.date), '조제일 정보 없음');
      expect(formatKoreanDate(prescription.date), '조제일 정보 없음');
    }
  });

  test('unknown dates sort last', () {
    final items = [
      imported('unknown', null),
      imported('old', '2026-08-02'),
      imported('new', '2026-10-02'),
    ]..sort((a, b) => comparePrescriptionDates(a.date, b.date));
    expect(items.map((item) => item.id), ['new', 'old', 'unknown']);
    expect(comparePrescriptionDates(null, null), 0);
    expect(comparePrescriptionDates(null, DateTime(2026)), greaterThan(0));
  });
}
