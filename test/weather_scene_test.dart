import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weather_app/core/constants/app_colors.dart';
import 'package:weather_app/features/weather/api/weather_route.dart';
import 'package:weather_app/features/weather/application/providers/weather_providers.dart';
import 'package:weather_app/features/weather/domain/entities/air_quality.dart';
import 'package:weather_app/features/weather/domain/entities/hourly_weather.dart';
import 'package:weather_app/features/weather/domain/entities/observation_provenance.dart';
import 'package:weather_app/features/weather/domain/entities/weather.dart';
import 'package:weather_app/features/weather/domain/entities/weather_condition_type.dart';
import 'package:weather_app/features/weather/domain/entities/weather_forecast.dart';
import 'package:weather_app/features/weather/domain/entities/weather_warning.dart';
import 'package:weather_app/features/weather/domain/repositories/weather_repository.dart';
import 'package:weather_app/features/weather/domain/solar_times.dart';
import 'package:weather_app/features/weather/presentation/background/scene_foreground.dart';
import 'package:weather_app/features/weather/presentation/background/scene_palette.dart';
import 'package:weather_app/features/weather/presentation/background/weather_background.dart';
import 'package:weather_app/features/weather/presentation/background/weather_effect_overlay.dart';
import 'package:weather_app/features/weather/presentation/background/weather_scene.dart';
import 'package:weather_app/features/weather/presentation/pages/weather_page_new.dart';
import 'package:weather_app/features/weather/presentation/widgets/hourly_forecast_card.dart';
import 'package:weather_app/shared/errors/failures.dart';

class _StubSceneWeatherRepository implements WeatherRepository {
  final Weather weather;

  const _StubSceneWeatherRepository(this.weather);

  @override
  Future<Either<Failure, Weather>> getCurrentWeather(
    String location, {
    bool forceRefresh = false,
  }) async => Right(weather);

  @override
  Future<Either<Failure, Weather>> getCurrentLocationWeather({
    bool forceRefresh = false,
  }) async => Right(weather);

  @override
  Future<Either<Failure, Weather>> getCurrentWeatherByCoordinates(
    double lat,
    double lon, {
    String? address,
    bool forceRefresh = false,
  }) async => Right(weather);

  @override
  Future<Either<Failure, List<WeatherForecast>>> getWeatherForecast(
    String location, {
    bool forceRefresh = false,
  }) async => const Right([]);

