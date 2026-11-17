import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:weather_app/features/weather/domain/entities/weather.dart';
import 'package:weather_app/features/weather/presentation/background/scene_foreground.dart';
import 'package:weather_app/features/weather/presentation/background/weather_scene.dart';
import 'package:weather_app/features/weather/presentation/widgets/weather_details_card.dart';

void main() {
  testWidgets('unavailable KMA values are shown as dashes', (tester) async {
    final weather = Weather(
      location: '서울특별시',
      latitude: 37.5665,
      longitude: 126.9780,
      temperature: 23,
      condition: 'sunny',
      description: '맑음',
      humidity: null,
      windSpeed: null,
      windDirection: null,
      pressure: null,
      visibility: null,
      uvIndex: null,
      precipitation: null,
      precipitationType: 'unknown',
      skyCondition: 'unknown',
      sunrise: null,
      sunset: null,
      icon: '',
      lastUpdated: DateTime(2026, 8, 13),
      dataSource: 'korea_weather_api',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: SingleChildScrollView(
          child: WeatherDetailsCard(
            weather: weather,
            fg: SceneForeground.of(WeatherScene.clear, TimeOfDayBand.day),
          ),
        ),
      ),
    );

    expect(find.text('-'), findsWidgets);
  });

  testWidgets('summary card shows calculated sunrise and sunset times', (
    tester,
  ) async {
    final weather = Weather(
      location: '서울특별시',
      latitude: 37.5665,
      longitude: 126.9780,
      temperature: 23,
      condition: 'sunny',
      description: '맑음',
      humidity: 50,
      windSpeed: 1.2,
      windDirection: 180,
      pressure: 1012,
      visibility: 10,
      uvIndex: 4,
      precipitation: 0,
      precipitationProbability: 10,
      precipitationType: 'none',
      skyCondition: 'clear',
      sunrise: DateTime(2026, 8, 28, 5, 58),
      sunset: DateTime(2026, 8, 28, 19, 5),
      icon: 'sunny',
      lastUpdated: DateTime(2026, 8, 28),
      dataSource: 'korea_weather_api',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: WeatherSummaryCard(
          weather: weather,
          fg: SceneForeground.of(WeatherScene.clear, TimeOfDayBand.day),
        ),
      ),
    );

    expect(find.text('05:58'), findsOneWidget);
    expect(find.text('19:05'), findsOneWidget);
    expect(find.text('일출'), findsOneWidget);
    expect(find.text('일몰'), findsOneWidget);
  });

  testWidgets('details card shows pressure, visibility, and UV values', (
    tester,
  ) async {
    final weather = Weather(
      location: '서울특별시',
      latitude: 37.5665,
      longitude: 126.9780,
      temperature: 23,
      condition: 'sunny',
      description: '맑음',
      humidity: 50,
      windSpeed: 1.2,
      windDirection: 180,
      pressure: 1013,
      visibility: 18.5,
      uvIndex: 7,
      precipitation: 0,
      precipitationType: 'none',
      skyCondition: 'clear',
      sunrise: DateTime(2026, 8, 28, 5, 58),
      sunset: DateTime(2026, 8, 28, 19, 5),
      icon: 'sunny',
      lastUpdated: DateTime(2026, 8, 28),
      dataSource: 'korea_weather_api',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: SingleChildScrollView(
          child: WeatherDetailsCard(
            weather: weather,
            fg: SceneForeground.of(WeatherScene.clear, TimeOfDayBand.day),
          ),
        ),
      ),
    );

    expect(find.text('1013 hPa'), findsOneWidget);
    expect(find.text('18.5 km'), findsOneWidget);
    expect(find.text('7'), findsOneWidget);
  });
}
