import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weather_app/core/constants/app_strings.dart';
import 'package:weather_app/features/weather/api/weather_route.dart';
import 'package:weather_app/features/weather/application/providers/weather_providers.dart';
import 'package:weather_app/features/weather/domain/entities/air_quality.dart';
import 'package:weather_app/features/weather/domain/entities/observation_provenance.dart';
import 'package:weather_app/features/weather/domain/entities/weather.dart';
import 'package:weather_app/features/weather/domain/entities/weather_forecast.dart';
import 'package:weather_app/features/weather/domain/repositories/weather_repository.dart';
import 'package:weather_app/features/weather/presentation/background/weather_background.dart';
import 'package:weather_app/features/weather/presentation/background/weather_effect_overlay.dart';
import 'package:weather_app/features/weather/presentation/background/weather_scene.dart';
import 'package:weather_app/features/weather/presentation/pages/weather_page_new.dart';
import 'package:weather_app/features/weather/presentation/widgets/weather_condition_label.dart';
import 'package:weather_app/features/weather/presentation/widgets/weather_scene_preview_sheet.dart';
import 'package:weather_app/shared/errors/failures.dart';

class _FakePreviewWeatherRepository implements WeatherRepository {
  final Weather weather;

  const _FakePreviewWeatherRepository(this.weather);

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

Weather _baseLiveWeather() {
  final now = DateTime.now();
  return Weather(
    location: '서울특별시 중구 명동',
    latitude: 37.5665,
    longitude: 126.9780,
    temperature: 15.4,
    condition: 'cloudy',
    description: '흐림',
    maxTemperature: 16.0,
    minTemperature: 11.0,
    feelsLike: 15.0,
    humidity: 60,
    windSpeed: 1.5,
    windDirection: 180,
    pressure: 1015,
    visibility: 10.0,
    uvIndex: 3,
    precipitation: 0,
    precipitationProbability: 20,
    precipitationType: 'none',
    precipitationTypeCode: 0,
    skyCondition: 'cloudy',
    skyCode: 4,
    sunrise: now.subtract(const Duration(hours: 5)),
    sunset: now.add(const Duration(hours: 5)),
    icon: 'cloudy',
    lastUpdated: now,
    dataSource: 'korea_weather_api',
    visibilityProvenance: ObservationProvenance.realtimeObserved,
    uvProvenance: ObservationProvenance.heuristicEstimated,
    airQuality: AirQuality.fromMeasurements(
      pm10: 22,
      pm25: 9,
      stationName: '중구',
      measuredAt: now,
    ),
  );
}

void main() {
  group('Per-weather-state unit tests (13 scenes x 3 bands x 4 air quality grades)', () {
    test(
      'all 13 WeatherScene presets resolve to exact scene, label, and precipitation kind',
      () {
        final base = _baseLiveWeather();

        final expectedPrecipitation = <WeatherScene, PrecipitationKind>{
          WeatherScene.clear: PrecipitationKind.none,
          WeatherScene.partlyCloudy: PrecipitationKind.none,
          WeatherScene.overcast: PrecipitationKind.none,
          WeatherScene.fog: PrecipitationKind.none,
          WeatherScene.drizzle: PrecipitationKind.drizzle,
          WeatherScene.rain: PrecipitationKind.rain,
          WeatherScene.rainHeavy: PrecipitationKind.rainHeavy,
          WeatherScene.sleet: PrecipitationKind.sleet,
          WeatherScene.snowLight: PrecipitationKind.snowLight,
          WeatherScene.snow: PrecipitationKind.snow,
          WeatherScene.snowHeavy: PrecipitationKind.snowHeavy,
          WeatherScene.thunderstorm: PrecipitationKind.rainHeavy,
          WeatherScene.unknownFallback: PrecipitationKind.none,
        };

        expect(WeatherPreviewConfig.allScenes.length, 13);

        for (final scene in WeatherPreviewConfig.allScenes) {
          final config = WeatherPreviewConfig(sceneOverride: scene);
          final previewWeather = config.applyTo(base);

          expect(
            resolveScene(previewWeather),
            scene,
            reason: 'resolveScene should match $scene',
          );
          expect(
            localizedWeatherConditionFor(previewWeather),
            WeatherPreviewConfig.labelForScene(scene),
            reason: 'localizedWeatherConditionFor should match $scene label',
          );
          expect(
            resolvePrecipitationKind(previewWeather, scene),
            expectedPrecipitation[scene],
            reason: 'resolvePrecipitationKind should match $scene',
          );
        }
      },
    );

    test(
      'all 3 TimeOfDayBand overrides resolve deterministically across all 13 scenes',
      () {
        final base = _baseLiveWeather();
        final fixedNow = DateTime(2026, 11, 17, 14, 0);

        for (final scene in WeatherPreviewConfig.allScenes) {
          for (final band in TimeOfDayBand.values) {
            final config = WeatherPreviewConfig(
              sceneOverride: scene,
              bandOverride: band,
            );
            final previewWeather = config.applyTo(base, nowOverride: fixedNow);
            expect(
              resolveTimeOfDay(previewWeather, now: fixedNow),
              band,
              reason: 'Scene $scene with band $band must resolve to $band',
            );
          }
        }
      },
    );

    test(
      'all 4 AirQualityGrade overrides apply and enforce CR-02 dust haze suppression during precipitation',
      () {
        final base = _baseLiveWeather();

        for (final grade in WeatherPreviewConfig.selectableAirQualityGrades) {
          for (final scene in WeatherPreviewConfig.allScenes) {
            final config = WeatherPreviewConfig(
              sceneOverride: scene,
              airQualityOverride: grade,
            );
            final previewWeather = config.applyTo(base);
            expect(previewWeather.airQuality?.overallGrade, grade);

            final precipKind = resolvePrecipitationKind(previewWeather, scene);
            final atmosphere = resolveAtmosphereSpec(
              scene: scene,
              band: TimeOfDayBand.day,
              airQualityGrade: grade,
              precipitationKind: precipKind,
              visibilityProvenance: previewWeather.visibilityProvenance,
              visibilityKm: previewWeather.visibility,
            );

            final isDustGrade =
                grade == AirQualityGrade.bad || grade == AirQualityGrade.veryBad;
            final isNonPrecip =
                !scene.isPrecipitating && precipKind == PrecipitationKind.none;
            expect(
              atmosphere.dustAlpha > 0,
              isDustGrade && isNonPrecip,
              reason: 'Scene $scene + grade $grade dust haze check failed',
            );
          }
        }
      },
    );
  });

  group('UI temporary weather selector widget tests', () {
    testWidgets(
      'allows selecting all 13 weather states, 3 time bands, and 4 dust grades in UI and resetting to live',
      (tester) async {
        tester.view.physicalSize = const Size(430, 932);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final liveWeather = _baseLiveWeather();
        final repo = _FakePreviewWeatherRepository(liveWeather);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [weatherRepositoryProvider.overrideWithValue(repo)],
            child: MaterialApp(
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(disableAnimations: true),
                child: child!,
              ),
              home: const WeatherPageNew(
                routeArgs: WeatherRouteArgs(
                  latitude: 37.5665,
                  longitude: 126.9780,
                  address: '서울특별시 중구 명동',
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        // Initially shows live overcast scene
        var stack = tester.widget<WeatherSceneStack>(
          find.byType(WeatherSceneStack),
        );
        expect(stack.scene, WeatherScene.overcast);
        expect(find.byKey(const ValueKey('weather_preview_active_banner')), findsNothing);

        // Open preview bottom sheet via top bar button
        final previewBtn = find.byKey(const ValueKey('weather_scene_preview_button'));
        expect(previewBtn, findsOneWidget);
        await tester.tap(previewBtn);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        // Cycle through all 13 weather scenes in the UI sheet
        for (final scene in WeatherPreviewConfig.allScenes) {
          final chip = find.byKey(ValueKey('preview_scene_${scene.name}'));
          await tester.ensureVisible(chip);
          await tester.pump();
          await tester.tap(chip);
          await tester.pump();

          stack = tester.widget<WeatherSceneStack>(find.byType(WeatherSceneStack));
          expect(
            stack.scene,
            scene,
            reason: 'UI scene stack should switch to $scene when tapped',
          );
          expect(
            find.text(WeatherPreviewConfig.labelForScene(scene)),
            findsWidgets,
          );
        }

        // Cycle through all 3 time-of-day bands in the UI sheet
        for (final band in TimeOfDayBand.values) {
          final bandChip = find.byKey(ValueKey('preview_band_${band.name}'));
          await tester.ensureVisible(bandChip);
          await tester.pump();
          await tester.tap(bandChip);
          await tester.pump();

          stack = tester.widget<WeatherSceneStack>(find.byType(WeatherSceneStack));
          expect(stack.band, band);
        }

        // Cycle through all 4 air quality grades in the UI sheet
        for (final grade in WeatherPreviewConfig.selectableAirQualityGrades) {
          final aqChip = find.byKey(ValueKey('preview_aq_${grade.name}'));
          await tester.ensureVisible(aqChip);
          await tester.pump();
          await tester.tap(aqChip);
          await tester.pump();

          stack = tester.widget<WeatherSceneStack>(find.byType(WeatherSceneStack));
          expect(stack.airQualityGrade, grade);
        }

        // Close bottom sheet and verify active preview banner resets to live weather
        Navigator.of(tester.element(find.byType(WeatherScenePreviewSheet))).pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        final activeBanner = find.byKey(
          const ValueKey('weather_preview_active_banner'),
        );
        expect(activeBanner, findsOneWidget);
        expect(find.text(AppStrings.weatherPreviewActiveBanner), findsOneWidget);

        await tester.tap(activeBanner);
        await tester.pump();

        expect(find.byKey(const ValueKey('weather_preview_active_banner')), findsNothing);
        stack = tester.widget<WeatherSceneStack>(find.byType(WeatherSceneStack));
        expect(stack.scene, WeatherScene.overcast);
        expect(stack.airQualityGrade, AirQualityGrade.good);
      },
    );
  });
}
