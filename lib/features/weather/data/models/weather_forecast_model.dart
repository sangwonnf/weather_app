import '../../domain/entities/weather_forecast.dart';

class WeatherForecastModel extends WeatherForecast {
  const WeatherForecastModel({
    required super.date,
    required super.maxTemperature,
    required super.minTemperature,
    required super.condition,
    required super.description,
    required super.humidity,
    required super.windSpeed,
    required super.icon,
  });

  factory WeatherForecastModel.fromJson(Map<String, dynamic> json) {
    return WeatherForecastModel(
      date: DateTime.parse(json['date'] as String),
      maxTemperature: (json['max_temperature'] as num).toDouble(),
      minTemperature: (json['min_temperature'] as num).toDouble(),
      condition: json['condition'] as String,
      description: json['description'] as String,
      humidity: (json['humidity'] as num?)?.toInt(),
      windSpeed: (json['wind_speed'] as num?)?.toDouble(),
      icon: json['icon'] as String,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'date': date.toIso8601String().split('T')[0],
      'max_temperature': maxTemperature,
      'min_temperature': minTemperature,
      'condition': condition,
      'description': description,
      'humidity': humidity,
      'wind_speed': windSpeed,
      'icon': icon,
    };
  }

  factory WeatherForecastModel.fromEntity(WeatherForecast forecast) {
    return WeatherForecastModel(
      date: forecast.date,
      maxTemperature: forecast.maxTemperature,
      minTemperature: forecast.minTemperature,
      condition: forecast.condition,
      description: forecast.description,
      humidity: forecast.humidity,
      windSpeed: forecast.windSpeed,
      icon: forecast.icon,
    );
  }
}
