import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../domain/entities/hourly_weather.dart';
import '../../domain/entities/weather_forecast.dart';

class OpenMeteoService {
  static Future<Map<String, dynamic>> getWeather({
    required double latitude,
    required double longitude,
  }) async {
    final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
      'latitude': latitude.toString(),
      'longitude': longitude.toString(),
      'current': [
        'temperature_2m',
        'relative_humidity_2m',
        'apparent_temperature',
        'precipitation',
        'weather_code',
        'wind_speed_10m',
        'wind_direction_10m',
        'surface_pressure',
        'visibility',
        'uv_index',
      ].join(','),
      'hourly': 'temperature_2m,precipitation_probability,weather_code',
      'daily':
          'temperature_2m_max,temperature_2m_min,sunrise,sunset,uv_index_max',
      'forecast_days': '2',
      'timezone': 'Asia/Seoul',
    });

    final response = await http.get(uri).timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw Exception('Open-Meteo HTTP ${response.statusCode}');
    }

    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final current = body['current'] as Map<String, dynamic>;
    final daily = body['daily'] as Map<String, dynamic>;

    final weatherCode = (current['weather_code'] as num).toInt();
    final sunrise = DateTime.parse((daily['sunrise'] as List).first as String);
    final sunset = DateTime.parse((daily['sunset'] as List).first as String);

    return {
      'temperature': (current['temperature_2m'] as num).toDouble(),
      'maxTemp': ((daily['temperature_2m_max'] as List).first as num)
          .toDouble(),
      'minTemp': ((daily['temperature_2m_min'] as List).first as num)
          .toDouble(),
      'feelsLike': (current['apparent_temperature'] as num).toDouble(),
      'humidity': (current['relative_humidity_2m'] as num).toInt(),
      'windSpeed': (current['wind_speed_10m'] as num).toDouble() / 3.6,
      'windDirection': (current['wind_direction_10m'] as num).toInt(),
      'pressure': (current['surface_pressure'] as num).toDouble(),
      'visibility': (current['visibility'] as num).toDouble() / 1000,
      'uvIndex':
          (current['uv_index'] as num?)?.round() ??
          ((daily['uv_index_max'] as List).first as num).round(),
      'precipitation': (current['precipitation'] as num).toDouble(),
      'pop': 0,
      'precipitationType': _precipitationType(weatherCode),
      'skyCondition': _skyCondition(weatherCode),
      'sunrise': sunrise,
      'sunset': sunset,
      'hourlyForecast': _hourlyForecast(body['hourly'] as Map<String, dynamic>),
    };
  }

  static Future<List<WeatherForecast>> getForecast({
    required double latitude,
    required double longitude,
  }) async {
    final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
      'latitude': latitude.toString(),
      'longitude': longitude.toString(),
      'daily': [
        'temperature_2m_max',
        'temperature_2m_min',
        'weather_code',
        'relative_humidity_2m_max',
        'wind_speed_10m_max',
      ].join(','),
      'forecast_days': '7',
      'timezone': 'Asia/Seoul',
    });

    final response = await http.get(uri).timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw Exception('Open-Meteo forecast HTTP ${response.statusCode}');
    }

    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final daily = body['daily'] as Map<String, dynamic>;
    final dates = (daily['time'] as List).cast<String>();
    final maxTemperatures = (daily['temperature_2m_max'] as List).cast<num>();
    final minTemperatures = (daily['temperature_2m_min'] as List).cast<num>();
    final codes = (daily['weather_code'] as List).cast<num>();
    final humidities = (daily['relative_humidity_2m_max'] as List).cast<num>();
    final windSpeeds = (daily['wind_speed_10m_max'] as List).cast<num>();

    return [
      for (var i = 0; i < dates.length; i++)
        WeatherForecast(
          date: DateTime.parse(dates[i]),
          maxTemperature: maxTemperatures[i].toDouble(),
          minTemperature: minTemperatures[i].toDouble(),
          condition: _condition(codes[i].toInt()),
          description: _description(codes[i].toInt()),
          humidity: humidities[i].round(),
          windSpeed: windSpeeds[i].toDouble() / 3.6,
          icon: _condition(codes[i].toInt()),
        ),
    ];
  }

  static List<HourlyWeather> _hourlyForecast(Map<String, dynamic> hourly) {
    final times = (hourly['time'] as List).cast<String>();
    final temperatures = (hourly['temperature_2m'] as List).cast<num>();
    final probabilities = (hourly['precipitation_probability'] as List)
        .cast<num>();
    final codes = (hourly['weather_code'] as List).cast<num>();
    final now = DateTime.now();

    final start = times.indexWhere(
      (time) => !DateTime.parse(time).isBefore(now),
    );
    final first = start < 0 ? 0 : start;

    return [
      for (var i = first; i < times.length && i < first + 8; i++)
        HourlyWeather(
          time: DateTime.parse(times[i]),
          temperature: temperatures[i].toDouble(),
          condition: _condition(codes[i].toInt()),
          precipitationProbability: probabilities[i].toInt(),
        ),
    ];
  }

  static String _condition(int code) {
    if (code >= 71 && code <= 86) return 'snowy';
    if ((code >= 51 && code <= 67) || code >= 80) return 'rainy';
    if (code == 2) return 'partly_cloudy';
    if (code == 3 || code == 45 || code == 48) return 'cloudy';
    return 'sunny';
  }

  static String _description(int code) {
    if (code >= 95) return '뇌우';
    if (code >= 80) return '소나기';
    if (code >= 51 && code <= 57) return '이슬비';

    switch (_condition(code)) {
      case 'rainy':
        return '비';
      case 'snowy':
        return '눈';
      case 'partly_cloudy':
        return '구름 조금';
      case 'cloudy':
        return '흐림';
      default:
        return '맑음';
    }
  }

  static String _skyCondition(int code) {
    switch (_condition(code)) {
      case 'partly_cloudy':
        return 'partly_cloudy';
      case 'cloudy':
        return 'cloudy';
      default:
        return 'clear';
    }
  }

  static String _precipitationType(int code) {
    if (code >= 71 && code <= 86) return 'snow';
    if ((code >= 51 && code <= 67) || code >= 80) return 'rain';
    return 'none';
  }
}
