// 화면 1 홈의 부품: 촬영 카드(hero), 섹션 제목, 처방 카드, 최근 확인 기록 카드.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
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

/// 「처방 추가하기」 표지 바탕. 토큰에 없는 값이라 홈에서만 쓴다.
const _addCoverColor = Color(0xFFEEF0F3);

const _cardWidth = 150.0;

/// 홈 맨 위 촬영 카드. 틸에서 인디고로 내려가는 그라데이션은 로고와 이 카드에만 쓴다.
class HomeHeroCard extends StatelessWidget {
  const HomeHeroCard({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.xl);
    return Semantics(
      button: true,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          height: 250,
          decoration: BoxDecoration(
            borderRadius: radius,
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [AppColors.brandAccent, AppColors.primary],
              stops: [0, 0.65],
            ),
          ),
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: SvgPicture.asset(
                          'assets/icons/camera_hero.svg',
                          width: 28,
                          height: 28,
                        ),
                      ),
                      Container(
                        height: 30,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppColors.primaryPressed,
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: const Text(
                          '여러 알도 한 번에',
                          style: TextStyle(
                            fontFamily: _family,
                            fontSize: 14,
                            height: 20 / 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.onBrand,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Column(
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
                        '처방 없이도 촬영하고 식별할 수 있어요',
                        style: TextStyle(
                          fontFamily: _family,
                          fontSize: 16,
                          height: 24 / 16,
                          fontWeight: FontWeight.w400,
                          color: AppColors.onBrand,
                        ),
                      ),
                    ],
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
    required this.caption,
    required this.onTap,
    this.coverColor = AppColors.brandSurface,
  });

  final Widget cover;
  final String title;
  final String caption;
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
              Text(caption, style: _cardCaptionStyle),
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
      cover: Stack(
        children: [
          Positioned(
            left: 14,
            top: 14,
            child: Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.bgSurface,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: SvgPicture.asset(
                'assets/icons/clipboard.svg',
                width: 22,
                height: 22,
              ),
            ),
          ),
          Positioned(
            left: 14,
            top: 106,
            child: Text(
              '약 ${prescription.drugCount}개',
              style: _sectionTitleStyle,
            ),
          ),
        ],
      ),
    );
  }
}

/// 처방 카드 줄 끝의 「처방 추가하기」 카드.
class HomeAddPrescriptionCard extends StatelessWidget {
  const HomeAddPrescriptionCard({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _CoverCard(
      title: '처방 추가하기',
      caption: '촬영, 검색, 간편인증',
      onTap: onTap,
      coverColor: _addCoverColor,
      cover: Center(
        child: Stack(
          alignment: Alignment.center,
          children: [
            SvgPicture.asset('assets/icons/plus_bg.svg', width: 52, height: 52),
            const ExcludeSemantics(
              child: Text(
                '+',
                style: TextStyle(
                  fontFamily: _family,
                  fontSize: 32,
                  height: 40 / 32,
                  fontWeight: FontWeight.w500,
                  color: AppColors.primary,
                ),
              ),
            ),
          ],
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
                          '처방 등록하기',
                          style: TextStyle(
                            fontFamily: _family,
                            fontSize: 18,
                            height: 26 / 18,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          '촬영, 검색, 간편인증으로 등록할 수 있어요',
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

/// 최근 확인 기록 카드(1-d). 모르는 약이 있으면 점선 동그라미와 둘째 줄 문구로 함께 알린다.
class HomeCheckRecordCard extends StatelessWidget {
  const HomeCheckRecordCard({
    super.key,
    required this.record,
    required this.onTap,
  });

  final HomeCheckRecord record;
  final VoidCallback onTap;

  /// 표지에 들어가는 동그라미 수. 넘치면 모르는 약 자리를 먼저 남긴다.
  static const _maxDots = 4;

  String get _title {
    final at = record.takenAt;
    return '${at.year}년 ${at.month}월 ${at.day}일\n${at.hour}시 ${at.minute}분';
  }

  String get _caption => record.unknownCount == 0
      ? '${record.detectedCount}개 모두 식별'
      : '${record.detectedCount}개 중 ${record.identifiedCount}개 식별\n'
            '모르는 약 ${record.unknownCount}개';

  @override
  Widget build(BuildContext context) {
    final shownUnknown = math.min(record.unknownCount, _maxDots);
    final foundDots = math.min(record.identifiedCount, _maxDots - shownUnknown);

    return _CoverCard(
      title: _title,
      caption: _caption,
      onTap: onTap,
      cover: Stack(
        children: [
          Positioned(
            left: 14,
            top: 14,
            child: Text(
              '${record.takenAt.month}월 ${record.takenAt.day}일',
              style: const TextStyle(
                fontFamily: _family,
                fontSize: 20,
                height: 28 / 20,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          Positioned(
            left: 14,
            top: 110,
            child: ExcludeSemantics(
              child: Row(
                spacing: 5,
                children: [
                  for (var i = 0; i < foundDots; i++)
                    SvgPicture.asset(
                      'assets/icons/pill_found.svg',
                      width: 26,
                      height: 26,
                    ),
                  for (var i = 0; i < shownUnknown; i++)
                    Image.asset(
                      'assets/icons/pill_unknown.png',
                      width: 26,
                      height: 26,
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
