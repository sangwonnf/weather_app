import 'package:flutter/material.dart';

import '../../../../core/constants/app_sizes.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../domain/entities/hourly_weather.dart';
import '../background/scene_foreground.dart';
import 'glass_card.dart';
import 'weather_icon.dart';

class HourlyForecastCard extends StatelessWidget {
  final List<HourlyWeather> forecast;
  final SceneForeground fg;
  final DateTime? now;

  const HourlyForecastCard({
    super.key,
    required this.forecast,
    required this.fg,
    this.now,
  });

  @override
  Widget build(BuildContext context) {
    final referenceNow = now ?? DateTime.now();
    final intervalLabel = _resolveIntervalLabel(forecast);
    final currentSlotIndex = _resolveCurrentSlotIndex(forecast, referenceNow);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSizes.screenPaddingH),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Flexible(
                child: Text(
                  AppStrings.hourlyForecast,
                  style: AppTextStyles.headlineSmall.copyWith(
                    color: fg.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: AppSizes.spaceS),
              Text(
                intervalLabel,
                style: AppTextStyles.labelSmall.copyWith(
                  color: fg.textTertiary,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSizes.spaceS),
          GlassCard(
            tint: fg.glassTint,
            borderColor: fg.glassBorder,
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 112),
              child: SizedBox(
                height: 112 * MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.5),
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  scrollDirection: Axis.horizontal,
                  itemCount: forecast.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (context, index) {
                    return _HourlyItem(
                      item: forecast[index],
                      fg: fg,
                      isCurrent: index == currentSlotIndex,
                    );
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Resolves the dynamic interval header (`1시간 간격` / `1~3시간 간격` / `3시간 간격`).
  static String _resolveIntervalLabel(List<HourlyWeather> forecast) {
    if (forecast.length < 2) return AppStrings.oneHourInterval;

    final diffs = <int>[];
    for (var i = 1; i < forecast.length; i++) {
      final minutes = forecast[i].time.difference(forecast[i - 1].time).inMinutes.abs();
      if (minutes > 0) diffs.add(minutes);
    }
    if (diffs.isEmpty) return AppStrings.oneHourInterval;

    final minDiff = diffs.reduce((a, b) => a < b ? a : b);
    final maxDiff = diffs.reduce((a, b) => a > b ? a : b);

    if (maxDiff <= 90) return AppStrings.oneHourInterval;
    if (minDiff >= 150) return AppStrings.threeHourInterval;
    return AppStrings.oneToThreeHourInterval;
  }

  /// Marks `'지금'` ONLY on the closest first slot within `±30m` of [referenceNow].
  static int? _resolveCurrentSlotIndex(
    List<HourlyWeather> forecast,
    DateTime referenceNow,
  ) {
    int? bestIndex;
    Duration? bestDistance;
    for (var i = 0; i < forecast.length; i++) {
      final distance = forecast[i].time.difference(referenceNow).abs();
      if (distance <= const Duration(minutes: 30)) {
        if (bestDistance == null || distance < bestDistance) {
          bestDistance = distance;
          bestIndex = i;
        }
      }
    }
    return bestIndex;
  }
}

class _HourlyItem extends StatelessWidget {
  final HourlyWeather item;
  final SceneForeground fg;
  final bool isCurrent;

  const _HourlyItem({
    required this.item,
    required this.fg,
    required this.isCurrent,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 58,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            isCurrent
                ? AppStrings.currentTime
                : '${item.time.hour.toString().padLeft(2, '0')}${AppStrings.hourSuffix}',
            style: AppTextStyles.labelSmall.copyWith(
              color: fg.textSecondary,
              fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w500,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 8),
          WeatherIcon(condition: item.condition, size: 24),
          const SizedBox(height: 5),
          Text(
            '${item.temperature.round()}°',
            style: AppTextStyles.titleSmall.copyWith(color: fg.textPrimary),
            maxLines: 1,
          ),
          const SizedBox(height: 1),
          Text(
            item.precipitationProbability == null
                ? '-'
                : '${item.precipitationProbability}%',
            style: AppTextStyles.labelSmall.copyWith(color: fg.textTertiary),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 1),
          Visibility(
            visible: item.precipitationAmount != null,
            maintainSize: true,
            maintainAnimation: true,
            maintainState: true,
            child: Text(
              item.precipitationAmount ?? '-',
              style: AppTextStyles.labelSmall.copyWith(
                color: fg.textTertiary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
