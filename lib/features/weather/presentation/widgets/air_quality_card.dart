import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../domain/entities/air_quality.dart';
import '../background/scene_foreground.dart';
import 'glass_card.dart';

// Local blue-key glass tokens for AirQualityCard inner surfaces and arcs.
const Color _lightPillFill = Color(0x99E8F3FF);
const Color _darkPillFill = Color(0x2B3B82F6);
const Color _lightTileFill = Color(0x66EDF5FF);
const Color _darkTileFill = Color(0x1C60A5FA);
const Color _lightTileBorder = Color(0x473B82F6);
const Color _darkTileBorder = Color(0x3660A5FA);
const Color _lightRingTrack = Color(0x212563EB);
const Color _darkRingTrack = Color(0x2660A5FA);
const Color _lightInnerRing = Color(0xFF93C5FD);
const Color _darkInnerRing = Color(0xB8BAE6FD);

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
    final gradeColor = _ringColorForGrade(grade, fg);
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
    final overallRingColor = _ringColorForGrade(overallGrade, fg);
    final overallLabel = _labelForGrade(overallGrade);
    final pm10RingColor = _ringColorForGrade(aq.pm10Grade, fg);
    final pm25RingColor = aq.pm25 != null && aq.pm25Grade == aq.pm10Grade
        ? _secondaryRingColorForGrade(aq.pm25Grade, fg)
        : _ringColorForGrade(aq.pm25Grade, fg);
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
                            formatAirStationSubtitle(
                              aq.stationName!,
                              aq.measuredAt,
                              distanceKm: aq.stationDistanceKm,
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
                    color: fg.isDark ? _darkPillFill : _lightPillFill,
                    borderRadius: BorderRadius.circular(AppSizes.radiusFull),
                    border: Border.all(
                      color: overallRingColor.withValues(
                        alpha: fg.isDark ? 0.45 : 0.36,
                      ),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: overallRingColor,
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
                        outerColor: pm10RingColor,
                        middleColor: pm25RingColor,
                        innerColor: fg.isDark ? _darkInnerRing : _lightInnerRing,
                        trackColor: fg.isDark ? _darkRingTrack : _lightRingTrack,
                      ),
                      child: Center(
                        child: Padding(
                          // Wider side inset keeps 4-char grades off the inner ring.
                          padding: const EdgeInsets.symmetric(
                            horizontal: 28,
                            vertical: 22,
                          ),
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
                                  AppStrings.airQualityIndexShort,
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
                        dotColor: pm10RingColor,
                        label: AppStrings.pm10Label,
                        value: aq.pm10,
                        grade: aq.pm10Grade,
                      ),
                      const SizedBox(height: 12),
                      _AirQualityDotLegendRow(
                        fg: fg,
                        dotColor: pm25RingColor,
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
        oldDelegate.innerColor != innerColor ||
        oldDelegate.trackColor != trackColor;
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
        color: fg.isDark ? _darkTileFill : _lightTileFill,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: fg.isDark ? _darkTileBorder : _lightTileBorder,
        ),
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

// Grade text accents (blue/green/orange/red) calibrated for WCAG AA on glass.
Color _accentColorForGrade(AirQualityGrade grade, SceneForeground fg) {
  switch (grade) {
    case AirQualityGrade.good:
      return fg.isDark ? AppColors.airQualityGoodOnDark : AppColors.airQualityGood;
    case AirQualityGrade.moderate:
      return fg.isDark
          ? AppColors.airQualityModerateOnDark
          : AppColors.airQualityModerate;
    case AirQualityGrade.bad:
      return fg.isDark ? AppColors.airQualityBadOnDark : AppColors.airQualityBad;
    case AirQualityGrade.veryBad:
      return fg.isDark ? AppColors.airQualityVeryBadOnDark : AppColors.airQualityVeryBad;
    case AirQualityGrade.unavailable:
      return fg.isDark
          ? AppColors.airQualityUnavailableOnDark
          : AppColors.airQualityUnavailable;
  }
}

// Vivid grade colors (AirKorea convention) for non-text arcs and indicator dots.
Color _ringColorForGrade(AirQualityGrade grade, SceneForeground fg) {
  switch (grade) {
    case AirQualityGrade.good:
      return fg.isDark ? const Color(0xFF38BDF8) : const Color(0xFF0EA5E9);
    case AirQualityGrade.moderate:
      return fg.isDark ? const Color(0xFF4ADE80) : const Color(0xFF16A34A);
    case AirQualityGrade.bad:
      return fg.isDark ? const Color(0xFFFB923C) : const Color(0xFFEA580C);
    case AirQualityGrade.veryBad:
      return fg.isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626);
    case AirQualityGrade.unavailable:
      return fg.isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8);
  }
}

// Lighter companion hue so PM2.5 stays distinct from PM10 when grades match.
Color _secondaryRingColorForGrade(AirQualityGrade grade, SceneForeground fg) {
  switch (grade) {
    case AirQualityGrade.good:
      return fg.isDark ? const Color(0xFF7DD3FC) : const Color(0xFF38BDF8);
    case AirQualityGrade.moderate:
      return fg.isDark ? const Color(0xFF86EFAC) : const Color(0xFF4ADE80);
    case AirQualityGrade.bad:
      return fg.isDark ? const Color(0xFFFDBA74) : const Color(0xFFFB923C);
    case AirQualityGrade.veryBad:
      return fg.isDark ? const Color(0xFFFCA5A5) : const Color(0xFFF87171);
    case AirQualityGrade.unavailable:
      return fg.isDark ? const Color(0xFF94A3B8) : const Color(0xFFCBD5E1);
  }
}

/// Islands and coasts can be tens of km from the nearest station; the distance
/// is shown from [_farStationKm] so the reading is not mistaken for local air.
const _farStationKm = 10.0;

@visibleForTesting
String formatAirStationSubtitle(
  String stationName,
  DateTime? measuredAt, {
  double? distanceKm,
}) {
  var base = '$stationName${AppStrings.airQualityStationSuffix}';
  if (distanceKm != null && distanceKm >= _farStationKm) {
    base = '$base · ${distanceKm.round()}km';
  }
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
