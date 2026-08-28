import '../../domain/entities/hourly_weather.dart';
import '../../domain/entities/weather_forecast.dart';

/// Typed result produced by the KMA forecast adapter.
class KoreaWeatherData {
  final double? temperature;
  final double? maxTemperature;
  final double? minTemperature;
  final int? humidity;
  final double? windSpeed;
  final int? windDirection;
  final double? pressure;
  final double? visibility;
  final int? uvIndex;
  final double? feelsLike;
  final double? precipitation;
  final int? precipitationProbability;
  final String? precipitationType;
  final String? skyCondition;
  final DateTime? sunrise;
  final DateTime? sunset;
  final List<HourlyWeather> hourlyForecast;
  final List<WeatherForecast> dailyForecast;

  const KoreaWeatherData({
    this.temperature,
    this.maxTemperature,
    this.minTemperature,
    this.humidity,
    this.windSpeed,
    this.windDirection,
    this.pressure,
    this.visibility,
    this.uvIndex,
    this.feelsLike,
    this.precipitation,
    this.precipitationProbability,
    this.precipitationType,
    this.skyCondition,
    this.sunrise,
    this.sunset,
    this.hourlyForecast = const [],
    this.dailyForecast = const [],
  });

  factory KoreaWeatherData.fromDecoded(Map<String, dynamic> data) {
    return KoreaWeatherData(
      temperature: (data['temperature'] as num?)?.toDouble(),
      maxTemperature: (data['maxTemp'] as num?)?.toDouble(),
      minTemperature: (data['minTemp'] as num?)?.toDouble(),
      humidity: (data['humidity'] as num?)?.toInt(),
      windSpeed: (data['windSpeed'] as num?)?.toDouble(),
      windDirection: (data['windDirection'] as num?)?.toInt(),
      pressure: (data['pressure'] as num?)?.toDouble(),
      visibility: (data['visibility'] as num?)?.toDouble(),
      uvIndex: (data['uvIndex'] as num?)?.toInt(),
      feelsLike: (data['feelsLike'] as num?)?.toDouble(),
      precipitation: (data['precipitation'] as num?)?.toDouble(),
      precipitationProbability: (data['pop'] as num?)?.toInt(),
      precipitationType: data['precipitationType'] as String?,
      skyCondition: data['skyCondition'] as String?,
      sunrise: data['sunrise'] as DateTime?,
      sunset: data['sunset'] as DateTime?,
      hourlyForecast:
          (data['hourlyForecast'] as List<dynamic>?)
              ?.whereType<HourlyWeather>()
              .toList() ??
          const [],
      dailyForecast:
          (data['dailyForecast'] as List<dynamic>?)
              ?.whereType<WeatherForecast>()
              .toList() ??
          const [],
    );
  }

  KoreaWeatherData mergeObservation(KoreaObservationData observation) {
    return KoreaWeatherData(
      temperature: observation.temperature ?? temperature,
      maxTemperature: maxTemperature,
      minTemperature: minTemperature,
      humidity: observation.humidity ?? humidity,
      windSpeed: observation.windSpeed ?? windSpeed,
      windDirection: observation.windDirection ?? windDirection,
      pressure: pressure,
      visibility: visibility,
      uvIndex: uvIndex,
      feelsLike: feelsLike,
      precipitation: observation.precipitation ?? precipitation,
      precipitationProbability: precipitationProbability,
      precipitationType: observation.precipitationType ?? precipitationType,
      skyCondition: skyCondition,
      sunrise: sunrise,
      sunset: sunset,
      hourlyForecast: hourlyForecast,
      dailyForecast: dailyForecast,
    );
  }

  KoreaWeatherData mergeSurface(KoreaSurfaceObservation observation) {
    return KoreaWeatherData(
      temperature: temperature,
      maxTemperature: maxTemperature,
      minTemperature: minTemperature,
      humidity: humidity,
      windSpeed: windSpeed,
      windDirection: windDirection,
      pressure: observation.pressure ?? pressure,
      visibility: observation.visibility ?? visibility,
      uvIndex: uvIndex,
      feelsLike: feelsLike,
      precipitation: precipitation,
      precipitationProbability: precipitationProbability,
      precipitationType: precipitationType,
      skyCondition: skyCondition,
      sunrise: sunrise,
      sunset: sunset,
      hourlyForecast: hourlyForecast,
      dailyForecast: dailyForecast,
    );
  }
}

class KoreaSurfaceObservation {
  final double? pressure;
  final double? visibility;

  const KoreaSurfaceObservation({this.pressure, this.visibility});

  factory KoreaSurfaceObservation.fromItem(Map<String, dynamic> item) {
    final seaLevel = double.tryParse(item['ps']?.toString() ?? '');
    final station = double.tryParse(item['pa']?.toString() ?? '');
    final vs = double.tryParse(item['vs']?.toString() ?? '');
    return KoreaSurfaceObservation(
      pressure: seaLevel ?? station,
      visibility: vs == null || vs <= 0 ? null : (vs >= 100 ? vs / 100 : vs),
    );
  }

  bool get hasData => pressure != null || visibility != null;
}

class KoreaObservationData {
  final double? temperature;
  final int? humidity;
  final double? windSpeed;
  final int? windDirection;
  final double? precipitation;
  final String? precipitationType;

  const KoreaObservationData({
    this.temperature,
    this.humidity,
    this.windSpeed,
    this.windDirection,
    this.precipitation,
    this.precipitationType,
  });

  factory KoreaObservationData.fromDecoded(Map<String, dynamic> data) {
    return KoreaObservationData(
      temperature: (data['temperature'] as num?)?.toDouble(),
      humidity: (data['humidity'] as num?)?.toInt(),
      windSpeed: (data['windSpeed'] as num?)?.toDouble(),
      windDirection: (data['windDirection'] as num?)?.toInt(),
      precipitation: (data['precipitation'] as num?)?.toDouble(),
      precipitationType: data['precipitationType'] as String?,
    );
  }
}
