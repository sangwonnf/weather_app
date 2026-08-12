import '../../../weather/domain/entities/weather.dart';
import '../../../weather/domain/entities/hourly_weather.dart';
import 'korea_weather_service.dart';
import 'location_service.dart';
import 'open_meteo_service.dart';

///
///
///     API
class RealWeatherService {
  ///
  ///
  /// 1. GPS
  /// 2. VWorld API //
  /// 3.
  /// 4.  API
  /// 5. Weather
  static Future<Weather?> getCurrentLocationWeather() async {
    try {
      print('       ...');

      final locationInfo = await LocationService.getCurrentLocationInfo();
      if (locationInfo == null) {
        print(' GPS ,    ');
        return null;
      }

      return getWeatherForCoordinates(
        latitude: locationInfo['latitude'] as double,
        longitude: locationInfo['longitude'] as double,
        address: locationInfo['address'] as String?,
      );
    } catch (e) {
      print('    : $e');
      return null;
    }
  }

  ///   Weather
  static Future<Weather?> getWeatherForCoordinates({
    required double latitude,
    required double longitude,
    String? address,
  }) async {
    try {
      final resolvedAddress =
          address ??
          await LocationService.getAddressFromCoordinates(
            latitude: latitude,
            longitude: longitude,
          ) ??
          '현재 위치';

      final locationInfo = {
        'latitude': latitude,
        'longitude': longitude,
        'address': resolvedAddress,
      };

      print('  : $resolvedAddress ($latitude, $longitude)');

      //  2: GPS
      final gridCoords = KoreaWeatherService.convertToGrid(latitude, longitude);
      final nx = gridCoords['nx']!;
      final ny = gridCoords['ny']!;

      print('   : nx=$nx, ny=$ny');

      //  3:
      final baseTimeInfo = KoreaWeatherService.getCurrentBaseTime();
      final baseDate = baseTimeInfo['baseDate']!;
      final baseTime = baseTimeInfo['baseTime']!;

      print('  API : $baseDate $baseTime');

      //  4:  API    (   )
      Map<String, dynamic> weatherData;
      try {
        weatherData = await KoreaWeatherService.getWeatherForecast(
          nx: nx,
          ny: ny,
          baseDate: baseDate,
          baseTime: baseTime,
        );
      } catch (e) {
        print('  API ,    : $e');
        weatherData = {};
      }

      try {
        final supplementary = await OpenMeteoService.getWeather(
          latitude: latitude,
          longitude: longitude,
        );
        if (weatherData.isEmpty) {
          weatherData = supplementary;
        } else {
          for (final key in const [
            'pressure',
            'visibility',
            'uvIndex',
            'sunrise',
            'sunset',
            'feelsLike',
          ]) {
            weatherData[key] = supplementary[key];
          }
          if (weatherData['hourlyForecast'] is! List ||
              (weatherData['hourlyForecast'] as List).isEmpty) {
            weatherData['hourlyForecast'] = supplementary['hourlyForecast'];
          }
          weatherData['maxTemp'] ??= supplementary['maxTemp'];
          weatherData['minTemp'] ??= supplementary['minTemp'];
        }
      } catch (e) {
        if (weatherData.isEmpty) rethrow;
        print('  Open-Meteo supplementary data unavailable: $e');
      }

      //  5: Weather
      final weather = _createWeatherEntity(
        locationInfo: locationInfo,
        weatherData: weatherData,
      );

      print('     ');
      return weather;
    } catch (e) {
      print('    : $e');
      return null;
    }
  }

  ///    Weather
  static Weather _createWeatherEntity({
    required Map<String, dynamic> locationInfo,
    required Map<String, dynamic> weatherData,
  }) {
    final now = DateTime.now();

    //
    final temperature = weatherData['temperature'] ?? 0.0;
    final skyCondition = weatherData['skyCondition'] ?? 'clear';
    final precipitationType = weatherData['precipitationType'] ?? 'none';
    final precipitationProbability = (weatherData['pop'] as num?)?.toInt() ?? 0;

    //
    final weatherCondition = _determineWeatherCondition(
      skyCondition,
      precipitationType,
    );
    final weatherIcon = _getWeatherIcon(weatherCondition['condition']!);

    return Weather(
      //
      location: locationInfo['address'] ?? '현재 위치',
      latitude: locationInfo['latitude'] ?? 0.0,
      longitude: locationInfo['longitude'] ?? 0.0,

      //
      temperature: temperature,
      condition: weatherCondition['condition']!,
      description: weatherCondition['description']!,

      //
      maxTemperature: weatherData['maxTemp'],
      minTemperature: weatherData['minTemp'],
      humidity: weatherData['humidity'] ?? 0,
      windSpeed: weatherData['windSpeed'] ?? 0.0,
      windDirection: weatherData['windDirection'] ?? 0,
      pressure: (weatherData['pressure'] as num?)?.toDouble() ?? 0.0,
      visibility: (weatherData['visibility'] as num?)?.toDouble() ?? 0.0,
      uvIndex: (weatherData['uvIndex'] as num?)?.toInt() ?? 0,
      feelsLike: (weatherData['feelsLike'] as num?)?.toDouble() ?? temperature,
      //
      precipitation: weatherData['precipitation'] ?? 0.0,
      precipitationProbability: precipitationProbability,
      precipitationType: precipitationType,
      skyCondition: skyCondition,

      //  / ( )
      sunrise:
          weatherData['sunrise'] as DateTime? ??
          DateTime(now.year, now.month, now.day, 6, 30),
      sunset:
          weatherData['sunset'] as DateTime? ??
          DateTime(now.year, now.month, now.day, 18, 30),

      //  UI
      icon: weatherIcon,
      lastUpdated: now,

      //
      dataSource: 'korea_weather_api',
      hourlyForecast:
          (weatherData['hourlyForecast'] as List<dynamic>?)
              ?.whereType<HourlyWeather>()
              .toList() ??
          const [],
    );
  }

  ///
  static Map<String, String> _determineWeatherCondition(
    String skyCondition,
    String precipitationType,
  ) {
    //
    if (precipitationType != 'none') {
      switch (precipitationType) {
        case 'rain':
          return {'condition': 'rainy', 'description': '비'};
        case 'snow':
          return {'condition': 'snowy', 'description': '눈'};
        case 'rain_snow':
          return {'condition': 'sleet', 'description': '진눈깨비'};
        case 'drizzle':
          return {'condition': 'drizzle', 'description': '이슬비'};
        default:
          break;
      }
    }

    //
    switch (skyCondition) {
      case 'clear':
        return {'condition': 'sunny', 'description': '맑음'};
      case 'partly_cloudy':
        return {'condition': 'partly_cloudy', 'description': '구름 조금'};
      case 'cloudy':
        return {'condition': 'cloudy', 'description': '흐림'};
      default:
        return {'condition': 'sunny', 'description': '맑음'};
    }
  }

  ///
  static String _getWeatherIcon(String condition) {
    switch (condition) {
      case 'sunny':
        return '';
      case 'partly_cloudy':
        return '';
      case 'cloudy':
        return '';
      case 'rainy':
        return '';
      case 'snowy':
        return '';
      case 'sleet':
        return '';
      case 'drizzle':
        return '';
      default:
        return '';
    }
  }
}
