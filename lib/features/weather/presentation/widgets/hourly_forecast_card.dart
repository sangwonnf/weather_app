import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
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

  const HourlyForecastCard({
    super.key,
    required this.forecast,
    required this.fg,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSizes.screenPaddingH),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                AppStrings.hourlyForecast,
                style: AppTextStyles.headlineSmall.copyWith(
                  color: fg.textPrimary,
                ),
              ),
              Text(
                AppStrings.oneHourInterval,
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
            child: SizedBox(
              height: 112,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                scrollDirection: Axis.horizontal,
                itemCount: forecast.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (context, index) {
                  return _HourlyItem(
                    item: forecast[index],
                    fg: fg,
                    isCurrent: index == 0,
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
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
              color: isCurrent ? AppColors.primary : fg.textSecondary,
              fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
          const SizedBox(height: 8),
          WeatherIcon(condition: item.condition, size: 24),
          const SizedBox(height: 5),
          Text(
            '${item.temperature.round()}°',
            style: AppTextStyles.titleSmall.copyWith(color: fg.textPrimary),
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
