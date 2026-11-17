import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pilllens/features/auth/presentation/session_controller.dart';
import 'package:pilllens/features/prescription/data/api_prescription_import_repository.dart';
import 'package:pilllens/features/prescription/domain/prescription_models.dart';
import 'package:pilllens/features/prescription/presentation/easy_auth/easy_auth_flow.dart';
import 'package:pilllens/features/prescription/presentation/prescription_providers.dart';

class _GuestSession extends SessionController {
  @override
  SessionStatus build() => SessionStatus.guest;
}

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

  test('unknown dates sort last and do not replace same-pharmacy records', () {
    final container = ProviderContainer(
      overrides: [sessionProvider.overrideWith(_GuestSession.new)],
    );
    addTearDown(container.dispose);
    final notifier = container.read(sessionPrescriptionsProvider.notifier);
    notifier.addAll([
      imported('unknown-1', null),
      imported('old', '2026-10-02'),
    ]);
    notifier.addAll([
      imported('unknown-2', null),
      imported('new', '2026-10-02'),
    ]);
    final items = container.read(sessionPrescriptionsProvider);
    expect(items.map((item) => item.id), ['new', 'unknown-2', 'unknown-1']);
    expect(comparePrescriptionDates(null, null), 0);
    expect(comparePrescriptionDates(null, DateTime(2026)), greaterThan(0));
  });
}
