// 화면 07-A/B/C 간편인증 요청, 08 인증 확인과 처방 불러오기, 08-a 시간이 지남
//
// 인증 요청을 보낸 뒤 완료 API를 부른다. 아직 승인 전이면 앞 호출이 끝나고 5초 뒤에 다시 부른다(#56).
// 요청 유효 시간(서버가 준 값, 지금 270초 = 4분 30초)이 지나면 08-a로 바꾼다.
// 처음에는 07(앱에서 확인해 주세요)을 보이고, 사용자가 간편인증 앱에 갔다가 돌아오면 08(불러오는 중)로 바꾼다.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/network/api_error.dart';
import '../../../../core/widgets/app_button.dart';
import '../../domain/prescription_import.dart';
import 'easy_auth_flow.dart';
import 'easy_auth_layout.dart';

enum _WaitStage { requested, loading, expired }

class EasyAuthWaitPage extends ConsumerStatefulWidget {
  const EasyAuthWaitPage({super.key});

  /// 승인 전이거나 일시적인 네트워크 오류일 때 다시 부르기까지 기다리는 시간(#56).
  static const pollGap = Duration(seconds: 5);

  @override
  ConsumerState<EasyAuthWaitPage> createState() => _EasyAuthWaitPageState();
}

class _EasyAuthWaitPageState extends ConsumerState<EasyAuthWaitPage> {
  late final AppLifecycleListener _lifecycle;
  Timer? _ticker;
  Timer? _nextPoll;

  _WaitStage _stage = _WaitStage.requested;
  int _elapsed = 0;
  int _limit = 270;
  bool _polling = false;
  bool _restarting = false;

