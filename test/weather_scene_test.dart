import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weather_app/core/constants/app_colors.dart';
import 'package:weather_app/features/weather/domain/entities/air_quality.dart';
import 'package:weather_app/features/weather/domain/entities/observation_provenance.dart';
import 'package:weather_app/features/weather/domain/entities/weather.dart';
import 'package:weather_app/features/weather/domain/entities/weather_condition_type.dart';
import 'package:weather_app/features/weather/domain/entities/weather_warning.dart';
import 'package:weather_app/features/weather/domain/solar_times.dart';
import 'package:weather_app/features/weather/presentation/background/scene_foreground.dart';
import 'package:weather_app/features/weather/presentation/background/scene_palette.dart';
import 'package:weather_app/features/weather/presentation/background/weather_background.dart';
import 'package:weather_app/features/weather/presentation/background/weather_effect_overlay.dart';
import 'package:weather_app/features/weather/presentation/background/weather_scene.dart';

Weather _makeWeather({
  String condition = 'sunny',
  String skyCondition = 'clear',
  String precipitationType = 'none',
  int? skyCode,
  int? precipitationTypeCode,
  double? precipitation = 0,
  double? snowDepthCm,
  double? lightningStrength,
  double? visibility = 10.0,
  ObservationProvenance visibilityProvenance = ObservationProvenance.unavailable,
  List<WeatherWarning> weatherWarnings = const [],
  DateTime? sunrise,
  DateTime? sunset,
}) {
  return Weather(
    location: '테스트시',
    latitude: 37.5665,
    longitude: 126.9780,
    temperature: 20,
    condition: condition,
    description: '',
    humidity: 55,
    windSpeed: 2.5,
    windDirection: 180,
    pressure: 1013,
    visibility: visibility,
    uvIndex: 3,
    precipitation: precipitation,
    precipitationType: precipitationType,
    skyCondition: skyCondition,
    sunrise: sunrise ?? DateTime(2026, 6, 15, 5, 10),
    sunset: sunset ?? DateTime(2026, 6, 15, 19, 55),
    icon: condition,
    lastUpdated: DateTime(2026, 6, 15, 12, 0),
    dataSource: 'korea_weather_api',
    skyCode: skyCode,
    precipitationTypeCode: precipitationTypeCode,
    snowDepthCm: snowDepthCm,
    lightningStrength: lightningStrength,
    visibilityProvenance: visibilityProvenance,
    weatherWarnings: weatherWarnings,
  );
}

