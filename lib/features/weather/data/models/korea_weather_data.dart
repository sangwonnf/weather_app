import 'dart:math' as math;

import '../../domain/derived_weather_metrics.dart';
import '../../domain/entities/hourly_weather.dart';
import '../../domain/entities/weather_condition_type.dart';
import '../../domain/entities/weather_forecast.dart';

/// Typed result produced by the KMA forecast adapter.
class KoreaWeatherData {
  final double? temperature;
  final double? maxTemperature;
  final double? minTemperature;
  final int? humidity;
  final double? windSpeed;
  final int? windDirection;
  final String? windSpeedLabel;
  final double? pressure;
  final double? visibility;
  final int? uvIndex;
  final double? feelsLike;
  final double? precipitation;
  final int? precipitationProbability;
  final String? precipitationType;
  final int? precipitationTypeCode;
  final String? skyCondition;
  final int? skyCode;
  final double? snowDepthCm;
  final double? lightningStrength;
  final DateTime? sunrise;
  final DateTime? sunset;
  final List<HourlyWeather> hourlyForecast;
  final List<WeatherForecast> dailyForecast;
  final bool isStale;
  final String? staleReason;

  const KoreaWeatherData({
    this.temperature,
    this.maxTemperature,
    this.minTemperature,
    this.humidity,
    this.windSpeed,
    this.windDirection,
    this.windSpeedLabel,
    this.pressure,
    this.visibility,
    this.uvIndex,
    this.feelsLike,
    this.precipitation,
    this.precipitationProbability,
    this.precipitationType,
    this.precipitationTypeCode,
    this.skyCondition,
    this.skyCode,
    this.snowDepthCm,
    this.lightningStrength,
    this.sunrise,
    this.sunset,
    this.hourlyForecast = const [],
    this.dailyForecast = const [],
    this.isStale = false,
    this.staleReason,
  });

  factory KoreaWeatherData.fromDecoded(Map<String, dynamic> data) {
    return KoreaWeatherData(
      temperature: (data['temperature'] as num?)?.toDouble(),
      maxTemperature: (data['maxTemp'] as num?)?.toDouble(),
      minTemperature: (data['minTemp'] as num?)?.toDouble(),
      humidity: (data['humidity'] as num?)?.toInt(),
      windSpeed: (data['windSpeed'] as num?)?.toDouble(),
      windDirection: (data['windDirection'] as num?)?.toInt(),
      windSpeedLabel: data['windSpeedLabel'] as String?,
      pressure: (data['pressure'] as num?)?.toDouble(),
      visibility: (data['visibility'] as num?)?.toDouble(),
      uvIndex: (data['uvIndex'] as num?)?.toInt(),
      feelsLike: (data['feelsLike'] as num?)?.toDouble(),
      precipitation: (data['precipitation'] as num?)?.toDouble(),
      precipitationProbability: (data['pop'] as num?)?.toInt(),
      precipitationType: data['precipitationType'] as String?,
      precipitationTypeCode: (data['precipitationTypeCode'] as num?)?.toInt(),
      skyCondition: data['skyCondition'] as String?,
      skyCode: (data['skyCode'] as num?)?.toInt(),
      snowDepthCm: (data['snowDepthCm'] as num?)?.toDouble(),
      lightningStrength: (data['lightningStrength'] as num?)?.toDouble(),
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
      isStale: data['isStale'] as bool? ?? false,
      staleReason: data['staleReason'] as String?,
    );
  }