  @override
  Future<Either<Failure, List<WeatherForecast>>> getWeatherForecastByCoordinates(
    double lat,
    double lon, {
    bool forceRefresh = false,
  }) async => const Right([]);
}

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
      'resolveSunPosition traces symmetric East -> high South -> West arc above card horizon and preserves seasonal height',
      () {
        final winterSr = DateTime(2026, 12, 18, 7, 42);
        final winterMorning = DateTime(2026, 12, 18, 10, 0);
        final winterNoon = DateTime(2026, 12, 18, 12, 30);
        final winterAfternoon = DateTime(2026, 12, 18, 15, 0);
        final winterSs = DateTime(2026, 12, 18, 17, 16);

        final wSunrise = resolveSunPosition(
          band: TimeOfDayBand.sunset,
          now: winterSr,
          sunrise: winterSr,
          sunset: winterSs,
          latitude: 37.5665,
          longitude: 126.9780,
        );
        final wMorning = resolveSunPosition(
          band: TimeOfDayBand.day,
          now: winterMorning,
          sunrise: winterSr,
          sunset: winterSs,
          latitude: 37.5665,
          longitude: 126.9780,
        );
        final wNoon = resolveSunPosition(
          band: TimeOfDayBand.day,
          now: winterNoon,
          sunrise: winterSr,
          sunset: winterSs,
          latitude: 37.5665,
          longitude: 126.9780,
        );
        final wAfternoon = resolveSunPosition(
          band: TimeOfDayBand.day,
          now: winterAfternoon,
          sunrise: winterSr,
          sunset: winterSs,
          latitude: 37.5665,
          longitude: 126.9780,
        );
        final wSunset = resolveSunPosition(
          band: TimeOfDayBand.sunset,
          now: winterSs,
          sunrise: winterSr,
          sunset: winterSs,
          latitude: 37.5665,
          longitude: 126.9780,
        );

        // Monotonic East -> South -> West horizontal progression across full span.
        expect(wSunrise.alignment.x, lessThanOrEqualTo(-0.74));
        expect(wSunrise.alignment.x, lessThan(wMorning.alignment.x));
        expect(wMorning.alignment.x, lessThan(wNoon.alignment.x));
        expect(wNoon.alignment.x.abs(), lessThan(0.05));
        expect(wNoon.alignment.x, lessThan(wAfternoon.alignment.x));
        expect(wAfternoon.alignment.x, lessThan(wSunset.alignment.x));
        expect(wSunset.alignment.x, greaterThanOrEqualTo(0.74));

        // Open-sky horizon stays clearly above the HourlyForecastCard (y <= -0.42),
        // sunrise and sunset sit at the same horizon height, and winter noon still
        // forms a distinct parabolic arc.
        expect(wSunrise.alignment.y, inInclusiveRange(-0.48, -0.42));
        expect(wSunset.alignment.y, closeTo(wSunrise.alignment.y, 0.01));
        expect(wMorning.alignment.y, lessThan(wSunrise.alignment.y));
        expect(wAfternoon.alignment.y, lessThan(wSunset.alignment.y));
        expect(wNoon.alignment.y, lessThan(wMorning.alignment.y));
        expect(wNoon.alignment.y, lessThan(wAfternoon.alignment.y));
        expect(wSunrise.alignment.y - wNoon.alignment.y, greaterThanOrEqualTo(0.18));

        // Summer noon rises noticeably higher than winter noon without clipping the AppBar.
        final summerSr = DateTime(2026, 6, 21, 5, 11);
        final summerSs = DateTime(2026, 6, 21, 19, 57);
        final summerNoon = DateTime(2026, 6, 21, 12, 34);
        final sNoon = resolveSunPosition(
          band: TimeOfDayBand.day,
          now: summerNoon,
          sunrise: summerSr,
          sunset: summerSs,
          latitude: 37.5665,
          longitude: 126.9780,
        );
        expect(sNoon.alignment.x.abs(), lessThan(0.05));
        expect(sNoon.alignment.y, lessThan(wNoon.alignment.y - 0.05));
        expect(sNoon.alignment.y, greaterThanOrEqualTo(-0.76));
      },
    );

    test(
      'resolveSunPosition dips slightly below horizon and fades smoothly during dawn/dusk twilight',
      () {
        final sr = DateTime(2026, 12, 18, 7, 42);
        final ss = DateTime(2026, 12, 18, 17, 16);

        final atSunrise = resolveSunPosition(
          band: TimeOfDayBand.sunset,
          now: sr,
          sunrise: sr,
          sunset: ss,
          latitude: 37.5665,
          longitude: 126.9780,
        );
        final midDawn = resolveSunPosition(
          band: TimeOfDayBand.sunset,
          now: sr.subtract(const Duration(minutes: 20)),
          sunrise: sr,
          sunset: ss,
          latitude: 37.5665,
          longitude: 126.9780,
        );
        final edgeDawn = resolveSunPosition(
          band: TimeOfDayBand.sunset,
          now: sr.subtract(const Duration(minutes: 45)),
          sunrise: sr,
          sunset: ss,
          latitude: 37.5665,
          longitude: 126.9780,
        );

        expect(midDawn.alignment.y, greaterThan(atSunrise.alignment.y));
        expect(edgeDawn.alignment.y, greaterThan(midDawn.alignment.y));
        expect(edgeDawn.alignment.y, lessThanOrEqualTo(-0.38));
        expect(midDawn.opacityMultiplier, greaterThan(0.0));
        expect(midDawn.opacityMultiplier, lessThan(atSunrise.opacityMultiplier));
        expect(edgeDawn.opacityMultiplier, 0.0);

        final atSunset = resolveSunPosition(
          band: TimeOfDayBand.sunset,
          now: ss,
          sunrise: sr,
          sunset: ss,
          latitude: 37.5665,
          longitude: 126.9780,
        );
        final midDusk = resolveSunPosition(
          band: TimeOfDayBand.sunset,
          now: ss.add(const Duration(minutes: 20)),
          sunrise: sr,
          sunset: ss,
          latitude: 37.5665,
          longitude: 126.9780,
        );
        final edgeDusk = resolveSunPosition(
          band: TimeOfDayBand.sunset,
          now: ss.add(const Duration(minutes: 45)),
          sunrise: sr,
          sunset: ss,
          latitude: 37.5665,
          longitude: 126.9780,
        );

        expect(midDusk.alignment.y, greaterThan(atSunset.alignment.y));
        expect(edgeDusk.alignment.y, greaterThan(midDusk.alignment.y));
        expect(edgeDusk.alignment.y, lessThanOrEqualTo(-0.38));
        expect(midDusk.opacityMultiplier, greaterThan(0.0));
        expect(midDusk.opacityMultiplier, lessThan(atSunset.opacityMultiplier));
        expect(edgeDusk.opacityMultiplier, 0.0);
      },
    );

    test(
      'resolveMoonPosition live astronomy maps East rise -> South transit -> West set across full sky span, fades at horizon, and hides below horizon',
      () {
        DateTime kst(int y, int m, int d, int h, int min) =>
            DateTime.utc(y, m, d, h, min).subtract(const Duration(hours: 9)).toLocal();

        // Dec 24, 2026 Full Moon in Seoul: rise (East), midnight transit (South), set (West).
        final riseTime = kst(2026, 12, 24, 18, 10);
        final transitTime = kst(2026, 12, 24, 0, 5);
        final setTime = kst(2026, 12, 24, 6, 50);

        final atRise = resolveMoonPosition(
          moonPhase: resolveMoonPhase(riseTime),
          now: riseTime,
          latitude: 37.5665,
          longitude: 126.9780,
          useLiveAstronomy: true,
        );
        final atTransit = resolveMoonPosition(
          moonPhase: resolveMoonPhase(transitTime),
          now: transitTime,
          latitude: 37.5665,
          longitude: 126.9780,
          useLiveAstronomy: true,
        );
        final atSet = resolveMoonPosition(
          moonPhase: resolveMoonPhase(setTime),
          now: setTime,
          latitude: 37.5665,
          longitude: 126.9780,
          useLiveAstronomy: true,
        );

        // Full East -> South -> West width matches the Sun's open-sky arc.
        expect(atRise.alignment.x, lessThanOrEqualTo(-0.74));
        expect(atTransit.alignment.x.abs(), lessThan(0.08));
        expect(atSet.alignment.x, greaterThanOrEqualTo(0.74));

        // Open-sky Y range stays above card at rise/set and below AppBar at transit.
        expect(atRise.alignment.y, inInclusiveRange(-0.56, -0.44));
        expect(atSet.alignment.y, inInclusiveRange(-0.56, -0.44));
        expect(atTransit.alignment.y, inInclusiveRange(-0.76, -0.70));
        expect(atTransit.alignment.y, lessThan(atRise.alignment.y));
        expect(atTransit.alignment.y, lessThan(atSet.alignment.y));
        expect(atRise.opacityMultiplier, greaterThan(0.8));
        expect(atTransit.opacityMultiplier, 1.0);
        expect(atSet.opacityMultiplier, 1.0);

        // First quarter moon setting across the horizon on Dec 16-17, 2026 (deep night).
        final evening1Q = kst(2026, 12, 16, 19, 30);
        final nearHorizonSet = kst(2026, 12, 16, 23, 55);
        final belowHorizon = kst(2026, 12, 17, 2, 30);

        final posEvening = resolveMoonPosition(
          moonPhase: resolveMoonPhase(evening1Q),
          now: evening1Q,
          latitude: 37.5665,
          longitude: 126.9780,
          useLiveAstronomy: true,
        );
        final lunarNear = SolarTimes.moonPosition(
          time: nearHorizonSet,
          latitude: 37.5665,
          longitude: 126.9780,
        );
        final posNearHorizon = resolveMoonPosition(
          moonPhase: resolveMoonPhase(nearHorizonSet),
          now: nearHorizonSet,
          latitude: 37.5665,
          longitude: 126.9780,
          useLiveAstronomy: true,
        );
        final posBelow = resolveMoonPosition(
          moonPhase: resolveMoonPhase(belowHorizon),
          now: belowHorizon,
          latitude: 37.5665,
          longitude: 126.9780,
          useLiveAstronomy: true,
        );

        // First quarter sits naturally in the SSW sky (not compressed toward center).
        expect(posEvening.alignment.x, greaterThan(0.22));
        expect(posEvening.alignment.y, lessThan(-0.58));
        expect(posEvening.opacityMultiplier, 1.0);

        // Smooth horizon fade inside (-0.03 .. +0.08 rad).
        expect(lunarNear.altitudeRadians, inInclusiveRange(-0.03, 0.08));
        expect(posNearHorizon.opacityMultiplier, greaterThan(0.0));
        expect(posNearHorizon.opacityMultiplier, lessThan(1.0));

        // Below horizon (<= -0.03 rad) hides cleanly instead of teleporting to fallback.
        expect(posBelow.opacityMultiplier, 0.0);
        expect(posBelow.elevationFactor, 0.0);
      },
    );

    test(
      'resolveMoonPosition unwraps Southern Hemisphere northern transit smoothly without jumping across ±pi',
      () {
        // Sydney (-33.8688, 151.2093), near full moon northern transit on 2026-12-24 ~13:30 UTC (~00:30 AEDT).
        final beforeTransit = DateTime.utc(2026, 12, 24, 13, 0);
        final afterTransit = DateTime.utc(2026, 12, 24, 14, 0);

        final posBefore = resolveMoonPosition(
          moonPhase: resolveMoonPhase(beforeTransit),
          now: beforeTransit,
          latitude: -33.8688,
          longitude: 151.2093,
          useLiveAstronomy: true,
        );
        final posAfter = resolveMoonPosition(
          moonPhase: resolveMoonPhase(afterTransit),
          now: afterTransit,
          latitude: -33.8688,
          longitude: 151.2093,
          useLiveAstronomy: true,
        );

        expect(posBefore.opacityMultiplier, greaterThan(0.9));
        expect(posAfter.opacityMultiplier, greaterThan(0.9));
        expect((posAfter.alignment.x - posBefore.alignment.x).abs(), lessThan(0.45));
      },
    );

    test(
      'resolveMoonPosition preview and missing-coordinate fallback preserves phase-accurate quadrants in open sky',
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
        final noCoordFallback = resolveMoonPosition(
          moonPhase: moonPhaseForAge(14.765),
          now: midnight,
          sunrise: sr,
          sunset: ss,
          latitude: null,
          longitude: null,
          useLiveAstronomy: true,
        );

        // Full moon culminates high near South at midnight inside open-sky band.
        expect(fullAtMidnight.alignment.x.abs(), lessThan(0.12));
        expect(fullAtMidnight.alignment.y, inInclusiveRange(-0.76, -0.70));
        expect(noCoordFallback.alignment, fullAtMidnight.alignment);

        // Waxing crescent sits in the western sky (+x) above open horizon with positive tilt.
        expect(waxingCrescent.alignment.x, greaterThan(0.35));
        expect(waxingCrescent.alignment.y, lessThanOrEqualTo(-0.44));
        expect(waxingCrescent.tiltRadians, greaterThan(0.0));

        // Waning crescent sits in the eastern sky (-x) above open horizon with negative tilt.
        expect(waningCrescent.alignment.x, lessThan(-0.35));
        expect(waningCrescent.alignment.y, lessThanOrEqualTo(-0.44));
        expect(waningCrescent.tiltRadians, lessThan(0.0));
      },
    );

    testWidgets(
      'WeatherBackground hides moon widget completely during live night when moon is below horizon',
      (tester) async {
        final belowHorizonTime = DateTime.utc(
          2026,
          12,
          17,
          2,
          30,
        ).subtract(const Duration(hours: 9)).toLocal();
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(disableAnimations: true),
              child: WeatherBackground(
                scene: WeatherScene.clear,
                band: TimeOfDayBand.night,
                now: belowHorizonTime,
                latitude: 37.5665,
                longitude: 126.9780,
              ),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(find.byKey(const ValueKey('celestial_opacity')), findsNothing);
      },
    );

    testWidgets(
      'WeatherPageNew keeps sun and moon cleanly above HourlyForecastCard across sunrise, noon, sunset, and moon transit',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        tester.view.viewPadding = const FakeViewPadding(top: 44);
        tester.view.padding = const FakeViewPadding(top: 44);
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          tester.view.resetViewPadding();
          tester.view.resetPadding();
        });

        final winterSr = DateTime(2026, 12, 18, 7, 42);
        final winterSs = DateTime(2026, 12, 18, 17, 16);
        final moonTransit = DateTime.utc(
          2026,
          12,
          24,
          0,
          5,
        ).subtract(const Duration(hours: 9)).toLocal();
        final moonSolar = SolarTimes.forDate(
          date: moonTransit,
          latitude: 37.5665,
          longitude: 126.9780,
        )!;

        final samples =
            <
              ({
                String label,
                DateTime now,
                DateTime sr,
                DateTime ss,
                Key celestialKey,
              })
            >[
              (
                label: 'sunrise',
                now: winterSr,
                sr: winterSr,
                ss: winterSs,
                celestialKey: const ValueKey('sun_body'),
              ),
              (
                label: 'noon',
                now: DateTime(2026, 12, 18, 12, 30),
                sr: winterSr,
                ss: winterSs,
                celestialKey: const ValueKey('sun_body'),
              ),
              (
                label: 'sunset',
                now: winterSs,
                sr: winterSr,
                ss: winterSs,
                celestialKey: const ValueKey('sun_body'),
              ),
              (
                label: 'moon_transit',
                now: moonTransit,
                sr: moonSolar.sunrise,
                ss: moonSolar.sunset,
                celestialKey: ValueKey(
                  'moon_${resolveMoonPhase(moonTransit).stage.name}',
                ),
              ),
            ];

        final rects = <String, Rect>{};
        for (final sample in samples) {
          final weather = Weather(
            location: '서울특별시 중구 명동',
            latitude: 37.5665,
            longitude: 126.9780,
            temperature: 2,
            condition: 'sunny',
            description: '맑음',
            maxTemperature: 4,
            minTemperature: -5,
            feelsLike: 0,
            humidity: 45,
            windSpeed: 2.0,
            windDirection: 270,
            pressure: 1020,
            visibility: 15.0,
            uvIndex: 3,
            precipitation: 0,
            precipitationType: 'none',
            precipitationTypeCode: 0,
            skyCondition: 'clear',
            skyCode: 1,
            sunrise: sample.sr,
            sunset: sample.ss,
            icon: 'sunny',
            lastUpdated: sample.now,
            dataSource: 'korea_weather_api',
            hourlyForecast: [
              HourlyWeather(
                time: sample.now,
                temperature: 2,
                condition: 'clear',
                precipitationProbability: 0,
              ),
              HourlyWeather(
                time: sample.now.add(const Duration(hours: 1)),
                temperature: 3,
                condition: 'clear',
                precipitationProbability: 0,
              ),
            ],
          );

          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                weatherRepositoryProvider.overrideWithValue(
                  _StubSceneWeatherRepository(weather),
                ),
                weatherRadarFramesProvider.overrideWith((_) async => const []),
              ],
              child: MaterialApp(
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(disableAnimations: true),
                  child: child!,
                ),
                home: WeatherPageNew(
                  routeArgs: const WeatherRouteArgs(
                    latitude: 37.5665,
                    longitude: 126.9780,
                    address: '서울특별시 중구 명동',
                  ),
                  nowOverride: sample.now,
                ),
              ),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 50));

          final hourlyRect = tester.getRect(find.byType(HourlyForecastCard));
          final celestialRect = tester.getRect(find.byKey(sample.celestialKey));
          rects[sample.label] = celestialRect;

          expect(
            celestialRect.bottom,
            lessThan(hourlyRect.top),
            reason: '${sample.label} celestial disc must stay above HourlyForecastCard',
          );
          expect(
            celestialRect.top,
            greaterThanOrEqualTo(96.0),
            reason: '${sample.label} celestial disc must not collide with the top AppBar',
          );
          expect(tester.takeException(), isNull);
        }

        // Verify full East -> high center -> West geometry in actual screen pixels.
        expect(rects['sunrise']!.center.dx, lessThan(rects['noon']!.center.dx - 90));
        expect(rects['sunset']!.center.dx, greaterThan(rects['noon']!.center.dx + 90));
        expect(rects['noon']!.top, lessThan(rects['sunrise']!.top - 60));
        expect(rects['sunrise']!.top, closeTo(rects['sunset']!.top, 2.0));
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
