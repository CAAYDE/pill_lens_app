import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/network/api_error.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_error_text.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../domain/auth_models.dart';
import 'auth_form_layout.dart';
import 'code_input.dart';

enum _CodeStatus { normal, mismatch, needsNewCode, limitReached }

/// 03-D 계열과 02-F-1이 같이 쓰는 인증번호 입력 화면.
class CodeVerifyView extends StatefulWidget {
  const CodeVerifyView({
    super.key,
    required this.headerTitle,
    required this.badge,
    required this.email,
    required this.submitLabel,
    required this.note,
    required this.initialCode,
    required this.onVerify,
    required this.onResend,
    this.now = DateTime.now,
  });

  final String headerTitle;
  final String badge;
  final String email;
  final String submitLabel;
  final String note;

  /// null이면 하루 발송 한도에 걸린 상태로 시작한다.
  final CodeSent? initialCode;

  /// 성공하면 다음 화면으로 넘기고, 실패는 ApiException으로 던진다.
  final Future<void> Function(String code) onVerify;
  final Future<CodeSent> Function() onResend;
  final DateTime Function() now;

  @override
  State<CodeVerifyView> createState() => _CodeVerifyViewState();
}

class _CodeVerifyViewState extends State<CodeVerifyView> {
  static const _codeLength = 6;
  static const _resendWait = Duration(seconds: 60);
  static const _expiredMessage = '인증 시간이 지났어요. 새 인증번호를 받아 주세요.';

  final _code = TextEditingController();
  late final Timer _ticker;

  // 메일 앱에 다녀와도 맞도록 남은 초를 세지 않고 끝나는 시각을 저장한다.
  DateTime _expiresAt = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _resendAt = DateTime.fromMillisecondsSinceEpoch(0);
  _CodeStatus _status = _CodeStatus.limitReached;
  String _needsNewCodeMessage = _expiredMessage;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final sent = widget.initialCode;
    if (sent != null) _applySent(sent);
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  @override
  void dispose() {
    _ticker.cancel();
    _code.dispose();
    super.dispose();
  }

  Duration get _timeLeft {
    final left = _expiresAt.difference(widget.now());
    return left.isNegative ? Duration.zero : left;
  }

  Duration get _resendLeft {
    final left = _resendAt.difference(widget.now());
    return left.isNegative ? Duration.zero : left;
  }

  bool get _canEnterCode =>
      _status == _CodeStatus.normal || _status == _CodeStatus.mismatch;

  void _tick() {
    if (!mounted) return;
    setState(() {
      if (_canEnterCode && _timeLeft == Duration.zero) {
        _showNeedsNewCode(_expiredMessage);
      }
    });
  }

  void _showNeedsNewCode(String message) {
    _status = _CodeStatus.needsNewCode;
    _needsNewCodeMessage = message;
    _code.clear();
  }

  void _applySent(CodeSent sent) {
    _status = _CodeStatus.normal;
    _expiresAt = widget.now().add(Duration(seconds: sent.expiresInSeconds));
    _resendAt = widget.now().add(_resendWait);
    // 메일 키가 없는 개발 서버용. 릴리스에서는 절대 채우지 않는다.
    _code.text = kDebugMode ? (sent.debugCode ?? '') : '';
  }

