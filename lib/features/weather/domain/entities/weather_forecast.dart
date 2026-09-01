import 'package:equatable/equatable.dart';

import 'hourly_weather.dart';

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
  });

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
    );
  }
}
