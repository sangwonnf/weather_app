import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../../core/constants/app_sizes.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../domain/entities/hourly_weather.dart';
import '../background/scene_foreground.dart';
import 'weather_condition_label.dart';
import 'weather_icon.dart';

/// 주간 예보 확장 영역 — 미니멀 기온 곡선 + 강수확률 라벨 가로 그래프 (B안)
class ForecastHourlyGraph extends StatefulWidget {
  final DateTime date;
  final List<HourlyWeather> forecast;
  final SceneForeground fg;

  const ForecastHourlyGraph({
    super.key,
    required this.date,
    required this.forecast,
    required this.fg,
  });

  @override
  State<ForecastHourlyGraph> createState() => _ForecastHourlyGraphState();
}

class _ForecastHourlyGraphState extends State<ForecastHourlyGraph> {
  int? _selectedIndex;

  @override
  void didUpdateWidget(covariant ForecastHourlyGraph oldWidget) {
    super.didUpdateWidget(oldWidget);
    final dateChanged = !_isSameDate(oldWidget.date, widget.date);
    final forecastChanged = !listEquals(oldWidget.forecast, widget.forecast);
    if (dateChanged || forecastChanged) {
      _selectedIndex = null;
    } else if (_selectedIndex != null && _selectedIndex! >= widget.forecast.length) {
      _selectedIndex = null;
    }
  }

  void _toggleSelection(int index) {
    setState(() {
      _selectedIndex = _selectedIndex == index ? null : index;
    });
  }

