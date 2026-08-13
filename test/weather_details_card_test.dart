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
            fg: SceneForeground.of(TimeOfDayBand.day),
          ),
        ),
      ),
    );

    expect(find.text('-'), findsWidgets);
  });
}