double _contrastRatio(Color fg, Color bg) {
  final l1 = fg.computeLuminance();
  final l2 = bg.computeLuminance();
  final lighter = math.max(l1, l2);
  final darker = math.min(l1, l2);
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  group('resolveScene precedence & 13 states', () {
    test('missing SKY and PTY resolves to unknownFallback', () {
      final weather = _makeWeather(
        condition: 'unknown',
        skyCondition: 'unknown',
        precipitationType: 'unknown',
        skyCode: null,
        precipitationTypeCode: null,
      );
      expect(resolveScene(weather), WeatherScene.unknownFallback);
    });

    test('thunderstorm triggers on LGT > 0 with precip or overcast SKY=4', () {
      final stormRain = _makeWeather(
        condition: 'rainy',
        skyCondition: 'cloudy',
        precipitationType: 'rain',
        skyCode: 4,
        precipitationTypeCode: 1,
        precipitation: 10,
        lightningStrength: 1.5,
      );
      final dryStormOvercast = _makeWeather(
        condition: 'cloudy',
        skyCondition: 'cloudy',
        precipitationType: 'none',
        skyCode: 4,
        precipitationTypeCode: 0,
        precipitation: 0,
        lightningStrength: 2.0,
      );
      expect(resolveScene(stormRain), WeatherScene.thunderstorm);
      expect(resolveScene(dryStormOvercast), WeatherScene.thunderstorm);
      expect(
        resolvePrecipitationKind(dryStormOvercast, WeatherScene.thunderstorm),
        PrecipitationKind.none,
      );
      expect(
        resolvePrecipitationKind(stormRain, WeatherScene.thunderstorm),
        PrecipitationKind.rain,
      );
    });

    test('blocks dry-clear false thunderstorm trigger when LGT > 0 and SKY=1 PTY=0', () {
      final dryClearNoise = _makeWeather(
        condition: 'sunny',
        skyCondition: 'clear',
        precipitationType: 'none',
        skyCode: 1,
        precipitationTypeCode: 0,
        precipitation: 0,
        lightningStrength: 0.8,
      );
      expect(resolveScene(dryClearNoise), WeatherScene.clear);
    });

    test('resolves precipitation intensity & precedence cleanly', () {
      expect(
        resolveScene(
          _makeWeather(
            skyCode: 4,
            skyCondition: 'cloudy',
            precipitationTypeCode: 5,
            precipitationType: 'drizzle',
            precipitation: 0.5,
          ),
        ),
        WeatherScene.drizzle,
      );
      expect(
        resolveScene(
          _makeWeather(
            skyCode: 4,
            skyCondition: 'cloudy',
            precipitationTypeCode: 1,
            precipitationType: 'rain',
            precipitation: 6.0,
          ),
        ),
        WeatherScene.rain,
      );
      expect(
        resolveScene(
          _makeWeather(
            skyCode: 4,
            skyCondition: 'cloudy',
            precipitationTypeCode: 4,
            precipitationType: 'showers',
            precipitation: 18.0,
          ),
        ),
        WeatherScene.rainHeavy,
      );
      expect(
        resolveScene(
          _makeWeather(
            skyCode: 4,
            skyCondition: 'cloudy',
            precipitationTypeCode: 2,
            precipitationType: 'sleet',
            precipitation: 4.0,
          ),
        ),
        WeatherScene.sleet,
      );
      expect(
        resolveScene(
          _makeWeather(
            skyCode: 4,
            skyCondition: 'cloudy',
            precipitationTypeCode: 7,
            precipitationType: 'snow_flurry',
            precipitation: 0.1,
          ),
        ),
        WeatherScene.snowLight,
      );
      expect(
        resolveScene(
          _makeWeather(
            skyCode: 4,
            skyCondition: 'cloudy',
            precipitationTypeCode: 3,
            precipitationType: 'snow',
            snowDepthCm: 2.0,
          ),
        ),
        WeatherScene.snow,
      );
      expect(
        resolveScene(
          _makeWeather(
            skyCode: 4,
            skyCondition: 'cloudy',
            precipitationTypeCode: 3,
            precipitationType: 'snow',
            snowDepthCm: 6.0,
            weatherWarnings: const [
              WeatherWarning(title: '대설주의보', kind: WeatherWarningKind.heavySnow),
            ],
          ),
        ),
        WeatherScene.snowHeavy,
      );
    });

    test(
      'fog activates ONLY with PTY=0 + realtimeObserved + visibility < 5.0 (CR-05)',
      () {
        final observedFog = _makeWeather(
          skyCode: 4,
          skyCondition: 'cloudy',
          precipitationTypeCode: 0,
          precipitationType: 'none',
          visibility: 0.8,
          visibilityProvenance: ObservationProvenance.realtimeObserved,
        );
        final heuristicFogRejected = _makeWeather(
          skyCode: 4,
          skyCondition: 'cloudy',
          precipitationTypeCode: 0,
          precipitationType: 'none',
          visibility: 0.8,
          visibilityProvenance: ObservationProvenance.heuristicEstimated,
        );
        final rainOverridesFog = _makeWeather(
          skyCode: 4,
          skyCondition: 'cloudy',
          precipitationTypeCode: 1,
          precipitationType: 'rain',
          precipitation: 5.0,
          visibility: 0.8,
          visibilityProvenance: ObservationProvenance.realtimeObserved,
        );

        expect(resolveScene(observedFog), WeatherScene.fog);
        expect(resolveScene(heuristicFogRejected), WeatherScene.overcast);
        expect(resolveScene(rainOverridesFog), WeatherScene.rain);
      },
    );

    test('fog hysteresis requires <1.0km entry and <1.2km exit', () {
      expect(
        isFogActiveWithHysteresis(1.1, currentlyActive: false),
        isFalse,
      );
      expect(
        isFogActiveWithHysteresis(0.95, currentlyActive: false),
        isTrue,
      );
      expect(
        isFogActiveWithHysteresis(1.1, currentlyActive: true),
        isTrue,
      );
      expect(
        isFogActiveWithHysteresis(1.2, currentlyActive: true),
        isFalse,
      );
      expect(
        isFogActiveWithHysteresis(
          0.5,
          currentlyActive: false,
          provenance: ObservationProvenance.heuristicEstimated,
        ),
        isFalse,
      );
    });

    test('sky fallback resolves clear, partlyCloudy, overcast', () {
      expect(
        resolveScene(
          _makeWeather(skyCode: 1, skyCondition: 'clear', precipitationTypeCode: 0),
        ),
        WeatherScene.clear,
      );
      expect(
        resolveScene(
          _makeWeather(
            skyCode: 3,
            skyCondition: 'partly_cloudy',
            precipitationTypeCode: 0,
          ),
        ),
        WeatherScene.partlyCloudy,
      );
      expect(
        resolveScene(
          _makeWeather(skyCode: 4, skyCondition: 'cloudy', precipitationTypeCode: 0),
        ),
        WeatherScene.overcast,
      );
    });
  });

  group('resolveTimeOfDay half-open intervals [start, end) & nextBoundary', () {
    final sr = DateTime(2026, 6, 15, 5, 10);
    final ss = DateTime(2026, 6, 15, 19, 55);
    final weather = _makeWeather(sunrise: sr, sunset: ss);

    test('covers exact half-open boundaries with zero gaps', () {
      expect(
        resolveTimeOfDay(
          weather,
          now: sr.subtract(const Duration(minutes: 45, seconds: 1)),
        ),
        TimeOfDayBand.night,
      );
      expect(
        resolveTimeOfDay(weather, now: sr.subtract(const Duration(minutes: 45))),
        TimeOfDayBand.sunset,
      );
      expect(
        resolveTimeOfDay(weather, now: sr.add(const Duration(minutes: 44, seconds: 59))),
        TimeOfDayBand.sunset,
      );
      expect(
        resolveTimeOfDay(weather, now: sr.add(const Duration(minutes: 45))),
        TimeOfDayBand.day,
      );
      expect(
        resolveTimeOfDay(
          weather,
          now: ss.subtract(const Duration(minutes: 45, seconds: 1)),
        ),
        TimeOfDayBand.day,
      );
      expect(
        resolveTimeOfDay(weather, now: ss.subtract(const Duration(minutes: 45))),
        TimeOfDayBand.sunset,
      );
      expect(
        resolveTimeOfDay(weather, now: ss.add(const Duration(minutes: 44, seconds: 59))),
        TimeOfDayBand.sunset,
      );
      expect(
        resolveTimeOfDay(weather, now: ss.add(const Duration(minutes: 45))),
        TimeOfDayBand.night,
      );
    });

    test('nextTimeOfDayBoundary picks next boundary strictly after now', () {
      expect(
        nextTimeOfDayBoundary(weather, now: DateTime(2026, 6, 15, 4, 0)),
        sr.subtract(const Duration(minutes: 45)),
      );
      expect(
        nextTimeOfDayBoundary(weather, now: DateTime(2026, 6, 15, 12, 0)),
        ss.subtract(const Duration(minutes: 45)),
      );
      final afterSunset = nextTimeOfDayBoundary(
        weather,
        now: ss.add(const Duration(minutes: 50)),
      );
      expect(afterSunset, isNotNull);
      expect(afterSunset!.day, 16);
    });
  });

  group('CR-01..09 visual & atmosphere invariants', () {
    test('CR-01 & CR-03 celestialOpacity gates celestial visibility', () {
      expect(WeatherScene.clear.celestialOpacity(), 1.0);
      expect(WeatherScene.partlyCloudy.celestialOpacity(), 0.85);
      expect(WeatherScene.fog.celestialOpacity(visibilityKm: 2.5), 0.40);
      expect(WeatherScene.fog.celestialOpacity(visibilityKm: 0.7), 0.0);
      expect(WeatherScene.overcast.celestialOpacity(), 0.0);
      expect(WeatherScene.rain.celestialOpacity(), 0.0);
      expect(WeatherScene.snow.celestialOpacity(), 0.0);
      expect(WeatherScene.thunderstorm.celestialOpacity(), 0.0);
      expect(WeatherScene.unknownFallback.celestialOpacity(), 0.0);
    });

    test('CR-02, CR-04, CR-05 resolveAtmosphereSpec obeys dust & fog rules', () {
      // CR-02: Rain + veryBad dust -> dustAlpha == 0.0
      final rainWithVeryBad = resolveAtmosphereSpec(
        scene: WeatherScene.rain,
        band: TimeOfDayBand.day,
        airQualityGrade: AirQualityGrade.veryBad,
        precipitationKind: PrecipitationKind.rain,
      );
      expect(rainWithVeryBad.dustAlpha, 0.0);

      // Clear + veryBad dust capped <= 0.24
      final clearVeryBad = resolveAtmosphereSpec(
        scene: WeatherScene.clear,
        band: TimeOfDayBand.day,
        airQualityGrade: AirQualityGrade.veryBad,
        precipitationKind: PrecipitationKind.none,
      );
      expect(clearVeryBad.dustAlpha, closeTo(0.22, 0.001));
      expect(clearVeryBad.dustAlpha, lessThanOrEqualTo(0.24));

      // CR-04: Fog + veryBad dust combined <= 0.45
      final fogVeryBad = resolveAtmosphereSpec(
        scene: WeatherScene.fog,
        band: TimeOfDayBand.day,
        airQualityGrade: AirQualityGrade.veryBad,
        precipitationKind: PrecipitationKind.none,
        visibilityProvenance: ObservationProvenance.realtimeObserved,
        visibilityKm: 0.5,
      );
      expect(fogVeryBad.combinedOpacity, lessThanOrEqualTo(0.45 + 1e-9));

      // CR-05: heuristicEstimated never renders fog veil
      final heuristicFog = resolveAtmosphereSpec(
        scene: WeatherScene.fog,
        band: TimeOfDayBand.day,
        airQualityGrade: AirQualityGrade.good,
        precipitationKind: PrecipitationKind.none,
        visibilityProvenance: ObservationProvenance.heuristicEstimated,
        visibilityKm: 0.5,
      );
      expect(heuristicFog.fogAlpha, 0.0);
    });

    test('CR-06 heavy precip & thunderstorm at sunset reduce saturation >= 40%', () {
      final clearSunsetBottom = HSVColor.fromColor(
        paletteFor(WeatherScene.clear, TimeOfDayBand.sunset).skyGradient.last,
      );
      final rainHeavySunset = HSVColor.fromColor(
        paletteFor(WeatherScene.rainHeavy, TimeOfDayBand.sunset).skyGradient.last,
      );
      final stormSunset = HSVColor.fromColor(
        paletteFor(WeatherScene.thunderstorm, TimeOfDayBand.sunset).skyGradient.last,
      );
      final snowHeavySunset = HSVColor.fromColor(
        paletteFor(WeatherScene.snowHeavy, TimeOfDayBand.sunset).skyGradient.last,
      );

      expect(
        rainHeavySunset.saturation,
        lessThanOrEqualTo(clearSunsetBottom.saturation * 0.6),
      );
      expect(
        stormSunset.saturation,
        lessThanOrEqualTo(clearSunsetBottom.saturation * 0.6),
      );
      expect(
        snowHeavySunset.saturation,
        lessThanOrEqualTo(clearSunsetBottom.saturation * 0.6),
      );
    });

    test('CR-07 clamps rain slant <= 12dp, snow drift <= 0.09, cloud speed <= 2.4x', () {
      final extremeWind = computeWindFactor(50.0);
      expect(extremeWind, 1.0);
      expect(computeCloudSpeedMultiplier(extremeWind), closeTo(2.4, 0.001));

      final calmRain = resolvePrecipitationVisualConfig(
        PrecipitationKind.rain,
        TimeOfDayBand.day,
        computeWindFactor(3.0),
      );
      expect(calmRain.rainSlantDx, 0.0);

      final heavyRain = resolvePrecipitationVisualConfig(
        PrecipitationKind.rainHeavy,
        TimeOfDayBand.day,
        extremeWind,
      );
      expect(heavyRain.rainSlantDx, lessThan(0.0));
      expect(heavyRain.rainSlantDx.abs(), lessThanOrEqualTo(12.0));
      expect(heavyRain.rainCount, 120);

      final heavySnow = resolvePrecipitationVisualConfig(
        PrecipitationKind.snowHeavy,
        TimeOfDayBand.day,
        extremeWind,
      );
      expect(heavySnow.snowDrift, lessThanOrEqualTo(0.09));
      expect(heavySnow.snowCount, 100);
    });

    test(
      'CR-09 SceneForeground heroPrimary passes >= 4.5:1 WCAG contrast on all 39 pairs',
      () {
        for (final scene in WeatherScene.values) {
          for (final band in TimeOfDayBand.values) {
            final palette = paletteFor(scene, band);
            final fg = SceneForeground.of(scene, band);
            final rawTop = palette.skyGradient.first;
            final effectiveBg = palette.topScrimAlpha > 0
                ? Color.alphaBlend(
                    Colors.black.withValues(alpha: palette.topScrimAlpha),
                    rawTop,
                  )
                : rawTop;
            final ratio = _contrastRatio(fg.heroPrimary, effectiveBg);
            expect(
              ratio,
              greaterThanOrEqualTo(4.5),
              reason: '$scene / $band contrast was $ratio',
            );
          }
        }
        final brightDay = SceneForeground.of(
          WeatherScene.clear,
          TimeOfDayBand.day,
          platformBrightness: Brightness.light,
        );
        expect(brightDay.isDark, isFalse);
        expect(brightDay.heroPrimary, const Color(0xFF191F28));
        expect(brightDay.heroShadows, isEmpty);

        final darkThemeDay = SceneForeground.of(
          WeatherScene.clear,
          TimeOfDayBand.day,
          platformBrightness: Brightness.dark,
        );
        expect(darkThemeDay.isDark, isTrue);
        expect(darkThemeDay.glassTint, isNot(equals(brightDay.glassTint)));

        final nightClear = SceneForeground.of(WeatherScene.clear, TimeOfDayBand.night);
        expect(nightClear.isDark, isTrue);
        expect(nightClear.heroPrimary, Colors.white);
        expect(nightClear.tileFill, Colors.white.withValues(alpha: 0.07));
      },
    );

    test(
      'CR-08 translucent glass card tints stay in target alpha bands and pass >= 4.5:1 WCAG contrast on all 39 pairs',
      () {
        // Light glass ~32%..35% opacity (0x52..0x59), dark smoked glass ~40%..44% (0x66..0x70).
        expect(AppColors.lightGlassTint.a, inInclusiveRange(0x52 / 255.0, 0x59 / 255.0));
        expect(AppColors.smokedGlass.a, inInclusiveRange(0x66 / 255.0, 0x70 / 255.0));

        for (final scene in WeatherScene.values) {
          for (final band in TimeOfDayBand.values) {
            final palette = paletteFor(scene, band);
            final fg = SceneForeground.of(scene, band);
            final top = palette.skyGradient.first;
            final bottom = palette.skyGradient.last;
            final mid = Color.lerp(top, bottom, 0.5)!;

            for (final sky in [top, mid, bottom]) {
              final cardSurface = Color.alphaBlend(fg.glassTint, sky);
              final primaryRatio = _contrastRatio(fg.textPrimary, cardSurface);
              expect(
                primaryRatio,
                greaterThanOrEqualTo(4.5),
                reason: '$scene / $band card textPrimary contrast was $primaryRatio',
              );
            }
          }
        }
      },
    );

    test('Layer 5 lightning double flash stays <= 0.28 and pauses during gap', () {
      expect(lightningFlashOpacityAt(0.01), lessThanOrEqualTo(0.28));
      expect(lightningFlashOpacityAt(0.01), greaterThan(0.0));
      expect(lightningFlashOpacityAt(0.08), 0.0);
      expect(lightningFlashOpacityAt(0.14), greaterThan(0.0));
      expect(lightningFlashOpacityAt(0.14), lessThanOrEqualTo(0.28));
      expect(lightningFlashOpacityAt(0.25), 0.0);
    });

    test('local 5-stage lunar phase maps lunar ages deterministically', () {
      expect(moonPhaseForAge(0.5).stage, MoonPhaseStage.newMoon);
      expect(moonPhaseForAge(4.0).stage, MoonPhaseStage.crescent);
      expect(moonPhaseForAge(4.0).isWaxing, isTrue);
      expect(moonPhaseForAge(7.4).stage, MoonPhaseStage.quarter);
      expect(moonPhaseForAge(11.0).stage, MoonPhaseStage.gibbous);
      expect(moonPhaseForAge(14.8).stage, MoonPhaseStage.fullMoon);
      expect(moonPhaseForAge(25.5).stage, MoonPhaseStage.crescent);
      expect(moonPhaseForAge(25.5).isWaxing, isFalse);

      final age = lunarAgeDays(DateTime.utc(2026, 6, 15, 22, 0));
      expect(age, inInclusiveRange(0.0, 29.53058867));
    });

    test('Weather.resolvedCondition promotes rain and snow under heavy warnings', () {
      final rainWithWarning = _makeWeather(
        skyCondition: 'cloudy',
        precipitationType: 'rain',
        precipitationTypeCode: 1,
        precipitation: 4.0,
        weatherWarnings: const [
          WeatherWarning(title: '호우경보', kind: WeatherWarningKind.heavyRain),
        ],
      );
      expect(rainWithWarning.resolvedCondition, WeatherConditionType.rainHeavy);

      final snowWithWarning = _makeWeather(
        skyCondition: 'cloudy',
        precipitationType: 'snow',
        precipitationTypeCode: 3,
        snowDepthCm: 1.5,
        weatherWarnings: const [
          WeatherWarning(title: '대설주의보', kind: WeatherWarningKind.heavySnow),
        ],
      );
      expect(snowWithWarning.resolvedCondition, WeatherConditionType.snowHeavy);
    });
  });

  group('Celestial position & detailed lunar phase geometry', () {
    test('MoonPhaseInfo computes continuous phaseFraction and illumination', () {
      expect(moonPhaseForAge(0.0).illumination, closeTo(0.0, 0.01));
      expect(moonPhaseForAge(7.38).illumination, closeTo(0.5, 0.02));
      expect(moonPhaseForAge(14.765).illumination, closeTo(1.0, 0.01));
      expect(moonPhaseForAge(22.15).illumination, closeTo(0.5, 0.02));
    });

    test(
      'resolveSunPosition traces East -> high South -> West arc and seasonal height',
      () {
        final summerSr = DateTime(2026, 6, 21, 5, 11);
        final summerSs = DateTime(2026, 6, 21, 19, 57);
        final summerNoon = DateTime(2026, 6, 21, 12, 34);

        final atSunrise = resolveSunPosition(
          band: TimeOfDayBand.sunset,
          now: summerSr,
          sunrise: summerSr,
          sunset: summerSs,
          latitude: 37.5665,
          longitude: 126.9780,
        );
        final atNoon = resolveSunPosition(
          band: TimeOfDayBand.day,
          now: summerNoon,
          sunrise: summerSr,
          sunset: summerSs,
          latitude: 37.5665,
          longitude: 126.9780,
        );
        final atSunset = resolveSunPosition(
          band: TimeOfDayBand.sunset,
          now: summerSs,
          sunrise: summerSr,
          sunset: summerSs,
          latitude: 37.5665,
          longitude: 126.9780,
        );

        expect(atSunrise.alignment.x, lessThan(-0.65));
        expect(atNoon.alignment.x.abs(), lessThan(0.05));
        expect(atSunset.alignment.x, greaterThan(0.65));
        expect(atNoon.alignment.y, lessThan(atSunrise.alignment.y));
        expect(atNoon.alignment.y, lessThan(atSunset.alignment.y));

        final winterSr = DateTime(2026, 12, 21, 7, 44);
        final winterSs = DateTime(2026, 12, 21, 17, 17);
        final winterNoon = DateTime(2026, 12, 21, 12, 30);
        final winterAtNoon = resolveSunPosition(
          band: TimeOfDayBand.day,
          now: winterNoon,
          sunrise: winterSr,
          sunset: winterSs,
          latitude: 37.5665,
          longitude: 126.9780,
        );
        expect(atNoon.alignment.y, lessThan(winterAtNoon.alignment.y));
      },
    );

    test(
      'resolveMoonPosition places waxing/full/waning phases in astronomically coherent quadrants',
      () {
        final midnight = DateTime(2026, 6, 16, 0, 0);
        final sr = DateTime(2026, 6, 16, 5, 10);
        final ss = DateTime(2026, 6, 16, 19, 55);

        final fullAtMidnight = resolveMoonPosition(
          moonPhase: moonPhaseForAge(14.765),
          now: midnight,
          sunrise: sr,
          sunset: ss,
          useLiveAstronomy: false,
        );
        final waxingCrescent = resolveMoonPosition(
          moonPhase: moonPhaseForAge(3.7),
          now: midnight,
          sunrise: sr,
          sunset: ss,
          useLiveAstronomy: false,
        );
        final waningCrescent = resolveMoonPosition(
          moonPhase: moonPhaseForAge(25.8),
          now: midnight,
          sunrise: sr,
          sunset: ss,
          useLiveAstronomy: false,
        );

        // Full moon culminates high near South at midnight
        expect(fullAtMidnight.alignment.x.abs(), lessThan(0.12));
        expect(fullAtMidnight.alignment.y, lessThan(-0.70));

        // Waxing crescent sits in the western sky (+x) with positive clockwise tilt
        expect(waxingCrescent.alignment.x, greaterThan(0.35));
        expect(waxingCrescent.tiltRadians, greaterThan(0.0));

        // Waning crescent sits in the eastern sky (-x) with negative tilt
        expect(waningCrescent.alignment.x, lessThan(-0.35));
        expect(waningCrescent.tiltRadians, lessThan(0.0));
      },
    );

    test(
      'SolarTimes.sunPosition and moonPosition return finite horizontal coordinates',
      () {
        final sunNoon = SolarTimes.sunPosition(
          time: DateTime.utc(2026, 6, 21, 3, 30), // ~12:30 KST in Seoul
          latitude: 37.5665,
          longitude: 126.9780,
        );
        expect(sunNoon.altitudeRadians, greaterThan(1.0));
        expect(sunNoon.azimuthRadians.abs(), lessThan(0.3));

        final moon = SolarTimes.moonPosition(
          time: DateTime.utc(2026, 6, 21, 15, 0),
          latitude: 37.5665,
          longitude: 126.9780,
        );
        expect(moon.altitudeRadians.isFinite, isTrue);
        expect(moon.azimuthRadians.isFinite, isTrue);
        expect(moon.parallacticAngleRadians.isFinite, isTrue);
      },
    );

    testWidgets(
      'WeatherBackground renders all lunar phases (0.2d..26.0d and live) cleanly without exceptions',
      (tester) async {
        final now = DateTime(2026, 12, 16, 21, 0);
        const phaseAges = <double>[
          0.2,
          1.5,
          4.0,
          7.4,
          11.0,
          14.8,
          18.5,
          22.1,
          26.0,
        ];

        CustomPainter? previousPainter;
        for (final age in phaseAges) {
          final expectedPhase = moonPhaseForAge(age);
          await tester.pumpWidget(
            MaterialApp(
              home: MediaQuery(
                data: const MediaQueryData(disableAnimations: true),
                child: WeatherBackground(
                  scene: WeatherScene.clear,
                  band: TimeOfDayBand.night,
                  now: now,
                  latitude: 37.5665,
                  longitude: 126.9780,
                  moonAgeOverride: age,
                ),
              ),
            ),
          );
          await tester.pump();

          expect(
            tester.takeException(),
            isNull,
            reason: 'Lunar age ${age}d should paint without throwing',
          );
          final moonFinder = find.byKey(ValueKey('moon_${expectedPhase.stage.name}'));
          expect(
            moonFinder,
            findsOneWidget,
            reason: 'Lunar age ${age}d should mount moon_${expectedPhase.stage.name}',
          );

          final paintWidget = tester.widget<CustomPaint>(
            find.descendant(of: moonFinder, matching: find.byType(CustomPaint)),
          );
          final painter = paintWidget.painter;
          expect(painter, isNotNull);
          if (previousPainter != null) {
            expect(
              painter!.shouldRepaint(previousPainter),
              isTrue,
              reason: 'Phase transition to ${age}d should trigger repaint',
            );
          }
          expect(
            painter!.shouldRepaint(painter),
            isFalse,
            reason: 'Identical painter state at ${age}d should not repaint',
          );
          previousPainter = painter;
        }

        // Also verify live astronomical resolution and translucent night scene (partlyCloudy).
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(disableAnimations: true),
              child: WeatherBackground(
                scene: WeatherScene.partlyCloudy,
                band: TimeOfDayBand.night,
                now: now,
                latitude: 37.5665,
                longitude: 126.9780,
              ),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        final liveStage = resolveMoonPhase(now).stage;
        expect(find.byKey(ValueKey('moon_${liveStage.name}')), findsOneWidget);
      },
    );

    testWidgets(
      'unlit lunar area stays transparent to sky gradient with no dark disc or cutout edge',
      (tester) async {
        final now = DateTime(2026, 12, 16, 21, 0);
        final palette = paletteFor(WeatherScene.clear, TimeOfDayBand.night);
        const canvasSize = Size(180, 180);
        const moonSize = Size(76, 76);
        const moonOrigin = Offset(52, 52); // centers 76x76 moon at (90, 90)

        Future<List<int>> renderPixels(CustomPainter? moonPainter) async {
          final recorder = ui.PictureRecorder();
          final canvas = Canvas(recorder);
          canvas.drawRect(
            Offset.zero & canvasSize,
            Paint()
              ..shader = LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: palette.skyGradient,
              ).createShader(Offset.zero & canvasSize),
          );
          if (moonPainter != null) {
            canvas.save();
            canvas.translate(moonOrigin.dx, moonOrigin.dy);
            moonPainter.paint(canvas, moonSize);
            canvas.restore();
          }
          final image = await recorder.endRecording().toImage(
            canvasSize.width.toInt(),
            canvasSize.height.toInt(),
          );
          final byteData = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
          image.dispose();
          return byteData!.buffer.asUint8List();
        }

        final pureSky = await tester.runAsync(() => renderPixels(null));
        expect(pureSky, isNotNull);

        Future<CustomPainter> extractPainter({double? moonAgeOverride}) async {
          final info = moonAgeOverride != null
              ? moonPhaseForAge(moonAgeOverride)
              : resolveMoonPhase(now);
          await tester.pumpWidget(
            MaterialApp(
              home: MediaQuery(
                data: const MediaQueryData(disableAnimations: true),
                child: WeatherBackground(
                  scene: WeatherScene.clear,
                  band: TimeOfDayBand.night,
                  now: now,
                  latitude: 37.5665,
                  longitude: 126.9780,
                  moonAgeOverride: moonAgeOverride,
                ),
              ),
            ),
          );
          await tester.pump();
          final moonFinder = find.byKey(ValueKey('moon_${info.stage.name}'));
          final paintWidget = tester.widget<CustomPaint>(
            find.descendant(of: moonFinder, matching: find.byType(CustomPaint)),
          );
          return paintWidget.painter!;
        }

        // 1. New moon (0.2d) must leave the sky gradient 100% untouched.
        final newMoonPainter = await extractPainter(moonAgeOverride: 0.2);
        final newMoonPixels = await tester.runAsync(() => renderPixels(newMoonPainter));
        expect(
          newMoonPixels,
          equals(pureSky),
          reason: 'New moon (0.2d) should render completely transparent over sky',
        );

        // 2. All partial and full phases must never paint darker than the sky,
        //    and unlit limb boundaries must have no circular cutout discontinuity.
        final cases = <({String label, double? age})>[
          (label: '1.5d', age: 1.5),
          (label: '4.0d', age: 4.0),
          (label: '7.4d', age: 7.4),
          (label: '11.0d', age: 11.0),
          (label: '14.8d', age: 14.8),
          (label: '18.5d', age: 18.5),
          (label: '22.1d', age: 22.1),
          (label: '26.0d', age: 26.0),
          (label: 'live 2026-12-16', age: null),
        ];

        int pixelIdx(int x, int y) => (y * canvasSize.width.toInt() + x) * 4;

        for (final testCase in cases) {
          final info = testCase.age != null
              ? moonPhaseForAge(testCase.age!)
              : resolveMoonPhase(now);
          final pos = resolveMoonPosition(
            moonPhase: info,
            now: now,
            latitude: 37.5665,
            longitude: 126.9780,
            useLiveAstronomy: testCase.age == null,
          );
          final painter = await extractPainter(moonAgeOverride: testCase.age);
          final pixels = await tester.runAsync(() => renderPixels(painter));
          expect(pixels, isNotNull);

          // Never darker than pure sky gradient at any pixel.
          var darkerPixels = 0;
          for (var i = 0; i < pixels!.length; i += 4) {
            final skySum = pureSky![i] + pureSky[i + 1] + pureSky[i + 2];
            final pxSum = pixels[i] + pixels[i + 1] + pixels[i + 2];
            if (pxSum < skySum) {
              darkerPixels++;
            }
          }
          expect(
            darkerPixels,
            0,
            reason:
                '${testCase.label} should not darken any sky pixel (no dark unlit disc)',
          );

          final litDir = info.phaseFraction <= 0.5 ? 1.0 : -1.0;
          final cosT = math.cos(pos.tiltRadians);
          final sinT = math.sin(pos.tiltRadians);

          // Lit limb sample must be noticeably brighter than the sky.
          final litSampleR = info.illumination < 0.05 ? 36.5 : 30.0;
          final lx = (90 + litDir * litSampleR * cosT).round();
          final ly = (90 + litDir * litSampleR * sinT).round();
          final lIdx = pixelIdx(lx, ly);
          final litSum = pixels[lIdx] + pixels[lIdx + 1] + pixels[lIdx + 2];
          final litSkySum = pureSky![lIdx] + pureSky[lIdx + 1] + pureSky[lIdx + 2];
          expect(
            litSum - litSkySum,
            greaterThan(200),
            reason: '${testCase.label} lit surface should remain brightly rendered',
          );

          // On crescent/quarter phases, verify smooth unlit limb (no dstOut edge).
          if (info.illumination <= 0.55) {
            final unlitDir = -litDir;
            final insideX = (90 + unlitDir * 33 * cosT).round();
            final insideY = (90 + unlitDir * 33 * sinT).round();
            final outsideX = (90 + unlitDir * 43 * cosT).round();
            final outsideY = (90 + unlitDir * 43 * sinT).round();
            final inIdx = pixelIdx(insideX, insideY);
            final outIdx = pixelIdx(outsideX, outsideY);
            for (var ch = 0; ch < 3; ch++) {
              final inDelta = pixels[inIdx + ch] - pureSky[inIdx + ch];
              final outDelta = pixels[outIdx + ch] - pureSky[outIdx + ch];
              expect(
                (inDelta - outDelta).abs(),
                lessThanOrEqualTo(3),
                reason:
                    '${testCase.label} unlit limb should transition smoothly into sky without cutout edge',
              );
            }
          }

          // On crescents, unlit center stays tightly matched to the pure sky.
          if (info.illumination <= 0.25) {
            final unlitDir = -litDir;
            final cx = (90 + unlitDir * 20 * cosT).round();
            final cy = (90 + unlitDir * 20 * sinT).round();
            final cIdx = pixelIdx(cx, cy);
            for (var ch = 0; ch < 3; ch++) {
              expect(
                (pixels[cIdx + ch] - pureSky[cIdx + ch]).abs(),
                lessThanOrEqualTo(3),
                reason:
                    '${testCase.label} unlit crescent interior should match sky background',
              );
            }
          }
        }
      },
    );
  });
}
