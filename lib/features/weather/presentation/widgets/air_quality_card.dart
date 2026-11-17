import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../domain/entities/air_quality.dart';
import '../background/scene_foreground.dart';
import 'glass_card.dart';

/// Hero pill badge summarizing overall Ministry of Environment air quality grade.
class AirQualityBadge extends StatelessWidget {
  final AirQuality? airQuality;
  final SceneForeground fg;

  const AirQualityBadge({
    super.key,
    required this.airQuality,
    required this.fg,
  });

  @override
  Widget build(BuildContext context) {
    final grade = airQuality?.overallGrade ?? AirQualityGrade.unavailable;
    final gradeColor = _colorForGrade(grade);
    final label = grade == AirQualityGrade.unavailable
        ? AppStrings.airQualitySummaryUnavailable
        : '${AppStrings.airQuality} ${_labelForGrade(grade)}';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: fg.glassTint,
        borderRadius: BorderRadius.circular(AppSizes.radiusFull),
        border: Border.all(color: fg.glassBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: gradeColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.labelMedium.copyWith(
                color: fg.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Detailed air quality glass card displaying PM10, PM2.5, and 4-level grades.
class AirQualityCard extends StatelessWidget {
  final AirQuality? airQuality;
  final SceneForeground fg;

  const AirQualityCard({
    super.key,
    required this.airQuality,
    required this.fg,
  });

  @override
  Widget build(BuildContext context) {
    final aq = airQuality ?? const AirQuality.unavailable();
    final overallGrade = aq.overallGrade;
    final overallColor = _colorForGrade(overallGrade);
    final overallLabel = _labelForGrade(overallGrade);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSizes.screenPaddingH),
      child: GlassCard(
        radius: AppSizes.radiusXL,
        tint: fg.glassTint,
        borderColor: fg.glassBorder,
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppStrings.airQuality,
                        style: AppTextStyles.titleMedium.copyWith(
                          color: fg.textPrimary,
                        ),
                      ),
                      if (aq.stationName != null && aq.stationName!.trim().isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            _formatStationSubtitle(
                              aq.stationName!,
                              aq.measuredAt,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.labelSmall.copyWith(
                              color: fg.textTertiary,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: overallColor.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(AppSizes.radiusFull),
                    border: Border.all(
                      color: overallColor.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Text(
                    overallLabel,
                    style: AppTextStyles.labelSmall.copyWith(
                      color: fg.isDark ? fg.textPrimary : overallColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: _AirQualityMetricTile(
                      fg: fg,
                      label: AppStrings.pm10Label,
                      value: aq.pm10,
                      grade: aq.pm10Grade,
                      maxScale: 150,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _AirQualityMetricTile(
                      fg: fg,
                      label: AppStrings.pm25Label,
                      value: aq.pm25,
                      grade: aq.pm25Grade,
                      maxScale: 75,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AirQualityMetricTile extends StatelessWidget {
  final SceneForeground fg;
  final String label;
  final int? value;
  final AirQualityGrade grade;
  final double maxScale;

  const _AirQualityMetricTile({
    required this.fg,
    required this.label,
    required this.value,
    required this.grade,
    required this.maxScale,
  });

  @override
  Widget build(BuildContext context) {
    final gradeColor = _colorForGrade(grade);
    final gradeLabel = _labelForGrade(grade);
    final progress = value == null ? null : (value! / maxScale).clamp(0.0, 1.0);

    return Container(
      constraints: const BoxConstraints(minHeight: 92),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: fg.tileFill,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: fg.tileBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.labelSmall.copyWith(
              color: fg.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                value == null ? '-' : '$value ${AppStrings.airQualityUnit}',
                style: AppTextStyles.titleMedium.copyWith(
                  color: fg.textPrimary,
                  letterSpacing: 0,
                ),
              ),
              Text(
                gradeLabel,
                style: AppTextStyles.labelSmall.copyWith(
                  color: fg.isDark ? fg.textSecondary : gradeColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 6,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(color: gradeColor.withValues(alpha: 0.18)),
                  if (progress != null)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: progress,
                        child: ColoredBox(color: gradeColor),
                      ),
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

Color _colorForGrade(AirQualityGrade grade) {
  switch (grade) {
    case AirQualityGrade.good:
      return AppColors.airQualityGood;
    case AirQualityGrade.moderate:
      return AppColors.airQualityModerate;
    case AirQualityGrade.bad:
      return AppColors.airQualityBad;
    case AirQualityGrade.veryBad:
      return AppColors.airQualityVeryBad;
    case AirQualityGrade.unavailable:
      return AppColors.airQualityUnavailable;
  }
}

String _formatStationSubtitle(String stationName, DateTime? measuredAt) {
  final base = '$stationName${AppStrings.airQualityStationSuffix}';
  if (measuredAt == null) return base;
  final hh = measuredAt.hour.toString().padLeft(2, '0');
  final mm = measuredAt.minute.toString().padLeft(2, '0');
  return '$base · $hh:$mm';
}

String _labelForGrade(AirQualityGrade grade) {
  switch (grade) {
    case AirQualityGrade.good:
      return AppStrings.airQualityGood;
    case AirQualityGrade.moderate:
      return AppStrings.airQualityModerate;
    case AirQualityGrade.bad:
      return AppStrings.airQualityBad;
    case AirQualityGrade.veryBad:
      return AppStrings.airQualityVeryBad;
    case AirQualityGrade.unavailable:
      return AppStrings.airQualityUnavailable;
  }
}
