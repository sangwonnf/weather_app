import 'package:flutter/cupertino.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../domain/entities/observation_provenance.dart';
import '../../domain/entities/weather.dart';
import '../../domain/entities/weather_warning.dart';
import '../background/scene_foreground.dart';
import 'glass_card.dart';
import 'weather_icon.dart';

/// 날씨 상세 정보 — 2×3 미니 타일과 강수/일출/일몰 요약 카드.
class WeatherDetailsCard extends StatelessWidget {
  final Weather weather;
  final SceneForeground fg;

  const WeatherDetailsCard({
    super.key,
    required this.weather,
    required this.fg,
  });

  @override
  Widget build(BuildContext context) {
    final hasStrongWindWarning = weather.weatherWarnings.any(
      (warning) =>
          warning.kind == WeatherWarningKind.strongWind ||
          warning.kind == WeatherWarningKind.typhoon,
    );
    final isStrongWind = (weather.windSpeed ?? 0) >= 9.0 || hasStrongWindWarning;
    final isExplicitNoPrecip =
        weather.precipitationTypeCode == 0 || weather.precipitationType == 'none';
    final hasPrecipitation =
        !isExplicitNoPrecip &&
        ((weather.precipitation != null && weather.precipitation! > 0) ||
            (weather.precipitationTypeCode != null &&
                weather.precipitationTypeCode != 0) ||
            (weather.precipitationType != 'none' &&
                weather.precipitationType != 'unknown'));
    final precipitationText = hasPrecipitation && weather.precipitation != null
        ? '${weather.precipitation!.toStringAsFixed(1)} mm'
        : null;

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
                  child: Text(
                    AppStrings.weatherDetails,
                    style: AppTextStyles.titleMedium.copyWith(
                      color: fg.textPrimary,
                    ),
                  ),
                ),
                if (precipitationText != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: fg.tileFill,
                      borderRadius: BorderRadius.circular(AppSizes.radiusFull),
                      border: Border.all(color: fg.tileBorder),
                    ),
                    child: Text(
                      '${AppStrings.precipitationAmount} $precipitationText',
                      style: AppTextStyles.labelSmall.copyWith(
                        color: AppColors.rainy,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Column(
              children: [
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _DetailTile(
                          fg: fg,
                          metric: WeatherDetailMetric.humidity,
                          iconColor: AppColors.rainy,
                          label: AppStrings.humidity,
                          value: weather.humidity == null ? '-' : '${weather.humidity}%',
                          progress: weather.humidity == null
                              ? null
                              : weather.humidity! / 100,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _DetailTile(
                          fg: fg,
                          metric: WeatherDetailMetric.windSpeed,
                          iconColor: fg.isDark ? fg.textSecondary : AppColors.grey700,
                          label: AppStrings.windSpeed,
                          value: formatWindDisplay(
                            weather.windSpeed,
                            weather.windDirection,
                          ),
                          badge: isStrongWind ? AppStrings.strongWindBadge : null,
                          badgeColor: AppColors.warning,
                          progress: weather.windSpeed == null
                              ? null
                              : weather.windSpeed! / 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _DetailTile(
                          fg: fg,
                          metric: WeatherDetailMetric.pressure,
                          iconColor: fg.isDark ? fg.textSecondary : AppColors.grey700,
                          label: AppStrings.pressure,
                          value: weather.pressure == null
                              ? '-'
                              : '${weather.pressure!.toStringAsFixed(0)} hPa',
                          badge:
                              weather.pressure != null &&
                                  weather.pressureProvenance ==
                                      ObservationProvenance.heuristicEstimated
                              ? AppStrings.estimatedBadge
                              : null,
                          progress: null,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _DetailTile(
                          fg: fg,
                          metric: WeatherDetailMetric.visibility,
                          iconColor: fg.isDark ? fg.textSecondary : AppColors.grey700,
                          label: AppStrings.visibility,
                          value: weather.visibility == null
                              ? '-'
                              : '${weather.visibility!.toStringAsFixed(1)} km',
                          badge:
                              weather.visibility != null &&
                                  weather.visibilityProvenance ==
                                      ObservationProvenance.heuristicEstimated
                              ? AppStrings.estimatedBadge
                              : null,
                          progress: weather.visibility == null
                              ? null
                              : weather.visibility! / 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _DetailTile(
                          fg: fg,
                          metric: WeatherDetailMetric.uvIndex,
                          iconColor: AppColors.sunny,
                          label: AppStrings.uvIndex,
                          value: weather.uvIndex == null ? '-' : '${weather.uvIndex}',
                          badge:
                              weather.uvIndex != null &&
                                  weather.uvProvenance ==
                                      ObservationProvenance.heuristicEstimated
                              ? AppStrings.estimatedBadge
                              : null,
                          progress: weather.uvIndex == null
                              ? null
                              : weather.uvIndex! / 11,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _DetailTile(
                          fg: fg,
                          metric: WeatherDetailMetric.feelsLike,
                          iconColor: AppColors.secondary,
                          label: AppStrings.feelsLike,
                          value: weather.feelsLike == null
                              ? '-'
                              : '${weather.feelsLike!.round()}°',
                          progress: weather.feelsLike == null
                              ? null
                              : normalizeFeelsLikeProgress(weather.feelsLike!),
                        ),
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

  /// Normalizes feels-like temperature across `[-20°C, 45°C]` -> `[0.0, 1.0]`.
  static double normalizeFeelsLikeProgress(double feelsLikeCelsius) {
    return ((feelsLikeCelsius + 20) / 65).clamp(0.0, 1.0).toDouble();
  }

  /// Formats 16-direction compass bearing + speed (`북서 3.2 m/s`).
  static String formatWindDisplay(double? windSpeed, int? windDirectionDeg) {
    if (windSpeed == null) return '-';
    final speedStr = '${windSpeed.toStringAsFixed(1)} m/s';
    if (windDirectionDeg == null) return speedStr;
    return '${windDirection16(windDirectionDeg)} $speedStr';
  }

  static String windDirection16(int degrees) {
    const directions = [
      '북',
      '북북동',
      '북동',
      '동북동',
      '동',
      '동남동',
      '남동',
      '남남동',
      '남',
      '남남서',
      '남서',
      '서남서',
      '서',
      '서북서',
      '북서',
      '북북서',
    ];
    final normalized = ((degrees % 360) + 360) % 360;
    final index = (normalized / 22.5).round() % 16;
    return directions[index];
  }
}

class WeatherSummaryCard extends StatelessWidget {
  final Weather weather;
  final SceneForeground fg;

  const WeatherSummaryCard({
    super.key,
    required this.weather,
    required this.fg,
  });

  @override
  Widget build(BuildContext context) {
    final isExplicitNoPrecip =
        weather.precipitationTypeCode == 0 || weather.precipitationType == 'none';
    final isPrecipitating =
        !isExplicitNoPrecip &&
        ((weather.precipitation != null && weather.precipitation! > 0) ||
            (weather.precipitationTypeCode != null &&
                weather.precipitationTypeCode != 0));
    final precipSubtitle = isPrecipitating && weather.precipitation != null
        ? '${weather.precipitation!.toStringAsFixed(1)} mm'
        : null;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSizes.screenPaddingH),
      child: GlassCard(
        radius: AppSizes.radiusXL,
        tint: fg.glassTint,
        borderColor: fg.glassBorder,
        padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
        child: IntrinsicHeight(
          child: Row(
            children: [
              Expanded(
                child: _SummaryColumn(
                  metric: WeatherDetailMetric.precipitationProbability,
                  iconColor: AppColors.rainy,
                  label: AppStrings.precipitationProbability,
                  value: weather.precipitationProbability == null
                      ? '-'
                      : '${weather.precipitationProbability}%',
                  subtitle: precipSubtitle,
                  fg: fg,
                ),
              ),
              Container(width: 1, color: fg.glassBorder),
              Expanded(
                child: _SummaryColumn(
                  metric: WeatherDetailMetric.sunrise,
                  iconColor: AppColors.sunrise,
                  label: AppStrings.sunrise,
                  value: _formatTime(weather.sunrise),
                  fg: fg,
                ),
              ),
              Container(width: 1, color: fg.glassBorder),
              Expanded(
                child: _SummaryColumn(
                  metric: WeatherDetailMetric.sunset,
                  iconColor: AppColors.sunrise,
                  label: AppStrings.sunset,
                  value: _formatTime(weather.sunset),
                  fg: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _formatTime(DateTime? dateTime) {
  if (dateTime == null) return '-';
  final hour = dateTime.hour.toString().padLeft(2, '0');
  final minute = dateTime.minute.toString().padLeft(2, '0');
  return '$hour:$minute';
}

class _DetailTile extends StatelessWidget {
  final SceneForeground fg;
  final WeatherDetailMetric metric;
  final Color iconColor;
  final String label;
  final String value;
  final String? badge;
  final Color? badgeColor;
  final double? progress;

  const _DetailTile({
    required this.fg,
    required this.metric,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.progress,
    this.badge,
    this.badgeColor,
  });

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 104),
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
        decoration: BoxDecoration(
          color: fg.tileFill,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: fg.tileBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                WeatherDetailIcon(
                  metric: metric,
                  size: 20,
                  fallbackColor: iconColor,
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.labelSmall.copyWith(
                      color: fg.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (badge != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: (badgeColor ?? fg.textTertiary).withValues(
                          alpha: 0.16,
                        ),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        badge!,
                        style: AppTextStyles.overline.copyWith(
                          fontSize: 10,
                          color: badgeColor ?? fg.textSecondary,
                        ),
                      ),
                    ),
                  ),
                Text(
                  value,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.titleMedium.copyWith(
                    color: fg.textPrimary,
                    letterSpacing: 0,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 7),
                if (progress == null)
                  const SizedBox(height: 6)
                else
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: SizedBox(
                      height: 6,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          ColoredBox(
                            color: AppColors.primary.withValues(alpha: 0.16),
                          ),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: FractionallySizedBox(
                              widthFactor: progress!.clamp(0.0, 1.0).toDouble(),
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      AppColors.primary.withValues(alpha: 0.55),
                                      AppColors.primary,
                                    ],
                                  ),
                                ),
                                child: const SizedBox.expand(),
                              ),
                            ),
                          ),
                        ],
                      ),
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

class _SummaryColumn extends StatelessWidget {
  final WeatherDetailMetric metric;
  final Color iconColor;
  final String label;
  final String value;
  final String? subtitle;
  final SceneForeground fg;

  const _SummaryColumn({
    required this.metric,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.fg,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 5,
            runSpacing: 2,
            children: [
              WeatherDetailIcon(
                metric: metric,
                size: 22,
                fallbackColor: iconColor,
              ),
              Text(
                label,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.labelMedium.copyWith(
                  color: fg.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            maxLines: 2,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.headlineMedium.copyWith(color: fg.textPrimary),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(
              subtitle!,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.labelSmall.copyWith(
                color: AppColors.rainy,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