  /// Merges `getUltraSrtFcst` (SKY/LGT 1st priority; T1H/REH/WSD/VEC/RN1/PTY 2nd priority).
  KoreaWeatherData mergeUltraShortForecast(
    KoreaUltraShortForecastData forecast, {
    DateTime? now,
  }) {
    final currentNow = now ?? DateTime.now();
    final mergedTemp = forecast.temperature ?? temperature;
    final mergedHumidity = forecast.humidity ?? humidity;
    final mergedWindSpeed = forecast.windSpeed ?? windSpeed;
    final mergedHourly = _mergeHourlySlots(
      forecast.hourlyForecast,
      hourlyForecast,
      now: now,
    );
    final mergedBounds = _resolveTodayTemperatureBounds(
      now: currentNow,
      currentTemp: mergedTemp,
      existingMax: maxTemperature,
      existingMin: minTemperature,
      hourly: mergedHourly,
    );
    final mergedFeelsLike = mergedTemp == null
        ? feelsLike
        : DerivedWeatherMetrics.feelsLike(
            temperatureC: mergedTemp,
            month: currentNow.month,
            humidity: mergedHumidity,
            windSpeedMs: mergedWindSpeed,
          );

    return KoreaWeatherData(
      temperature: mergedTemp,
      maxTemperature: mergedBounds.max,
      minTemperature: mergedBounds.min,
      humidity: mergedHumidity,
      windSpeed: mergedWindSpeed,
      windDirection: forecast.windDirection ?? windDirection,
      windSpeedLabel: windSpeedLabel,
      pressure: pressure,
      visibility: visibility,
      uvIndex: uvIndex,
      feelsLike: mergedFeelsLike,
      precipitation: forecast.precipitation ?? precipitation,
      precipitationProbability: precipitationProbability,
      precipitationType: forecast.precipitationType ?? precipitationType,
      precipitationTypeCode: forecast.precipitationTypeCode ?? precipitationTypeCode,
      skyCondition: forecast.skyCondition ?? skyCondition,
      skyCode: forecast.skyCode ?? skyCode,
      snowDepthCm: snowDepthCm,
      lightningStrength: forecast.lightningStrength ?? lightningStrength,
      sunrise: sunrise,
      sunset: sunset,
      hourlyForecast: mergedHourly,
      dailyForecast: dailyForecast,
      isStale: isStale,
      staleReason: staleReason,
    );
  }

  /// Merges another [KoreaWeatherData] representing ultra-short forecast data.
  KoreaWeatherData mergeWithUltraShortForecast({
    required KoreaWeatherData ultraShortForecast,
    DateTime? now,
  }) {
    return mergeUltraShortForecast(
      KoreaUltraShortForecastData(
        temperature: ultraShortForecast.temperature,
        humidity: ultraShortForecast.humidity,
        windSpeed: ultraShortForecast.windSpeed,
        windDirection: ultraShortForecast.windDirection,
        precipitation: ultraShortForecast.precipitation,
        precipitationType: ultraShortForecast.precipitationType,
        precipitationTypeCode: ultraShortForecast.precipitationTypeCode,
        skyCondition: ultraShortForecast.skyCondition,
        skyCode: ultraShortForecast.skyCode,
        lightningStrength: ultraShortForecast.lightningStrength,
        hourlyForecast: ultraShortForecast.hourlyForecast,
      ),
      now: now,
    );
  }

  /// Merges `getUltraSrtNcst` (1st priority realtime observation) and
  /// always recalculates KMA seasonal feels-like temperature (BUG-12).
  KoreaWeatherData mergeObservation(
    KoreaObservationData observation, {
    DateTime? now,
  }) {
    final currentNow = now ?? DateTime.now();
    final mergedTemp = observation.temperature ?? temperature;
    final mergedHumidity = observation.humidity ?? humidity;
    final mergedWindSpeed = observation.windSpeed ?? windSpeed;
    final mergedBounds = _resolveTodayTemperatureBounds(
      now: currentNow,
      currentTemp: mergedTemp,
      existingMax: maxTemperature,
      existingMin: minTemperature,
      hourly: hourlyForecast,
    );
    final mergedFeelsLike = mergedTemp == null
        ? feelsLike
        : DerivedWeatherMetrics.feelsLike(
            temperatureC: mergedTemp,
            month: currentNow.month,
            humidity: mergedHumidity,
            windSpeedMs: mergedWindSpeed,
          );

    final isExplicitNoPrecip =
        observation.precipitationTypeCode == 0 || observation.precipitationType == 'none';
    final mergedPrecipitation = isExplicitNoPrecip
        ? (observation.precipitation ?? 0.0)
        : (observation.precipitation ?? precipitation);
    final mergedSnowDepthCm = isExplicitNoPrecip ? null : snowDepthCm;

    return KoreaWeatherData(
      temperature: mergedTemp,
      maxTemperature: mergedBounds.max,
      minTemperature: mergedBounds.min,
      humidity: mergedHumidity,
      windSpeed: mergedWindSpeed,
      windDirection: observation.windDirection ?? windDirection,
      windSpeedLabel: windSpeedLabel,
      pressure: pressure,
      visibility: visibility,
      uvIndex: uvIndex,
      feelsLike: mergedFeelsLike,
      precipitation: mergedPrecipitation,
      precipitationProbability: precipitationProbability,
      precipitationType: observation.precipitationType ?? precipitationType,
      precipitationTypeCode: observation.precipitationTypeCode ?? precipitationTypeCode,
      skyCondition: skyCondition,
      skyCode: skyCode,
      snowDepthCm: mergedSnowDepthCm,
      lightningStrength: lightningStrength,
      sunrise: sunrise,
      sunset: sunset,
      hourlyForecast: hourlyForecast,
      dailyForecast: dailyForecast,
      isStale: isStale,
      staleReason: staleReason,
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
      windSpeedLabel: windSpeedLabel,
      pressure: observation.pressure ?? pressure,
      visibility: observation.visibility ?? visibility,
      uvIndex: uvIndex,
      feelsLike: feelsLike,
      precipitation: precipitation,
      precipitationProbability: precipitationProbability,
      precipitationType: precipitationType,
      precipitationTypeCode: precipitationTypeCode,
      skyCondition: skyCondition,
      skyCode: skyCode,
      snowDepthCm: snowDepthCm,
      lightningStrength: lightningStrength,
      sunrise: sunrise,
      sunset: sunset,
      hourlyForecast: hourlyForecast,
      dailyForecast: dailyForecast,
      isStale: isStale,
      staleReason: staleReason,
    );
  }

