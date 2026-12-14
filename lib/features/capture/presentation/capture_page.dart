// 화면 1-1 촬영, 1-1-0 카메라 권한 거부, 1-1-2c 이 알만 다시 찍기
// 찍거나 고른 사진은 1-1-1b(IdentifyingPage)에서 규격에 맞춰 바꾼 뒤 식별 API로 보낸다.
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/widgets/app_toast.dart';
import 'identifying_page.dart';

/// 기기의 카메라 목록. 테스트에서는 빈 목록으로 바꾼다(플러그인이 응답하지 않음).
final availableCamerasProvider =
    Provider<Future<List<CameraDescription>> Function()>(
      (ref) => availableCameras,
    );

class CapturePage extends ConsumerStatefulWidget {
  const CapturePage({super.key, this.retakeNumber});

  /// 결과 화면의 이 번호 알약만 다시 찍을 때(1-1-2c).
  final int? retakeNumber;

  @override
  ConsumerState<CapturePage> createState() => _CapturePageState();
}

enum _CameraStatus { starting, ready, denied, unavailable }

class _CapturePageState extends ConsumerState<CapturePage>
    with WidgetsBindingObserver {
  static const _background = Color(0xFF14171B);
  static const _frameColor = Color(0xFF2A2F36);

  CameraController? _controller;
  _CameraStatus _status = _CameraStatus.starting;
  FlashMode _flash = FlashMode.off;
  bool _busy = false;

  /// 권한 팝업이 떠도 앱이 잠깐 inactive가 되므로 겹쳐서 시작하지 않게 막는다.
  bool _starting = false;

  /// 식별 중 화면 등이 위에 올라와 있는지. 가려져 있으면 카메라를 놓는다
  /// (상태 표시줄의 카메라 사용 중 표시가 계속 켜져 있지 않게).
  bool _covered = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startCamera();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final current = ModalRoute.of(context)?.isCurrent ?? true;
    if (!current && !_covered) {
      _covered = true;
      _releaseCamera();
    } else if (current && _covered) {
      _covered = false;
      // 빌드 중이라 다음 프레임에 시작한다.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_covered && _controller == null) _startCamera();
      });
    }
  }

  /// build 직전에 부르므로 setState 없이 바꾸고, 미리보기가 빠진 뒤에 정리한다.
  void _releaseCamera() {
    final controller = _controller;
    if (controller == null) return;
    _controller = null;
    _status = _CameraStatus.starting;
    WidgetsBinding.instance.addPostFrameCallback((_) => controller.dispose());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    super.dispose();
  }

  /// 다른 앱(설정, 앨범)에 다녀오면 카메라를 놓았다가 다시 잡는다.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive) {
      final controller = _controller;
      if (controller == null) return;
      setState(() {
        _controller = null;
        _status = _CameraStatus.starting;
      });
      controller.dispose();
    } else if (state == AppLifecycleState.resumed &&
        !_covered &&
        _controller == null) {
      _startCamera();
    }
  }

  Future<void> _startCamera() async {
    if (_starting) return;
    _starting = true;
    setState(() => _status = _CameraStatus.starting);
    try {
      final cameras = await ref.read(availableCamerasProvider)();
      if (cameras.isEmpty) {
        if (mounted) setState(() => _status = _CameraStatus.unavailable);
        return;
      }
      final back = cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        back,
        // 네모로 자른 뒤에도 한 변이 2000px 가까이 남도록 가장 큰 해상도로 찍는다.
        ResolutionPreset.max,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );
      await controller.initialize();
      try {
        await controller.setFlashMode(_flash);
      } on CameraException {
        // 플래시가 없는 기기(에뮬레이터 등)는 그대로 둔다.
      }
      if (!mounted || _covered) {
        await controller.dispose();
        return;
      }
      await _controller?.dispose();
      setState(() {
        _controller = controller;
        _status = _CameraStatus.ready;
      });
    } on CameraException catch (error) {
      if (!mounted) return;
      setState(
        () => _status = error.code.startsWith('CameraAccess')
            ? _CameraStatus.denied
            : _CameraStatus.unavailable,
      );
    } on Object {
      // 카메라 플러그인이 없는 환경(웹 일부, 테스트) 등. 앨범으로 고르는 길은 남긴다.
      if (mounted) setState(() => _status = _CameraStatus.unavailable);
    } finally {
      _starting = false;
    }
  }

  Future<void> _toggleFlash() async {
    final controller = _controller;
    if (controller == null) return;
    final next = _flash == FlashMode.off ? FlashMode.always : FlashMode.off;
    try {
      await controller.setFlashMode(next);
      setState(() => _flash = next);
    } on CameraException {
      if (mounted) showAppToast(context, '이 기기에서는 플래시를 쓸 수 없어요');
    }
  }

  Future<void> _shoot() async {
    final controller = _controller;
    if (controller == null || _busy) return;
    setState(() => _busy = true);
    try {
      final file = await controller.takePicture();
      if (mounted) _open(file.path, fromCamera: true);
    } on CameraException {
      if (mounted) showAppToast(context, '사진을 찍지 못했어요. 다시 눌러 주세요');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickFromAlbum() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      // 크기, 형식 맞추기는 PhotoNormalizer가 한다. 여기서 줄이면 두 번 압축된다.
      final file = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (file != null && mounted) _open(file.path, fromCamera: false);
    } on Exception {
      if (mounted) showAppToast(context, '앨범을 열지 못했어요');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// 카메라 사진은 앱 캐시에 생긴 파일이라 읽은 뒤 지우고, 네모 밖은 잘라 낸다.
  void _open(String path, {required bool fromCamera}) {
    context.pushNamed(
      Routes.identifying,
      extra: IdentifyArgs(
        path: path,
        deleteAfterRead: fromCamera,
        cropToSquare: fromCamera,
        retakeNumber: widget.retakeNumber,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final retake = widget.retakeNumber;
    return Scaffold(
      backgroundColor: _background,
      body: SafeArea(
        child: Column(
          children: [
            _TopBar(
              title: retake == null ? '알약 촬영' : '$retake번 알약 다시 찍기',
              flashOn: _flash != FlashMode.off,
              onFlash: _status == _CameraStatus.ready ? _toggleFlash : null,
            ),
            Expanded(
              child: switch (_status) {
                _CameraStatus.denied ||
                _CameraStatus.unavailable => _CameraBlocked(
                  denied: _status == _CameraStatus.denied,
                  onRetry: _startCamera,
                  onAlbum: _pickFromAlbum,
                ),
                _ => _Viewfinder(
                  controller: _controller,
                  retake: retake != null,
                  busy: _busy,
                  onShoot: _shoot,
                  onAlbum: _pickFromAlbum,
                ),
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.title,
    required this.flashOn,
    required this.onFlash,
  });

  final String title;
  final bool flashOn;
  final VoidCallback? onFlash;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.close, color: AppColors.onBrand),
            tooltip: '닫기',
            onPressed: () => Navigator.maybePop(context),
          ),
          Expanded(
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(color: AppColors.onBrand),
            ),
          ),
          IconButton(
            icon: Icon(
              flashOn ? Icons.flash_on : Icons.flash_off,
              color: onFlash == null ? AppColors.iconMuted : AppColors.onBrand,
            ),
            tooltip: flashOn ? '플래시 끄기' : '플래시 켜기',
            onPressed: onFlash,
          ),
        ],
      ),
    );
  }
}

class _Viewfinder extends StatelessWidget {
  const _Viewfinder({
    required this.controller,
    required this.retake,
    required this.busy,
    required this.onShoot,
    required this.onAlbum,
  });

  final CameraController? controller;
  final bool retake;
  final bool busy;
  final VoidCallback onShoot;
  final VoidCallback onAlbum;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    const light = Color(0xFFD5D9DE);
    return Column(
      children: [
        const SizedBox(height: AppSpacing.s16),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s16,
            vertical: AppSpacing.s8,
          ),
          decoration: BoxDecoration(
            color: AppColors.bgSurface,
            borderRadius: BorderRadius.circular(AppRadius.full),
          ),
          child: Text(
            retake ? '이 알약 하나만 네모 안에 찍어 주세요' : '약들이 네모 안에 들어오게 찍어 주세요',
            style: textTheme.labelMedium,
          ),
        ),
        const SizedBox(height: AppSpacing.s20),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 36),
          child: AspectRatio(
            aspectRatio: 1,
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: _CapturePageState._frameColor,
                borderRadius: BorderRadius.circular(AppRadius.lg),
                border: Border.all(color: AppColors.onBrand, width: 2),
              ),
              child: _Preview(controller: controller),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.s20),
        Text(
          '각인이 위를 보면 더 정확해요',
          textAlign: TextAlign.center,
          style: textTheme.bodySmall?.copyWith(color: AppColors.onBrand),
        ),
        const Spacer(),
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.s32),
          child: Row(
            children: [
              Expanded(
                child: Center(
                  child: _RoundIconButton(
                    icon: Icons.photo_outlined,
                    label: '앨범에서 고르기',
                    onPressed: busy ? null : onAlbum,
                    color: light,
                  ),
                ),
              ),
              _ShutterButton(
                onPressed: busy || controller == null ? null : onShoot,
                busy: busy,
              ),
              const Expanded(child: SizedBox()),
            ],
          ),
        ),
      ],
    );
  }
}

