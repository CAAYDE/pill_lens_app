// 화면 1 홈의 부품: 촬영 카드(hero), 섹션 제목, 처방 카드, 최근 촬영 내역 카드.

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../capture/presentation/widgets/dashed_border.dart';
import '../../../records/domain/medication_record.dart';
import '../../../records/presentation/record_providers.dart';
import '../../domain/home_models.dart';

const _family = AppTextStyles.fontFamily;

const _sectionTitleStyle = TextStyle(
  fontFamily: _family,
  fontSize: 22,
  height: 30 / 22,
  fontWeight: FontWeight.w700,
  color: AppColors.textPrimary,
);
const _cardTitleStyle = TextStyle(
  fontFamily: _family,
  fontSize: 16,
  height: 22 / 16,
  fontWeight: FontWeight.w600,
  color: AppColors.textPrimary,
);
const _cardCaptionStyle = TextStyle(
  fontFamily: _family,
  fontSize: 14,
  height: 20 / 14,
  fontWeight: FontWeight.w400,
  color: AppColors.textSecondary,
);

const _cardWidth = 150.0;

/// 홈 맨 위 촬영 카드. 파란색에서 인디고로 내려가는 그라데이션은 로고와 이 카드에만 쓴다.
class HomeHeroCard extends StatelessWidget {
  const HomeHeroCard({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(36);
    return Semantics(
      button: true,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: radius,
            gradient: AppGradients.capture,
            boxShadow: const [
              BoxShadow(
                color: Color(0x243E3E93),
                offset: Offset(0, 10),
                blurRadius: 10,
                spreadRadius: -4,
              ),
            ],
          ),
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 250),
              margin: const EdgeInsets.all(2),
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(34),
                border: Border.all(color: const Color(0x66FFFFFF), width: 2),
              ),
              child: const Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                spacing: 24,
                children: [_CaptureHeader(), _CaptureLabel()],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CaptureHeader extends StatelessWidget {
  const _CaptureHeader();

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _GlassTile(
        size: 54,
        radius: 18,
        child: SvgPicture.asset(
          'assets/icons/camera_hero.svg',
          width: 36,
          height: 36,
          excludeFromSemantics: true,
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Align(
          alignment: Alignment.topRight,
          child: Container(
            margin: const EdgeInsets.only(top: 5),
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
            decoration: BoxDecoration(
              color: const Color(0x22FFFFFF),
              borderRadius: BorderRadius.circular(24),
            ),
            child: const Text(
              '여러 알도 한 번에',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: _family,
                fontSize: 14,
                height: 20 / 14,
                fontWeight: FontWeight.w600,
                color: AppColors.onBrand,
              ),
            ),
          ),
        ),
      ),
    ],
  );
}

class _CaptureLabel extends StatelessWidget {
  const _CaptureLabel();

  @override
  Widget build(BuildContext context) => const Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,
          children: [
            Text(
              '알약 촬영하기',
              style: TextStyle(
                fontFamily: _family,
                fontSize: 30,
                height: 38 / 30,
                fontWeight: FontWeight.w700,
                color: AppColors.onBrand,
              ),
            ),
            Text(
              '처방 없이도 촬영하고 식별해요',
              style: TextStyle(
                fontFamily: _family,
                fontSize: 16,
                height: 24 / 16,
                fontWeight: FontWeight.w500,
                color: Color(0xFFE2E9FF),
              ),
            ),
          ],
        ),
      ),
      SizedBox(width: 8),
      _GlassTile(
        size: 54,
        radius: 27,
        child: Icon(
          Icons.arrow_forward_rounded,
          size: 32,
          color: AppColors.onBrand,
        ),
      ),
    ],
  );
}

class _GlassTile extends StatelessWidget {
  const _GlassTile({
    required this.size,
    required this.radius,
    required this.child,
  });
  final double size;
  final double radius;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: const Color(0x29FFFFFF),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: const Color(0x4DFFFFFF), width: 1.5),
    ),
    child: child,
  );
}

/// 섹션 제목. [onTap]이 있으면 오른쪽 화살표가 붙고 누르면 전체 보기로 간다.
class HomeSectionTitle extends StatelessWidget {
  const HomeSectionTitle({super.key, required this.title, this.onTap});

  final String title;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          spacing: 2,
          children: [
            Flexible(child: Text(title, style: _sectionTitleStyle)),
            if (onTap != null)
              SvgPicture.asset(
                'assets/icons/chevron_right.svg',
                width: 22,
                height: 22,
              ),
          ],
        ),
      ),
    );
    if (onTap == null) return Semantics(header: true, child: row);
    return Semantics(
      header: true,
      button: true,
      hint: '전체 보기',
      child: InkWell(onTap: onTap, child: row),
    );
  }
}

/// 옆으로 넘기는 카드 줄.
class HomeCardRow extends StatelessWidget {
  const HomeCardRow({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: children,
      ),
    );
  }
}

/// 표지(150x150) 아래에 제목과 설명이 붙는 카드의 공통 틀.
class _CoverCard extends StatelessWidget {
  const _CoverCard({
    required this.cover,
    required this.title,
    this.caption,
    required this.onTap,
    this.coverColor = AppColors.brandSurface,
  });

