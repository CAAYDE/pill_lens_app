// 화면 06-A 본인 정보 입력, 06-A-1 휴대폰 번호 오류, 06-A-2 정보 불일치, 06-A-3 하루 요청 한도
// 주민등록번호는 저장하지 않고 로그에도 남기지 않는다(메모리에서 인증 요청과 완료에만 쓴다).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/network/api_error.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_error_text.dart';
import '../../../../core/widgets/app_text_field.dart';
import 'easy_auth_flow.dart';
import 'easy_auth_layout.dart';
import 'identity_number_field.dart';

const invalidPhoneMessage = '휴대폰 번호를 확인해 주세요.';
const invalidIdentityMessage = '주민등록번호 앞 6자리와 뒤 7자리를 확인해 주세요.';

final _phonePattern = RegExp(r'^01[016789]\d{7,8}$');
final _identityPattern = RegExp(r'^\d{13}$');

String _digits(String text) => text.replaceAll(RegExp(r'\D'), '');

class EasyAuthIdentityPage extends ConsumerStatefulWidget {
  const EasyAuthIdentityPage({super.key});

  /// 07, 08에서 정보가 맞지 않아 돌아올 때 띄울 문구(06-A-2).
  static const mismatchMessage = '이름, 주민등록번호, 휴대폰 번호가 인증서와 같은지 확인해 주세요.';

  @override
  ConsumerState<EasyAuthIdentityPage> createState() =>
      _EasyAuthIdentityPageState();
}

class _EasyAuthIdentityPageState extends ConsumerState<EasyAuthIdentityPage> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _identityFront = TextEditingController();
  final _identityBack = TextEditingController();
  late final _form = Listenable.merge([
    _name,
    _phone,
    _identityFront,
    _identityBack,
  ]);

  // 주민등록번호 두 칸과 화면 아래 보안 키패드를 잇는다. 값은 위 두 컨트롤러에 그대로 들어간다.
  late final _identityKeypad = IdentityKeypadController(
    front: _identityFront,
    back: _identityBack,
  )..addListener(_onKeypadChanged);

  String? _phoneError;
  String? _identityError;

  /// 정보 불일치, 하루 한도처럼 칸 하나에 묶이지 않는 오류.
  String? _formError;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _identityFront.dispose();
    _identityKeypad.dispose();
    _identityBack.dispose();
    super.dispose();
  }

  // 키패드를 열고 닫을 때 아래 버튼 자리를 키패드로 바꾼다.
  void _onKeypadChanged() => setState(() {});

  Future<void> _submit() async {
    final phone = _digits(_phone.text);
    final identity = _identityFront.text + _identityBack.text;
    setState(() {
      _formError = null;
      _phoneError = _phonePattern.hasMatch(phone) ? null : invalidPhoneMessage;
      _identityError = _identityPattern.hasMatch(identity)
          ? null
          : invalidIdentityMessage;
    });
    if (_phoneError != null || _identityError != null) return;

    final draft = ref.read(prescriptionImportDraftProvider);
    setState(() => _busy = true);
    try {
      final started = await ref
          .read(prescriptionImportRepositoryProvider)
          .start(
            app: draft.app!,
            userName: _name.text.trim(),
            identity: identity,
            phoneNumber: phone,
          );
      ref
          .read(prescriptionImportDraftProvider.notifier)
          .requested(
            userName: _name.text.trim(),
            phoneNumber: phone,
            identity: identity,
            started: started,
          );
      if (!mounted) return;
      final mismatch = await context.pushNamed<bool>(Routes.easyAuthWait);
      // 07, 08에서 정보가 다르다고 돌아오면 이 화면에서 알려 준다.
      if (mismatch == true && mounted) {
        setState(() => _formError = EasyAuthIdentityPage.mismatchMessage);
      }
    } on ApiException catch (exception) {
      if (!mounted) return;
      switch (exception.code) {
        case ApiErrorCode.phoneInvalidNumber:
          setState(() => _phoneError = invalidPhoneMessage);
        case ApiErrorCode.prescriptionIdentityMismatch:
          setState(() => _formError = EasyAuthIdentityPage.mismatchMessage);
        case ApiErrorCode.prescriptionImportLimitExceeded:
        case ApiErrorCode.commonInvalidInput:
          setState(() => _formError = exception.message);
        default:
          context.pushReplacementNamed(Routes.easyAuthFailed);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = ref.watch(
      prescriptionImportDraftProvider.select((draft) => draft.app),
    );
    final muted = Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: AppColors.textSecondary);
    return AutofillGroup(
      child: EasyAuthLayout(
        headerTitle: '본인 확인',
        badge: app == null ? null : '${app.label} 간편인증',
        title: '본인 정보를 입력해 주세요',
        description: '간편인증 요청을 보내는 데 필요해요.',
        keypad: _identityKeypad.isOpen
            ? IdentityKeypad(controller: _identityKeypad)
            : null,
        bottom: [
          ListenableBuilder(
            listenable: _form,
            builder: (context, _) => AppButton(
              label: '인증 요청 보내기',
              loading: _busy,
              onPressed:
                  _name.text.trim().isEmpty ||
                      _phone.text.isEmpty ||
                      _identityFront.text.isEmpty ||
                      _identityBack.text.isEmpty
                  ? null
                  : _submit,
            ),
          ),
          const SizedBox(height: AppSpacing.s12),
          Text('주민등록번호는 저장하지 않고 인증에만 써요.\n하루 10번까지 요청할 수 있어요.', style: muted),
        ],
        children: [
          AppTextField(
            label: '이름',
            controller: _name,
            hint: '이름을 입력하세요',
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.name],
            enabled: !_busy,
          ),
          const SizedBox(height: AppSpacing.s16),
          AppTextField(
            label: '휴대폰 번호',
            controller: _phone,
            hint: '010-0000-0000',
            errorText: _phoneError,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.telephoneNumber],
            // 키보드의 다음을 누르면 주민등록번호 앞자리 키패드를 연다.
            onSubmitted: (_) => _identityKeypad.open(IdentityPart.front),
            enabled: !_busy,
          ),
          const SizedBox(height: AppSpacing.s16),
          IdentityNumberField(
            controller: _identityKeypad,
            errorText: _identityError,
            enabled: !_busy,
          ),
          if (_formError != null) ...[
            const SizedBox(height: AppSpacing.s16),
            AppErrorText(_formError!),
          ],
        ],
      ),
    );
  }
}
