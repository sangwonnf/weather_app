import 'package:equatable/equatable.dart';

class WeatherForecast extends Equatable {
  final DateTime date;
  final double maxTemperature;
  final double minTemperature;
  final String condition;
  final String description;
  final int humidity;
  final double windSpeed;
  final String icon;

  const WeatherForecast({
    required this.date,
    required this.maxTemperature,
    required this.minTemperature,
    required this.condition,
    required this.description,
    required this.humidity,
    required this.windSpeed,
    required this.icon,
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
        icon,
      ];

  WeatherForecast copyWith({
    DateTime? date,
    double? maxTemperature,
    double? minTemperature,
    String? condition,
    String? description,
    int? humidity,
    double? windSpeed,
    String? icon,
  }) {
    return WeatherForecast(
      date: date ?? this.date,
      maxTemperature: maxTemperature ?? this.maxTemperature,
      minTemperature: minTemperature ?? this.minTemperature,
      condition: condition ?? this.condition,
      description: description ?? this.description,
      humidity: humidity ?? this.humidity,
      windSpeed: windSpeed ?? this.windSpeed,
      icon: icon ?? this.icon,
    );
  }
}