import 'package:flutter_test/flutter_test.dart';
import 'package:weather_app/features/weather/data/asos_stations.dart';
import 'package:weather_app/features/weather/data/models/korea_weather_data.dart';
import 'package:weather_app/features/weather/domain/derived_weather_metrics.dart';

void main() {
  test('picks the Seoul ASOS station for city-hall coordinates', () {
    expect(nearestAsosStation(37.5665, 126.9780).id, '108');
  });

  test('parses ASOS sea-level pressure and 10m visibility units', () {
    final observation = KoreaSurfaceObservation.fromItem({
      'ps': '1012.8',
      'pa': '1001.2',
      'vs': '2300',
    });

    expect(observation.pressure, 1012.8);
    expect(observation.visibility, 23.0);
  });

  test('estimates a high UV index for Seoul at summer noon', () {
    final uv = DerivedWeatherMetrics.uvIndex(
      time: DateTime.utc(2025, 6, 21, 3),
      latitude: 37.5665,
      longitude: 126.9780,
      skyCondition: 'clear',
      precipitationType: 'none',
    );

    expect(uv, inInclusiveRange(8, 12));
  });

  test('returns UV 0 after sunset', () {
    final uv = DerivedWeatherMetrics.uvIndex(
      time: DateTime.utc(2025, 6, 21, 14),
      latitude: 37.5665,
      longitude: 126.9780,
      skyCondition: 'clear',
      precipitationType: 'none',
    );

    expect(uv, 0);
  });

  test('reduces visibility when humid and raining', () {
    final visibility = DerivedWeatherMetrics.visibilityKm(
      humidity: 96,
      precipitation: 8,
      skyCondition: 'cloudy',
      precipitationType: 'rain',
    );

    expect(visibility, lessThan(5));
  });
}
