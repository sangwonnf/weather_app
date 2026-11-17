import 'dart:math' as math;

import 'solar_times.dart';

/// Values the KMA village forecast does not provide.
///
/// UV is estimated from solar elevation and sky. Visibility is a humidity /
/// precipitation heuristic used when realtime observation is missing.
/// Feels-like follows KMA's seasonal formulas (summer Stull wet-bulb / winter
/// wind chill).
abstract final class DerivedWeatherMetrics {
  /// KMA seasonal feels-like temperature:
  /// - Summer (months 5..9, valid RH): Stull (2011) wet-bulb Tw formula
  /// - Winter (months 10..4, Ta <= 10.0 and WSD >= 1.3 m/s): wind chill formula
  /// - Otherwise returns [temperatureC].
  static double feelsLike({
    required double temperatureC,
    required int month,
    int? humidity,
    double? windSpeedMs,
  }) {
    if (month >= 5 && month <= 9) {
      if (humidity == null || humidity < 0) return temperatureC;
      final rh = humidity.toDouble().clamp(0.0, 100.0);
      final tw =
          temperatureC * math.atan(0.151977 * math.sqrt(rh + 8.313659)) +
          math.atan(temperatureC + rh) -
          math.atan(rh - 1.676331) +
          0.00391838 * math.pow(rh, 1.5) * math.atan(0.023101 * rh) -
          4.686035;
      return -0.2442 +
          0.55399 * tw +
          0.45535 * temperatureC -
          0.0022 * tw * tw +
          0.00278 * tw * temperatureC +
          3.0;
    }

    if (temperatureC <= 10.0 && windSpeedMs != null && windSpeedMs >= 1.3) {
      final vKmh = windSpeedMs * 3.6;
      final vPow = math.pow(vKmh, 0.16);
      return 13.12 + 0.6215 * temperatureC - 11.37 * vPow + 0.3965 * vPow * temperatureC;
    }

    return temperatureC;
  }

  static int uvIndex({
    required DateTime time,
    required double latitude,
    required double longitude,
    required String skyCondition,
    required String precipitationType,
  }) {
    final elevation = SolarTimes.elevationRadians(
      time: time,
      latitude: latitude,
      longitude: longitude,
    );
    if (elevation <= 0) return 0;

    final cosineZenith = math.sin(elevation).clamp(0.0, 1.0);
    final clearSky = 12.2 * math.pow(cosineZenith, 1.8);
    final cloudFactor = _uvCloudFactor(skyCondition, precipitationType);
    return (clearSky * cloudFactor).round().clamp(0, 12);
  }

  static double visibilityKm({
    required int? humidity,
    required double? precipitation,
    required String skyCondition,
    required String precipitationType,
  }) {
    var visibility = 20.0;
    switch (precipitationType) {
      case 'rain':
      case 'showers':
      case 'drizzle':
      case 'snow':
      case 'sleet':
      case 'snow_flurry':
      case 'rain_snow':
      case 'drizzle_snow':
      case 'heavy_snow':
        visibility *= 0.4;
    }
    if ((precipitation ?? 0) >= 5) visibility *= 0.5;
    if ((humidity ?? 0) >= 95) {
      visibility *= 0.3;
    } else if ((humidity ?? 0) >= 85) {
      visibility *= 0.6;
    }
    if (skyCondition == 'cloudy') visibility *= 0.85;
    return visibility.clamp(0.4, 20.0);
  }

  /// Estimates precipitation probability (%) when KMA `POP` is omitted
  /// (e.g., `getUltraSrtFcst` slots or `getVilageFcst` fallback).
  static int precipitationProbability({
    required double? precipitation,
    required String precipitationType,
    required String skyCondition,
  }) {
    if ((precipitation ?? 0) > 0) return 90;
    switch (precipitationType) {
      case 'rain':
      case 'showers':
      case 'snow':
      case 'sleet':
      case 'rain_snow':
      case 'heavy_snow':
        return 80;
      case 'drizzle':
      case 'snow_flurry':
      case 'drizzle_snow':
        return 60;
    }
    switch (skyCondition) {
      case 'cloudy':
        return 30;
      case 'partly_cloudy':
        return 20;
      case 'clear':
        return 0;
      default:
        return 0;
    }
  }

  static double _uvCloudFactor(String skyCondition, String precipitationType) {
    switch (precipitationType) {
      case 'rain':
      case 'showers':
      case 'drizzle':
      case 'snow':
      case 'sleet':
      case 'snow_flurry':
      case 'rain_snow':
      case 'drizzle_snow':
      case 'heavy_snow':
        return 0.25;
    }
    switch (skyCondition) {
      case 'partly_cloudy':
        return 0.7;
      case 'cloudy':
        return 0.4;
      default:
        return 1.0;
    }
  }
}
