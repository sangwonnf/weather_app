import 'dart:math' as math;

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
    final gradeColor = _accentColorForGrade(grade, fg);
    final label = grade == AirQualityGrade.unavailable
        ? AppStrings.airQualitySummaryUnavailable
        : '${AppStrings.airQuality} ${_labelForGrade(grade)}';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: fg.glassTint,
        borderRadius: BorderRadius.circular(AppSizes.radiusFull),
        border: Border.all(color: fg.glassBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: gradeColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 7),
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

/// Detailed air quality glass card displaying PM10, PM2.5, and 4-level grades
/// with concentric radial arc rings modeled after the reference dashboard.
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
    final overallColor = _accentColorForGrade(overallGrade, fg);
    final overallLabel = _labelForGrade(overallGrade);
    final pm10Progress = aq.pm10 == null
        ? 0.0
        : (aq.pm10! / 150).clamp(0.06, 1.0).toDouble();
    final pm25Progress = aq.pm25 == null
        ? 0.0
        : (aq.pm25! / 75).clamp(0.06, 1.0).toDouble();
    final purityProgress = aq.pm10 == null && aq.pm25 == null
        ? 0.0
        : (1.0 - math.max(pm10Progress, pm25Progress) * 0.55)
              .clamp(0.18, 0.92)
              .toDouble();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSizes.screenPaddingH),
      child: GlassCard(
        radius: AppSizes.radiusXL,
        tint: fg.glassTint,
        borderColor: fg.glassBorder,
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppStrings.airQuality,
                        style: AppTextStyles.titleMedium.copyWith(
                          color: fg.textPrimary,
                          fontWeight: FontWeight.w700,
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
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: overallColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(AppSizes.radiusFull),
                    border: Border.all(
                      color: overallColor.withValues(alpha: 0.34),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: overallColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        overallLabel,
                        style: AppTextStyles.labelSmall.copyWith(
                          color: overallColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                SizedBox(
                  width: 112,
                  height: 112,
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: _ConcentricAirRingsPainter(
                        outerProgress: pm10Progress,
                        middleProgress: pm25Progress,
                        innerProgress: purityProgress,
                        outerColor: aq.pm10 == null
                            ? fg.accentButter.withValues(alpha: 0.25)
                            : _pm10RingColor(aq.pm10Grade, fg),
                        middleColor: aq.pm25 == null
                            ? fg.accentSage.withValues(alpha: 0.25)
                            : _pm25RingColor(aq.pm25Grade, fg),
                        innerColor: fg.capsuleMuted,
                        trackColor: fg.trackColor,
                      ),
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(22),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  overallLabel,
                                  style: AppTextStyles.titleMedium.copyWith(
                                    color: fg.textPrimary,
                                    fontWeight: FontWeight.w700,
                                    height: 1.1,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'AQI',
                                  style: AppTextStyles.overline.copyWith(
                                    fontSize: 9,
                                    letterSpacing: 0.8,
                                    color: fg.textTertiary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _AirQualityDotLegendRow(
                        fg: fg,
                        dotColor: _pm10RingColor(aq.pm10Grade, fg),
                        label: AppStrings.pm10Label,
                        value: aq.pm10,
                        grade: aq.pm10Grade,
                      ),
                      const SizedBox(height: 12),
                      _AirQualityDotLegendRow(
                        fg: fg,
                        dotColor: _pm25RingColor(aq.pm25Grade, fg),
                        label: AppStrings.pm25Label,
                        value: aq.pm25,
                        grade: aq.pm25Grade,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ConcentricAirRingsPainter extends CustomPainter {
  final double outerProgress;
  final double middleProgress;
  final double innerProgress;
  final Color outerColor;
  final Color middleColor;
  final Color innerColor;
  final Color trackColor;

  const _ConcentricAirRingsPainter({
    required this.outerProgress,
    required this.middleProgress,
    required this.innerProgress,
    required this.outerColor,
    required this.middleColor,
    required this.innerColor,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    const startAngle = math.pi * 0.72;
    const totalSweep = math.pi * 1.56;

    _drawRing(
      canvas,
      center: center,
      radius: size.width * 0.45,
      strokeWidth: 7.5,
      progress: outerProgress,
      color: outerColor,
      startAngle: startAngle,
      totalSweep: totalSweep,
    );
    _drawRing(
      canvas,
      center: center,
      radius: size.width * 0.355,
      strokeWidth: 7.5,
      progress: middleProgress,
      color: middleColor,
      startAngle: startAngle,
      totalSweep: totalSweep,
    );
    _drawRing(
      canvas,
      center: center,
      radius: size.width * 0.26,
      strokeWidth: 6.5,
      progress: innerProgress,
      color: innerColor,
      startAngle: startAngle,
      totalSweep: totalSweep,
    );
  }

  void _drawRing(
    Canvas canvas, {
    required Offset center,
    required double radius,
    required double strokeWidth,
    required double progress,
    required Color color,
    required double startAngle,
    required double totalSweep,
  }) {
    final rect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth,
    );

    if (progress <= 0) return;
    canvas.drawArc(
      rect,
      startAngle,
      totalSweep * progress.clamp(0.0, 1.0),
      false,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _ConcentricAirRingsPainter oldDelegate) {
    return oldDelegate.outerProgress != outerProgress ||
        oldDelegate.middleProgress != middleProgress ||
        oldDelegate.innerProgress != innerProgress ||
        oldDelegate.outerColor != outerColor ||
        oldDelegate.middleColor != middleColor ||
        oldDelegate.innerColor != innerColor;
  }
}

class _AirQualityDotLegendRow extends StatelessWidget {
  final SceneForeground fg;
  final Color dotColor;
  final String label;
  final int? value;
  final AirQualityGrade grade;

  const _AirQualityDotLegendRow({
    required this.fg,
    required this.dotColor,
    required this.label,
    required this.value,
    required this.grade,
  });

  @override
  Widget build(BuildContext context) {
    final gradeLabel = _labelForGrade(grade);
    final gradeColor = _accentColorForGrade(grade, fg);

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
      decoration: BoxDecoration(
        color: fg.tileFill,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: fg.tileBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.labelSmall.copyWith(
                    color: fg.textTertiary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            runSpacing: 2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                value == null ? '-' : '$value ${AppStrings.airQualityUnit}',
                style: AppTextStyles.titleMedium.copyWith(
                  color: fg.textPrimary,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              Text(
                gradeLabel,
                style: AppTextStyles.labelSmall.copyWith(
                  color: gradeColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

Color _pm10RingColor(AirQualityGrade grade, SceneForeground fg) {
  switch (grade) {
    case AirQualityGrade.bad:
    case AirQualityGrade.veryBad:
      return fg.accentCoral;
    case AirQualityGrade.good:
    case AirQualityGrade.moderate:
    case AirQualityGrade.unavailable:
      return fg.accentButter;
  }
}

Color _pm25RingColor(AirQualityGrade grade, SceneForeground fg) {
  switch (grade) {
    case AirQualityGrade.bad:
    case AirQualityGrade.veryBad:
      return fg.accentCoral;
    case AirQualityGrade.good:
    case AirQualityGrade.moderate:
    case AirQualityGrade.unavailable:
      return fg.accentSage;
  }
}

Color _accentColorForGrade(AirQualityGrade grade, SceneForeground fg) {
  switch (grade) {
    case AirQualityGrade.good:
      return fg.accentSage;
    case AirQualityGrade.moderate:
      return fg.accentButter;
    case AirQualityGrade.bad:
      return fg.accentCoral;
    case AirQualityGrade.veryBad:
      return AppColors.error;
    case AirQualityGrade.unavailable:
      return fg.textTertiary;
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
