// 화면 05-C 약 직접 입력, 05-C-1 결과 없음
// 약품명 검색 API(`GET /api/catalog/search`)로 찾아 하나씩 담고, 09 처방 내역 확인으로 넘긴다.
// 약품명은 식약처 원문 그대로(#71), 형태 태그는 서버 문구 그대로(#79, #85), 판매 상태는 묶어서(#79).
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/network/api_error.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_confirm_dialog.dart';
import '../../../../core/widgets/app_header.dart';
import '../../../../core/widgets/step_bar.dart';
import '../../../catalog/domain/catalog_models.dart';
import '../../../catalog/presentation/catalog_providers.dart';
import '../../domain/prescription_models.dart';
import '../easy_auth/easy_auth_flow.dart';

class DrugSearchPage extends ConsumerStatefulWidget {
  const DrugSearchPage({super.key, this.fromOnboarding = false});

  /// 가입 직후 05에서 왔으면 단계 표시(3/3)를 보인다.
  final bool fromOnboarding;

  @override
  ConsumerState<DrugSearchPage> createState() => _DrugSearchPageState();
}

class _DrugSearchPageState extends ConsumerState<DrugSearchPage> {
  /// 서버 제한(1~50자).
  static const _maxLength = 50;
  static const _debounce = Duration(milliseconds: 300);

