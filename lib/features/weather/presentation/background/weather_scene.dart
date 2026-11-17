import 'dart:math' as math;

import '../../domain/entities/observation_provenance.dart';
import '../../domain/entities/weather.dart';
import '../../domain/entities/weather_condition_type.dart';
import '../../domain/entities/weather_warning.dart';
import '../../domain/solar_times.dart';

/// Visual archetypes for the 5-layer weather scene stack (13 core W_* states).
enum WeatherScene {
  clear,
  partlyCloudy,
  overcast,
  drizzle,
  rain,
  rainHeavy,
  sleet,
  snowLight,
  snow,
  snowHeavy,
  thunderstorm,
  fog,
  unknownFallback,
}

/// Time-of-day band derived from sunrise/sunset with half-open boundaries.
enum TimeOfDayBand { day, sunset, night }

/// 5-stage lunar phase representation for local Julian moon age calculation.
enum MoonPhaseStage { newMoon, crescent, quarter, gibbous, fullMoon }

/// Local lunar phase metadata computed without external HTTP calls.
class MoonPhaseInfo {
  final double ageDays;
  final MoonPhaseStage stage;
  final bool isWaxing;

  const MoonPhaseInfo({
    required this.ageDays,
    required this.stage,
    required this.isWaxing,
  });

  String get bucket => '${stage.name}_${isWaxing ? 'wax' : 'wan'}';
}

/// Precipitation family/intensity rendered by Layer 3.
///
/// Separated from [WeatherScene] so `thunderstorm` follows actual `PTY`
/// (e.g., dry overcast lightning renders 0 rain particles).
enum PrecipitationKind {
  none,
  drizzle,
  rain,
  rainHeavy,
  sleet,
  snowLight,
  snow,
  snowHeavy,
}

extension WeatherSceneAsset on WeatherScene {
  /// Silhouette SVG path mapped across the 3 bundled landscape assets.
  String get silhouetteAsset {
    switch (this) {
      case WeatherScene.drizzle:
      case WeatherScene.rain:
      case WeatherScene.rainHeavy:
      case WeatherScene.thunderstorm:
        return 'assets/images/weather/landscape_rain.svg';
      case WeatherScene.sleet:
      case WeatherScene.snowLight:
      case WeatherScene.snow:
      case WeatherScene.snowHeavy:
        return 'assets/images/weather/landscape_snow.svg';
      case WeatherScene.clear:
      case WeatherScene.partlyCloudy:
      case WeatherScene.overcast:
      case WeatherScene.fog:
      case WeatherScene.unknownFallback:
        return 'assets/images/weather/landscape_base.svg';
    }
  }

  /// Whether this scene inherently represents active precipitation.
  bool get isPrecipitating {
    switch (this) {
      case WeatherScene.drizzle:
      case WeatherScene.rain:
      case WeatherScene.rainHeavy:
      case WeatherScene.sleet:
      case WeatherScene.snowLight:
      case WeatherScene.snow:
      case WeatherScene.snowHeavy:
        return true;
      case WeatherScene.clear:
      case WeatherScene.partlyCloudy:
      case WeatherScene.overcast:
      case WeatherScene.thunderstorm:
      case WeatherScene.fog:
      case WeatherScene.unknownFallback:
        return false;
    }
  }

  /// Base Layer 1 celestial visibility before dense-fog distance check.
  double celestialOpacity({double? visibilityKm}) {
    switch (this) {
      case WeatherScene.clear:
        return 1.0;
      case WeatherScene.partlyCloudy:
        return 0.85;
      case WeatherScene.fog:
        if (visibilityKm != null && visibilityKm < 1.0) return 0.0;
        return 0.40;
      case WeatherScene.overcast:
      case WeatherScene.drizzle:
      case WeatherScene.rain:
      case WeatherScene.rainHeavy:
      case WeatherScene.sleet:
      case WeatherScene.snowLight:
      case WeatherScene.snow:
      case WeatherScene.snowHeavy:
      case WeatherScene.thunderstorm:
      case WeatherScene.unknownFallback:
        return 0.0;
    }
  }
}

