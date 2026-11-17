import 'observation_provenance.dart';

/// Normalized meteorological condition codes covering the 13 W_* core states
/// (with `showers` distinguished from `rain` for icon/label accuracy).
enum WeatherConditionType {
  clear,
  partlyCloudy,
  cloudy,
  drizzle,
  rain,
  showers,
  rainHeavy,
  sleet,
  snowLight,
  snow,
  snowHeavy,
  thunderstorm,
  fog,
  unknown;

  /// Resolves a normalized condition from raw meteorological attributes using
  /// the Section 2.1 / 4.1 precedence rules.
  static WeatherConditionType resolve({
    String? condition,
    String? skyCondition,
    String? precipitationType,
    int? precipitationTypeCode,
    double? precipitationMm,
    double? snowDepthCm,
    double? lightningStrength,
    ObservationProvenance visibilityProvenance = ObservationProvenance.unavailable,
    double? visibilityKm,
    bool isHeavyRainWarning = false,
    bool isHeavySnowWarning = false,
  }) {
    final hasLightning = lightningStrength != null && lightningStrength > 0;
    final hasPrecipitation =
        (precipitationTypeCode != null && precipitationTypeCode != 0) ||
        (precipitationType != null &&
            precipitationType != 'none' &&
            precipitationType != 'unknown');

    if (hasLightning && (hasPrecipitation || skyCondition == 'cloudy')) {
      return WeatherConditionType.thunderstorm;
    }

    if (hasPrecipitation) {
      if (precipitationTypeCode == 2 ||
          precipitationTypeCode == 6 ||
          precipitationType == 'sleet' ||
          precipitationType == 'rain_snow' ||
          precipitationType == 'drizzle_snow') {
        return WeatherConditionType.sleet;
      }

      if (precipitationTypeCode == 7 || precipitationType == 'snow_flurry') {
        return WeatherConditionType.snowLight;
      }

      if (precipitationTypeCode == 3 ||
          precipitationType == 'snow' ||
          precipitationType == 'heavy_snow') {
        if (isHeavySnowWarning || (snowDepthCm != null && snowDepthCm >= 5.0)) {
          return WeatherConditionType.snowHeavy;
        }
        if (snowDepthCm != null && snowDepthCm < 0.5) {
          return WeatherConditionType.snowLight;
        }
        return WeatherConditionType.snow;
      }

      if (precipitationTypeCode == 5 || precipitationType == 'drizzle') {
        return WeatherConditionType.drizzle;
      }

      if (precipitationTypeCode == 4 || precipitationType == 'showers') {
        if (isHeavyRainWarning || (precipitationMm != null && precipitationMm >= 15.0)) {
          return WeatherConditionType.rainHeavy;
        }
        return WeatherConditionType.showers;
      }

      if (precipitationTypeCode == 1 || precipitationType == 'rain') {
        if (isHeavyRainWarning || (precipitationMm != null && precipitationMm >= 15.0)) {
          return WeatherConditionType.rainHeavy;
        }
        if (precipitationMm != null && precipitationMm >= 0.0 && precipitationMm < 3.0) {
          return WeatherConditionType.drizzle;
        }
        return WeatherConditionType.rain;
      }
    }

    if ((precipitationTypeCode == 0 || precipitationType == 'none') &&
        visibilityProvenance == ObservationProvenance.realtimeObserved &&
        visibilityKm != null &&
        visibilityKm < 5.0) {
      return WeatherConditionType.fog;
    }

    switch (skyCondition) {
      case 'clear':
        return WeatherConditionType.clear;
      case 'partly_cloudy':
        return WeatherConditionType.partlyCloudy;
      case 'cloudy':
        return WeatherConditionType.cloudy;
    }

    return fromConditionString(condition);
  }

  static WeatherConditionType fromConditionString(String? condition) {
    switch (condition?.toLowerCase()) {
      case 'sunny':
      case 'clear':
        return WeatherConditionType.clear;
      case 'partly_cloudy':
      case 'partly_cloudy_day':
        return WeatherConditionType.partlyCloudy;
      case 'cloudy':
      case 'overcast':
        return WeatherConditionType.cloudy;
      case 'drizzle':
        return WeatherConditionType.drizzle;
      case 'rainy':
      case 'rain':
        return WeatherConditionType.rain;
      case 'showers':
        return WeatherConditionType.showers;
      case 'rain_heavy':
        return WeatherConditionType.rainHeavy;
      case 'sleet':
      case 'rain_snow':
      case 'drizzle_snow':
        return WeatherConditionType.sleet;
      case 'snow_light':
      case 'snow_flurry':
        return WeatherConditionType.snowLight;
      case 'snowy':
      case 'snow':
        return WeatherConditionType.snow;
      case 'snow_heavy':
      case 'heavy_snow':
        return WeatherConditionType.snowHeavy;
      case 'thunderstorm':
      case 'storm':
        return WeatherConditionType.thunderstorm;
      case 'fog':
      case 'foggy':
      case 'mist':
        return WeatherConditionType.fog;
      default:
        return WeatherConditionType.unknown;
    }
  }
}