  final _controller = TextEditingController();
  Timer? _timer;
  String _query = '';
  final List<CatalogSearchItem> _added = [];

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String text) {
    _timer?.cancel();
    _timer = Timer(_debounce, () {
      if (mounted) setState(() => _query = text.trim());
    });
  }

  bool _isAdded(CatalogSearchItem item) =>
      _added.any((added) => added.itemSeq == item.itemSeq);

  void _toggle(CatalogSearchItem item) {
    // 추가를 누르면 키보드를 내려 결과가 가리지 않게.
    FocusScope.of(context).unfocus();
    setState(() {
      if (_isAdded(item)) {
        _added.removeWhere((added) => added.itemSeq == item.itemSeq);
      } else {
        _added.add(item);
      }
    });
  }

  void _register() {
    if (_added.isEmpty) return;
    final now = DateTime.now();
    final prescription = Prescription(
      id: 'manual-${now.microsecondsSinceEpoch}',
      source: PrescriptionSource.manual,
      // 직접 입력은 조제일이 없어 등록한 날을 쓴다.
      date: now,
      drugs: [
        for (final item in _added)
          PrescribedDrug(
            name: item.name,
            itemSeq: item.itemSeq,
            ingredients: item.ingredients.isEmpty
                ? null
                : item.ingredients.join(', '),
          ),
      ],
    );
    ref
        .read(prescriptionImportDraftProvider.notifier)
        .reviewEntered(prescription, fromOnboarding: widget.fromOnboarding);
    context.pushNamed(Routes.importReview);
  }

  /// 담은 약이 있을 때 뒤로 가기(헤더 ‹, 시스템 뒤로 가기)를 누르면 한 번 묻는다.
  /// 그냥 나가면 담은 약이 말없이 사라져서(12/3 에뮬레이터 확인).
  Future<void> _confirmLeave() async {
    final leave = await showAppConfirmDialog(
      context,
      title: '추가한 약을 두고 나갈까요?',
      message: '지금 나가면 추가한 약 ${_added.length}개가 사라져요.',
      confirmLabel: '나가기',
      destructive: true,
    );
    if (!leave || !mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _added.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: _scaffold(context),
    );
  }

  Widget _scaffold(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: AppColors.bgSurface,
      appBar: const AppHeader(title: '약 직접 입력'),
      // 빈 곳을 누르면 키보드를 내린다. 결과가 적어 스크롤되지 않는 화면에서는 끌기를 여기서 받는다.
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => FocusScope.of(context).unfocus(),
        onVerticalDragStart: (_) => FocusScope.of(context).unfocus(),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    // 결과를 스크롤하면 키보드를 내린다.
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.only(
                      top: AppSpacing.s12,
                      bottom: AppSpacing.s16,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (widget.fromOnboarding) ...[
                          const StepBar(filled: 3, total: 3),
                          const SizedBox(height: AppSpacing.s20),
                        ],
                        TextField(
                          controller: _controller,
                          onChanged: _onChanged,
                          textInputAction: TextInputAction.search,
                          onSubmitted: (text) {
                            _timer?.cancel();
                            setState(() => _query = text.trim());
                          },
                          inputFormatters: [
                            LengthLimitingTextInputFormatter(_maxLength),
                          ],
                          decoration: const InputDecoration(
                            hintText: '약품명을 입력하세요',
                            prefixIcon: Icon(Icons.search),
                          ),
                        ),
                        // 고른 약은 검색창 바로 밑에서 보이게(결과가 길어도 스크롤 없이).
                        const SizedBox(height: AppSpacing.s16),
                        Text(
                          '추가한 약 ${_added.length}개',
                          style: textTheme.labelMedium,
                        ),
                        if (_added.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.s8),
                          Wrap(
                            spacing: AppSpacing.s8,
                            runSpacing: AppSpacing.s8,
                            children: [
                              for (final item in _added)
                                InputChip(
                                  label: Text(item.name),
                                  onDeleted: () => _toggle(item),
                                  deleteButtonTooltipMessage: '빼기',
                                  backgroundColor: AppColors.primaryTint,
                                  side: BorderSide.none,
                                  shape: const StadiumBorder(),
                                ),
                            ],
                          ),
                        ],
                        const SizedBox(height: AppSpacing.s20),
                        if (_query.isNotEmpty)
                          _SearchResults(
                            query: _query,
                            isAdded: _isAdded,
                            onToggle: _toggle,
                          ),
                      ],
                    ),
                  ),
                ),
                AppButton(
                  label: '이 약들로 처방 등록',
                  onPressed: _added.isEmpty ? null : _register,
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

class _SearchResults extends ConsumerWidget {
  const _SearchResults({
    required this.query,
    required this.isAdded,
    required this.onToggle,
  });

  final String query;
  final bool Function(CatalogSearchItem item) isAdded;
  final ValueChanged<CatalogSearchItem> onToggle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final results = ref.watch(catalogSearchProvider(query));
    return switch (results) {
      AsyncData(:final value) when value.isEmpty => const _NoResults(),
      AsyncData(:final value) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.s12,
        children: [
          for (final item in value)
            _ResultCard(
              item: item,
              added: isAdded(item),
              onToggle: () => onToggle(item),
            ),
        ],
      ),
      AsyncError(:final error) => _SearchFailed(
        message: error is ApiException ? error.message : '잠시 후 다시 시도해 주세요',
        onRetry: () => ref.invalidate(catalogSearchProvider(query)),
      ),
      _ => const Padding(
        padding: EdgeInsets.symmetric(vertical: AppSpacing.s24),
        child: Center(child: CircularProgressIndicator()),
      ),
    };
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({
    required this.item,
    required this.added,
    required this.onToggle,
  });

  final CatalogSearchItem item;
  final bool added;
  final VoidCallback onToggle;

  /// 「추가됨」 기준 폭(Figma 05-C 76).
  static const _toggleWidth = 76.0;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final tags = [?item.formLabel, ?item.saleStatus.tagLabel];
    return Container(
      padding: const EdgeInsets.all(AppSpacing.s16),
      // 테두리 없이 가장 연한 바탕으로만 구분. 추가돼도 카드 모양은 그대로(고른 약은 위 칩에서 보임).
      decoration: BoxDecoration(
        color: AppColors.brandSurface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Row(
        spacing: AppSpacing.s12,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.s4,
              children: [
                Text(item.name, style: textTheme.labelMedium),
                if (item.company != null)
                  Text(
                    item.company!,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                if (tags.isNotEmpty)
                  Wrap(
                    spacing: AppSpacing.s4,
                    runSpacing: AppSpacing.s4,
                    children: [
                      for (final (i, tag) in tags.indexed)
                        _Tag(
                          text: tag,
                          filled: i == 0 && item.formLabel != null,
                        ),
                    ],
                  ),
              ],
            ),
          ),
          // 「추가」와 「추가됨」이 같은 폭이라 눌러도 카드가 흔들리지 않는다.
          Semantics(
            button: true,
            label: added ? '${item.name} 빼기' : '${item.name} 추가',
            excludeSemantics: true,
            child: SizedBox(
              width: _toggleWidth,
              child: added
                  ? FilledButton.tonal(
                      clipBehavior: Clip.none,
                      onPressed: onToggle,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(_toggleWidth, 44),
                        padding: EdgeInsets.zero,
                        backgroundColor: AppColors.primaryTint,
                        foregroundColor: AppColors.primary,
                      ),
                      child: const Text('추가됨'),
                    )
                  : OutlinedButton(
                      clipBehavior: Clip.none,
                      onPressed: onToggle,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(_toggleWidth, 44),
                        padding: EdgeInsets.zero,
                        backgroundColor: AppColors.bgSurface,
                        foregroundColor: AppColors.textPrimary,
                        side: const BorderSide(color: AppColors.lineDefault),
                      ),
                      child: const Text('추가'),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 형태 태그는 채운 칸, 판매 상태 태그는 테두리만.
class _Tag extends StatelessWidget {
  const _Tag({required this.text, required this.filled});

  final String text;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: filled ? AppColors.primaryTint : AppColors.bgSurface,
        borderRadius: BorderRadius.circular(6),
        border: filled ? null : Border.all(color: AppColors.lineInteractive),
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(fontSize: 14),
      ),
    );
  }
}

/// 05-C-1.
class _NoResults extends StatelessWidget {
  const _NoResults();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s16,
        vertical: AppSpacing.s24,
      ),
      decoration: BoxDecoration(
        color: AppColors.bgPage,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Column(
        spacing: AppSpacing.s4,
        children: [
          Text('검색 결과가 없어요.', style: textTheme.labelMedium),
          Text(
            '처방전에 적힌 약품명 그대로 입력해 보세요.',
            textAlign: TextAlign.center,
            style: textTheme.bodySmall?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchFailed extends StatelessWidget {
  const _SearchFailed({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.s16),
      decoration: BoxDecoration(
        color: AppColors.bgPage,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(message, style: Theme.of(context).textTheme.bodySmall),
          ),
          TextButton(
            onPressed: onRetry,
            // 테마의 버튼은 가로를 꽉 채워서 한 줄 안에서는 크기를 따로 준다.
            style: TextButton.styleFrom(minimumSize: const Size(64, 44)),
            child: const Text('다시 시도'),
          ),
        ],
      ),
    );
  }
}
