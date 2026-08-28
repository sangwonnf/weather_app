import 'dart:math' as math;

import 'solar_times.dart';

/// Values the KMA village forecast does not provide.
///
/// UV is estimated from solar elevation and sky. Visibility is a humidity /
/// precipitation heuristic used when ASOS observation is missing.
abstract final class DerivedWeatherMetrics {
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
      case 'drizzle':
      case 'snow':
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

  static double _uvCloudFactor(String skyCondition, String precipitationType) {
    switch (precipitationType) {
      case 'rain':
      case 'drizzle':
      case 'snow':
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
