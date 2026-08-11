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
      child: Column(
        children: [
          GlassCard(
            radius: AppSizes.radiusXL,
            tint: fg.glassTint,
            borderColor: fg.glassBorder,
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '상세 정보',
                  style: AppTextStyles.titleMedium.copyWith(
                    color: fg.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                GridView.count(
                  crossAxisCount: 3,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                  childAspectRatio: 1.18,
                  children: [
                    _DetailTile(
                      icon: Icons.water_drop_rounded,
                      iconColor: AppColors.rainy,
                      label: AppStrings.humidity,
                      value: '${weather.humidity}%',
                      progress: weather.humidity / 100,
                    ),
                    _DetailTile(
                      icon: Icons.air_rounded,
                      iconColor: AppColors.grey700,
                      label: AppStrings.windSpeed,
                      value: '${weather.windSpeed.toStringAsFixed(1)} m/s',
                      progress: weather.windSpeed / 20,
                    ),
                    _DetailTile(
                      icon: Icons.compress_rounded,
                      iconColor: AppColors.grey700,
                      label: AppStrings.pressure,
                      value: '${weather.pressure.toStringAsFixed(0)} hPa',
                      progress: 0.48,
                    ),
                    _DetailTile(
                      icon: Icons.visibility_rounded,
                      iconColor: AppColors.grey700,
                      label: AppStrings.visibility,
                      value: '${weather.visibility.toStringAsFixed(1)} km',
                      progress: weather.visibility / 20,
                    ),
                    _DetailTile(
                      icon: Icons.wb_sunny_rounded,
                      iconColor: AppColors.sunny,
                      label: AppStrings.uvIndex,
                      value: '${weather.uvIndex}',
                      progress: weather.uvIndex / 11,
                    ),
                    _DetailTile(
                      icon: Icons.thermostat_rounded,
                      iconColor: AppColors.secondary,
                      label: AppStrings.feelsLike,
                      value: '${(weather.temperature + 2).round()}°',
                      progress: (weather.temperature + 2) / 40,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          GlassCard(
            radius: AppSizes.radiusXL,
            tint: fg.glassTint,
            borderColor: fg.glassBorder,
            padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 12),
            child: Row(
              children: [
                Expanded(
                  child: _SummaryColumn(
                    icon: Icons.water_drop_rounded,
                    iconColor: AppColors.rainy,
                    label: '강수 확률',
                    value: '${weather.precipitationProbability}%',
                    chipIcon: weather.precipitationType == 'none'
                        ? Icons.cloud_outlined
                        : Icons.water_drop_rounded,
                    fg: fg,
                  ),
                ),
                Container(width: 1, height: 72, color: fg.glassBorder),
                Expanded(
                  child: _SummaryColumn(
                    icon: Icons.wb_sunny_outlined,
                    iconColor: AppColors.sunrise,
                    label: '일출',
                    value: _formatTime(weather.sunrise),
                    chipIcon: Icons.wb_sunny_rounded,
                    fg: fg,
                  ),
                ),
                Container(width: 1, height: 72, color: fg.glassBorder),
                Expanded(
                  child: _SummaryColumn(
                    icon: Icons.wb_twilight_rounded,
                    iconColor: AppColors.sunrise,
                    label: '일몰',
                    value: _formatTime(weather.sunset),
                    chipIcon: Icons.nightlight_round,
                    fg: fg,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatTime(DateTime dateTime) {
    final hour = dateTime.hour.toString().padLeft(2, '0');
    final minute = dateTime.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
}

class _DetailTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;
  final double progress;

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
              letterSpacing: -0.6,
            ),
          ),
          const SizedBox(height: 7),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 6,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(color: const Color(0xFFDCE5F2)),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: progress.clamp(0.0, 1.0).toDouble(),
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
  final IconData chipIcon;
  final String? chipLabel;
  final SceneForeground fg;

  const _SummaryColumn({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.chipIcon,
    this.chipLabel,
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
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: iconColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(AppSizes.radiusFull),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(chipIcon, size: 12, color: iconColor),
              if (chipLabel != null) ...[
                const SizedBox(width: 4),
                Text(
                  chipLabel!,
                  style: AppTextStyles.labelSmall.copyWith(color: iconColor),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
