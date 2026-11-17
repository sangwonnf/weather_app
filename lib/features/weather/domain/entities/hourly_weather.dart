import 'package:equatable/equatable.dart';

import 'weather_condition_type.dart';

class HourlyWeather extends Equatable {
  final DateTime time;
  final double temperature;
  final String condition;
  final int? precipitationProbability;
  final String? precipitationAmount;
  final double? windSpeed;
  final int? windDirection;
  final String? windSpeedLabel;
  final String? precipitationType;
  final int? precipitationTypeCode;
  final String? skyCondition;
  final int? skyCode;
  final double? precipitationMm;
  final double? snowDepthCm;
  final double? lightningStrength;
  final WeatherConditionType? normalizedCondition;

  const HourlyWeather({
    required this.time,
    required this.temperature,
    required this.condition,
    required this.precipitationProbability,
    this.precipitationAmount,
    this.windSpeed,
    this.windDirection,
    this.windSpeedLabel,
    this.precipitationType,
    this.precipitationTypeCode,
    this.skyCondition,
    this.skyCode,
    this.precipitationMm,
    this.snowDepthCm,
    this.lightningStrength,
    this.normalizedCondition,
  });

  WeatherConditionType get resolvedCondition =>
      normalizedCondition ??
      WeatherConditionType.resolve(
        condition: condition,
        skyCondition: skyCondition,
        precipitationType: precipitationType,
        precipitationTypeCode: precipitationTypeCode,
        precipitationMm: precipitationMm,
        snowDepthCm: snowDepthCm,
        lightningStrength: lightningStrength,
      );

  @override
  List<Object?> get props => [
    time,
    temperature,
    condition,
    precipitationProbability,
    precipitationAmount,
    windSpeed,
    windDirection,
    windSpeedLabel,
    precipitationType,
    precipitationTypeCode,
    skyCondition,
    skyCode,
    precipitationMm,
    snowDepthCm,
    lightningStrength,
    normalizedCondition,
  ];
}
