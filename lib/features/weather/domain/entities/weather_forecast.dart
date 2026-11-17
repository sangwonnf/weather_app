import 'package:equatable/equatable.dart';

import 'hourly_weather.dart';
import 'weather_condition_type.dart';

class WeatherForecast extends Equatable {
  final DateTime date;
  final double maxTemperature;
  final double minTemperature;
  final String condition;
  final String description;
  final int? humidity;
  final double? windSpeed;
  final String? precipitationAmount;
  final String icon;
  final List<HourlyWeather> hourlyForecast;
  final String? precipitationType;
  final int? precipitationTypeCode;
  final String? windSpeedLabel;
  final WeatherConditionType? normalizedCondition;

  const WeatherForecast({
    required this.date,
    required this.maxTemperature,
    required this.minTemperature,
    required this.condition,
    required this.description,
    required this.humidity,
    required this.windSpeed,
    this.precipitationAmount,
    required this.icon,
    this.hourlyForecast = const [],
    this.precipitationType,
    this.precipitationTypeCode,
    this.windSpeedLabel,
    this.normalizedCondition,
  });

  WeatherConditionType get resolvedCondition =>
      normalizedCondition ??
      WeatherConditionType.resolve(
        condition: condition,
        precipitationType: precipitationType,
        precipitationTypeCode: precipitationTypeCode,
      );

  @override
  List<Object?> get props => [
    date,
    maxTemperature,
    minTemperature,
    condition,
    description,
    humidity,
    windSpeed,
    precipitationAmount,
    icon,
    hourlyForecast,
    precipitationType,
    precipitationTypeCode,
    windSpeedLabel,
    normalizedCondition,
  ];

  WeatherForecast copyWith({
    DateTime? date,
    double? maxTemperature,
    double? minTemperature,
    String? condition,
    String? description,
    int? humidity,
    double? windSpeed,
    String? precipitationAmount,
    String? icon,
    List<HourlyWeather>? hourlyForecast,
    String? precipitationType,
    int? precipitationTypeCode,
    String? windSpeedLabel,
    WeatherConditionType? normalizedCondition,
  }) {
    return WeatherForecast(
      date: date ?? this.date,
      maxTemperature: maxTemperature ?? this.maxTemperature,
      minTemperature: minTemperature ?? this.minTemperature,
      condition: condition ?? this.condition,
      description: description ?? this.description,
      humidity: humidity ?? this.humidity,
      windSpeed: windSpeed ?? this.windSpeed,
      precipitationAmount: precipitationAmount ?? this.precipitationAmount,
      icon: icon ?? this.icon,
      hourlyForecast: hourlyForecast ?? this.hourlyForecast,
      precipitationType: precipitationType ?? this.precipitationType,
      precipitationTypeCode: precipitationTypeCode ?? this.precipitationTypeCode,
      windSpeedLabel: windSpeedLabel ?? this.windSpeedLabel,
      normalizedCondition: normalizedCondition ?? this.normalizedCondition,
    );
  }
}
