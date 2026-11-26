import 'dart:math' as math;

import 'package:flutter/painting.dart';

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
  static const double synodicMonthDays = 29.53058867;

  final double ageDays;
  final MoonPhaseStage stage;
  final bool isWaxing;

  const MoonPhaseInfo({
    required this.ageDays,
    required this.stage,
    required this.isWaxing,
  });

  /// Continuous lunar cycle progress in `[0.0, 1.0)` (`0.0` = new, `0.5` = full).
  double get phaseFraction => (ageDays / synodicMonthDays).clamp(0.0, 1.0);

  /// Illuminated disc fraction in `[0.0, 1.0]` (`0.0` = new, `1.0` = full).
  double get illumination =>
      ((1.0 - math.cos(2 * math.pi * phaseFraction)) / 2.0).clamp(0.0, 1.0);

  String get bucket => '${stage.name}_${isWaxing ? 'wax' : 'wan'}';
}

/// Resolved sky coordinates, opacity, and tilt for rendering the sun or moon.
class CelestialPosition {
  /// Sky alignment (`x`: `-0.74` East .. `0` South .. `+0.74` West; `y`: `-0.78` high .. `-0.30` horizon).
  final Alignment alignment;

  /// Normalized elevation in `[0.0, 1.0]` (`0` = near horizon, `1` = high transit).
  final double elevationFactor;

  /// Clockwise tilt in radians applied to the lunar disc so the lit limb faces the horizon naturally.
  final double tiltRadians;

  /// Additional twilight / low-horizon opacity attenuation in `[0.0, 1.0]`.
  final double opacityMultiplier;

