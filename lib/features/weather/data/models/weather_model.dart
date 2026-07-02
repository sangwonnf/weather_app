import '../../domain/entities/weather.dart';

class WeatherModel extends Weather {
  const WeatherModel({
    required super.location,
    required super.latitude,
    required super.longitude,
    required super.temperature,
    required super.condition,
    required super.description,
    super.maxTemperature,
    super.minTemperature,
    required super.humidity,
    required super.windSpeed,
    required super.windDirection,
    required super.pressure,
    required super.visibility,
    required super.uvIndex,
    required super.precipitation,
    required super.precipitationType,
    required super.skyCondition,
    required super.sunrise,
    required super.sunset,
    required super.icon,
    required super.lastUpdated,
    required super.dataSource,
  });

  factory WeatherModel.fromJson(Map<String, dynamic> json) {
    return WeatherModel(
      location: json['location'] as String,
      latitude: (json['latitude'] as num?)?.toDouble() ?? 37.5665,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 126.9780,
      temperature: (json['temperature'] as num).toDouble(),
      condition: json['condition'] as String,
      description: json['description'] as String,
      maxTemperature: (json['max_temperature'] as num?)?.toDouble(),
      minTemperature: (json['min_temperature'] as num?)?.toDouble(),
      humidity: json['humidity'] as int,
      windSpeed: (json['wind_speed'] as num).toDouble(),
      windDirection: json['wind_direction'] as int? ?? 0,
      pressure: (json['pressure'] as num).toDouble(),
      visibility: (json['visibility'] as num).toDouble(),
      uvIndex: json['uv_index'] as int,
      precipitation: (json['precipitation'] as num?)?.toDouble() ?? 0.0,
      precipitationType: json['precipitation_type'] as String? ?? 'none',
      skyCondition: json['sky_condition'] as String? ?? 'clear',
      sunrise: DateTime.parse(json['sunrise'] as String),
      sunset: DateTime.parse(json['sunset'] as String),
      icon: json['icon'] as String,
      lastUpdated: DateTime.parse(json['last_updated'] as String),
      dataSource: json['data_source'] as String? ?? 'fallback',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'location': location,
      'latitude': latitude,
      'longitude': longitude,
      'temperature': temperature,
      'condition': condition,
      'description': description,
      'max_temperature': maxTemperature,
      'min_temperature': minTemperature,
      'humidity': humidity,
      'wind_speed': windSpeed,
      'wind_direction': windDirection,
      'pressure': pressure,
      'visibility': visibility,
      'uv_index': uvIndex,
      'precipitation': precipitation,
      'precipitation_type': precipitationType,
      'sky_condition': skyCondition,
      'sunrise': sunrise.toIso8601String(),
      'sunset': sunset.toIso8601String(),
      'icon': icon,
      'last_updated': lastUpdated.toIso8601String(),
      'data_source': dataSource,
    };
  }

  factory WeatherModel.fromEntity(Weather weather) {
    return WeatherModel(
      location: weather.location,
      latitude: weather.latitude,
      longitude: weather.longitude,
      temperature: weather.temperature,
      condition: weather.condition,
      description: weather.description,
      maxTemperature: weather.maxTemperature,
      minTemperature: weather.minTemperature,
      humidity: weather.humidity,
      windSpeed: weather.windSpeed,
      windDirection: weather.windDirection,
      pressure: weather.pressure,
      visibility: weather.visibility,
      uvIndex: weather.uvIndex,
      precipitation: weather.precipitation,
      precipitationType: weather.precipitationType,
      skyCondition: weather.skyCondition,
      sunrise: weather.sunrise,
      sunset: weather.sunset,
      icon: weather.icon,
      lastUpdated: weather.lastUpdated,
      dataSource: weather.dataSource,
    );
  }
}