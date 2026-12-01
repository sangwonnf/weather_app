import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weather_app/core/constants/app_strings.dart';
import 'package:weather_app/features/weather/domain/entities/air_quality.dart';
import 'package:weather_app/features/weather/presentation/background/scene_foreground.dart';
import 'package:weather_app/features/weather/presentation/background/weather_scene.dart';
import 'package:weather_app/features/weather/presentation/widgets/air_quality_card.dart';

void main() {
  test('station subtitle shows distance only for far stations', () {
    final at = DateTime(2026, 12, 1, 7);
    expect(formatAirStationSubtitle('중구', at, distanceKm: 1.0), '중구 측정소 · 07:00');
    expect(formatAirStationSubtitle('울릉', at, distanceKm: 90.1), '울릉 측정소 · 90km · 07:00');
    expect(formatAirStationSubtitle('추자도', null, distanceKm: 52.9), '추자도 측정소 · 53km');
    expect(formatAirStationSubtitle('종로구', null), '종로구 측정소');
  });

  for (final scale in [1.0, 1.5]) {
    testWidgets(
      'very bad gauge label keeps clear of the inner ring at ${scale}x',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(scale)),
              child: Scaffold(
                body: AirQualityCard(
                  airQuality: const AirQuality(
                    pm10: 160,
                    pm25: 80,
                    pm10Grade: AirQualityGrade.veryBad,
                    pm25Grade: AirQualityGrade.veryBad,
                    overallGrade: AirQualityGrade.veryBad,
                  ),
                  fg: SceneForeground.of(WeatherScene.clear, TimeOfDayBand.day),
                ),
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);

        final gauge = find.descendant(
          of: find.byType(AirQualityCard),
          matching: find.byType(FittedBox),
        );
        final gaugeRect = tester.getRect(
          find.ancestor(of: gauge, matching: find.byType(CustomPaint)).first,
        );
        final labelRect = tester.getRect(
          find.descendant(
            of: gauge,
            matching: find.text(AppStrings.airQualityVeryBad),
          ),
        );
        expect(
          labelRect.left - gaugeRect.left,
          greaterThanOrEqualTo(28 - 0.01),
        );
        expect(
          gaugeRect.right - labelRect.right,
          greaterThanOrEqualTo(28 - 0.01),
        );
      },
    );
  }
}