  const CelestialPosition({
    required this.alignment,
    required this.elevationFactor,
    this.tiltRadians = 0.0,
    this.opacityMultiplier = 1.0,
  });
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

bool _isSameCalendarDate(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

DateTime _projectOntoDate(DateTime template, DateTime targetDate) {
  if (template.isUtc) {
    return DateTime.utc(
      targetDate.year,
      targetDate.month,
      targetDate.day,
      template.hour,
      template.minute,
      template.second,
      template.millisecond,
      template.microsecond,
    );
  }
  return DateTime(
    targetDate.year,
    targetDate.month,
    targetDate.day,
    template.hour,
    template.minute,
    template.second,
    template.millisecond,
    template.microsecond,
  );
}

/// Ensures [sunrise] and [sunset] fall on the same calendar date as [t] so
/// midnight rollover never gets stuck in `TimeOfDayBand.night`.
({DateTime sunrise, DateTime sunset})? _resolveSolarPairForDate({
  required DateTime t,
  DateTime? sunrise,
  DateTime? sunset,
  double? latitude,
  double? longitude,
}) {
  if (sunrise != null &&
      sunset != null &&
      sunset.isAfter(sunrise) &&
      _isSameCalendarDate(sunrise, t)) {
    return (sunrise: sunrise, sunset: sunset);
  }

  if (latitude != null &&
      longitude != null &&
      (latitude.abs() > 1e-4 || longitude.abs() > 1e-4)) {
    final computed = SolarTimes.forDate(
      date: t,
      latitude: latitude,
      longitude: longitude,
    );
    if (computed != null && computed.sunset.isAfter(computed.sunrise)) {
      return computed;
    }
  }

  if (sunrise != null && sunset != null) {
    final projectedSr = _projectOntoDate(sunrise, t);
    var projectedSs = _projectOntoDate(sunset, t);
    if (!projectedSs.isAfter(projectedSr)) {
      projectedSs = projectedSs.add(const Duration(days: 1));
    }
    return (sunrise: projectedSr, sunset: projectedSs);
  }

  return null;
}

/// Subtle horizontal/vertical shift and opacity softening for low-altitude
/// eastern celestial positions so the sun/moon disc does not collide with the
/// upper-left hero text block.
({double x, double y, double opacityScale}) _applyHeroClearance(
  double rawX,
  double rawY,
) {
  if (rawX >= -0.35) {
    return (x: rawX, y: rawY, opacityScale: 1.0);
  }
  // t spans 0.0 at x = -0.35 to 1.0 at x = -0.74 (Eastern horizon).
  final eastWeight = ((-0.35 - rawX) / (_skyXSpan - 0.35)).clamp(0.0, 1.0);
  // Shift eastern horizon slightly inward and higher in the sky header band
  // while keeping x < -0.65 at sunrise.
  final adjustedX = rawX + 0.055 * eastWeight;
  final adjustedY = rawY - 0.08 * eastWeight;
  final opacityScale = 1.0 - 0.12 * eastWeight;
  return (x: adjustedX, y: adjustedY, opacityScale: opacityScale);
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
  final solar = _resolveSolarPairForDate(
    t: t,
    sunrise: weather.sunrise,
    sunset: weather.sunset,
    latitude: weather.latitude,
    longitude: weather.longitude,
  );

  if (solar == null) {
    return TimeOfDayBand.day;
  }

  final sr = solar.sunrise;
  final ss = solar.sunset;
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
  final solar = _resolveSolarPairForDate(
    t: t,
    sunrise: weather.sunrise,
    sunset: weather.sunset,
    latitude: weather.latitude,
    longitude: weather.longitude,
  );

  if (solar == null) {
    return null;
  }

  final sr = solar.sunrise;
  final ss = solar.sunset;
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

const double _synodicMonthDays = MoonPhaseInfo.synodicMonthDays;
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

const double _skyXSpan = 0.74;
const double _skyHorizonY = -0.30;
const double _skyZenithRange = 0.48;

/// Computes the Sun's sky alignment and elevation along the East -> South -> West arc.
///
/// Uses real [sunrise]/[sunset] progress and optional seasonal noon altitude
/// modulation from [latitude]/[longitude] when available.
CelestialPosition resolveSunPosition({
  required TimeOfDayBand band,
  DateTime? now,
  DateTime? sunrise,
  DateTime? sunset,
  double? latitude,
  double? longitude,
  Duration twilightMargin = const Duration(minutes: 45),
}) {
  final t = now ?? DateTime.now();
  final solar = _resolveSolarPairForDate(
    t: t,
    sunrise: sunrise,
    sunset: sunset,
    latitude: latitude,
    longitude: longitude,
  );

  if (solar == null) {
    if (band == TimeOfDayBand.sunset) {
      return const CelestialPosition(
        alignment: Alignment(0.70, -0.34),
        elevationFactor: 0.14,
      );
    }
    return const CelestialPosition(
      alignment: Alignment(0.46, -0.68),
      elevationFactor: 0.76,
    );
  }

  final sr = solar.sunrise;
  final ss = solar.sunset;
  final totalMs = ss.difference(sr).inMilliseconds;
  final progress = (t.difference(sr).inMilliseconds / totalMs).clamp(0.0, 1.0);

  double seasonalPeak = 0.88;
  if (latitude != null && longitude != null) {
    final solarNoon = sr.add(Duration(milliseconds: totalMs ~/ 2));
    final noonAlt = SolarTimes.elevationRadians(
      time: solarNoon,
      latitude: latitude,
      longitude: longitude,
    );
    seasonalPeak = (noonAlt / (math.pi * 0.44)).clamp(0.45, 1.0);
  }

  // Attenuate sun opacity smoothly during pre-sunrise / post-sunset twilight.
  double twilightOpacity = 1.0;
  final twilightMs = twilightMargin.inMilliseconds;
  if (twilightMs > 0) {
    if (t.isBefore(sr)) {
      final beforeMs = sr.difference(t).inMilliseconds;
      final frac = (beforeMs / twilightMs).clamp(0.0, 1.0);
      twilightOpacity = 1.0 - 0.80 * frac;
    } else if (t.isAfter(ss)) {
      final afterMs = t.difference(ss).inMilliseconds;
      final frac = (afterMs / twilightMs).clamp(0.0, 1.0);
      twilightOpacity = 1.0 - 0.80 * frac;
    }
  }

  final rawX = -_skyXSpan + 2.0 * _skyXSpan * progress;
  final arcElev = math.sin(progress * math.pi).clamp(0.0, 1.0);
  final elevFactor = (arcElev * seasonalPeak).clamp(0.0, 1.0);
  final peakY = _skyHorizonY - _skyZenithRange * seasonalPeak;
  final rawY = _skyHorizonY + (peakY - _skyHorizonY) * math.pow(arcElev, 0.85);
  final cleared = _applyHeroClearance(rawX, rawY);

  return CelestialPosition(
    alignment: Alignment(cleared.x, cleared.y),
    elevationFactor: elevFactor,
    opacityMultiplier: (twilightOpacity * cleared.opacityScale).clamp(0.0, 1.0),
  );
}

/// Computes the Moon's sky alignment, elevation, and natural limb tilt.
///
/// During live astronomical night with coordinates and an above-horizon moon,
/// uses real lunar horizontal coordinates ([SolarTimes.moonPosition]). Otherwise
/// (preview overrides, missing coordinates, or moon below horizon) places the
/// moon along a phase-accurate night arc: waxing crescent in the West, first
/// quarter in the South-West, full moon East->South->West, last quarter in the
/// South-East, and waning crescent in the East.
CelestialPosition resolveMoonPosition({
  required MoonPhaseInfo moonPhase,
  DateTime? now,
  DateTime? sunrise,
  DateTime? sunset,
  double? latitude,
  double? longitude,
  bool useLiveAstronomy = true,
}) {
  final t = now ?? DateTime.now();

  if (useLiveAstronomy && latitude != null && longitude != null) {
    final solarAlt = SolarTimes.elevationRadians(
      time: t,
      latitude: latitude,
      longitude: longitude,
    );
    if (solarAlt < 0.05) {
      final lunar = SolarTimes.moonPosition(
        time: t,
        latitude: latitude,
        longitude: longitude,
      );
      if (lunar.altitudeRadians > -0.02) {
        // In the Southern Hemisphere, the Moon transits across the North (±pi).
        // Unwrap the azimuth around North so East (-pi/2) -> North (0) -> West (+pi/2)
        // is continuous instead of jumping from -1 to +1 at ±pi.
        final unwrappedAzimuth = latitude < 0
            ? -math.atan2(
                math.sin(lunar.azimuthRadians),
                -math.cos(lunar.azimuthRadians),
              )
            : lunar.azimuthRadians;
        final normX = (unwrappedAzimuth / (0.68 * math.pi)).clamp(-1.0, 1.0);
        final rawX = normX * _skyXSpan;
        final elevFactor = (lunar.altitudeRadians / (math.pi * 0.42)).clamp(0.0, 1.0);
        final rawY = _skyHorizonY - _skyZenithRange * math.pow(elevFactor, 0.78);
        final cleared = _applyHeroClearance(rawX, rawY);
        final tilt = lunar.parallacticAngleRadians.clamp(-0.62, 0.62);
        return CelestialPosition(
          alignment: Alignment(cleared.x, cleared.y),
          elevationFactor: elevFactor,
          tiltRadians: tilt,
          opacityMultiplier: cleared.opacityScale,
        );
      }
    }
  }

  // Fallback / preview mode: physically grounded hour-angle night arc.
  final solar = _resolveSolarPairForDate(
    t: t,
    sunrise: sunrise,
    sunset: sunset,
    latitude: latitude,
    longitude: longitude,
  );
  double nightProgress = 0.5;
  if (solar != null) {
    final sr = solar.sunrise;
    final ss = solar.sunset;
    if (!t.isBefore(ss)) {
      final nextSunrise = sr.add(const Duration(days: 1));
      final nightMs = nextSunrise.difference(ss).inMilliseconds;
      if (nightMs > 0) {
        nightProgress = (t.difference(ss).inMilliseconds / nightMs).clamp(0.0, 1.0);
      }
    } else if (t.isBefore(sr)) {
      final prevSunset = ss.subtract(const Duration(days: 1));
      final nightMs = sr.difference(prevSunset).inMilliseconds;
      if (nightMs > 0) {
        nightProgress = (t.difference(prevSunset).inMilliseconds / nightMs).clamp(
          0.0,
          1.0,
        );
      }
    } else {
      nightProgress = 0.35;
    }
  }

  // Sun hour angle spans +6h (sunset) -> +12h (midnight) -> +18h (sunrise).
  // Moon trails Sun by phaseFraction * 24h.
  final sunHourAngle = 6.0 + nightProgress * 12.0;
  final moonHourAngle = sunHourAngle - moonPhase.phaseFraction * 24.0;

  final double arcNorm;
  if (moonHourAngle >= -6.0 && moonHourAngle <= 6.0) {
    arcNorm = (moonHourAngle / 6.0).clamp(-0.92, 0.92);
  } else {
    // When below horizon at this hour, place in its characteristic sky quadrant
    // (waxing -> western sky, waning -> eastern sky).
    arcNorm = ((0.5 - moonPhase.phaseFraction) * 1.9).clamp(-0.90, 0.90);
  }

  final rawX = arcNorm * _skyXSpan;
  final elevFactor = math.cos(arcNorm * math.pi * 0.5).clamp(0.14, 1.0);
  final rawY = _skyHorizonY - _skyZenithRange * math.pow(elevFactor, 0.85);
  final cleared = _applyHeroClearance(rawX, rawY);
  final tilt = (arcNorm * 0.44).clamp(-0.48, 0.48);

  return CelestialPosition(
    alignment: Alignment(cleared.x, cleared.y),
    elevationFactor: elevFactor,
    tiltRadians: tilt,
    opacityMultiplier: cleared.opacityScale,
  );
}