  KoreaWeatherData copyWith({
    double? maxTemperature,
    double? minTemperature,
    bool? isStale,
    String? staleReason,
  }) {
    return KoreaWeatherData(
      temperature: temperature,
      maxTemperature: maxTemperature ?? this.maxTemperature,
      minTemperature: minTemperature ?? this.minTemperature,
      humidity: humidity,
      windSpeed: windSpeed,
      windDirection: windDirection,
      windSpeedLabel: windSpeedLabel,
      pressure: pressure,
      visibility: visibility,
      uvIndex: uvIndex,
      feelsLike: feelsLike,
      precipitation: precipitation,
      precipitationProbability: precipitationProbability,
      precipitationType: precipitationType,
      precipitationTypeCode: precipitationTypeCode,
      skyCondition: skyCondition,
      skyCode: skyCode,
      snowDepthCm: snowDepthCm,
      lightningStrength: lightningStrength,
      sunrise: sunrise,
      sunset: sunset,
      hourlyForecast: hourlyForecast,
      dailyForecast: dailyForecast,
      isStale: isStale ?? this.isStale,
      staleReason: staleReason ?? this.staleReason,
    );
  }

  static ({double? max, double? min}) _resolveTodayTemperatureBounds({
    required DateTime now,
    required double? currentTemp,
    required double? existingMax,
    required double? existingMin,
    required List<HourlyWeather> hourly,
  }) {
    final todayHourlyTemps = hourly
        .where(
          (slot) =>
              slot.time.year == now.year &&
              slot.time.month == now.month &&
              slot.time.day == now.day,
        )
        .map((slot) => slot.temperature)
        .toList();

    final maxCandidates = <double>[
      if (existingMax != null) existingMax,
      if (currentTemp != null) currentTemp,
      ...todayHourlyTemps,
    ];
    final minCandidates = <double>[
      if (existingMin != null) existingMin,
      if (currentTemp != null) currentTemp,
      ...todayHourlyTemps,
    ];

    return (
      max: maxCandidates.isEmpty ? null : maxCandidates.reduce(math.max),
      min: minCandidates.isEmpty ? null : minCandidates.reduce(math.min),
    );
  }