/// Deterministic/hysteresis helper for conditional `W_FOG` (`1.0km` entry / `1.2km` exit).
bool isFogActiveWithHysteresis(
  double? visibilityKm, {
  required bool currentlyActive,
  ObservationProvenance provenance = ObservationProvenance.realtimeObserved,
  bool isPrecipitating = false,
  double entryKm = 1.0,
  double exitKm = 1.2,
}) {
  if (isPrecipitating || provenance != ObservationProvenance.realtimeObserved) {
    return false;
  }
  if (visibilityKm == null) return false;
  return currentlyActive ? visibilityKm < exitKm : visibilityKm < entryKm;
}

/// Resolves [WeatherScene] from [Weather] following Section 4.1 precedence:
/// 1. Missing SKY/PTY -> `unknownFallback`
/// 2. `LGT > 0` && (`PTY != 0` || `SKY == 4`) -> `thunderstorm`
/// 3. Precipitation: `snowHeavy > snow > sleet > snowLight > rainHeavy > rain > drizzle`
/// 4. `fog` ONLY when `PTY == 0 && realtimeObserved && visibility < 5.0`
/// 5. Sky: `overcast > partlyCloudy > clear`
WeatherScene resolveScene(Weather weather) {
  final hasPtyCode = weather.precipitationTypeCode != null;
  final hasPtyLabel =
      weather.precipitationType.isNotEmpty && weather.precipitationType != 'unknown';
  final hasSkyCode = weather.skyCode != null;
  final hasSkyLabel =
      weather.skyCondition.isNotEmpty && weather.skyCondition != 'unknown';
  final condType = WeatherConditionType.fromConditionString(weather.condition);
  final hasCondition = condType != WeatherConditionType.unknown;

  // 1. Missing SKY/PTY fallback
  if (!hasPtyCode && !hasPtyLabel && !hasSkyCode && !hasSkyLabel && !hasCondition) {
    return WeatherScene.unknownFallback;
  }
  if (weather.normalizedCondition == WeatherConditionType.unknown &&
      !hasPtyCode &&
      !hasPtyLabel &&
      !hasSkyCode &&
      !hasSkyLabel) {
    return WeatherScene.unknownFallback;
  }

  final hasExplicitNoPrecip =
      weather.precipitationTypeCode == 0 ||
      (weather.precipitationTypeCode == null && weather.precipitationType == 'none');
  final hasActivePtyCode =
      weather.precipitationTypeCode != null && weather.precipitationTypeCode != 0;
  final hasActivePtyLabel = hasPtyLabel && weather.precipitationType != 'none';
  final hasPrecip =
      hasActivePtyCode ||
      hasActivePtyLabel ||
      (!hasExplicitNoPrecip && _isPrecipCondition(condType));

  final isOvercastSky =
      weather.skyCode == 4 ||
      weather.skyCondition == 'cloudy' ||
      weather.skyCondition == 'overcast';

  // 2. Thunderstorm promotion (block dry-clear false triggers)
  final hasLightning =
      weather.lightningStrength != null && weather.lightningStrength! > 0;
  if (hasLightning && (hasPrecip || isOvercastSky)) {
    return WeatherScene.thunderstorm;
  }

  // 3. Precipitation precedence:
  // snowHeavy > snow > sleet > snowLight > rainHeavy > rain > drizzle
  if (hasPrecip) {
    return _resolvePrecipitationScene(weather, condType);
  }

  // 4. Conditional P2 fog (ONLY realtimeObserved && non-precipitating && < 5.0km)
  if (weather.visibilityProvenance == ObservationProvenance.realtimeObserved &&
      weather.visibility != null &&
      weather.visibility! < 5.0) {
    return WeatherScene.fog;
  }

  // 5. Sky precedence: overcast > partlyCloudy > clear
  if (isOvercastSky) return WeatherScene.overcast;
  if (weather.skyCode == 3 || weather.skyCondition == 'partly_cloudy') {
    return WeatherScene.partlyCloudy;
  }
  if (weather.skyCode == 1 || weather.skyCondition == 'clear') {
    return WeatherScene.clear;
  }

  // Fallback to normalized condition string when sky fields are unknown
  switch (condType) {
    case WeatherConditionType.thunderstorm:
      // Dry-clear guard even if condition string says thunderstorm
      if (weather.skyCode == 1 ||
          weather.skyCondition == 'clear' ||
          weather.skyCode == 3 ||
          weather.skyCondition == 'partly_cloudy') {
        return weather.skyCondition == 'partly_cloudy' || weather.skyCode == 3
            ? WeatherScene.partlyCloudy
            : WeatherScene.clear;
      }
      return WeatherScene.thunderstorm;
    case WeatherConditionType.cloudy:
      return WeatherScene.overcast;
    case WeatherConditionType.partlyCloudy:
      return WeatherScene.partlyCloudy;
    case WeatherConditionType.clear:
      return WeatherScene.clear;
    case WeatherConditionType.fog:
      // CR-05: Never enter fog without realtimeObserved visibility < 5.0
      return WeatherScene.overcast;
    case WeatherConditionType.unknown:
      return WeatherScene.unknownFallback;
    case WeatherConditionType.drizzle:
    case WeatherConditionType.rain:
    case WeatherConditionType.showers:
    case WeatherConditionType.rainHeavy:
    case WeatherConditionType.sleet:
    case WeatherConditionType.snowLight:
    case WeatherConditionType.snow:
    case WeatherConditionType.snowHeavy:
      return hasExplicitNoPrecip
          ? WeatherScene.overcast
          : _resolvePrecipitationScene(weather, condType);
  }
}

