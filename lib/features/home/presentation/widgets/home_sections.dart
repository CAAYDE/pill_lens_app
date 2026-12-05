// 화면 1 홈의 부품: 촬영 카드(hero), 섹션 제목, 처방 카드, 최근 확인 기록 카드.

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../records/domain/medication_record.dart';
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

/// 최근 확인 기록 카드(1-d). 표지는 저장한 약의 낱알 사진 2x2(12/5 지호).
/// 사진은 복용 기록 목록(#103)의 약 정보 imageUrl이라 따로 부르지 않는다.
class HomeCheckRecordCard extends StatelessWidget {
  const HomeCheckRecordCard({
    super.key,
    required this.record,
    required this.onTap,
  });

  final MedicationRecord record;
  final VoidCallback onTap;

  /// 바꾼 제목이 있으면 그것, 없으면 확인 시각 두 줄.
  String get _title {
    if (record.title case final title?) return title;
    final at = record.takenAt;
    return '${at.year}년 ${at.month}월 ${at.day}일\n${at.hour}시 ${at.minute}분';
  }

  @override
  Widget build(BuildContext context) {
    return _CoverCard(
      title: _title,
      caption: '확인한 약 ${record.drugs.length}개',
      onTap: onTap,
      cover: ExcludeSemantics(
        child: RecordPhotoCover(
          imageUrls: [for (final drug in record.drugs) drug.drug?.imageUrl],
        ),
      ),
    );
  }
}

/// 기록 표지. 1개면 한 장 가득, 2개면 좌우 반씩, 3개 이상이면 2x2.
/// 5개 이상이면 넷째 칸에 「+N」(사진 3장 뒤 남은 수).
/// 넷째 칸을 사진으로 채우고 「+N」을 덮지 않는다. 사진 위에 글자를 얹으면 사진도 숫자도 둘 다
/// 안 보이고, 그 칸의 약이 저장된 약 중 하나인지 남은 수인지 헷갈린다.
class RecordPhotoCover extends StatelessWidget {
  const RecordPhotoCover({super.key, required this.imageUrls});

  /// 약마다 사진 주소. 사진이 없는 약은 null.
  final List<String?> imageUrls;

  static const _gap = 4.0;

  @override
  Widget build(BuildContext context) {
    final urls = imageUrls;
    if (urls.isEmpty) return const SizedBox.expand();
    if (urls.length == 1) return _CoverPhoto(url: urls.first);
    if (urls.length == 2) {
      return Row(
        spacing: _gap,
        children: [
          for (final url in urls) Expanded(child: _CoverPhoto(url: url)),
        ],
      );
    }
    final overflow = urls.length - 3;
    final cells = <Widget>[
      for (final url in urls.take(3)) _CoverPhoto(url: url),
      if (urls.length == 4)
        _CoverPhoto(url: urls[3])
      else if (overflow > 1)
        _MoreCell(count: overflow)
      else
        const SizedBox.expand(),
    ];
    return Column(
      spacing: _gap,
      children: [
        for (var row = 0; row < 2; row++)
          Expanded(
            child: Row(
              spacing: _gap,
              children: [
                for (var col = 0; col < 2; col++)
                  Expanded(child: cells[row * 2 + col]),
              ],
            ),
          ),
      ],
    );
  }
}

class _CoverPhoto extends StatelessWidget {
  const _CoverPhoto({required this.url});

  final String? url;

  @override
  Widget build(BuildContext context) {
    const placeholder = ColoredBox(
      color: AppColors.brandSurface,
      child: Center(
        child: Icon(Icons.medication_outlined, color: AppColors.iconMuted),
      ),
    );
    final url = this.url;
    if (url == null) return placeholder;
    // 낱알 사진은 앞뒷면이 나란한 가로 사진이라 잘라 내지 않고 칸 안에 다 보이게 둔다.
    // 칸에 꽉 차게(cover) 자르면 한쪽 면만 남는다. 각인이 있는 면이 잘려 나가면 무슨 약인지 못 알아본다.
    return ColoredBox(
      color: AppColors.brandSurface,
      child: Image.network(
        url,
        fit: BoxFit.contain,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (context, error, stack) => placeholder,
      ),
    );
  }
}

class _MoreCell extends StatelessWidget {
  const _MoreCell({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.primaryTint,
      child: Center(
        child: Text(
          '+$count',
          style: const TextStyle(
            fontFamily: _family,
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: AppColors.primary,
          ),
        ),
      ),
    );
  }
}