  @override
  Widget build(BuildContext context) {
    final slots = widget.forecast;
    if (slots.isEmpty) {
      return const SizedBox.shrink();
    }

    final fg = widget.fg;
    final textScaler = MediaQuery.textScalerOf(context);
    final widthScale = textScaler.scale(1.0).clamp(1.0, 1.5);
    final scaledLabelSize = textScaler.scale(12.0);
    final lineHeight = (scaledLabelSize * 1.5).ceilToDouble();

    final baseSlotWidth = 56.0 * widthScale;
    const horizontalInset = 8.0;
    const topPadding = 6.0;
    const gap1 = 6.0;
    const iconRowHeight = 22.0;
    const gap2 = 6.0;
    const curveSpan = 34.0;
    const curveBottomPadding = 12.0;
    const gap3 = 6.0;
    const bottomPadding = 6.0;

    final timeRowTop = topPadding;
    final iconRowTop = timeRowTop + lineHeight + gap1;
    final curveBandTop = iconRowTop + iconRowHeight + gap2;
    final absCurveTop = curveBandTop + lineHeight + 8.0;
    final absCurveBottom = absCurveTop + curveSpan;
    final popRowTop = absCurveBottom + curveBottomPadding + gap3;
    final totalGraphHeight = popRowTop + lineHeight + bottomPadding;

    final (minTemp, maxTemp, minIndex, maxIndex) = _resolveTemperatureStats(
      slots,
    );
    final rangeText = '${minTemp.round()}° ~ ${maxTemp.round()}°';
    final selectedSlot = (_selectedIndex != null && _selectedIndex! < slots.length)
        ? slots[_selectedIndex!]
        : null;
    final trailingSummary = _buildTrailingSummary(
      slots: slots,
      selectedSlot: selectedSlot,
    );

    return Container(
      decoration: BoxDecoration(
        color: fg.tileFill,
        borderRadius: BorderRadius.circular(AppSizes.radiusL),
        border: Border.all(color: fg.tileBorder),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppSizes.radiusL - 1),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
              child: Row(
                children: [
                  Text(
                    rangeText,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.labelSmall.copyWith(
                      color: fg.accentButter,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  if (trailingSummary.isNotEmpty) ...[
                    const SizedBox(width: AppSizes.spaceS),
                    Expanded(
                      child: Text(
                        trailingSummary,
                        textAlign: TextAlign.end,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.labelSmall.copyWith(
                          color: selectedSlot != null ? fg.textPrimary : fg.textTertiary,
                          fontWeight: selectedSlot != null
                              ? FontWeight.w600
                              : FontWeight.w500,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Divider(
              height: 1,
              thickness: 0.5,
              color: fg.dividerColor.withValues(
                alpha: fg.dividerColor.a * (fg.isDark ? 0.6 : 0.7),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 6),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final viewportWidth = constraints.maxWidth.isFinite
                      ? constraints.maxWidth
                      : (slots.length * baseSlotWidth + horizontalInset * 2);

                  final double canvasWidth;
                  final double effectiveSlotWidth;
                  if (slots.length == 1) {
                    canvasWidth = math.max(
                      viewportWidth,
                      baseSlotWidth + horizontalInset * 2,
                    );
                    effectiveSlotWidth = baseSlotWidth;
                  } else {
                    final naturalWidth =
                        slots.length * baseSlotWidth + horizontalInset * 2;
                    if (naturalWidth < viewportWidth) {
                      canvasWidth = viewportWidth;
                      effectiveSlotWidth =
                          (canvasWidth - horizontalInset * 2) / slots.length;
                    } else {
                      canvasWidth = naturalWidth;
                      effectiveSlotWidth = baseSlotWidth;
                    }
                  }

                  final highlightWidth = slots.length == 1
                      ? baseSlotWidth
                      : math.min(
                          effectiveSlotWidth - 4.0,
                          baseSlotWidth + 8.0,
                        );

                  final points = List<Offset>.generate(slots.length, (i) {
                    final centerX = slots.length == 1
                        ? canvasWidth / 2
                        : horizontalInset + effectiveSlotWidth * (i + 0.5);
                    final nodeY = _computeNodeY(
                      temperature: slots[i].temperature,
                      minTemp: minTemp,
                      maxTemp: maxTemp,
                      curveTop: absCurveTop,
                      curveBottom: absCurveBottom,
                    );
                    return Offset(centerX, nodeY);
                  });

                  return SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(
                      width: canvasWidth,
                      height: totalGraphHeight,
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: RepaintBoundary(
                              child: CustomPaint(
                                painter: _TemperatureGraphPainter(
                                  points: points,
                                  fg: fg,
                                  selectedIndex: _selectedIndex,
                                  minTempIndex: minIndex,
                                  maxTempIndex: maxIndex,
                                  highlightWidth: highlightWidth,
                                  curveTop: absCurveTop,
                                  curveBottom: absCurveBottom,
                                  curveBottomPadding: curveBottomPadding,
                                  guideTop: iconRowTop + iconRowHeight + 2.0,
                                  horizontalInset: horizontalInset,
                                  baseSlotWidth: baseSlotWidth,
                                ),
                              ),
                            ),
                          ),
                          for (int i = 0; i < slots.length; i++)
                            _buildSlotOverlay(
                              index: i,
                              slot: slots[i],
                              centerX: points[i].dx,
                              nodeY: points[i].dy,
                              hitWidth: slots.length == 1
                                  ? math.max(baseSlotWidth, 64.0)
                                  : effectiveSlotWidth,
                              timeRowTop: timeRowTop,
                              iconRowTop: iconRowTop,
                              iconRowHeight: iconRowHeight,
                              popRowTop: popRowTop,
                              lineHeight: lineHeight,
                              isSelected: _selectedIndex == i,
                              fg: fg,
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSlotOverlay({
    required int index,
    required HourlyWeather slot,
    required double centerX,
    required double nodeY,
    required double hitWidth,
    required double timeRowTop,
    required double iconRowTop,
    required double iconRowHeight,
    required double popRowTop,
    required double lineHeight,
    required bool isSelected,
    required SceneForeground fg,
  }) {
    final pop = slot.precipitationProbability;
    final isHighPop = pop != null && pop >= 30;
    final tempLabelTop = nodeY - lineHeight - 7.0;

    return Positioned(
      left: centerX - hitWidth / 2,
      width: hitWidth,
      top: 0,
      bottom: 0,
      child: Semantics(
        button: true,
        selected: isSelected,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _toggleSelection(index),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: 2,
                right: 2,
                top: timeRowTop,
                height: lineHeight,
                child: Center(
                  child: Text(
                    _formatHour(slot.time),
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.labelSmall.copyWith(
                      color: isSelected ? fg.textPrimary : fg.textSecondary,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: iconRowTop,
                height: iconRowHeight,
                child: Center(
                  child: WeatherIcon(
                    condition: slot.condition,
                    size: 20,
                    isNight: slot.time.hour < 6 || slot.time.hour >= 19,
                  ),
                ),
              ),
              Positioned(
                left: 2,
                right: 2,
                top: tempLabelTop,
                height: lineHeight,
                child: Center(
                  child: Text(
                    '${slot.temperature.round()}°',
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.labelSmall.copyWith(
                      color: fg.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 2,
                right: 2,
                top: popRowTop,
                height: lineHeight,
                child: Center(
                  child: Text(
                    pop == null ? '-' : '$pop%',
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.labelSmall.copyWith(
                      color: isHighPop ? fg.accentSage : fg.textTertiary,
                      fontWeight: isHighPop ? FontWeight.w700 : FontWeight.w500,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static (double, double, int?, int?) _resolveTemperatureStats(
    List<HourlyWeather> slots,
  ) {
    var minTemp = slots.first.temperature;
    var maxTemp = slots.first.temperature;
    var minIndex = 0;
    var maxIndex = 0;

    for (var i = 1; i < slots.length; i++) {
      final temp = slots[i].temperature;
      if (temp < minTemp) {
        minTemp = temp;
        minIndex = i;
      }
      if (temp > maxTemp) {
        maxTemp = temp;
        maxIndex = i;
      }
    }

    if ((maxTemp - minTemp).abs() < 1e-6) {
      return (minTemp, maxTemp, null, null);
    }
    return (minTemp, maxTemp, minIndex, maxIndex);
  }

  static double _computeNodeY({
    required double temperature,
    required double minTemp,
    required double maxTemp,
    required double curveTop,
    required double curveBottom,
  }) {
    final span = maxTemp - minTemp;
    if (span.abs() < 1e-6) {
      return (curveTop + curveBottom) / 2;
    }
    final normalized = ((temperature - minTemp) / span).clamp(0.0, 1.0);
    return curveBottom - normalized * (curveBottom - curveTop);
  }

  static String _formatHour(DateTime time) {
    return '${time.hour.toString().padLeft(2, '0')}${AppStrings.hourSuffix}';
  }

  static String _buildTrailingSummary({
    required List<HourlyWeather> slots,
    required HourlyWeather? selectedSlot,
  }) {
    if (selectedSlot != null) {
      final timeText = _formatHour(selectedSlot.time);
      final conditionText = localizedWeatherCondition(selectedSlot.condition);
      final tempText = '${selectedSlot.temperature.round()}°';
      final pop = selectedSlot.precipitationProbability;
      final popText = pop == null ? '-' : '$pop%';
      return '$timeText · $conditionText · $tempText · ${AppStrings.precipitationShort} $popText';
    }
    if (slots.length >= 2) {
      return '${_formatHour(slots.first.time)} ~ ${_formatHour(slots.last.time)}';
    }
    return '';
  }

  static bool _isSameDate(DateTime first, DateTime second) {
    return first.year == second.year &&
        first.month == second.month &&
        first.day == second.day;
  }
}

class _TemperatureGraphPainter extends CustomPainter {
  final List<Offset> points;
  final SceneForeground fg;
  final int? selectedIndex;
  final int? minTempIndex;
  final int? maxTempIndex;
  final double highlightWidth;
  final double curveTop;
  final double curveBottom;
  final double curveBottomPadding;
  final double guideTop;
  final double horizontalInset;
  final double baseSlotWidth;

  const _TemperatureGraphPainter({
    required this.points,
    required this.fg,
    required this.selectedIndex,
    required this.minTempIndex,
    required this.maxTempIndex,
    required this.highlightWidth,
    required this.curveTop,
    required this.curveBottom,
    required this.curveBottomPadding,
    required this.guideTop,
    required this.horizontalInset,
    required this.baseSlotWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;

    final areaBottom = curveBottom + curveBottomPadding;

    // 1. Selected column highlight background + subtle vertical dashed guide
    if (selectedIndex != null && selectedIndex! >= 0 && selectedIndex! < points.length) {
      final selectedPoint = points[selectedIndex!];
      final highlightRect = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(selectedPoint.dx, size.height / 2),
          width: highlightWidth,
          height: math.max(size.height - 4.0, 1.0),
        ),
        const Radius.circular(12),
      );
      final highlightPaint = Paint()
        ..color = fg.accentButter.withValues(alpha: fg.isDark ? 0.14 : 0.09)
        ..style = PaintingStyle.fill;
      canvas.drawRRect(highlightRect, highlightPaint);

      final verticalGuidePaint = Paint()
        ..color = fg.accentButter.withValues(alpha: fg.isDark ? 0.42 : 0.34)
        ..strokeWidth = 1.0
        ..strokeCap = StrokeCap.round;
      _drawDashedLine(
        canvas,
        Offset(selectedPoint.dx, guideTop),
        Offset(selectedPoint.dx, areaBottom),
        verticalGuidePaint,
        dashLength: 3.0,
        gapLength: 3.0,
      );
    }

    // 2. Three subtle horizontal guide lines across the curve band
    final guidePaint = Paint()
      ..color = fg.dividerColor.withValues(
        alpha: fg.dividerColor.a * (fg.isDark ? 0.65 : 0.85),
      )
      ..strokeWidth = 0.8
      ..strokeCap = StrokeCap.round;
    final guideStartX = horizontalInset * 0.5;
    final guideEndX = math.max(guideStartX + 1.0, size.width - horizontalInset * 0.5);
    final midY = (curveTop + curveBottom) / 2;
    for (final y in [curveTop, midY, curveBottom]) {
      _drawDashedLine(
        canvas,
        Offset(guideStartX, y),
        Offset(guideEndX, y),
        guidePaint,
        dashLength: 3.0,
        gapLength: 4.0,
      );
    }

    // 3. Smooth temperature curve + vertical fade area fill
    final areaGradient = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        fg.accentButter.withValues(alpha: fg.isDark ? 0.26 : 0.20),
        fg.accentButter.withValues(alpha: 0.0),
      ],
    );

    if (points.length == 1) {
      final pt = points.first;
      final halfLen = (baseSlotWidth * 0.42).clamp(18.0, 32.0);
      final startX = math.max(horizontalInset, pt.dx - halfLen);
      final endX = math.min(size.width - horizontalInset, pt.dx + halfLen);
      final safeEndX = math.max(startX + 1.0, endX);

      final singleArea = Path()
        ..moveTo(startX, pt.dy)
        ..lineTo(safeEndX, pt.dy)
        ..lineTo(safeEndX, areaBottom)
        ..lineTo(startX, areaBottom)
        ..close();
      final areaPaint = Paint()
        ..shader = areaGradient.createShader(
          Rect.fromLTRB(
            startX,
            curveTop,
            safeEndX,
            math.max(areaBottom, curveTop + 1.0),
          ),
        )
        ..style = PaintingStyle.fill;
      canvas.drawPath(singleArea, areaPaint);

      final baselinePaint = Paint()
        ..shader = LinearGradient(
          colors: [fg.accentSage, fg.accentButter],
        ).createShader(Rect.fromLTRB(startX, pt.dy - 2, safeEndX, pt.dy + 2))
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      canvas.drawLine(Offset(startX, pt.dy), Offset(safeEndX, pt.dy), baselinePaint);
    } else {
      final curvePath = _buildMonotoneCubicPath(points);

      final areaPath = Path.from(curvePath)
        ..lineTo(points.last.dx, areaBottom)
        ..lineTo(points.first.dx, areaBottom)
        ..close();
      final gradientLeft = points.first.dx;
      final gradientRight = math.max(points.last.dx, gradientLeft + 1.0);
      final gradientBottom = math.max(areaBottom, curveTop + 1.0);

      final areaPaint = Paint()
        ..shader = areaGradient.createShader(
          Rect.fromLTRB(gradientLeft, curveTop, gradientRight, gradientBottom),
        )
        ..style = PaintingStyle.fill;
      canvas.drawPath(areaPath, areaPaint);

      final strokePaint = Paint()
        ..shader =
            LinearGradient(
              colors: [fg.accentSage, fg.accentButter],
            ).createShader(
              Rect.fromLTRB(gradientLeft, curveTop, gradientRight, gradientBottom),
            )
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      canvas.drawPath(curvePath, strokePaint);
    }

    // 4. Data point nodes with thin contrasting ring border
    final ringColor = fg.isDark
        ? fg.glassTint.withValues(alpha: 0.96)
        : fg.glassBorder.withValues(alpha: 0.96);

    for (var i = 0; i < points.length; i++) {
      final pt = points[i];
      final isSelected = i == selectedIndex;
      final isExtreme = i == minTempIndex || i == maxTempIndex;
      final radius = isSelected ? 5.0 : (isExtreme ? 4.2 : 3.2);
      final t = points.length <= 1 ? 0.5 : i / (points.length - 1);
      final dotColor = isSelected
          ? fg.accentButter
          : (Color.lerp(fg.accentSage, fg.accentButter, t) ?? fg.accentButter);

      if (isSelected) {
        final haloPaint = Paint()
          ..color = fg.accentButter.withValues(alpha: fg.isDark ? 0.28 : 0.20)
          ..style = PaintingStyle.fill;
        canvas.drawCircle(pt, radius + 3.2, haloPaint);
      }

      final fillPaint = Paint()
        ..color = dotColor
        ..style = PaintingStyle.fill;
      canvas.drawCircle(pt, radius, fillPaint);

      final ringPaint = Paint()
        ..color = ringColor
        ..strokeWidth = isSelected ? 2.0 : 1.4
        ..style = PaintingStyle.stroke;
      canvas.drawCircle(pt, radius, ringPaint);
    }
  }

  /// Fritsch-Carlson monotone cubic Hermite interpolation with control-point
  /// Y clamping to `[curveTop, curveBottom]` so sharp swings never overshoot.
  Path _buildMonotoneCubicPath(List<Offset> pts) {
    final n = pts.length;
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    if (n == 2) {
      path.lineTo(pts[1].dx, pts[1].dy);
      return path;
    }

    final dx = List<double>.filled(n - 1, 0.0);
    final delta = List<double>.filled(n - 1, 0.0);
    for (var i = 0; i < n - 1; i++) {
      dx[i] = math.max(pts[i + 1].dx - pts[i].dx, 1e-6);
      delta[i] = (pts[i + 1].dy - pts[i].dy) / dx[i];
    }

    final tangents = List<double>.filled(n, 0.0);
    tangents[0] = delta[0];
    tangents[n - 1] = delta[n - 2];
    for (var i = 1; i < n - 1; i++) {
      if (delta[i - 1] * delta[i] <= 0.0) {
        tangents[i] = 0.0;
      } else {
        tangents[i] = (delta[i - 1] + delta[i]) * 0.5;
      }
    }

    for (var i = 0; i < n - 1; i++) {
      if (delta[i].abs() < 1e-6) {
        tangents[i] = 0.0;
        tangents[i + 1] = 0.0;
      } else {
        final alpha = tangents[i] / delta[i];
        final beta = tangents[i + 1] / delta[i];
        final norm = alpha * alpha + beta * beta;
        if (norm > 9.0) {
          final tau = 3.0 / math.sqrt(norm);
          tangents[i] = tau * alpha * delta[i];
          tangents[i + 1] = tau * beta * delta[i];
        }
      }
    }

    for (var i = 0; i < n - 1; i++) {
      final segmentDx = dx[i];
      final cp1x = pts[i].dx + segmentDx / 3.0;
      final cp1y = (pts[i].dy + tangents[i] * segmentDx / 3.0).clamp(
        curveTop,
        curveBottom,
      );
      final cp2x = pts[i + 1].dx - segmentDx / 3.0;
      final cp2y = (pts[i + 1].dy - tangents[i + 1] * segmentDx / 3.0).clamp(
        curveTop,
        curveBottom,
      );
      path.cubicTo(cp1x, cp1y, cp2x, cp2y, pts[i + 1].dx, pts[i + 1].dy);
    }

    return path;
  }

  void _drawDashedLine(
    Canvas canvas,
    Offset start,
    Offset end,
    Paint paint, {
    required double dashLength,
    required double gapLength,
  }) {
    final totalVector = end - start;
    final totalDistance = totalVector.distance;
    if (totalDistance <= 0.0) return;

    final unit = totalVector / totalDistance;
    final step = dashLength + gapLength;
    var drawn = 0.0;
    while (drawn < totalDistance) {
      final segEnd = math.min(drawn + dashLength, totalDistance);
      canvas.drawLine(start + unit * drawn, start + unit * segEnd, paint);
      drawn += step;
    }
  }

  @override
  bool shouldRepaint(covariant _TemperatureGraphPainter oldDelegate) {
    return !listEquals(oldDelegate.points, points) ||
        oldDelegate.selectedIndex != selectedIndex ||
        oldDelegate.minTempIndex != minTempIndex ||
        oldDelegate.maxTempIndex != maxTempIndex ||
        oldDelegate.highlightWidth != highlightWidth ||
        oldDelegate.curveTop != curveTop ||
        oldDelegate.curveBottom != curveBottom ||
        oldDelegate.curveBottomPadding != curveBottomPadding ||
        oldDelegate.guideTop != guideTop ||
        oldDelegate.horizontalInset != horizontalInset ||
        oldDelegate.baseSlotWidth != baseSlotWidth ||
        oldDelegate.fg.isDark != fg.isDark ||
        oldDelegate.fg.accentSage != fg.accentSage ||
        oldDelegate.fg.accentButter != fg.accentButter ||
        oldDelegate.fg.dividerColor != fg.dividerColor ||
        oldDelegate.fg.glassTint != fg.glassTint ||
        oldDelegate.fg.glassBorder != fg.glassBorder;
  }
}
