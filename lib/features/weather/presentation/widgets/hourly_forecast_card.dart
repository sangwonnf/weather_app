import 'package:flutter/cupertino.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../domain/entities/hourly_weather.dart';
import '../background/scene_foreground.dart';
import 'glass_card.dart';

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
                AppStrings.threeHourInterval,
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
    final iconColor = _iconColor(item.condition);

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
          const SizedBox(height: 10),
          Icon(_iconFor(item.condition), size: 24, color: iconColor),
          const SizedBox(height: 8),
          Text(
            '${item.temperature.round()}°',
            style: AppTextStyles.titleSmall.copyWith(color: fg.textPrimary),
          ),
          const SizedBox(height: 3),
          Text(
            item.precipitationProbability == null
                ? '-'
                : '${item.precipitationProbability}%',
            style: AppTextStyles.labelSmall.copyWith(color: fg.textTertiary),
          ),
        ],
      ),
    );
  }

  IconData _iconFor(String condition) {
    switch (condition) {
      case 'rainy':
        return CupertinoIcons.cloud_rain_fill;
      case 'snowy':
        return CupertinoIcons.cloud_snow_fill;
      case 'cloudy':
        return CupertinoIcons.cloud_fill;
      case 'partly_cloudy':
        return CupertinoIcons.cloud_sun_fill;
      default:
        return CupertinoIcons.sun_max_fill;
    }
  }

  Color _iconColor(String condition) {
    switch (condition) {
      case 'rainy':
        return AppColors.rainy;
      case 'snowy':
        return AppColors.snowy;
      case 'cloudy':
      case 'partly_cloudy':
        return AppColors.cloudy;
      default:
        return AppColors.sunny;
    }
  }
}
