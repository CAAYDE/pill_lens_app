import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pilllens/features/auth/presentation/session_controller.dart';
import 'package:pilllens/features/prescription/data/prescription_json.dart';
import 'package:pilllens/features/prescription/domain/prescription_models.dart';
import 'package:pilllens/features/prescription/presentation/easy_auth/easy_auth_flow.dart';

class _GuestSession extends SessionController {
  @override
  SessionStatus build() => SessionStatus.guest;
}

/// 불러오기 완료 응답의 처방 한 건(백엔드 ImportedPrescription 그대로).
Map<String, dynamic> _importedJson() => {
  'dispensedDate': '2026-09-30',
  'pharmacy': '희남약국',
  'prescriber': '헥토의원',
  'drugs': [
    {
      'drugCode': '645301220',
      'name': '타이레놀정500밀리그람',
      'ingredients': null,
      'content': '1정',
      'oneDose': '1.00',
      'dailyDoses': '3',
      'totalDosingDays': '3',
      'effect': '해열.진통.소염제',
      'atcCode': 'N02BE01',
      'formula': '흰색의 장방형 정제',
      'itemSeq': '202106092',
      'matchedBy': 'CODE',
      'pill': true,
      'formType': 'TABLET',
      'formLabel': '정제',
      'saleStatus': 'NORMAL',
      'saleStatusLabel': '판매 중',
    },
    {
      'drugCode': '670400030',
      'name': '연결 안 된 약',
      'content': null,
      'oneDose': '0.5',
      'dailyDoses': null,
      'totalDosingDays': null,
      'effect': null,
      'atcCode': null,
      'formula': null,
      'itemSeq': null,
    },
  ],
};