/// Resolves Layer 3 [PrecipitationKind] directly from actual `PTY` & amounts.
PrecipitationKind resolvePrecipitationKind(Weather weather, WeatherScene scene) {
  switch (scene) {
    case WeatherScene.drizzle:
      return PrecipitationKind.drizzle;
    case WeatherScene.rain:
      return PrecipitationKind.rain;
    case WeatherScene.rainHeavy:
      return PrecipitationKind.rainHeavy;
    case WeatherScene.sleet:
      return PrecipitationKind.sleet;
    case WeatherScene.snowLight:
      return PrecipitationKind.snowLight;
    case WeatherScene.snow:
      return PrecipitationKind.snow;
    case WeatherScene.snowHeavy:
      return PrecipitationKind.snowHeavy;
    case WeatherScene.thunderstorm:
      final hasExplicitNoPrecip =
          weather.precipitationTypeCode == 0 ||
          (weather.precipitationTypeCode == null && weather.precipitationType == 'none');
      final hasActivePtyCode =
          weather.precipitationTypeCode != null && weather.precipitationTypeCode != 0;
      final hasPtyLabel =
          weather.precipitationType.isNotEmpty &&
          weather.precipitationType != 'unknown' &&
          weather.precipitationType != 'none';
      if (hasExplicitNoPrecip || (!hasActivePtyCode && !hasPtyLabel)) {
        return PrecipitationKind.none;
      }
      final condType = WeatherConditionType.fromConditionString(weather.condition);
      final precipScene = _resolvePrecipitationScene(weather, condType);
      return resolvePrecipitationKind(weather, precipScene);
    case WeatherScene.clear:
    case WeatherScene.partlyCloudy:
    case WeatherScene.overcast:
    case WeatherScene.fog:
    case WeatherScene.unknownFallback:
      return PrecipitationKind.none;
  }
}

