import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../domain/entities/weather.dart';
import '../background/scene_foreground.dart';
import 'glass_card.dart';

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
            Text(
              AppStrings.weatherDetails,
              style: AppTextStyles.titleMedium.copyWith(color: fg.textPrimary),
            ),
            const SizedBox(height: 12),
            Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _DetailTile(
                        icon: CupertinoIcons.drop_fill,
                        iconColor: AppColors.rainy,
                        label: AppStrings.humidity,
                        value: weather.humidity == null ? '-' : '${weather.humidity}%',
                        progress: weather.humidity == null
                            ? null
                            : weather.humidity! / 100,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _DetailTile(
                        icon: CupertinoIcons.wind,
                        iconColor: AppColors.grey700,
                        label: AppStrings.windSpeed,
                        value: weather.windSpeed == null
                            ? '-'
                            : '${weather.windSpeed!.toStringAsFixed(1)} m/s',
                        progress: weather.windSpeed == null
                            ? null
                            : weather.windSpeed! / 20,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _DetailTile(
                        icon: CupertinoIcons.gauge,
                        iconColor: AppColors.grey700,
                        label: AppStrings.pressure,
                        value: weather.pressure == null
                            ? '-'
                            : '${weather.pressure!.toStringAsFixed(0)} hPa',
                        progress: null,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _DetailTile(
                        icon: CupertinoIcons.eye_fill,
                        iconColor: AppColors.grey700,
                        label: AppStrings.visibility,
                        value: weather.visibility == null
                            ? '-'
                            : '${weather.visibility!.toStringAsFixed(1)} km',
                        progress: weather.visibility == null
                            ? null
                            : weather.visibility! / 20,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _DetailTile(
                        icon: CupertinoIcons.sun_max_fill,
                        iconColor: AppColors.sunny,
                        label: AppStrings.uvIndex,
                        value: weather.uvIndex == null ? '-' : '${weather.uvIndex}',
                        progress: weather.uvIndex == null ? null : weather.uvIndex! / 11,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _DetailTile(
                        icon: CupertinoIcons.thermometer_sun,
                        iconColor: AppColors.secondary,
                        label: AppStrings.feelsLike,
                        value: weather.feelsLike == null
                            ? '-'
                            : '${weather.feelsLike!.round()}°',
                        progress: weather.feelsLike == null
                            ? null
                            : weather.feelsLike! / 40,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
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
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSizes.screenPaddingH),
      child: GlassCard(
        radius: AppSizes.radiusXL,
        tint: fg.glassTint,
        borderColor: fg.glassBorder,
        padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
        child: Row(
          children: [
            Expanded(
              child: _SummaryColumn(
                icon: CupertinoIcons.drop_fill,
                iconColor: AppColors.rainy,
                label: AppStrings.precipitationProbability,
                value: weather.precipitationProbability == null
                    ? '-'
                    : '${weather.precipitationProbability}%',
                fg: fg,
              ),
            ),
            Container(width: 1, height: 56, color: fg.glassBorder),
            Expanded(
              child: _SummaryColumn(
                icon: CupertinoIcons.sunrise_fill,
                iconColor: AppColors.sunrise,
                label: AppStrings.sunrise,
                value: _formatTime(weather.sunrise),
                fg: fg,
              ),
            ),
            Container(width: 1, height: 56, color: fg.glassBorder),
            Expanded(
              child: _SummaryColumn(
                icon: CupertinoIcons.sunset_fill,
                iconColor: AppColors.sunrise,
                label: AppStrings.sunset,
                value: _formatTime(weather.sunset),
                fg: fg,
              ),
            ),
          ],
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
  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;
  final double? progress;

  const _DetailTile({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.progress,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 104,
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: iconColor),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.labelSmall.copyWith(
                    color: AppColors.grey800,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const Spacer(),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.titleMedium.copyWith(
              color: AppColors.grey900,
              letterSpacing: 0,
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
                      color: AppColors.primary.withValues(alpha: 0.14),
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
    );
  }
}

class _SummaryColumn extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;
  final SceneForeground fg;

  const _SummaryColumn({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.fg,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: iconColor),
            const SizedBox(width: 6),
            Text(
              label,
              style: AppTextStyles.labelMedium.copyWith(
                color: fg.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          value,
          style: AppTextStyles.headlineMedium.copyWith(color: fg.textPrimary),
        ),
      ],
    );
  }
}