class _Preview extends StatelessWidget {
  const _Preview({required this.controller});

  final CameraController? controller;

  @override
  Widget build(BuildContext context) {
    final controller = this.controller;
    final size = controller?.value.previewSize;
    if (controller == null || !controller.value.isInitialized || size == null) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.onBrand),
      );
    }
    // previewSize는 가로 기준이라 세로 화면에서는 뒤집어 네모를 꽉 채운다.
    return FittedBox(
      fit: BoxFit.cover,
      child: SizedBox(
        width: size.height,
        height: size.width,
        child: CameraPreview(controller),
      ),
    );
  }
}

class _ShutterButton extends StatelessWidget {
  const _ShutterButton({required this.onPressed, required this.busy});

  final VoidCallback? onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '찍기',
      child: GestureDetector(
        onTap: onPressed,
        child: Container(
          width: 76,
          height: 76,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.primary, width: 3),
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: onPressed == null && !busy
                  ? AppColors.lineInteractive
                  : AppColors.primary,
            ),
            child: busy
                ? const Padding(
                    padding: EdgeInsets.all(20),
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: AppColors.onBrand,
                    ),
                  )
                : null,
          ),
        ),
      ),
    );
  }
}

class _RoundIconButton extends StatelessWidget {
  const _RoundIconButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    required this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: Material(
        color: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: BorderSide(color: color.withValues(alpha: 0.6)),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: onPressed,
          child: SizedBox.square(
            dimension: 52,
            child: Icon(icon, color: color, semanticLabel: label),
          ),
        ),
      ),
    );
  }
}

