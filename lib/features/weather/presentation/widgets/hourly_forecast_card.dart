import 'package:flutter/material.dart';

import '../../../../core/constants/app_sizes.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../domain/entities/hourly_weather.dart';
import '../background/scene_foreground.dart';
import '../background/weather_scene.dart';
import 'card_precipitation_cap.dart';
import 'glass_card.dart';
import 'weather_icon.dart';

class HourlyForecastCard extends StatelessWidget {
  final List<HourlyWeather> forecast;
  final SceneForeground fg;
  final DateTime? now;
  final PrecipitationKind precipitationKind;
  final double? windSpeed;
  final DateTime? sunrise;
  final DateTime? sunset;
  final bool powerSave;

  const HourlyForecastCard({
    super.key,
    required this.forecast,
    required this.fg,
    this.now,
    this.precipitationKind = PrecipitationKind.none,
    this.windSpeed,
    this.sunrise,
    this.sunset,
    this.powerSave = false,
  });

  @override
  Widget build(BuildContext context) {
    final referenceNow = now ?? DateTime.now();
    final intervalLabel = _resolveIntervalLabel(forecast);
    final currentSlotIndex = _resolveCurrentSlotIndex(forecast, referenceNow);
    final tempRange = _resolveTempRange(forecast);
    final hasAnyPrecipitationAmount = forecast.any(
      (slot) => slot.precipitationAmount != null,
    );
    final textScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.5);
    final listHeight = (hasAnyPrecipitationAmount
        ? 62.0 + 86.0 * textScale
        : 60.0 + 66.0 * textScale);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSizes.screenPaddingH),
      child: CardPrecipitationCap(
        precipitationKind: precipitationKind,
        windSpeed: windSpeed,
        fg: fg,
        radius: AppSizes.radiusXL,
        powerSave: powerSave,
        child: GlassCard(
          radius: AppSizes.radiusXL,
          tint: fg.glassTint,
          borderColor: fg.glassBorder,
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppStrings.hourlyForecast,
                          style: AppTextStyles.titleMedium.copyWith(
                            color: fg.textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          intervalLabel,
                          style: AppTextStyles.labelSmall.copyWith(
                            color: fg.textTertiary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSizes.spaceS),
                  if (tempRange != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: fg.tileFill,
                        borderRadius: BorderRadius.circular(AppSizes.radiusFull),
                        border: Border.all(color: fg.tileBorder),
                      ),
                      child: Text(
                        '${tempRange.$1.round()}° ~ ${tempRange.$2.round()}°',
                        style: AppTextStyles.labelSmall.copyWith(
                          color: fg.accentButter,
                          fontWeight: FontWeight.w600,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              ConstrainedBox(
                constraints: BoxConstraints(minHeight: listHeight),
                child: SizedBox(
                  height: listHeight,
                  child: ListView.separated(
                    padding: EdgeInsets.zero,
                    scrollDirection: Axis.horizontal,
                    itemCount: forecast.length,
                    separatorBuilder: (_, index) {
                      final current = forecast[index].time;
                      final next = forecast[index + 1].time;
                      if (_isDifferentDay(current, next)) {
                        return _DayBoundarySeparator(
                          label: _resolveDayBoundaryLabel(next, referenceNow),
                          fg: fg,
                        );
                      }
                      return const SizedBox(width: 8);
                    },
                    itemBuilder: (context, index) {
                      final slot = forecast[index];
                      return _HourlyItem(
                        item: slot,
                        fg: fg,
                        isCurrent: index == currentSlotIndex,
                        isNight: _isNightSlot(
                          slot.time,
                          sunrise: sunrise,
                          sunset: sunset,
                        ),
                        showPrecipitationAmountRow: hasAnyPrecipitationAmount,
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static bool _isNightSlot(
    DateTime slotTime, {
    DateTime? sunrise,
    DateTime? sunset,
  }) {
    if (sunrise != null && sunset != null) {
      final slotMinutes = slotTime.hour * 60 + slotTime.minute;
      final sunriseMinutes = sunrise.hour * 60 + sunrise.minute;
      final sunsetMinutes = sunset.hour * 60 + sunset.minute;
      if (sunriseMinutes < sunsetMinutes) {
        return slotMinutes < sunriseMinutes || slotMinutes >= sunsetMinutes;
      }
    }
    return slotTime.hour < 6 || slotTime.hour >= 19;
  }

  static bool _isDifferentDay(DateTime a, DateTime b) {
    return a.year != b.year || a.month != b.month || a.day != b.day;
  }

  static String _resolveDayBoundaryLabel(DateTime nextTime, DateTime referenceNow) {
    final today = DateTime(referenceNow.year, referenceNow.month, referenceNow.day);
    final target = DateTime(nextTime.year, nextTime.month, nextTime.day);
    final diffDays = target.difference(today).inDays;
    if (diffDays == 1) return AppStrings.tomorrow;
    if (diffDays == 2) return AppStrings.dayAfterTomorrow;
    return '${nextTime.month}/${nextTime.day}';
  }

  static (double, double)? _resolveTempRange(List<HourlyWeather> forecast) {
    if (forecast.isEmpty) return null;
    var minTemp = forecast.first.temperature;
    var maxTemp = forecast.first.temperature;
    for (final slot in forecast) {
      if (slot.temperature < minTemp) minTemp = slot.temperature;
      if (slot.temperature > maxTemp) maxTemp = slot.temperature;
    }
    return (minTemp, maxTemp);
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
  final bool isNight;
  final bool showPrecipitationAmountRow;

  const _HourlyItem({
    required this.item,
    required this.fg,
    required this.isCurrent,
    required this.isNight,
    required this.showPrecipitationAmountRow,
  });

  @override
  Widget build(BuildContext context) {
    final pop = item.precipitationProbability;
    final hasRainChance = pop != null && pop >= 30;

    return Container(
      width: 58,
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
      decoration: BoxDecoration(
        color: isCurrent ? fg.tileFill : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        border: isCurrent ? Border.all(color: fg.tileBorder) : null,
      ),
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
          WeatherIcon(condition: item.condition, size: 24, isNight: isNight),
          const SizedBox(height: 8),
          Text(
            '${item.temperature.round()}°',
            style: AppTextStyles.titleSmall.copyWith(
              color: fg.textPrimary,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
            maxLines: 1,
          ),
          const SizedBox(height: 3),
          Text(
            pop == null ? '-' : '$pop%',
            style: AppTextStyles.labelSmall.copyWith(
              color: hasRainChance ? fg.accentSage : fg.textTertiary,
              fontWeight: hasRainChance ? FontWeight.w600 : FontWeight.w500,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          if (showPrecipitationAmountRow) ...[
            const SizedBox(height: 2),
            Visibility(
              visible: item.precipitationAmount != null,
              maintainSize: true,
              maintainAnimation: true,
              maintainState: true,
              child: Text(
                item.precipitationAmount ?? '-',
                style: AppTextStyles.labelSmall.copyWith(
                  color: fg.accentButter,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DayBoundarySeparator extends StatelessWidget {
  final String label;
  final SceneForeground fg;

  const _DayBoundarySeparator({
    required this.label,
    required this.fg,
  });

  @override
  Widget build(BuildContext context) {
    final lineColor = fg.textTertiary.withValues(alpha: fg.isDark ? 0.28 : 0.24);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: fg.tileFill,
              borderRadius: BorderRadius.circular(AppSizes.radiusFull),
              border: Border.all(color: fg.tileBorder, width: 0.8),
            ),
            child: Text(
              label,
              style: AppTextStyles.labelSmall.copyWith(
                fontSize: 10,
                height: 1.15,
                color: fg.accentButter,
                fontWeight: FontWeight.w700,
              ),
              maxLines: 1,
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: Container(
              width: 1,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    lineColor,
                    lineColor.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
