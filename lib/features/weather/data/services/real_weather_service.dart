import '../../domain/derived_weather_metrics.dart';
import '../../domain/entities/weather.dart';
import '../../domain/solar_times.dart';
import '../models/korea_weather_data.dart';
import 'korea_weather_service.dart';
import 'location_service.dart';

/// Coordinates location resolution and the KMA data adapter.
class RealWeatherService {
  final LocationService locationService;

  const RealWeatherService({required this.locationService});

  Future<Weather?> getCurrentLocationWeather() async {
    final location = await locationService.getCurrentLocationInfo();
    if (location == null) return null;

    return getWeatherForCoordinates(
      latitude: location.latitude,
      longitude: location.longitude,
      address: location.address,
    );
  }

  Future<Weather?> getWeatherForCoordinates({
    required double latitude,
    required double longitude,
    String? address,
  }) async {
    try {
      final resolvedAddress =
          address ??
          await locationService.getAddressFromCoordinates(
            latitude: latitude,
            longitude: longitude,
          ) ??
          '';

      final grid = KoreaWeatherService.convertToGrid(latitude, longitude);
      final baseTime = KoreaWeatherService.getCurrentBaseTime();
      var weatherData = await KoreaWeatherService.getWeatherForecast(
        nx: grid['nx']!,
        ny: grid['ny']!,
        baseDate: baseTime['baseDate']!,
        baseTime: baseTime['baseTime']!,
      );

      try {
        final observationBaseTime = KoreaWeatherService.getCurrentObservationBaseTime();
        final observation = await KoreaWeatherService.getCurrentObservation(
          nx: grid['nx']!,
          ny: grid['ny']!,
          baseDate: observationBaseTime['baseDate']!,
          baseTime: observationBaseTime['baseTime']!,
        );
        weatherData = weatherData.mergeObservation(observation);
      } catch (_) {
        // Forecast data remains usable when the optional observation call fails.
      }

      try {
        final surface = await KoreaWeatherService.getSurfaceObservation(
          latitude: latitude,
          longitude: longitude,
        );
        weatherData = weatherData.mergeSurface(surface);
      } catch (_) {
        // Pressure/visibility stay derived or empty when ASOS is unavailable.
      }

      return _createWeatherEntity(
        latitude: latitude,
        longitude: longitude,
        address: resolvedAddress,
        weatherData: weatherData,
      );
    } catch (_) {
      return null;
    }
  }

  Weather _createWeatherEntity({
    required double latitude,
    required double longitude,
    required String address,
    required KoreaWeatherData weatherData,
  }) {
    final temperature = weatherData.temperature;
    if (temperature == null) {
      throw StateError('KMA temperature is unavailable');
    }

    final skyCondition = weatherData.skyCondition ?? 'unknown';
    final precipitationType = weatherData.precipitationType ?? 'unknown';
    final condition = _determineWeatherCondition(
      skyCondition,
      precipitationType,
    );
    final now = DateTime.now();
    final solar = SolarTimes.forDate(
      date: now,
      latitude: latitude,
      longitude: longitude,
    );

    return Weather(
      location: address,
      latitude: latitude,
      longitude: longitude,
      temperature: temperature,
      condition: condition.condition,
      description: condition.description,
      maxTemperature: weatherData.maxTemperature,
      minTemperature: weatherData.minTemperature,
      humidity: weatherData.humidity,
      windSpeed: weatherData.windSpeed,
      windDirection: weatherData.windDirection,
      pressure: weatherData.pressure,
      visibility:
          weatherData.visibility ??
          DerivedWeatherMetrics.visibilityKm(
            humidity: weatherData.humidity,
            precipitation: weatherData.precipitation,
            skyCondition: skyCondition,
            precipitationType: precipitationType,
          ),
      uvIndex:
          weatherData.uvIndex ??
          DerivedWeatherMetrics.uvIndex(
            time: now,
            latitude: latitude,
            longitude: longitude,
            skyCondition: skyCondition,
            precipitationType: precipitationType,
          ),
      feelsLike: weatherData.feelsLike,
      precipitation: weatherData.precipitation,
      precipitationProbability: weatherData.precipitationProbability,
      precipitationType: precipitationType,
      skyCondition: skyCondition,
      sunrise: weatherData.sunrise ?? solar?.sunrise,
      sunset: weatherData.sunset ?? solar?.sunset,
      icon: condition.condition,
      lastUpdated: DateTime.now(),
      dataSource: 'korea_weather_api',
      hourlyForecast: weatherData.hourlyForecast,
    );
  }

  ({String condition, String description}) _determineWeatherCondition(
    String skyCondition,
    String precipitationType,
  ) {
    switch (precipitationType) {
      case 'rain':
        return (condition: 'rainy', description: '비');
      case 'snow':
        return (condition: 'snowy', description: '눈');
      case 'rain_snow':
        return (condition: 'sleet', description: '진눈깨비');
      case 'drizzle':
        return (condition: 'drizzle', description: '이슬비');
    }

    switch (skyCondition) {
      case 'clear':
        return (condition: 'sunny', description: '맑음');
      case 'partly_cloudy':
        return (condition: 'partly_cloudy', description: '구름 조금');
      case 'cloudy':
        return (condition: 'cloudy', description: '흐림');
      default:
        return (condition: 'unknown', description: '정보 없음');
    }
  }
}