bool _isPrecipCondition(WeatherConditionType type) {
  switch (type) {
    case WeatherConditionType.drizzle:
    case WeatherConditionType.rain:
    case WeatherConditionType.showers:
    case WeatherConditionType.rainHeavy:
    case WeatherConditionType.sleet:
    case WeatherConditionType.snowLight:
    case WeatherConditionType.snow:
    case WeatherConditionType.snowHeavy:
      return true;
    default:
      return false;
  }
}

WeatherScene _resolvePrecipitationScene(
  Weather weather,
  WeatherConditionType condType,
) {
  final pty = weather.precipitationTypeCode;
  final ptyStr = weather.precipitationType;
  final hasHeavySnowWarning = weather.weatherWarnings.any(
    (w) => w.kind == WeatherWarningKind.heavySnow,
  );
  final hasHeavyRainWarning = weather.weatherWarnings.any(
    (w) => w.kind == WeatherWarningKind.heavyRain,
  );

  final isSnow =
      pty == 3 ||
      ptyStr == 'snow' ||
      ptyStr == 'heavy_snow' ||
      (pty == null &&
          (condType == WeatherConditionType.snowHeavy ||
              condType == WeatherConditionType.snow));
  if (isSnow) {
    if (hasHeavySnowWarning ||
        (weather.snowDepthCm != null && weather.snowDepthCm! >= 5.0) ||
        condType == WeatherConditionType.snowHeavy ||
        ptyStr == 'heavy_snow') {
      return WeatherScene.snowHeavy;
    }
    if (weather.snowDepthCm != null && weather.snowDepthCm! < 0.5) {
      return WeatherScene.snowLight;
    }
    return WeatherScene.snow;
  }

  final isSleet =
      pty == 2 ||
      pty == 6 ||
      ptyStr == 'sleet' ||
      ptyStr == 'rain_snow' ||
      ptyStr == 'drizzle_snow' ||
      (pty == null && condType == WeatherConditionType.sleet);
  if (isSleet) {
    return WeatherScene.sleet;
  }

  final isSnowLight =
      pty == 7 ||
      ptyStr == 'snow_flurry' ||
      (pty == null && condType == WeatherConditionType.snowLight);
  if (isSnowLight) {
    return WeatherScene.snowLight;
  }

  final isShowers =
      pty == 4 ||
      ptyStr == 'showers' ||
      (pty == null && condType == WeatherConditionType.showers);
  if (isShowers) {
    if (hasHeavyRainWarning ||
        (weather.precipitation != null && weather.precipitation! >= 15.0) ||
        condType == WeatherConditionType.rainHeavy) {
      return WeatherScene.rainHeavy;
    }
    return WeatherScene.rain;
  }

  final isRain =
      pty == 1 ||
      ptyStr == 'rain' ||
      (pty == null &&
          (condType == WeatherConditionType.rainHeavy ||
              condType == WeatherConditionType.rain));
  if (isRain) {
    if (hasHeavyRainWarning ||
        (weather.precipitation != null && weather.precipitation! >= 15.0) ||
        condType == WeatherConditionType.rainHeavy) {
      return WeatherScene.rainHeavy;
    }
    if (weather.precipitation != null &&
        weather.precipitation! >= 0.0 &&
        weather.precipitation! < 3.0) {
      return WeatherScene.drizzle;
    }
    return WeatherScene.rain;
  }

  if (pty == 5 || ptyStr == 'drizzle' || condType == WeatherConditionType.drizzle) {
    return WeatherScene.drizzle;
  }

  return WeatherScene.rain;
}

