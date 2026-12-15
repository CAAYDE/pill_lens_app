// 화면 3-1 프로필 수정, 3-1-b 이름 비었을 때
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../app/providers.dart';
import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/image/photo_normalizer.dart';
import '../../../core/network/api_error.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_header.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/profile_avatar.dart';
import '../../auth/presentation/session_controller.dart';
import 'login_method_row.dart';

final profilePhotoPickerProvider =
    Provider<Future<Uint8List?> Function(ImageSource)>((ref) {
      return (source) async {
        final file = await ImagePicker().pickImage(
          source: source,
          requestFullMetadata: false,
        );
        if (file == null) return null;
        final photo = await const PhotoNormalizer().normalize(
          file.path,
          cropToSquare: true,
        );
        return photo.bytes;
      };
    });

class ProfileEditPage extends ConsumerStatefulWidget {
  const ProfileEditPage({super.key});

  @override
  ConsumerState<ProfileEditPage> createState() => _ProfileEditPageState();
}

class _ProfileEditPageState extends ConsumerState<ProfileEditPage> {
  static const _maxNameLength = 20;

  late String _savedName = ref.read(meProvider).value?.name ?? '';
  late final _name = TextEditingController(text: _savedName);
  bool _saving = false;
  bool _picking = false;
  Uint8List? _preview;
  bool _remove = false;
  bool get _photoChanged => _preview != null || _remove;

