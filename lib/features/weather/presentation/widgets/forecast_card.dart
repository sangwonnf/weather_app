import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/constants/app_sizes.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../domain/entities/hourly_weather.dart';
import '../../domain/entities/weather_forecast.dart';
import '../background/scene_foreground.dart';
import 'forecast_hourly_graph.dart';
import 'glass_card.dart';
import 'weather_condition_label.dart';
import 'weather_icon.dart';

/// 주간 예보 — 스모크드 글래스 리스트
///
/// 요일 · 날씨 아이콘 · 설명 · 온도 범위 바 · 최저/최고 온도를 한 줄에 정리합니다.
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
  void didUpdateWidget(covariant ForecastCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.forecast != widget.forecast) {
      final firstDateChanged =
          oldWidget.forecast.isNotEmpty &&
          widget.forecast.isNotEmpty &&
          !_isSameDate(oldWidget.forecast.first.date, widget.forecast.first.date);
      final expandedStillExists =
          _expandedDate != null &&
          widget.forecast.any((item) => _isSameDate(_expandedDate, item.date));
      if (!expandedStillExists || firstDateChanged) {
        _expandedDate = null;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final range = _resolveGlobalRange(widget.forecast);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final animDuration = disableAnimations
        ? Duration.zero
        : const Duration(milliseconds: 240);
    const animCurve = Curves.easeOutCubic;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSizes.screenPaddingH),
      child: GlassCard(
        radius: AppSizes.radiusXL,
        tint: widget.fg.glassTint,
        borderColor: widget.fg.glassBorder,
        padding: const EdgeInsets.fromLTRB(10, 18, 10, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                AppStrings.weatherForecast,
                style: AppTextStyles.titleMedium.copyWith(
                  color: widget.fg.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 6),
            for (int i = 0; i < widget.forecast.length; i++) ...[
              if (i > 0)
                _buildDivider(
                  hidden:
                      _isSameDate(_expandedDate, widget.forecast[i - 1].date) ||
                      _isSameDate(_expandedDate, widget.forecast[i].date),
                  duration: animDuration,
                  curve: animCurve,
                ),
              _buildForecastItem(
                widget.forecast[i],
                i == 0,
                range,
                disableAnimations: disableAnimations,
                animDuration: animDuration,
                animCurve: animCurve,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildDivider({
    required bool hidden,
    required Duration duration,
    required Curve curve,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: AnimatedOpacity(
        opacity: hidden ? 0.0 : 1.0,
        duration: duration,
        curve: curve,
        child: Divider(height: 1, color: widget.fg.dividerColor),
      ),
    );
  }

  (double, double)? _resolveGlobalRange(List<WeatherForecast> items) {
    if (items.isEmpty) return null;
    var minT = items.first.minTemperature;
    var maxT = items.first.maxTemperature;
    for (final item in items) {
      if (item.minTemperature < minT) minT = item.minTemperature;
      if (item.maxTemperature > maxT) maxT = item.maxTemperature;
    }
    return (minT, maxT);
  }

  Widget _buildForecastItem(
    WeatherForecast item,
    bool isToday,
    (double, double)? globalRange, {
    required bool disableAnimations,
    required Duration animDuration,
    required Curve animCurve,
  }) {
    final canExpand = item.hourlyForecast.isNotEmpty;
    final isExpanded = _isSameDate(_expandedDate, item.date);
    final maxPop = _maxPrecipitationProbability(item.hourlyForecast);
    final subtitleText = _buildDailySubtitle(maxPop: maxPop);
    final emphasizeWeekday = isToday || isExpanded;
    final showRangeBar =
        globalRange != null && MediaQuery.textScalerOf(context).scale(1.0) <= 1.2;
    final expandedTint = widget.fg.isDark
        ? Colors.white.withValues(alpha: 0.065)
        : const Color(0xFF121822).withValues(alpha: 0.055);

    return AnimatedContainer(
      key: ValueKey(
        'forecast_item_block_${item.date.year}_${item.date.month}_${item.date.day}',
      ),
      duration: animDuration,
      curve: animCurve,
      margin: isExpanded ? const EdgeInsets.symmetric(vertical: 4) : EdgeInsets.zero,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: isExpanded ? expandedTint : Colors.transparent,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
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
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: AppSizes.paddingM - 2,
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 48,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _formatDate(item.date),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.titleSmall.copyWith(
                                color: emphasizeWeekday
                                    ? widget.fg.accentButter
                                    : widget.fg.textPrimary,
                                fontWeight: emphasizeWeekday
                                    ? FontWeight.w700
                                    : FontWeight.w600,
                              ),
                            ),
                            Text(
                              '${item.date.month}/${item.date.day}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.labelSmall.copyWith(
                                fontSize: 11,
                                height: 1.15,
                                color: widget.fg.textTertiary,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSizes.spaceS),
                      WeatherIcon(condition: item.condition, size: 24),
                      const SizedBox(width: 12),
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
                                  color: widget.fg.accentSage,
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
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      if (showRangeBar) ...[
                        const SizedBox(width: 8),
                        _TemperatureRangeBar(
                          fg: widget.fg,
                          minTemp: item.minTemperature,
                          maxTemp: item.maxTemperature,
                          globalMin: globalRange.$1,
                          globalMax: globalRange.$2,
                        ),
                        const SizedBox(width: 8),
                      ] else
                        const SizedBox(width: AppSizes.spaceM),
                      Text(
                        '${item.maxTemperature.round()}°',
                        style: AppTextStyles.titleSmall.copyWith(
                          color: widget.fg.textPrimary,
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      if (canExpand) ...[
                        const SizedBox(width: AppSizes.spaceXS),
                        AnimatedRotation(
                          turns: isExpanded ? 0.5 : 0.0,
                          duration: animDuration,
                          curve: animCurve,
                          child: Icon(
                            Icons.keyboard_arrow_down_rounded,
                            color: isExpanded
                                ? widget.fg.accentButter
                                : widget.fg.textTertiary,
                            size: 20,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
          ClipRect(
            child: disableAnimations
                ? (isExpanded
                      ? _buildHourlyForecast(item.date, item.hourlyForecast)
                      : const SizedBox(width: double.infinity, height: 0))
                : AnimatedSize(
                    duration: animDuration,
                    curve: animCurve,
                    alignment: Alignment.topCenter,
                    child: isExpanded
                        ? _buildHourlyForecast(item.date, item.hourlyForecast)
                        : const SizedBox(width: double.infinity, height: 0),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildHourlyForecast(DateTime date, List<HourlyWeather> forecast) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSizes.paddingS),
      child: ForecastHourlyGraph(
        key: ValueKey('forecast_hourly_graph_${date.year}_${date.month}_${date.day}'),
        date: date,
        forecast: forecast,
        fg: widget.fg,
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

  String? _buildDailySubtitle({required int? maxPop}) {
    if (maxPop != null && maxPop >= 30) {
      return '${AppStrings.precipitationProbability} $maxPop%';
    }
    return null;
  }
}

class _TemperatureRangeBar extends StatelessWidget {
  final SceneForeground fg;
  final double minTemp;
  final double maxTemp;
  final double globalMin;
  final double globalMax;

  const _TemperatureRangeBar({
    required this.fg,
    required this.minTemp,
    required this.maxTemp,
    required this.globalMin,
    required this.globalMax,
  });

  @override
  Widget build(BuildContext context) {
    final span = math.max(globalMax - globalMin, 1.0);
    final startFrac = ((minTemp - globalMin) / span).clamp(0.0, 0.88);
    final endFrac = ((maxTemp - globalMin) / span).clamp(startFrac + 0.12, 1.0);

    return SizedBox(
      width: 44,
      height: 5,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final left = width * startFrac;
          final barWidth = math.max(width * (endFrac - startFrac), 8.0);
          return Stack(
            children: [
              Container(
                decoration: BoxDecoration(
                  color: fg.trackColor,
                  borderRadius: BorderRadius.circular(AppSizes.radiusFull),
                ),
              ),
              Positioned(
                left: left.clamp(0.0, width - barWidth),
                width: barWidth,
                top: 0,
                bottom: 0,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppSizes.radiusFull),
                    gradient: LinearGradient(
                      colors: [fg.accentSage, fg.accentButter],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