  final Widget cover;
  final String title;
  final String? caption;
  final VoidCallback onTap;
  final Color coverColor;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        onTap: onTap,
        child: SizedBox(
          width: _cardWidth,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              Container(
                width: _cardWidth,
                height: _cardWidth,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: coverColor,
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                ),
                child: cover,
              ),
              Text(title, style: _cardTitleStyle),
              if (caption case final text?)
                Text(text, style: _cardCaptionStyle),
            ],
          ),
        ),
      ),
    );
  }
}

/// 처방 카드. 간편인증은 약국과 병원 이름, 촬영과 직접 입력은 등록 방식이 제목이다.
class HomePrescriptionCard extends StatelessWidget {
  const HomePrescriptionCard({
    super.key,
    required this.prescription,
    required this.onTap,
  });

  final HomePrescription prescription;
  final VoidCallback onTap;

  String get _title => switch (prescription.source) {
    PrescriptionSource.easyAuth => [
      prescription.pharmacyName,
      prescription.clinicName,
    ].whereType<String>().join('\n'),
    PrescriptionSource.photo => '처방전 촬영',
    PrescriptionSource.manual => '직접 입력',
  };

  String get _caption {
    final date = prescription.date;
    if (date == null) return '조제일 정보 없음';
    if (prescription.source == PrescriptionSource.easyAuth) {
      final month = date.month.toString().padLeft(2, '0');
      final day = date.day.toString().padLeft(2, '0');
      return '${date.year}.$month.$day 처방';
    }
    return '${date.month}월 ${date.day}일 등록';
  }

  @override
  Widget build(BuildContext context) {
    return _CoverCard(
      title: _title,
      caption: _caption,
      onTap: onTap,
      cover: _DrugCountCover(
        icon: 'assets/icons/clipboard.svg',
        count: prescription.drugCount,
      ),
    );
  }
}

class _DrugCountCover extends StatelessWidget {
  const _DrugCountCover({required this.icon, required this.count});

  final String icon;
  final int count;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.bgSurface,
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: SvgPicture.asset(
            icon,
            width: 22,
            height: 22,
            excludeFromSemantics: true,
          ),
        ),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text('약 ${count}개', style: _sectionTitleStyle),
          ),
        ),
      ],
    ),
  );
}

/// 등록 내역 맨 앞의 「약 추가하기」 카드.
class HomeAddPrescriptionCard extends StatelessWidget {
  const HomeAddPrescriptionCard({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _CoverCard(
      title: '약 추가하기',
      caption: '촬영, 검색, 간편인증',
      onTap: onTap,
      coverColor: Color.lerp(
        AppColors.brandSurface,
        AppColors.primaryTint,
        0.35,
      )!,
      cover: DashedBorder(
        radius: AppRadius.lg,
        color: AppColors.primary.withValues(alpha: 0.5),
        child: const Center(
          child: CircleAvatar(
            radius: 26,
            backgroundColor: AppColors.bgSurface,
            child: Icon(Icons.add_rounded, size: 32, color: AppColors.primary),
          ),
        ),
      ),
    );
  }
}

/// 1-b 처방이 없을 때 한 줄로 보이는 「처방 등록하기」 카드.
class HomeRegisterPrescriptionCard extends StatelessWidget {
  const HomeRegisterPrescriptionCard({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.lg);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Semantics(
        button: true,
        child: Material(
          color: AppColors.brandSurface,
          borderRadius: radius,
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                spacing: 14,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: AppColors.bgSurface,
                      shape: BoxShape.circle,
                    ),
                    child: const ExcludeSemantics(
                      child: Text(
                        '+',
                        style: TextStyle(
                          fontFamily: _family,
                          fontSize: 28,
                          height: 34 / 28,
                          fontWeight: FontWeight.w500,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 2,
                      children: [
                        Text(
                          '약 등록하기',
                          style: TextStyle(
                            fontFamily: _family,
                            fontSize: 18,
                            height: 26 / 18,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          '촬영·검색·간편인증으로 등록해요',
                          style: TextStyle(
                            fontFamily: _family,
                            fontSize: 15,
                            height: 22 / 15,
                            fontWeight: FontWeight.w400,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SvgPicture.asset(
                    'assets/icons/chevron_right_18.svg',
                    width: 18,
                    height: 18,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 최근 촬영 내역 카드. 날짜와 시각은 제목을 바꾼 뒤에도 표시한다.
class HomeCheckRecordCard extends StatelessWidget {
  const HomeCheckRecordCard({
    super.key,
    required this.record,
    required this.onTap,
  });

  final MedicationRecord record;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final date = formatTakenAt(record.takenAt, separator: '\n');
    return _CoverCard(
      title: record.title ?? date,
      caption: record.title == null ? null : date,
      onTap: onTap,
      cover: _DrugCountCover(
        icon: 'assets/icons/pill.svg',
        count: record.drugs.length,
      ),
    );
  }
}
