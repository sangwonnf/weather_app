import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../domain/entities/hourly_weather.dart';
import '../../domain/entities/weather_forecast.dart';
import '../background/scene_foreground.dart';
import 'glass_card.dart';
import 'weather_icon.dart';
import 'weather_condition_label.dart';

/// 주간 예보 — 글래스 리스트
///
/// 요일 · 날씨 아이콘 · 설명 · 최저/최고 온도를 한 줄에 정리합니다.
/// 색은 시간대(fg)에 맞춰 조정됩니다.
class ForecastCard extends StatefulWidget {
  final List<WeatherForecast> forecast;
  final SceneForeground fg;

  const ForecastCard({super.key, required this.forecast, required this.fg});

  @override
  State<ForecastCard> createState() => _ForecastCardState();
}

class _ForecastCardState extends State<ForecastCard> {
  DateTime? _expandedDate;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSizes.screenPaddingH),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppStrings.weatherForecast,
            style: AppTextStyles.headlineSmall.copyWith(
              color: widget.fg.textPrimary,
            ),
          ),
          const SizedBox(height: AppSizes.spaceS),
          GlassCard(
            tint: widget.fg.glassTint,
            borderColor: widget.fg.glassBorder,
            padding: const EdgeInsets.symmetric(horizontal: AppSizes.paddingM),
            child: Column(
              children: [
                for (int i = 0; i < widget.forecast.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: widget.fg.glassBorder),
                  _buildForecastItem(widget.forecast[i], i == 0),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildForecastItem(WeatherForecast item, bool isToday) {
    final canExpand = item.hourlyForecast.isNotEmpty;
    final isExpanded = _isSameDate(_expandedDate, item.date);
    final maxPop = _maxPrecipitationProbability(item.hourlyForecast);
    final subtitleText = _buildDailySubtitle(
      maxPop: maxPop,
      precipitationAmount: item.precipitationAmount,
    );
    final todayColor = widget.fg.isDark ? AppColors.rainy : AppColors.primary;

    return Column(
      children: [
        Semantics(
          button: canExpand,
          expanded: canExpand ? isExpanded : null,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: canExpand
                  ? () => setState(() {
                      _expandedDate = isExpanded ? null : item.date;
                    })
                  : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: AppSizes.paddingM - 2,
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 44,
                      child: Text(
                        _formatDate(item.date),
                        style: AppTextStyles.titleSmall.copyWith(
                          color: isToday ? todayColor : widget.fg.textPrimary,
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
                              color: widget.fg.textSecondary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (subtitleText != null)
                            Text(
                              subtitleText,
                              style: AppTextStyles.labelSmall.copyWith(
                                color: widget.fg.textTertiary,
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
                      style: AppTextStyles.titleSmall.copyWith(
                        color: widget.fg.textTertiary,
                      ),
                    ),
                    const SizedBox(width: AppSizes.spaceM),
                    Text(
                      '${item.maxTemperature.round()}°',
                      style: AppTextStyles.titleSmall.copyWith(
                        color: widget.fg.textPrimary,
                      ),
                    ),
                    if (canExpand) ...[
                      const SizedBox(width: AppSizes.spaceXS),
                      Icon(
                        isExpanded
                            ? Icons.keyboard_arrow_up_rounded
                            : Icons.keyboard_arrow_down_rounded,
                        color: widget.fg.textTertiary,
                        size: 20,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
        if (isExpanded) _buildHourlyForecast(item.hourlyForecast),
      ],
    );
  }

  Widget _buildHourlyForecast(List<HourlyWeather> forecast) {
    final textScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.6);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSizes.paddingM),
      child: SizedBox(
        height: 108 * textScale,
        child: ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: AppSizes.spaceXS),
          scrollDirection: Axis.horizontal,
          itemCount: forecast.length,
          separatorBuilder: (_, __) => const SizedBox(width: AppSizes.spaceS),
          itemBuilder: (context, index) {
            final item = forecast[index];
            return SizedBox(
              width: 56,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '${item.time.hour.toString().padLeft(2, '0')}${AppStrings.hourSuffix}',
                    style: AppTextStyles.labelSmall.copyWith(
                      color: widget.fg.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSizes.spaceXS),
                  WeatherIcon(condition: item.condition, size: 22),
                  const SizedBox(height: 2),
                  Text(
                    '${item.temperature.round()}°',
                    style: AppTextStyles.labelSmall.copyWith(
                      color: widget.fg.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    item.precipitationProbability == null
                        ? '-'
                        : '${item.precipitationProbability}%',
                    style: AppTextStyles.labelSmall.copyWith(
                      color: widget.fg.textTertiary,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  bool _isSameDate(DateTime? first, DateTime second) {
    return first?.year == second.year &&
        first?.month == second.month &&
        first?.day == second.day;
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

  int? _maxPrecipitationProbability(List<HourlyWeather> slots) {
    int? maxPop;
    for (final slot in slots) {
      final pop = slot.precipitationProbability;
      if (pop == null) continue;
      if (maxPop == null || pop > maxPop) {
        maxPop = pop;
      }
    }
    return maxPop;
  }

  String? _buildDailySubtitle({
    required int? maxPop,
    required String? precipitationAmount,
  }) {
    final hasHighPop = maxPop != null && maxPop >= 30;
    if (hasHighPop && precipitationAmount != null) {
      return '${AppStrings.precipitationProbability} $maxPop% · $precipitationAmount';
    }
    if (precipitationAmount != null) {
      return precipitationAmount;
    }
    if (hasHighPop) {
      return '${AppStrings.precipitationProbability} $maxPop%';
    }
    return null;
  }
}