  static List<HourlyWeather> _mergeHourlySlots(
    List<HourlyWeather> primary,
    List<HourlyWeather> fallback, {
    DateTime? now,
  }) {
    final cutoff = now == null ? null : DateTime(now.year, now.month, now.day, now.hour);
    List<HourlyWeather> filterPast(List<HourlyWeather> slots) {
      if (cutoff == null) return slots;
      return slots.where((slot) => !slot.time.isBefore(cutoff)).toList();
    }

    if (primary.isEmpty) return filterPast(fallback).take(24).toList();
    if (fallback.isEmpty) return filterPast(primary).take(24).toList();

    final byHour = <DateTime, HourlyWeather>{};
    for (final slot in fallback) {
      final key = DateTime(
        slot.time.year,
        slot.time.month,
        slot.time.day,
        slot.time.hour,
      );
      byHour[key] = slot;
    }
    for (final slot in primary) {
      final key = DateTime(
        slot.time.year,
        slot.time.month,
        slot.time.day,
        slot.time.hour,
      );
      final existing = byHour[key];
      if (existing == null) {
        byHour[key] = slot;
        continue;
      }

      // Keep the condition tied to the forecast that supplied the displayed amount.
      final precipitationSlot =
          slot.precipitationAmount == null && existing.precipitationAmount != null
          ? existing
          : slot;
      final conditionSlot = slot.condition == 'thunderstorm' ? slot : precipitationSlot;
      final resolvedSkyCondition = slot.skyCondition ?? existing.skyCondition;
      final resolvedPrecipitationType =
          precipitationSlot.precipitationType ?? existing.precipitationType;
      final resolvedPrecipitationMm =
          precipitationSlot.precipitationMm ?? existing.precipitationMm;
      final resolvedCondition =
          conditionSlot.condition != 'unknown' && conditionSlot.condition.isNotEmpty
          ? conditionSlot.condition
          : existing.condition;
      final resolvedPop =
          existing.precipitationProbability ??
          slot.precipitationProbability ??
          DerivedWeatherMetrics.precipitationProbability(
            precipitation: resolvedPrecipitationMm,
            precipitationType: resolvedPrecipitationType ?? 'unknown',
            skyCondition: resolvedSkyCondition ?? 'unknown',
          );
      final resolvedNormalizedCondition =
          (conditionSlot.normalizedCondition != null &&
              conditionSlot.normalizedCondition != WeatherConditionType.unknown)
          ? conditionSlot.normalizedCondition
          : existing.normalizedCondition ?? conditionSlot.normalizedCondition;

      byHour[key] = HourlyWeather(
        time: slot.time,
        temperature: slot.temperature,
        condition: resolvedCondition,
        precipitationProbability: resolvedPop,
        precipitationAmount: precipitationSlot.precipitationAmount,
        windSpeed: slot.windSpeed ?? existing.windSpeed,
        windDirection: slot.windDirection ?? existing.windDirection,
        windSpeedLabel: slot.windSpeedLabel ?? existing.windSpeedLabel,
        precipitationType: resolvedPrecipitationType,
        precipitationTypeCode:
            precipitationSlot.precipitationTypeCode ?? existing.precipitationTypeCode,
        skyCondition: resolvedSkyCondition,
        skyCode: slot.skyCode ?? existing.skyCode,
        precipitationMm: resolvedPrecipitationMm,
        snowDepthCm: precipitationSlot.snowDepthCm ?? existing.snowDepthCm,
        lightningStrength: slot.lightningStrength ?? existing.lightningStrength,
        normalizedCondition: resolvedNormalizedCondition,
      );
    }

    final merged = filterPast(byHour.values.toList())
      ..sort((a, b) => a.time.compareTo(b.time));
    return merged.take(24).toList();
  }
}

class KoreaSurfaceObservation {
  final double? pressure;
  final double? visibility;

  const KoreaSurfaceObservation({this.pressure, this.visibility});

  /// ASOS `vs` is reported in 10m units (e.g., 50 -> 0.5 km, 2300 -> 23.0 km).
  factory KoreaSurfaceObservation.fromItem(Map<String, dynamic> item) {
    final seaLevel = double.tryParse(item['ps']?.toString() ?? '');
    final station = double.tryParse(item['pa']?.toString() ?? '');
    final vs = double.tryParse(item['vs']?.toString() ?? '');
    return KoreaSurfaceObservation(
      pressure: seaLevel ?? station,
      visibility: vs == null || vs <= 0 ? null : vs / 100,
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
  final int? precipitationTypeCode;

  const KoreaObservationData({
    this.temperature,
    this.humidity,
    this.windSpeed,
    this.windDirection,
    this.precipitation,
    this.precipitationType,
    this.precipitationTypeCode,
  });

  factory KoreaObservationData.fromDecoded(Map<String, dynamic> data) {
    return KoreaObservationData(
      temperature: (data['temperature'] as num?)?.toDouble(),
      humidity: (data['humidity'] as num?)?.toInt(),
      windSpeed: (data['windSpeed'] as num?)?.toDouble(),
      windDirection: (data['windDirection'] as num?)?.toInt(),
      precipitation: (data['precipitation'] as num?)?.toDouble(),
      precipitationType: data['precipitationType'] as String?,
      precipitationTypeCode: (data['precipitationTypeCode'] as num?)?.toInt(),
    );
  }
}

class KoreaUltraShortForecastData {
  final double? temperature;
  final int? humidity;
  final double? windSpeed;
  final int? windDirection;
  final double? precipitation;
  final String? precipitationText;
  final String? precipitationType;
  final int? precipitationTypeCode;
  final String? skyCondition;
  final int? skyCode;
  final double? lightningStrength;
  final List<HourlyWeather> hourlyForecast;

  const KoreaUltraShortForecastData({
    this.temperature,
    this.humidity,
    this.windSpeed,
    this.windDirection,
    this.precipitation,
    this.precipitationText,
    this.precipitationType,
    this.precipitationTypeCode,
    this.skyCondition,
    this.skyCode,
    this.lightningStrength,
    this.hourlyForecast = const [],
  });
}