/// Resolves time-of-day band using half-open intervals `[start, end)`:
/// - `[sr - margin, sr + margin)` or `[ss - margin, ss + margin)` -> `sunset`
/// - `[sr + margin, ss - margin)` -> `day`
/// - `< sr - margin` or `>= ss + margin` -> `night`
TimeOfDayBand resolveTimeOfDay(
  Weather weather, {
  DateTime? now,
  Duration margin = const Duration(minutes: 45),
}) {
  final t = now ?? DateTime.now();
  final sr = weather.sunrise;
  final ss = weather.sunset;

  if (sr == null || ss == null || !ss.isAfter(sr)) {
    return TimeOfDayBand.day;
  }

  final srStart = sr.subtract(margin);
  final srEnd = sr.add(margin);
  final ssStart = ss.subtract(margin);
  final ssEnd = ss.add(margin);

  if (t.isBefore(srStart) || !t.isBefore(ssEnd)) {
    return TimeOfDayBand.night;
  }

  final inSunrise = !t.isBefore(srStart) && t.isBefore(srEnd);
  final inSunset = !t.isBefore(ssStart) && t.isBefore(ssEnd);
  if (inSunrise || inSunset) {
    return TimeOfDayBand.sunset;
  }

  return TimeOfDayBand.day;
}

/// Computes the next `[sr-margin, sr+margin, ss-margin, ss+margin]` boundary
/// strictly after [now] so callers can schedule a single boundary `Timer`.
DateTime? nextTimeOfDayBoundary(
  Weather weather, {
  DateTime? now,
  Duration margin = const Duration(minutes: 45),
}) {
  final t = now ?? DateTime.now();
  final sr = weather.sunrise;
  final ss = weather.sunset;

  if (sr == null || ss == null || !ss.isAfter(sr)) {
    return null;
  }

  final boundaries = <DateTime>[
    sr.subtract(margin),
    sr.add(margin),
    ss.subtract(margin),
    ss.add(margin),
  ];

  for (final boundary in boundaries) {
    if (boundary.isAfter(t)) {
      return boundary;
    }
  }

  final tomorrowSolar = SolarTimes.forDate(
    date: t.add(const Duration(days: 1)),
    latitude: weather.latitude,
    longitude: weather.longitude,
  );
  if (tomorrowSolar != null) {
    final nextSrStart = tomorrowSolar.sunrise.subtract(margin);
    if (nextSrStart.isAfter(t)) {
      return nextSrStart;
    }
  }
  return sr.subtract(margin).add(const Duration(days: 1));
}

const double _synodicMonthDays = 29.53058867;
final DateTime _knownNewMoonUtc = DateTime.utc(2000, 1, 6, 18, 14);

/// Local Julian lunar age in days `[0, 29.53058867)` (pure Dart, zero network).
double lunarAgeDays(DateTime time) {
  final diffDays =
      time.toUtc().difference(_knownNewMoonUtc).inMilliseconds /
      Duration.millisecondsPerDay;
  return ((diffDays % _synodicMonthDays) + _synodicMonthDays) % _synodicMonthDays;
}

/// Maps a lunar age in `[0, 29.53)` days to the 5-stage visual moon phase.
MoonPhaseInfo moonPhaseForAge(double ageDays) {
  final age = ((ageDays % _synodicMonthDays) + _synodicMonthDays) % _synodicMonthDays;
  final isWaxing = age < _synodicMonthDays / 2.0;

  final MoonPhaseStage stage;
  if (age < 1.845 || age >= 27.685) {
    stage = MoonPhaseStage.newMoon;
  } else if (age < 5.537 || age >= 23.994) {
    stage = MoonPhaseStage.crescent;
  } else if (age < 9.228 || age >= 20.302) {
    stage = MoonPhaseStage.quarter;
  } else if (age < 12.919 || age >= 16.611) {
    stage = MoonPhaseStage.gibbous;
  } else {
    stage = MoonPhaseStage.fullMoon;
  }

  return MoonPhaseInfo(
    ageDays: math.max(0.0, age),
    stage: stage,
    isWaxing: isWaxing,
  );
}

/// Resolves local 5-stage [MoonPhaseInfo] for [time].
MoonPhaseInfo resolveMoonPhase(DateTime time) {
  return moonPhaseForAge(lunarAgeDays(time));
}