  /// 화면을 떠났거나 끝났으면 더 부르지 않는다.
  bool _stopped = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () {
        if (_stage == _WaitStage.requested) {
          setState(() => _stage = _WaitStage.loading);
        }
      },
    );
    _begin();
  }

  @override
  void dispose() {
    _stopped = true;
    _ticker?.cancel();
    _nextPoll?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  /// 남은 시간을 세고 완료 호출을 시작한다. 시간은 Timer로 세서 테스트에서도 앞당길 수 있다.
  void _begin() {
    final started = ref.read(prescriptionImportDraftProvider).started;
    _limit = started?.expiresInSeconds ?? 270;
    _elapsed = 0;
    _stopped = false;
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _elapsed++);
      if (_elapsed >= _limit && !_polling) _expire();
    });
    _poll();
  }

  void _expire() {
    _ticker?.cancel();
    _nextPoll?.cancel();
    _stopped = true;
    if (mounted) setState(() => _stage = _WaitStage.expired);
  }

  Future<void> _poll() async {
    if (_stopped || !mounted) return;
    final draft = ref.read(prescriptionImportDraftProvider);
    final started = draft.started;
    if (started == null) return;
    _polling = true;
    try {
      final results = await ref
          .read(prescriptionImportRepositoryProvider)
          .complete(importId: started.importId, identity: draft.identity);
      if (_stopped || !mounted) return;
      _stopped = true;
      _ticker?.cancel();
      ref.read(prescriptionImportDraftProvider.notifier).completed(results);
      context.pushReplacementNamed(Routes.importReview);
    } on ApiException catch (exception) {
      if (_stopped || !mounted) return;
      switch (exception.code) {
        case ApiErrorCode.prescriptionAuthNotApproved:
        case ApiErrorCode.network:
          if (_elapsed >= _limit) {
            _expire();
          } else {
            _nextPoll = Timer(EasyAuthWaitPage.pollGap, _poll);
          }
        case ApiErrorCode.prescriptionImportExpired:
          _expire();
        case ApiErrorCode.prescriptionIdentityMismatch:
          _stopped = true;
          // 06-A로 돌아가서 정보가 다르다고 알린다(06-A-2).
          context.pop(true);
        default:
          _stopped = true;
          context.pushReplacementNamed(Routes.easyAuthFailed);
      }
    } finally {
      _polling = false;
    }
  }

  /// 08-a 「다시 요청」. 들고 있는 정보로 인증 요청을 새로 보낸다.
  Future<void> _restart() async {
    final draft = ref.read(prescriptionImportDraftProvider);
    setState(() => _restarting = true);
    try {
      final started = await ref
          .read(prescriptionImportRepositoryProvider)
          .start(
            app: draft.app!,
            userName: draft.userName,
            identity: draft.identity,
            phoneNumber: draft.phoneNumber,
          );
      ref
          .read(prescriptionImportDraftProvider.notifier)
          .requested(
            userName: draft.userName,
            phoneNumber: draft.phoneNumber,
            identity: draft.identity,
            started: started,
          );
      if (!mounted) return;
      setState(() => _stage = _WaitStage.requested);
      _begin();
    } on ApiException {
      if (mounted) context.pushReplacementNamed(Routes.easyAuthFailed);
    } finally {
      if (mounted) setState(() => _restarting = false);
    }
  }

  String get _limitLabel {
    final minutes = _limit ~/ 60;
    final seconds = _limit % 60;
    return seconds == 0 ? '$minutes분' : '$minutes분 $seconds초';
  }

  @override
  Widget build(BuildContext context) {
    final app =
        ref.watch(
          prescriptionImportDraftProvider.select((draft) => draft.app),
        ) ??
        EasyAuthApp.kakao;
    return switch (_stage) {
      _WaitStage.requested => _requested(context, app),
      _WaitStage.loading => _loading(context),
      _WaitStage.expired => _expired(context),
    };
  }

  /// 07-A/B/C.
  Widget _requested(BuildContext context, EasyAuthApp app) {
    final textTheme = Theme.of(context).textTheme;
    return EasyAuthLayout(
      headerTitle: '${app.label} 간편인증',
      title: '${app.label} 간편인증을\n이용해 주세요',
      description: '${app.label} 앱에서 인증 요청을 확인하고\n본인 확인을 완료해 주세요.',
      children: [
        Container(
          padding: const EdgeInsets.all(AppSpacing.s20),
          decoration: BoxDecoration(
            color: AppColors.brandSurface,
            borderRadius: BorderRadius.circular(AppRadius.lg),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.s12,
            children: [
              _AppMark(app: app),
              Text(
                '${app.label} 앱에서 인증 요청을 확인해 주세요',
                style: textTheme.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                '${app.label} 간편인증을 완료하면\n처방 정보를 불러와 알약 식별 후보를 좁혀요.',
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              _Note('인증 요청은 $_limitLabel 동안 유효해요.\n최근 1년 처방만 불러와요.'),
            ],
          ),
        ),
      ],
    );
  }

  /// 08.
  Widget _loading(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return EasyAuthLayout(
      headerTitle: '인증 확인하고 처방 불러오기',
      title: '본인 인증 후\n처방을 불러올게요',
      description: '선택한 수단으로 인증을 완료하면\n처방 정보를 자동으로 불러와요.',
      children: [
        ServiceInfoBox(
          title: '처방 내역 불러오기',
          children: [
            Semantics(
              label: '인증 기다리는 중',
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.full),
                child: LinearProgressIndicator(
                  value: (_elapsed / _limit).clamp(0, 1),
                  minHeight: 8,
                  color: AppColors.primary,
                  backgroundColor: AppColors.lineDefault,
                ),
              ),
            ),
            Text(
              '인증을 기다리고 있어요. $_limitLabel 안에 인증을 마쳐 주세요.\n'
              '최근 1년 처방만 불러와요. 조회 결과는 제공 범위에 따라 달라질 수 있어요.',
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// 08-a.
  Widget _expired(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return EasyAuthLayout(
      headerTitle: '인증 확인하고 처방 불러오기',
      title: '인증 시간이\n지났어요',
      description:
          '$_limitLabel 안에 인증이 확인되지 않았어요.\n'
          '다시 요청하면 인증 알림을 새로 보내요.',
      stepFilled: 2,
      children: [
        ServiceInfoBox(
          title: '처방 내역 불러오기',
          children: [
            Text(
              '인증 요청이 만료됐어요. 아직 불러온 처방은 없어요.',
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            AppButton(
              label: '다시 요청',
              loading: _restarting,
              onPressed: _restart,
            ),
          ],
        ),
      ],
    );
  }
}

class _AppMark extends StatelessWidget {
  const _AppMark({required this.app});

  final EasyAuthApp app;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final Widget mark = switch (app) {
      EasyAuthApp.kakao => SvgPicture.asset(
        'assets/icons/kakao_symbol.svg',
        width: 26,
        height: 26,
      ),
      // 토스 공식 심볼 PNG(easy_auth_start_pages.dart와 같은 파일).
      EasyAuthApp.toss => Image.asset(
        'assets/icons/toss_symbol.png',
        width: 26,
        height: 26,
      ),
      EasyAuthApp.naver => Text(
        'N',
        style: textTheme.headlineSmall?.copyWith(
          color: const Color(0xFF03C75A),
        ),
      ),
    };
    return Row(
      spacing: AppSpacing.s8,
      children: [
        mark,
        Text(app.label, style: textTheme.titleMedium),
      ],
    );
  }
}

class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.s12),
      decoration: BoxDecoration(
        color: AppColors.bgSurface,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.s8,
        children: [
          const Icon(
            Icons.shield_outlined,
            size: 18,
            color: AppColors.textSecondary,
          ),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: AppColors.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}
