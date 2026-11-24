import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/providers.dart';
import '../../../auth/presentation/session_controller.dart';
import '../../data/api_prescription_import_repository.dart';
import '../../domain/prescription_import.dart';
import '../../domain/prescription_models.dart';

final prescriptionImportRepositoryProvider =
    Provider<PrescriptionImportRepository>(
      (ref) => ApiPrescriptionImportRepository(ref.watch(apiClientProvider)),
    );

/// 간편인증으로 처방을 불러오는 동안의 값. 기기에 저장하지 않고 메모리에만 둔다.
///
/// 주민등록번호는 인증 요청과 완료에 한 번씩 보내야 해서 흐름이 끝날 때까지만 들고 있다.
class EasyAuthDraft {
  const EasyAuthDraft({
    this.fromOnboarding = false,
    this.app,
    this.userName = '',
    this.phoneNumber = '',
    this.identity = '',
    this.started,
    this.results = const [],
    this.manual = false,
  });

  /// 가입 직후 05에서 왔으면 true, 05-M 처방 추가에서 왔으면 false.
  final bool fromOnboarding;
  final EasyAuthApp? app;
  final String userName;
  final String phoneNumber;
  final String identity;
  final EasyAuthStarted? started;

  /// 09 처방 내역 확인에서 보이는 불러온 처방. 「빼기」로 줄어든다.
  final List<Prescription> results;

  /// 05-C 직접 입력으로 만든 처방을 09에 올렸으면 true. 09 문구와 다음 화면(09-D)이 달라진다.
  final bool manual;

  EasyAuthDraft copyWith({
    EasyAuthApp? app,
    String? userName,
    String? phoneNumber,
    String? identity,
    EasyAuthStarted? started,
    List<Prescription>? results,
  }) => EasyAuthDraft(
    fromOnboarding: fromOnboarding,
    app: app ?? this.app,
    userName: userName ?? this.userName,
    phoneNumber: phoneNumber ?? this.phoneNumber,
    identity: identity ?? this.identity,
    started: started ?? this.started,
    results: results ?? this.results,
    manual: manual,
  );
}

final easyAuthDraftProvider = NotifierProvider<EasyAuthFlow, EasyAuthDraft>(
  EasyAuthFlow.new,
);

class EasyAuthFlow extends Notifier<EasyAuthDraft> {
  @override
  EasyAuthDraft build() {
    // 로그아웃하면 들고 있던 값을 버린다.
    ref.watch(sessionProvider);
    return const EasyAuthDraft();
  }

  void begin({required bool fromOnboarding}) =>
      state = EasyAuthDraft(fromOnboarding: fromOnboarding);

  /// 05-C 직접 입력으로 만든 처방을 09 처방 내역 확인에 올린다. 간편인증 값은 쓰지 않는다.
  void reviewManual(
    Prescription prescription, {
    required bool fromOnboarding,
  }) => state = EasyAuthDraft(
    fromOnboarding: fromOnboarding,
    results: [prescription],
    manual: true,
  );

  void chooseApp(EasyAuthApp app) => state = state.copyWith(app: app);

  void requested({
    required String userName,
    required String phoneNumber,
    required String identity,
    required EasyAuthStarted started,
  }) => state = state.copyWith(
    userName: userName,
    phoneNumber: phoneNumber,
    identity: identity,
    started: started,
  );

  /// 불러오기가 끝나면 주민등록번호는 바로 지운다.
  void completed(List<Prescription> results) => state = EasyAuthDraft(
    fromOnboarding: state.fromOnboarding,
    app: state.app,
    results: results,
  );

  /// 09-B 「빼기」. 약이 하나도 안 남은 처방은 목록에서도 뺀다.
  void removeDrug(String prescriptionId, int index) {
    state = state.copyWith(
      results: [
        for (final item in state.results)
          if (item.id != prescriptionId)
            item
          else if (item.drugs.length > 1)
            Prescription(
              id: item.id,
              source: item.source,
              date: item.date,
              pharmacyName: item.pharmacyName,
              clinicName: item.clinicName,
              drugs: [...item.drugs]..removeAt(index),
            ),
      ],
    );
  }

  void clear() => state = const EasyAuthDraft();
}

/// 이번 실행에서 불러와 확인한 처방. 서버 저장 API가 없어 앱이 켜져 있는 동안만 보인다.
// TODO(api): 처방 저장 API(#55, #46)가 생기면 09에서 서버로 보내고 이 저장소는 없앤다.
final sessionPrescriptionsProvider =
    NotifierProvider<SessionPrescriptions, List<Prescription>>(
      SessionPrescriptions.new,
    );

class SessionPrescriptions extends Notifier<List<Prescription>> {
  @override
  List<Prescription> build() {
    ref.watch(sessionProvider);
    return const [];
  }

  /// 같은 날 같은 약국의 간편인증 처방은 새로 불러온 것으로 바꾼다. 최신순으로 둔다.
  /// 직접 입력은 약국이 없어 같은 날 여러 번 등록해도 서로 바꾸지 않는다.
  void addAll(List<Prescription> items) {
    bool same(Prescription a, Prescription b) =>
        a.source == PrescriptionSource.easyAuth &&
        b.source == PrescriptionSource.easyAuth &&
        a.date != null &&
        b.date != null &&
        a.date == b.date &&
        a.pharmacyName == b.pharmacyName;
    final kept = state.where((old) => !items.any((item) => same(old, item)));
    state = [...items, ...kept]
      ..sort((a, b) => comparePrescriptionDates(a.date, b.date));
  }
}
