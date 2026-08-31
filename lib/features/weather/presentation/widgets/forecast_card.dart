import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../domain/entities/weather_forecast.dart';
import '../background/scene_foreground.dart';
import 'glass_card.dart';
import 'weather_icon.dart';
import 'weather_condition_label.dart';

/// 주간 예보 — 글래스 리스트
///
/// 요일 · 날씨 아이콘 · 설명 · 최저/최고 온도를 한 줄에 정리합니다.
/// 색은 시간대(fg)에 맞춰 조정됩니다.
class ForecastCard extends StatelessWidget {
  final List<WeatherForecast> forecast;
  final SceneForeground fg;

  const ForecastCard({super.key, required this.forecast, required this.fg});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSizes.screenPaddingH),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppStrings.weatherForecast,
            style: AppTextStyles.headlineSmall.copyWith(color: fg.textPrimary),
          ),
          const SizedBox(height: AppSizes.spaceS),
          GlassCard(
            tint: fg.glassTint,
            borderColor: fg.glassBorder,
            padding: const EdgeInsets.symmetric(horizontal: AppSizes.paddingM),
            child: Column(
              children: [
                for (int i = 0; i < forecast.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: fg.glassBorder),
                  _buildRow(forecast[i], i == 0),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRow(WeatherForecast item, bool isToday) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSizes.paddingM - 2),
      child: Row(
        children: [
          SizedBox(
            width: 44,
            child: Text(
              _formatDate(item.date),
              style: AppTextStyles.titleSmall.copyWith(
                color: isToday ? AppColors.primary : fg.textPrimary,
              ),
            ),
          ),
          const SizedBox(width: AppSizes.spaceS),
          WeatherIcon(condition: item.condition, size: 26),
          const SizedBox(width: AppSizes.spaceM),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  localizedWeatherCondition(item.condition),
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: fg.textSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (item.precipitationAmount != null)
                  Text(
                    item.precipitationAmount!,
                    style: AppTextStyles.labelSmall.copyWith(
                      color: fg.textTertiary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
          const SizedBox(width: AppSizes.spaceS),
          Text(
            '${item.minTemperature.round()}°',
            style: AppTextStyles.titleSmall.copyWith(color: fg.textTertiary),
          ),
          const SizedBox(width: AppSizes.spaceM),
          Text(
            '${item.maxTemperature.round()}°',
            style: AppTextStyles.titleSmall.copyWith(color: fg.textPrimary),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final targetDate = DateTime(date.year, date.month, date.day);
    final difference = targetDate.difference(today).inDays;

    switch (difference) {
      case 0:
        return AppStrings.today;
      case 1:
        return AppStrings.tomorrow;
      default:
        return AppStrings.weekdayShortNames[date.weekday - 1];
    }
  }
}