  Future<void> _runBusy(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verify() => _runBusy(() async {
    try {
      await widget.onVerify(_code.text);
    } on ApiException catch (exception) {
      if (mounted) _handleVerifyError(exception);
    }
  });

  void _handleVerifyError(ApiException exception) {
    switch (exception.code) {
      case ApiErrorCode.emailCodeMismatch:
        setState(() => _status = _CodeStatus.mismatch);
      case ApiErrorCode.emailCodeExpired:
      case ApiErrorCode.emailCodeNotRequested:
        setState(() => _showNeedsNewCode(_expiredMessage));
      case ApiErrorCode.emailTooManyAttempts:
        setState(() => _showNeedsNewCode(exception.message));
      default:
        showAppToast(context, exception.message);
    }
  }

  Future<void> _resend() => _runBusy(() async {
    try {
      final sent = await widget.onResend();
      if (mounted) setState(() => _applySent(sent));
    } on ApiException catch (exception) {
      if (mounted) _handleResendError(exception);
    }
  });

  void _handleResendError(ApiException exception) {
    switch (exception.code) {
      case ApiErrorCode.emailSendLimitExceeded:
        setState(() {
          _status = _CodeStatus.limitReached;
          _code.clear();
        });
      case ApiErrorCode.emailSendTooFrequent:
        setState(() => _resendAt = widget.now().add(_resendWait));
        showAppToast(context, exception.message);
      case ApiErrorCode.emailSendFailed:
        showAppToast(
          context,
          '메일을 보내지 못했어요',
          actionLabel: '다시 보내기',
          onAction: _resend,
        );
      default:
        showAppToast(context, exception.message);
    }
  }

  String _clock(Duration duration, {bool padMinutes = true}) {
    final minutes = duration.inMinutes.toString();
    final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
    return '${padMinutes ? minutes.padLeft(2, '0') : minutes}:$seconds';
  }

  String? get _errorMessage => switch (_status) {
    _CodeStatus.normal => null,
    _CodeStatus.mismatch => '인증번호가 맞지 않아요. 다시 확인해 주세요.',
    _CodeStatus.needsNewCode => _needsNewCodeMessage,
    _CodeStatus.limitReached => '오늘은 인증번호를 더 받을 수 없어요.',
  };

  String get _timeText => switch (_status) {
    _CodeStatus.normal => '남은 시간 ${_clock(_timeLeft)}',
    _CodeStatus.mismatch => '남은 시간 ${_clock(_timeLeft)}, 5번 틀리면 새로 받아야 해요',
    _CodeStatus.needsNewCode => '남은 시간 00:00',
    _CodeStatus.limitReached => '인증번호는 하루 5번까지 받을 수 있어요',
  };

  Widget _primaryButton() => switch (_status) {
    _CodeStatus.limitReached => const AppButton(
      label: '내일 다시 받을 수 있어요',
      onPressed: null,
    ),
    _CodeStatus.needsNewCode => AppButton(
      label: '인증번호 다시 받기',
      loading: _busy,
      onPressed: _resendLeft == Duration.zero ? _resend : null,
    ),
    _ => ValueListenableBuilder(
      valueListenable: _code,
      builder: (context, value, _) => AppButton(
        label: widget.submitLabel,
        loading: _busy,
        onPressed: value.text.length == _codeLength ? _verify : null,
      ),
    ),
  };

  Widget _resendRow(TextTheme textTheme) {
    final left = _resendLeft;
    if (left > Duration.zero) {
      return SizedBox(
        height: 44,
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(
            '${_clock(left, padMinutes: false)} 뒤에 인증번호를 다시 받을 수 있어요',
            style: textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
      );
    }
    return AuthLink(label: '인증번호 다시 받기', onPressed: _busy ? null : _resend);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final error = _errorMessage;
    return AuthFormLayout(
      headerTitle: widget.headerTitle,
      badge: widget.badge,
      title: '인증번호를 입력해 주세요',
      description: '입력한 이메일 주소로 6자리 인증번호를 보냈어요.',
      children: [
        Container(
          padding: const EdgeInsets.all(AppSpacing.s16),
          decoration: BoxDecoration(
            color: AppColors.brandSurface,
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: Text(widget.email, style: textTheme.labelMedium),
        ),
        const SizedBox(height: AppSpacing.s24),
        Text('인증번호 6자리', style: textTheme.labelMedium),
        const SizedBox(height: AppSpacing.s12),
        CodeInput(
          controller: _code,
          length: _codeLength,
          enabled: _canEnterCode && !_busy,
          hasError: _status == _CodeStatus.mismatch,
          onChanged: (_) {
            if (_status == _CodeStatus.mismatch) {
              setState(() => _status = _CodeStatus.normal);
            }
          },
        ),
        const SizedBox(height: AppSpacing.s12),
        if (error != null) ...[
          AppErrorText(error),
          const SizedBox(height: AppSpacing.s8),
        ],
        Text(
          _timeText,
          style: textTheme.bodySmall?.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: AppSpacing.s20),
        _primaryButton(),
        const SizedBox(height: AppSpacing.s8),
        if (_canEnterCode) _resendRow(textTheme),
        const SizedBox(height: AppSpacing.s16),
        AuthNote(widget.note),
      ],
    );
  }
}
