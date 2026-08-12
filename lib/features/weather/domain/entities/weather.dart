import 'package:equatable/equatable.dart';

import 'hourly_weather.dart';

class Weather extends Equatable {
  //
  final String location;
  final double latitude;
  final double longitude;

  //
  final double temperature;
  final String condition;
  final String description;

  //
  final double? maxTemperature;
  final double? minTemperature;
  final double? feelsLike;
  final int humidity;
  final double windSpeed;
  final int windDirection;
  final double pressure;
  final double visibility;
  final int uvIndex;

  //   ()
  final double precipitation;
  final int precipitationProbability;
  final String precipitationType; // none, rain, snow, rain_snow
  final String skyCondition; // clear, partly_cloudy, cloudy

  // /
  final DateTime sunrise;
  final DateTime sunset;

  // UI
  final String icon;
  final DateTime lastUpdated;

  //
  final String dataSource; // 'korea_weather_api', 'fallback', etc.
  final List<HourlyWeather> hourlyForecast;

  const Weather({
    required this.location,
    required this.latitude,
    required this.longitude,
    required this.temperature,
    required this.condition,
    required this.description,
    this.maxTemperature,
    this.minTemperature,
    this.feelsLike,
    required this.humidity,
    required this.windSpeed,
    required this.windDirection,
    required this.pressure,
    required this.visibility,
    required this.uvIndex,
    required this.precipitation,
    this.precipitationProbability = 0,
    required this.precipitationType,
    required this.skyCondition,
    required this.sunrise,
    required this.sunset,
    required this.icon,
    required this.lastUpdated,
    required this.dataSource,
    this.hourlyForecast = const [],
  });

  @override
  List<Object?> get props => [
    location,
    latitude,
    longitude,
    temperature,
    condition,
    description,
    maxTemperature,
    minTemperature,
    feelsLike,
    humidity,
    windSpeed,
    windDirection,
    pressure,
    visibility,
    uvIndex,
    precipitation,
    precipitationProbability,
    precipitationType,
    skyCondition,
    sunrise,
    sunset,
    icon,
    lastUpdated,
    dataSource,
    hourlyForecast,
  ];

  Weather copyWith({
    String? location,
    double? latitude,
    double? longitude,
    double? temperature,
    String? condition,
    String? description,
    double? maxTemperature,
    double? minTemperature,
    double? feelsLike,
    int? humidity,
    double? windSpeed,
    int? windDirection,
    double? pressure,
    double? visibility,
    int? uvIndex,
    double? precipitation,
    int? precipitationProbability,
    String? precipitationType,
    String? skyCondition,
    DateTime? sunrise,
    DateTime? sunset,
    String? icon,
    DateTime? lastUpdated,
    String? dataSource,
    List<HourlyWeather>? hourlyForecast,
  }) {
    return Weather(
      location: location ?? this.location,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      temperature: temperature ?? this.temperature,
      condition: condition ?? this.condition,
      description: description ?? this.description,
      maxTemperature: maxTemperature ?? this.maxTemperature,
      minTemperature: minTemperature ?? this.minTemperature,
      feelsLike: feelsLike ?? this.feelsLike,
      humidity: humidity ?? this.humidity,
      windSpeed: windSpeed ?? this.windSpeed,
      windDirection: windDirection ?? this.windDirection,
      pressure: pressure ?? this.pressure,
      visibility: visibility ?? this.visibility,
      uvIndex: uvIndex ?? this.uvIndex,
      precipitation: precipitation ?? this.precipitation,
      precipitationProbability:
          precipitationProbability ?? this.precipitationProbability,
      precipitationType: precipitationType ?? this.precipitationType,
      skyCondition: skyCondition ?? this.skyCondition,
      sunrise: sunrise ?? this.sunrise,
      sunset: sunset ?? this.sunset,
      icon: icon ?? this.icon,
      lastUpdated: lastUpdated ?? this.lastUpdated,
      dataSource: dataSource ?? this.dataSource,
      hourlyForecast: hourlyForecast ?? this.hourlyForecast,
    );
  }
}