/// 1-1-0. 카메라를 못 쓰면 앨범으로 고르는 길을 남긴다.
class _CameraBlocked extends StatelessWidget {
  const _CameraBlocked({
    required this.denied,
    required this.onRetry,
    required this.onAlbum,
  });

  final bool denied;
  final VoidCallback onRetry;
  final VoidCallback onAlbum;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    const muted = Color(0xFFB8BEC6);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.s20,
        AppSpacing.s32,
        AppSpacing.s20,
        AppSpacing.s24,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: AspectRatio(
              aspectRatio: 1,
              child: Container(
                padding: const EdgeInsets.all(AppSpacing.s20),
                decoration: BoxDecoration(
                  color: _CapturePageState._frameColor,
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  border: Border.all(color: AppColors.onBrand, width: 2),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: AppSpacing.s12,
                  children: [
                    const Icon(
                      Icons.no_photography_outlined,
                      color: AppColors.onBrand,
                      size: 40,
                    ),
                    Text(
                      '카메라를 쓸 수 없어요',
                      style: textTheme.titleLarge?.copyWith(
                        color: AppColors.onBrand,
                      ),
                    ),
                    Text(
                      denied
                          ? '설정에서 카메라 권한을 켜면 바로 찍을 수 있어요.\n앨범에 있는 사진을 골라도 돼요.'
                          : '카메라를 열지 못했어요.\n앨범에 있는 사진을 골라도 돼요.',
                      textAlign: TextAlign.center,
                      style: textTheme.bodySmall?.copyWith(color: muted),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.s24),
          Text(
            '카메라 권한은 알약을 찍을 때만 써요.',
            textAlign: TextAlign.center,
            style: textTheme.bodySmall?.copyWith(color: muted),
          ),
          const Spacer(),
          FilledButton(
            clipBehavior: Clip.none,
            onPressed: onRetry,
            child: const Text('카메라 다시 켜기'),
          ),
          const SizedBox(height: AppSpacing.s12),
          OutlinedButton(
            clipBehavior: Clip.none,
            onPressed: onAlbum,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.onBrand,
              side: const BorderSide(color: AppColors.onBrand),
            ),
            child: const Text('앨범에서 사진 고르기'),
          ),
        ],
      ),
    );
  }
}
