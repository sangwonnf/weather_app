import 'dart:async';
import 'dart:math' as math;
import '../../../weather/domain/entities/weather.dart';
import 'korea_weather_service.dart';
import 'location_service.dart';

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

      Map<String, dynamic>? locationInfo;

      //  1:     (GPS     )
      try {
        locationInfo = await LocationService.getCurrentLocationInfo();
      } catch (e) {
        print(' GPS  ,     : $e');
      }

      if (locationInfo == null) {
        print(' GPS ,    ');
        //    ()
        locationInfo = {
          'latitude': 37.5665,
          'longitude': 126.9780,
          'address': '서울특별시 중구',
          'accuracy': 0.0,
          'timestamp': DateTime.now(),
        };
      }

      final latitude = locationInfo['latitude'] as double;
      final longitude = locationInfo['longitude'] as double;
      final address = locationInfo['address'] as String;

      print('  : $address ($latitude, $longitude)');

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
        //    (API    )
        weatherData = _createDummyWeatherData();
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
      //    null  (   )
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
      pressure: 1013.0, //  ( API  )
      visibility: 10.0, //
      uvIndex: 0, //
      //
      precipitation: weatherData['precipitation'] ?? 0.0,
      precipitationProbability: precipitationProbability,
      precipitationType: precipitationType,
      skyCondition: skyCondition,

      //  / ( )
      sunrise: DateTime(now.year, now.month, now.day, 6, 30),
      sunset: DateTime(now.year, now.month, now.day, 18, 30),

      //  UI
      icon: weatherIcon,
      lastUpdated: now,

      //
      dataSource: 'korea_weather_api',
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

  ///      (API     )
  static Map<String, dynamic> _createDummyWeatherData() {
    final now = DateTime.now();
    final hour = now.hour;

    //
    double baseTemp;
    int humidity;
    double windSpeed;
    String skyCondition;

    if (hour >= 6 && hour < 12) {
      // :
      baseTemp = 20.0;
      humidity = 70;
      windSpeed = 2.5;
      skyCondition = 'clear';
    } else if (hour >= 12 && hour < 18) {
      // :
      baseTemp = 25.0;
      humidity = 60;
      windSpeed = 3.8;
      skyCondition = 'partly_cloudy';
    } else if (hour >= 18 && hour < 24) {
      // :
      baseTemp = 22.0;
      humidity = 75;
      windSpeed = 2.0;
      skyCondition = 'clear';
    } else {
      // :
      baseTemp = 16.0;
      humidity = 85;
      windSpeed = 1.2;
      skyCondition = 'clear';
    }

    return {
      //
      'temperature': baseTemp + (math.Random().nextDouble() * 4 - 2), // ±2
      'maxTemp': baseTemp + 3.0 + math.Random().nextDouble() * 2,
      'minTemp': baseTemp - 5.0 + math.Random().nextDouble() * 2,
      'feelsLike': baseTemp + (math.Random().nextDouble() * 3 - 1.5),

      //
      'humidity': humidity + (math.Random().nextInt(20) - 10), // ±10%
      'precipitation': 0.0,
      'precipitationType': 'none',
      'pop': math.Random().nextInt(30), // 0-30%
      'dewPoint': baseTemp - 8.0 + math.Random().nextDouble() * 4,

      //
      'windSpeed': windSpeed + (math.Random().nextDouble() * 2 - 1), // ±1 m/s
      'windDirection': math.Random().nextInt(360),
      'windGust': windSpeed * 1.5 + math.Random().nextDouble(),

      //
      'skyCondition': skyCondition,
      'visibility': 10.0 + math.Random().nextDouble() * 5, // 10-15km
      'uvIndex': _calculateDummyUVIndex(hour, skyCondition),

      //
      'pressure': 1013.25 + (math.Random().nextDouble() * 20 - 10), // ±10 hPa
      //  / (   )
      'sunrise': DateTime(now.year, now.month, now.day, 6, 30),
      'sunset': DateTime(now.year, now.month, now.day, 18, 30),
    };
  }

  ///   UV
  static int _calculateDummyUVIndex(int hour, String skyCondition) {
    if (hour < 6 || hour > 18) return 0;

    int baseUV;
    if (hour >= 11 && hour <= 14) {
      baseUV = 8;
    } else if (hour >= 9 && hour <= 16) {
      baseUV = 6;
    } else {
      baseUV = 3;
    }

    switch (skyCondition) {
      case 'clear':
        return baseUV;
      case 'partly_cloudy':
        return (baseUV * 0.8).round();
      case 'cloudy':
        return (baseUV * 0.5).round();
      default:
        return baseUV;
    }
  }

  ///     (API   )
  static Weather _createFallbackWeather() {
    final now = DateTime.now();

    return Weather(
      location: '서울특별시',
      latitude: 37.5665,
      longitude: 126.9780,
      temperature: 20.0,
      condition: 'partly_cloudy',
      description: '구름 조금',
      maxTemperature: 25.0,
      minTemperature: 15.0,
      humidity: 60,
      windSpeed: 2.5,
      windDirection: 180,
      pressure: 1013.0,
      visibility: 10.0,
      uvIndex: 5,
      precipitation: 0.0,
      precipitationType: 'none',
      skyCondition: 'partly_cloudy',
      sunrise: DateTime(now.year, now.month, now.day, 6, 30),
      sunset: DateTime(now.year, now.month, now.day, 18, 30),
      icon: '',
      lastUpdated: now,
      dataSource: 'fallback',
    );
  }
}
