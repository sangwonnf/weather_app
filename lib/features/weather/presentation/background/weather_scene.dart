import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../../../../core/theme/scene_palette.dart';
import '../../../../shared/theme/atmospheric_scene.dart';
import '../../application/weather_scene_resolver.dart';
import '../../domain/solar_times.dart';

export '../../../../shared/theme/atmospheric_scene.dart';
export '../../application/weather_scene_resolver.dart' hide resolveSolarPairForDate;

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
  /// Sky alignment (`x`: `-0.76` East .. `0` South .. `+0.76` West; `y`: `-0.74` high .. `-0.44` horizon).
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

extension WeatherSceneAsset on WeatherScene {
  /// Silhouette SVG path mapped across the 3 bundled landscape assets.
  String get silhouetteAsset => silhouetteAssetForScene(this);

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

/// Gentle opacity softening when a low-altitude eastern celestial body passes
/// behind the upper-left hero text block, preserving symmetric arc coordinates
/// so sunrise/moonrise align naturally with sunset/moonset.
({double x, double y, double opacityScale}) _applyHeroClearance(
  double rawX,
  double rawY,
) {
  if (rawX >= -0.35 || rawY <= -0.62) {
    return (x: rawX, y: rawY, opacityScale: 1.0);
  }
  // eastWeight spans 0.0 at x = -0.35 to 1.0 at x = -_skyXSpan (Eastern horizon).
  final eastWeight = ((-0.35 - rawX) / (_skyXSpan - 0.35)).clamp(0.0, 1.0);
  // heroBandWeight peaks near the lower hero text band (_skyHorizonY) and fades out above -0.62.
  final heroBandWeight = ((rawY - (-0.62)) / (_skyHorizonY - (-0.62))).clamp(
    0.0,
    1.0,
  );
  final opacityScale = 1.0 - 0.14 * eastWeight * heroBandWeight;
  return (x: rawX, y: rawY, opacityScale: opacityScale);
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

const double _skyXSpan = 0.76;
const double _skyHorizonY = -0.44;
const double _skyZenithRange = 0.30;
const double _sunTwilightDipMax = 0.045;
const double _lunarBelowHorizonCutoff = -0.03;
const double _lunarFullVisibleAlt = 0.08;
const double _lunarHorizonDipMax = 0.04;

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
  final solar = resolveSolarPairForDate(
    t: t,
    sunrise: sunrise,
    sunset: sunset,
    latitude: latitude,
    longitude: longitude,
  );

  if (solar == null) {
    if (band == TimeOfDayBand.sunset) {
      return const CelestialPosition(
        alignment: Alignment(0.74, _skyHorizonY),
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
    // Preserve seasonal noon height separation (summer > winter) while ensuring
    // winter midday still forms a clear parabolic arc above the open horizon.
    final rawSeasonal = (noonAlt / (math.pi * 0.44)).clamp(0.0, 1.0);
    seasonalPeak = (0.56 + 0.44 * rawSeasonal).clamp(0.68, 1.0);
  }

  // Smoothly dip slightly below the horizon and fade during pre-sunrise /
  // post-sunset twilight so the transition into night has no abrupt pop.
  double twilightFrac = 0.0;
  final twilightMs = twilightMargin.inMilliseconds;
  if (twilightMs > 0) {
    if (t.isBefore(sr)) {
      final beforeMs = sr.difference(t).inMilliseconds;
      twilightFrac = (beforeMs / twilightMs).clamp(0.0, 1.0);
    } else if (t.isAfter(ss)) {
      final afterMs = t.difference(ss).inMilliseconds;
      twilightFrac = (afterMs / twilightMs).clamp(0.0, 1.0);
    }
  }
  final twilightOpacity = (1.0 - twilightFrac).clamp(0.0, 1.0);
  final twilightDip = _sunTwilightDipMax * twilightFrac;

  final rawX = -_skyXSpan + 2.0 * _skyXSpan * progress;
  final arcElev = math.sin(progress * math.pi).clamp(0.0, 1.0);
  final elevFactor = (arcElev * seasonalPeak).clamp(0.0, 1.0);
  final peakY = _skyHorizonY - _skyZenithRange * seasonalPeak;
  final rawY =
      _skyHorizonY + (peakY - _skyHorizonY) * math.pow(arcElev, 0.85) + twilightDip;
  final cleared = _applyHeroClearance(rawX, rawY);

  return CelestialPosition(
    alignment: Alignment(cleared.x, cleared.y),
    elevationFactor: elevFactor,
    opacityMultiplier: (twilightOpacity * cleared.opacityScale).clamp(0.0, 1.0),
  );
}

/// Computes the Moon's sky alignment, elevation, and natural limb tilt.
///
/// During live astronomical night with coordinates, uses real lunar horizontal
/// coordinates ([SolarTimes.moonPosition]): mapping East (`-pi/2`) -> `-span`,
/// South (`0`) -> `0`, West (`+pi/2`) -> `+span`, fading smoothly across the
/// horizon (`-0.03..+0.08 rad`), and hiding (`opacityMultiplier == 0.0`) when
/// the moon is below the horizon (`<= -0.03 rad`). Otherwise (preview overrides,
/// missing coordinates, or daytime preview) places the moon along a
/// phase-accurate night arc in the same open-sky band.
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
      // In the Southern Hemisphere, the Moon transits across the North (±pi).
      // Unwrap the azimuth around North so the sky arc stays continuous
      // instead of jumping from -1 to +1 at ±pi.
      final unwrappedAzimuth = latitude < 0
          ? -math.atan2(
              math.sin(lunar.azimuthRadians),
              -math.cos(lunar.azimuthRadians),
            )
          : lunar.azimuthRadians;
      final normX = (unwrappedAzimuth / (math.pi * 0.5)).clamp(-1.0, 1.0);
      final rawX = normX * _skyXSpan;
      final tilt = lunar.parallacticAngleRadians.clamp(-0.62, 0.62);

      if (lunar.altitudeRadians <= _lunarBelowHorizonCutoff) {
        return CelestialPosition(
          alignment: Alignment(rawX, _skyHorizonY + _lunarHorizonDipMax),
          elevationFactor: 0.0,
          tiltRadians: tilt,
          opacityMultiplier: 0.0,
        );
      }

      final horizonFade =
          ((lunar.altitudeRadians - _lunarBelowHorizonCutoff) /
                  (_lunarFullVisibleAlt - _lunarBelowHorizonCutoff))
              .clamp(0.0, 1.0);
      final elevFactor = (lunar.altitudeRadians / (math.pi * 0.42)).clamp(
        0.0,
        1.0,
      );
      final belowHorizonFrac = lunar.altitudeRadians < 0
          ? ((-lunar.altitudeRadians) / (-_lunarBelowHorizonCutoff)).clamp(
              0.0,
              1.0,
            )
          : 0.0;
      final rawY =
          _skyHorizonY -
          _skyZenithRange * math.pow(elevFactor, 0.78) +
          _lunarHorizonDipMax * belowHorizonFrac;
      final cleared = _applyHeroClearance(rawX, rawY);
      return CelestialPosition(
        alignment: Alignment(cleared.x, cleared.y),
        elevationFactor: elevFactor,
        tiltRadians: tilt,
        opacityMultiplier: (horizonFade * cleared.opacityScale).clamp(0.0, 1.0),
      );
    }
  }

  // Fallback / preview mode: physically grounded hour-angle night arc.
  final solar = resolveSolarPairForDate(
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
