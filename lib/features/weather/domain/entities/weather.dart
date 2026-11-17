import 'package:equatable/equatable.dart';

import 'air_quality.dart';
import 'hourly_weather.dart';
import 'observation_provenance.dart';
import 'weather_condition_type.dart';
import 'weather_warning.dart';

class Weather extends Equatable {
  final String location;
  final double latitude;
  final double longitude;

  final double temperature;
  final String condition;
  final String description;

  final double? maxTemperature;
  final double? minTemperature;
  final double? feelsLike;
  final int? humidity;
  final double? windSpeed;
  final int? windDirection;
  final double? pressure;
  final double? visibility;
  final int? uvIndex;

  final double? precipitation;
  final int? precipitationProbability;
  final String
  precipitationType; // none, rain, showers, drizzle, sleet, snow, snow_flurry
  final String skyCondition; // clear, partly_cloudy, cloudy

  final DateTime? sunrise;
  final DateTime? sunset;

  final String icon;
  final DateTime lastUpdated;

  final String dataSource; // 'korea_weather_api', 'fallback', etc.
  final List<HourlyWeather> hourlyForecast;

  final ObservationProvenance visibilityProvenance;
  final ObservationProvenance uvProvenance;
  final ObservationProvenance pressureProvenance;
  final AirQuality? airQuality;
  final double? lightningStrength;
  final List<WeatherWarning> weatherWarnings;
  final int? precipitationTypeCode;
  final int? skyCode;
  final double? snowDepthCm;
  final String? windSpeedLabel;
  final WeatherConditionType? normalizedCondition;
  final bool isStale;
  final String? staleReason;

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
    this.precipitationProbability,
    required this.precipitationType,
    required this.skyCondition,
    required this.sunrise,
    required this.sunset,
    required this.icon,
    required this.lastUpdated,
    required this.dataSource,
    this.hourlyForecast = const [],
    this.visibilityProvenance = ObservationProvenance.unavailable,
    this.uvProvenance = ObservationProvenance.unavailable,
    this.pressureProvenance = ObservationProvenance.unavailable,
    this.airQuality,
    this.lightningStrength,
    this.weatherWarnings = const [],
    this.precipitationTypeCode,
    this.skyCode,
    this.snowDepthCm,
    this.windSpeedLabel,
    this.normalizedCondition,
    this.isStale = false,
    this.staleReason,
  });

  double? get lightningImpact => lightningStrength;

  WeatherConditionType get resolvedCondition =>
      normalizedCondition ??
      WeatherConditionType.resolve(
        condition: condition,
        skyCondition: skyCondition,
        precipitationType: precipitationType,
        precipitationTypeCode: precipitationTypeCode,
        precipitationMm: precipitation,
        snowDepthCm: snowDepthCm,
        lightningStrength: lightningStrength,
        visibilityProvenance: visibilityProvenance,
        visibilityKm: visibility,
        isHeavyRainWarning: weatherWarnings.any(
          (w) => w.kind == WeatherWarningKind.heavyRain,
        ),
        isHeavySnowWarning: weatherWarnings.any(
          (w) => w.kind == WeatherWarningKind.heavySnow,
        ),
      );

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
    visibilityProvenance,
    uvProvenance,
    pressureProvenance,
    airQuality,
    lightningStrength,
    weatherWarnings,
    precipitationTypeCode,
    skyCode,
    snowDepthCm,
    windSpeedLabel,
    normalizedCondition,
    isStale,
    staleReason,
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
    ObservationProvenance? visibilityProvenance,
    ObservationProvenance? uvProvenance,
    ObservationProvenance? pressureProvenance,
    AirQuality? airQuality,
    double? lightningStrength,
    List<WeatherWarning>? weatherWarnings,
    int? precipitationTypeCode,
    int? skyCode,
    double? snowDepthCm,
    String? windSpeedLabel,
    WeatherConditionType? normalizedCondition,
    bool? isStale,
    String? staleReason,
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
      precipitationProbability: precipitationProbability ?? this.precipitationProbability,
      precipitationType: precipitationType ?? this.precipitationType,
      skyCondition: skyCondition ?? this.skyCondition,
      sunrise: sunrise ?? this.sunrise,
      sunset: sunset ?? this.sunset,
      icon: icon ?? this.icon,
      lastUpdated: lastUpdated ?? this.lastUpdated,
      dataSource: dataSource ?? this.dataSource,
      hourlyForecast: hourlyForecast ?? this.hourlyForecast,
      visibilityProvenance: visibilityProvenance ?? this.visibilityProvenance,
      uvProvenance: uvProvenance ?? this.uvProvenance,
      pressureProvenance: pressureProvenance ?? this.pressureProvenance,
      airQuality: airQuality ?? this.airQuality,
      lightningStrength: lightningStrength ?? this.lightningStrength,
      weatherWarnings: weatherWarnings ?? this.weatherWarnings,
      precipitationTypeCode: precipitationTypeCode ?? this.precipitationTypeCode,
      skyCode: skyCode ?? this.skyCode,
      snowDepthCm: snowDepthCm ?? this.snowDepthCm,
      windSpeedLabel: windSpeedLabel ?? this.windSpeedLabel,
      normalizedCondition: normalizedCondition ?? this.normalizedCondition,
      isStale: isStale ?? this.isStale,
      staleReason: staleReason ?? this.staleReason,
    );
  }
}