  Future<void> _choosePhoto(bool hasPhoto) async {
    FocusScope.of(context).unfocus();
    final action = await showModalBottomSheet<_PhotoAction>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('프로필 사진', style: Theme.of(context).textTheme.titleMedium),
              for (final item in _PhotoAction.values)
                if (item != _PhotoAction.remove ||
                    _preview != null ||
                    (hasPhoto && !_remove))
                  ListTile(
                    leading: Icon(item.icon),
                    title: Text(item.label),
                    onTap: () => Navigator.pop(context, item),
                  ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || action == null || action == _PhotoAction.cancel) return;
    if (action == _PhotoAction.remove) {
      setState(() {
        _preview = null;
        _remove = hasPhoto;
      });
      return;
    }
    setState(() => _picking = true);
    try {
      final photo = await ref.read(profilePhotoPickerProvider)(
        action == _PhotoAction.camera
            ? ImageSource.camera
            : ImageSource.gallery,
      );
      if (!mounted || photo == null) return;
      setState(() {
        _preview = photo;
        _remove = false;
      });
    } on PhotoNormalizeException catch (e) {
      if (!mounted) return;
      showAppToast(
        context,
        e.failure == PhotoNormalizeFailure.tooLarge
            ? '5MB 이하의 사진을 선택해 주세요.'
            : '사진을 읽을 수 없어요. 다른 사진을 선택해 주세요.',
      );
    } on Exception {
      if (mounted) showAppToast(context, '사진을 가져오지 못했어요. 접근 권한을 확인해 주세요.');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final repository = ref.read(authRepositoryProvider);
    final name = _name.text.trim();
    var nameSaved = false;
    try {
      if (name != _savedName) {
        await repository.updateName(name);
        _savedName = name;
        nameSaved = true;
        if (!mounted) return;
        ref.invalidate(meProvider);
      }
      if (_preview != null) {
        await repository.uploadProfileImage(_preview!);
      } else if (_remove) {
        await repository.deleteProfileImage();
      }
      if (!mounted) return;
      if (_photoChanged) ref.invalidate(meProvider);
      showAppToast(context, _photoChanged ? '프로필을 저장했어요' : '이름을 바꿨어요');
      context.pop();
    } on ApiException catch (exception) {
      if (!mounted) return;
      showAppToast(
        context,
        nameSaved ? '이름은 저장됐어요. 사진 저장을 다시 시도해 주세요.' : exception.message,
      );
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final muted = textTheme.bodySmall?.copyWith(color: AppColors.textSecondary);
    final me = ref.watch(meProvider).value;
    final hasEmailLogin = me?.hasEmailLogin ?? false;

    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        backgroundColor: AppColors.bgSurface,
        appBar: const AppHeader(title: '프로필 수정', bordered: true),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.s24,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text('프로필과 계정을 관리해요', style: textTheme.titleLarge),
                        const SizedBox(height: 6),
                        Text(
                          hasEmailLogin
                              ? '사진과 이름을 바꾸고 비밀번호를 수정할 수 있어요.'
                              : '사진과 이름을 바꿀 수 있어요.',
                          style: muted,
                        ),
                        const SizedBox(height: AppSpacing.s20),
                        Center(
                          child: IconButton(
                            tooltip: '프로필 사진 변경',
                            onPressed: _saving || _picking || me == null
                                ? null
                                : () => _choosePhoto(
                                    me.profileImageUrl?.isNotEmpty ?? false,
                                  ),
                            icon: Stack(
                              children: [
                                ProfileAvatar(
                                  size: 104,
                                  url: _remove ? null : me?.profileImageUrl,
                                  preview: _preview,
                                ),
                                Positioned(
                                  right: 0,
                                  bottom: 0,
                                  child: CircleAvatar(
                                    radius: 19,
                                    backgroundColor: AppColors.bgSurface,
                                    child: CircleAvatar(
                                      radius: 17,
                                      backgroundColor: AppColors.primary,
                                      child: _picking
                                          ? const SizedBox.square(
                                              dimension: 16,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: Colors.white,
                                              ),
                                            )
                                          : const Icon(
                                              Icons.camera_alt_outlined,
                                              color: Colors.white,
                                              size: 20,
                                            ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.s20),
                        ValueListenableBuilder(
                          valueListenable: _name,
                          builder: (context, value, _) => AppTextField(
                            label: '이름',
                            controller: _name,
                            hint: '이름을 입력해 주세요',
                            errorText: value.text.trim().isEmpty
                                ? '이름을 1자 이상 입력해 주세요.'
                                : null,
                            maxLength: _maxNameLength,
                            autofillHints: const [AutofillHints.name],
                            textInputAction: TextInputAction.done,
                            enabled: !_saving,
                          ),
                        ),
                        if (me != null && me.loginMethods.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.s16),
                          Text('계정 정보', style: textTheme.labelMedium),
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.all(AppSpacing.s16),
                            decoration: BoxDecoration(
                              color: AppColors.brandSurface,
                              borderRadius: BorderRadius.circular(AppRadius.md),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              spacing: AppSpacing.s12,
                              children: [
                                Text('로그인 수단', style: muted),
                                for (final method in me.loginMethods)
                                  LoginMethodRow(
                                    method: method,
                                    style: textTheme.bodyMedium,
                                  ),
                                // 비밀번호는 이메일로 가입한 계정에만 있다.
                                if (hasEmailLogin)
                                  OutlinedButton(
                                    clipBehavior: Clip.none,
                                    onPressed: _saving
                                        ? null
                                        : () => context.pushNamed(
                                            Routes.passwordChange,
                                          ),
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: AppColors.bgSurface,
                                      minimumSize: const Size.fromHeight(48),
                                    ),
                                    child: const Text('비밀번호 수정'),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                Text(
                  '변경사항을 저장하면 마이페이지로 돌아가요.',
                  textAlign: TextAlign.center,
                  style: muted,
                ),
                const SizedBox(height: AppSpacing.s12),
                ValueListenableBuilder(
                  valueListenable: _name,
                  builder: (context, value, _) {
                    final name = value.text.trim();
                    return AppButton(
                      label: '저장하기',
                      loading: _saving,
                      onPressed:
                          _picking ||
                              _saving ||
                              name.isEmpty ||
                              (name == _savedName && !_photoChanged)
                          ? null
                          : _save,
                    );
                  },
                ),
                const SizedBox(height: AppSpacing.s16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

enum _PhotoAction {
  gallery('앨범에서 선택', Icons.photo_library_outlined),
  camera('카메라로 촬영', Icons.camera_alt_outlined),
  remove('기본 이미지로 변경', Icons.person_outline),
  cancel('취소', Icons.close);

  const _PhotoAction(this.label, this.icon);
  final String label;
  final IconData icon;
}