void main() {
  group('불러오기 원본 보관 (#99 1번)', () {
    test('화면용 값과 함께 처방과 약의 원본을 그대로 들고 있다', () {
      final prescription = importedPrescriptionFromJson(
        _importedJson(),
        id: 'import-1-0',
      );
      final drug = prescription.drugs.first;
      // 화면용 값은 가공한다.
      expect(drug.dosePerTime, '1정');
      expect(drug.effect, '해열.진통.소염제');
      // 원본에는 가공 전 값과 화면이 쓰지 않는 값이 남아 있다.
      expect(drug.raw?['oneDose'], '1.00');
      expect(drug.raw?['drugCode'], '645301220');
      expect(drug.raw?['content'], '1정');
      expect(drug.raw?['atcCode'], 'N02BE01');
      expect(drug.raw?['formula'], '흰색의 장방형 정제');
      expect(prescription.raw, {
        'dispensedDate': '2026-09-30',
        'pharmacy': '희남약국',
        'prescriber': '헥토의원',
      });
    });

    test('09-B에서 약을 빼면 그 약의 원본도 저장 요청에서 빠진다', () {
      final container = ProviderContainer(
        overrides: [sessionProvider.overrideWith(_GuestSession.new)],
      );
      addTearDown(container.dispose);
      final flow = container.read(prescriptionImportDraftProvider.notifier);
      flow.completed([
        importedPrescriptionFromJson(_importedJson(), id: 'import-1-0'),
      ]);
      flow.removeDrug('import-1-0', 0);

      final left = container.read(prescriptionImportDraftProvider).results;
      final json = prescriptionSaveJson(left.single);
      final drugs = json['drugs']! as List<Object?>;
      expect(drugs, hasLength(1));
      expect((drugs.single! as Map)['drugCode'], '670400030');
      // 처방 쪽 원본은 그대로 남는다.
      expect(json['pharmacy'], '희남약국');
    });
  });

  group('저장 요청 형식 (#99 요청 예시)', () {
    test('간편인증은 불러오기 응답에 source만 붙여 보낸다', () {
      final json = prescriptionSaveJson(
        importedPrescriptionFromJson(_importedJson(), id: 'import-1-0'),
      );
      final expected = {..._importedJson(), 'source': 'EASY_AUTH'};
      expect(json, expected);
      // 값이 없는 칸도 null 그대로 보낸다(서버는 null과 빈 값을 같이 본다).
      final second = (json['drugs']! as List<Object?>)[1]! as Map;
      expect(second.containsKey('itemSeq'), isTrue);
      expect(second['itemSeq'], isNull);
    });

    test('직접 입력은 약마다 name과 itemSeq만, 날짜와 약국은 보내지 않는다', () {
      final json = prescriptionSaveJson(
        Prescription(
          id: 'manual-1',
          source: PrescriptionSource.manual,
          date: DateTime(2026, 12, 2, 10, 30),
          drugs: const [
            // 검색 응답의 itemName이 name, itemSeq가 itemSeq.
            PrescribedDrug(
              name: '타이레놀정500밀리그람(아세트아미노펜)',
              itemSeq: '202106092',
              ingredients: '아세트아미노펜',
            ),
            PrescribedDrug(name: '코드 없는 약'),
          ],
        ),
      );
      expect(json, {
        'source': 'MANUAL',
        'drugs': [
          {'name': '타이레놀정500밀리그람(아세트아미노펜)', 'itemSeq': '202106092'},
          {'name': '코드 없는 약'},
        ],
      });
    });

    test('처방전 촬영은 날짜, 약품명과 확인한 투약 정보만 보낸다', () {
      final json = prescriptionSaveJson(
        Prescription(
          id: 'photo-1',
          source: PrescriptionSource.photo,
          date: DateTime(2026, 9, 3),
          dispensed: true,
          drugs: const [
            PrescribedDrug(
              name: '베포탄정',
              itemSeq: '123',
              ingredients: '카탈로그 성분명',
              effect: '확인한 약효',
              dosePerTime: '1',
              timesPerDay: 3,
              days: 2,
            ),
          ],
        ),
      );
      expect(json, {
        'dispensedDate': '2026-09-03',
        'source': 'PHOTO',
        'drugs': [
          {
            'name': '베포탄정',
            'effect': '확인한 약효',
            'oneDose': '1',
            'dailyDoses': '3',
            'totalDosingDays': '2',
          },
        ],
      });
    });
  });

  group('저장된 처방 응답 읽기', () {
    test('id는 문자열로, source는 응답 값으로, 날짜는 조제일', () {
      final prescription = savedPrescriptionFromJson({
        'id': 12,
        'source': 'EASY_AUTH',
        'dispensedDate': '2026-09-30',
        'pharmacy': '희남약국',
        'prescriber': '헥토의원',
        'registeredAt': '2026-11-30T21:10:00',
        'drugs': [
          {..._importedJson()['drugs'][0] as Map<String, dynamic>},
        ],
      });
      expect(prescription.id, '12');
      expect(prescription.source, PrescriptionSource.easyAuth);
      expect(prescription.date, DateTime(2026, 9, 30));
      expect(prescription.hasPrescribedDate, isTrue);
      expect(prescription.placeLine, '희남약국, 헥토의원');
      expect(prescription.drugs.single.doseLine, '1회 1정, 하루 3회, 3일');
      expect(prescription.drugs.single.itemSeq, '202106092');
      // 서버에서 읽은 처방은 다시 보낼 원본을 들고 있지 않는다.
      expect(prescription.raw, isNull);
      expect(prescription.drugs.single.raw, isNull);
    });

    test('조제일이 없으면 등록일을 보이고 등록일이라고 표시한다', () {
      final prescription = savedPrescriptionFromJson({
        'id': 13,
        'source': 'MANUAL',
        'dispensedDate': null,
        'pharmacy': null,
        'prescriber': null,
        'registeredAt': '2026-12-02T09:05:00',
        'drugs': [
          {'name': '판콜아이시럽', 'itemSeq': '201900001'},
        ],
      });
      expect(prescription.source, PrescriptionSource.manual);
      expect(prescription.date, DateTime(2026, 12, 2, 9, 5));
      expect(prescription.hasPrescribedDate, isFalse);
      expect(prescription.placeLine, isNull);
    });

    test('조제일을 모르는 간편인증은 등록일을 조제일처럼 보이지 않는다', () {
      final prescription = savedPrescriptionFromJson({
        'id': 14,
        'source': 'EASY_AUTH',
        'registeredAt': '2026-12-02T09:05:00',
        'drugs': <dynamic>[],
      });
      expect(prescription.date, isNull);
    });

    test('조제일이 있는 처방전 촬영은 조제일로 표시한다', () {
      final prescription = savedPrescriptionFromJson({
        'id': 15,
        'source': 'PHOTO',
        'dispensedDate': '2026-09-03',
        'registeredAt': '2026-12-02T09:05:00',
        'drugs': <dynamic>[],
      });
      expect(prescription.source, PrescriptionSource.photo);
      expect(prescription.date, DateTime(2026, 9, 3));
      expect(prescription.hasPrescribedDate, isTrue);
    });
  });
}
