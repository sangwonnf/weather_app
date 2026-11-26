import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weather_app/core/constants/app_colors.dart';
import 'package:weather_app/core/constants/app_strings.dart';
import 'package:weather_app/features/weather/api/weather_route.dart';
import 'package:weather_app/features/weather/application/providers/weather_providers.dart';
import 'package:weather_app/features/weather/domain/entities/air_quality.dart';
import 'package:weather_app/features/weather/domain/entities/hourly_weather.dart';
import 'package:weather_app/features/weather/domain/entities/observation_provenance.dart';
import 'package:weather_app/features/weather/domain/entities/weather.dart';
import 'package:weather_app/features/weather/domain/entities/weather_forecast.dart';
import 'package:weather_app/features/weather/domain/entities/weather_warning.dart';
import 'package:weather_app/features/weather/domain/repositories/weather_repository.dart';
import 'package:weather_app/features/weather/presentation/background/scene_foreground.dart';
import 'package:weather_app/features/weather/presentation/background/scene_palette.dart';
import 'package:weather_app/features/weather/presentation/background/weather_background.dart';
import 'package:weather_app/features/weather/presentation/background/weather_scene.dart';
import 'package:weather_app/features/weather/presentation/pages/weather_page_new.dart';
import 'package:weather_app/features/weather/presentation/widgets/air_quality_card.dart';
import 'package:weather_app/features/weather/presentation/widgets/glass_card.dart';
import 'package:weather_app/features/weather/presentation/widgets/hourly_forecast_card.dart';
import 'package:weather_app/features/weather/presentation/widgets/weather_condition_label.dart';
import 'package:weather_app/features/weather/presentation/widgets/weather_details_card.dart';
import 'package:weather_app/features/weather/presentation/widgets/weather_icon.dart';
import 'package:weather_app/shared/errors/failures.dart';

Weather _sampleWeather({
  String location = '테스트구 테스트동',
  double latitude = 37.5665,
  double longitude = 126.9780,
  double temperature = 22,
  String condition = 'sunny',
  String skyCondition = 'clear',
  String precipitationType = 'none',
  int? skyCode = 1,
  int? precipitationTypeCode = 0,
  double? precipitation = 0,
  double? windSpeed = 3.2,
  int? windDirection = 315,
  double? visibility = 12.0,
  ObservationProvenance visibilityProvenance = ObservationProvenance.realtimeObserved,
  int? uvIndex = 5,
  ObservationProvenance uvProvenance = ObservationProvenance.heuristicEstimated,
  double? feelsLike = 21.0,
  AirQuality? airQuality,
  List<WeatherWarning> weatherWarnings = const [],
  bool isStale = false,
  DateTime? lastUpdated,
}) {
  final now = DateTime.now();
  return Weather(
    location: location,
    latitude: latitude,
    longitude: longitude,
    temperature: temperature,
    condition: condition,
    description: '',
    maxTemperature: 26,
    minTemperature: 18,
    feelsLike: feelsLike,
    humidity: 55,
    windSpeed: windSpeed,
    windDirection: windDirection,
    pressure: 1014,
    visibility: visibility,
    uvIndex: uvIndex,
    precipitation: precipitation,
    precipitationProbability: 30,
    precipitationType: precipitationType,
    skyCondition: skyCondition,
    sunrise: now.subtract(const Duration(hours: 6)),
    sunset: now.add(const Duration(hours: 6)),
    icon: condition,
    lastUpdated: lastUpdated ?? DateTime(2026, 6, 15, 12, 35),
    dataSource: 'korea_weather_api',
    skyCode: skyCode,
    precipitationTypeCode: precipitationTypeCode,
    visibilityProvenance: visibilityProvenance,
    uvProvenance: uvProvenance,
    airQuality: airQuality,
    weatherWarnings: weatherWarnings,
    isStale: isStale,
  );
}

void main() {
  testWidgets('UI-01: WeatherIcon uses AppColors.rainy and covers new conditions', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Column(
          children: [
            WeatherIcon(condition: 'rain', size: 24),
            WeatherIcon(condition: 'showers', size: 24),
            WeatherIcon(condition: 'drizzle', size: 24),
            WeatherIcon(condition: 'rain_heavy', size: 24),
            WeatherIcon(condition: 'sleet', size: 24),
            WeatherIcon(condition: 'thunderstorm', size: 24),
            WeatherIcon(condition: 'fog', size: 24),
            WeatherIcon(condition: 'snow_flurry', size: 24),
            WeatherIcon(condition: 'unknown', size: 24),
          ],
        ),
      ),
    );

    final icons = tester.widgetList<Icon>(find.byType(Icon)).toList();
    expect(icons[0].color, AppColors.rainy);
    expect(icons[1].color, AppColors.rainy);
    expect(icons[2].icon, CupertinoIcons.cloud_drizzle_fill);
    expect(icons[2].color, AppColors.rainy);
    expect(icons[3].icon, CupertinoIcons.cloud_heavyrain_fill);
    expect(icons[4].icon, CupertinoIcons.cloud_sleet_fill);
    expect(icons[5].icon, Icons.thunderstorm_rounded);
    expect(icons[6].icon, Icons.foggy);
    expect(icons[7].icon, CupertinoIcons.cloud_snow_fill);
    expect(icons[8].icon, CupertinoIcons.minus);

    final heavyShowers = _sampleWeather(
      condition: 'showers',
      skyCondition: 'cloudy',
      precipitationType: 'showers',
      skyCode: 4,
      precipitationTypeCode: 4,
      precipitation: 20.0,
    );
    expect(localizedWeatherConditionFor(heavyShowers), AppStrings.showers);
  });

  testWidgets('UI-02 & CR-08: WeatherDetailsCard uses dark glass tokens at night', (
    tester,
  ) async {
    final fg = SceneForeground.of(WeatherScene.clear, TimeOfDayBand.night);
    await tester.pumpWidget(
      MaterialApp(
        home: SingleChildScrollView(
          child: WeatherDetailsCard(weather: _sampleWeather(), fg: fg),
        ),
      ),
    );

    final containers = tester.widgetList<Container>(find.byType(Container));
    final hasDarkTile = containers.any((c) {
      final dec = c.decoration;
      return dec is BoxDecoration && dec.color == Colors.white.withValues(alpha: 0.08);
    });
    expect(hasDarkTile, isTrue);

    final label = tester.widget<Text>(find.text(AppStrings.humidity));
    expect(label.style?.color, fg.textSecondary);
  });

  testWidgets('UI-05: HourlyForecastCard dynamic intervals and ±30m 지금 gating', (
    tester,
  ) async {
    final now = DateTime(2026, 6, 15, 12, 10);

    // 1) Mixed 1~3h interval + slot within ±30m gets '지금'
    await tester.pumpWidget(
      MaterialApp(
        home: HourlyForecastCard(
          now: now,
          fg: SceneForeground.of(WeatherScene.clear, TimeOfDayBand.day),
          forecast: [
            HourlyWeather(
              time: DateTime(2026, 6, 15, 12, 0),
              temperature: 22,
              condition: 'sunny',
              precipitationProbability: 10,
            ),
            HourlyWeather(
              time: DateTime(2026, 6, 15, 13, 0),
              temperature: 23,
              condition: 'sunny',
              precipitationProbability: 10,
            ),
            HourlyWeather(
              time: DateTime(2026, 6, 15, 16, 0),
              temperature: 24,
              condition: 'cloudy',
              precipitationProbability: 20,
            ),
          ],
        ),
      ),
    );
    expect(find.text(AppStrings.oneToThreeHourInterval), findsOneWidget);
    expect(find.text(AppStrings.currentTime), findsOneWidget);

    // 2) Pure 3h interval with first slot >30m away -> NO '지금'
    await tester.pumpWidget(
      MaterialApp(
        home: HourlyForecastCard(
          now: now,
          fg: SceneForeground.of(WeatherScene.clear, TimeOfDayBand.day),
          forecast: [
            HourlyWeather(
              time: DateTime(2026, 6, 15, 15, 0),
              temperature: 22,
              condition: 'sunny',
              precipitationProbability: 10,
            ),
            HourlyWeather(
              time: DateTime(2026, 6, 15, 18, 0),
              temperature: 20,
              condition: 'cloudy',
              precipitationProbability: 30,
            ),
          ],
        ),
      ),
    );
    expect(find.text(AppStrings.threeHourInterval), findsOneWidget);
    expect(find.text(AppStrings.currentTime), findsNothing);
    expect(find.text('15시'), findsOneWidget);

    // 3) Day rollover shows 내일 / 모레 boundary dividers while preserving 23시 & 00시 labels
    await tester.pumpWidget(
      MaterialApp(
        home: HourlyForecastCard(
          now: DateTime(2026, 6, 15, 22, 0),
          fg: SceneForeground.of(WeatherScene.clear, TimeOfDayBand.night),
          forecast: [
            HourlyWeather(
              time: DateTime(2026, 6, 15, 23, 0),
              temperature: 18,
              condition: 'sunny',
              precipitationProbability: 0,
            ),
            HourlyWeather(
              time: DateTime(2026, 6, 16, 0, 0),
              temperature: 17,
              condition: 'sunny',
              precipitationProbability: 0,
            ),
            HourlyWeather(
              time: DateTime(2026, 6, 17, 0, 0),
              temperature: 16,
              condition: 'sunny',
              precipitationProbability: 10,
            ),
          ],
        ),
      ),
    );
    expect(find.text('23시'), findsOneWidget);
    expect(find.text('00시'), findsNWidgets(2));
    expect(find.text(AppStrings.tomorrow), findsOneWidget);
    expect(find.text(AppStrings.dayAfterTomorrow), findsOneWidget);
  });

  testWidgets(
    'UI-06: WeatherDetailsCard renders 16-dir wind, 강풍, precip amount, feelsLike gauge without 추정 badge',
    (tester) async {
      final weather = _sampleWeather(
        precipitation: 12.5,
        precipitationType: 'rain',
        precipitationTypeCode: 1,
        windSpeed: 10.4,
        windDirection: 315, // 북서
        visibility: 4.5,
        visibilityProvenance: ObservationProvenance.heuristicEstimated,
        uvIndex: 6,
        uvProvenance: ObservationProvenance.heuristicEstimated,
        feelsLike: 12.5,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: SingleChildScrollView(
            child: Column(
              children: [
                WeatherSummaryCard(
                  weather: weather,
                  fg: SceneForeground.of(WeatherScene.rain, TimeOfDayBand.day),
                ),
                WeatherDetailsCard(
                  weather: weather,
                  fg: SceneForeground.of(WeatherScene.rain, TimeOfDayBand.day),
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text('북서 10.4 m/s'), findsOneWidget);
      expect(find.text(AppStrings.strongWindBadge), findsOneWidget);
      expect(find.text('추정'), findsNothing);
      expect(find.text('강수량 12.5 mm'), findsOneWidget);
      expect(find.text('12.5 mm'), findsOneWidget);

      expect(WeatherDetailsCard.normalizeFeelsLikeProgress(-20), 0.0);
      expect(WeatherDetailsCard.normalizeFeelsLikeProgress(45), 1.0);
      expect(WeatherDetailsCard.normalizeFeelsLikeProgress(12.5), 0.5);
    },
  );

  testWidgets('AirQualityBadge & AirQualityCard render 4 grades and unavailable state', (
    tester,
  ) async {
    final fg = SceneForeground.of(WeatherScene.clear, TimeOfDayBand.day);
    final aqBad = AirQuality.fromMeasurements(
      pm10: 95,
      pm25: 28,
      stationName: '종로구',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: SingleChildScrollView(
          child: Column(
            children: [
              AirQualityBadge(airQuality: aqBad, fg: fg),
              AirQualityCard(airQuality: aqBad, fg: fg),
              AirQualityBadge(airQuality: const AirQuality.unavailable(), fg: fg),
            ],
          ),
        ),
      ),
    );

    expect(find.text('대기질 나쁨'), findsOneWidget);
    expect(find.text('대기질 -'), findsOneWidget);
    expect(find.text('종로구 측정소'), findsOneWidget);
    expect(find.text('95 µg/m³'), findsOneWidget);
    expect(find.text('28 µg/m³'), findsOneWidget);
    expect(find.text('보통'), findsOneWidget);

    final badge = tester.element(find.text('대기질 나쁨'));
    final container = badge.findAncestorWidgetOfExactType<Container>()!;
    final decoration = container.decoration! as BoxDecoration;
    expect(decoration.color, fg.glassTint);
    expect(decoration.border, Border.all(color: fg.glassBorder));
  });

  testWidgets(
    'every air quality grade has distinct readable colors on day and night glass',
    (
      tester,
    ) async {
      const samples = [
        (AppStrings.airQualityGood, 18, 8),
        (AppStrings.airQualityModerate, 52, 24),
        (AppStrings.airQualityBad, 110, 55),
        (AppStrings.airQualityVeryBad, 160, 80),
        (AppStrings.airQualityUnavailable, null, null),
      ];

      for (final band in [TimeOfDayBand.day, TimeOfDayBand.night]) {
        const scene = WeatherScene.overcast;
        final fg = SceneForeground.of(scene, band);
        final sky = paletteFor(scene, band).skyGradient;
        final accents = <Color>{};
        for (final (label, pm10, pm25) in samples) {
          final airQuality = AirQuality.fromMeasurements(pm10: pm10, pm25: pm25);
          await tester.pumpWidget(
            MaterialApp(
              home: AirQualityCard(airQuality: airQuality, fg: fg),
            ),
          );

          final glass = tester.widget<GlassCard>(find.byType(GlassCard));
          expect(glass.tint, fg.glassTint);
          expect(glass.borderColor, fg.glassBorder);
          final surface = Color.alphaBlend(
            glass.tint,
            fg.isDark ? sky.last : sky.first,
          );
          final labels = find.text(label);
          expect(labels, findsNWidgets(4));
          final accent = tester.widget<Text>(labels.first).style!.color!;
          expect(accents.add(accent), isTrue, reason: '$label in $band');

          // Check the badge label and the two measurement labels.
          for (final gradeLabel in [labels.first, labels.at(2), labels.at(3)]) {
            final text = tester.widget<Text>(gradeLabel);
            final container = tester
                .element(gradeLabel)
                .findAncestorWidgetOfExactType<Container>()!;
            final fill = (container.decoration! as BoxDecoration).color!;
            final foreground = text.style!.color!.computeLuminance();
            final background = Color.alphaBlend(fill, surface).computeLuminance();
            final contrast = foreground > background
                ? (foreground + 0.05) / (background + 0.05)
                : (background + 0.05) / (foreground + 0.05);
            expect(contrast, greaterThanOrEqualTo(4.5), reason: '$label in $band');
          }
        }
      }
    },
  );

  testWidgets(
    'WeatherPageNew: UI-04 no Seoul hardcoding, CR-09 bright hero text, stale banner, warning pill',
    (tester) async {
      final weather = _sampleWeather(
        location: '수원시 영통구',
        latitude: 37.55,
        longitude: 127.0,
        airQuality: AirQuality.fromMeasurements(pm10: 20, pm25: 10),
        weatherWarnings: const [
          WeatherWarning(title: '강풍주의보', kind: WeatherWarningKind.strongWind),
        ],
        isStale: true,
        lastUpdated: DateTime(2026, 6, 15, 9, 45),
      );
      final repo = _SwitchableWeatherRepository(initialWeather: weather);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [weatherRepositoryProvider.overrideWithValue(repo)],
          child: const MaterialApp(
            home: WeatherPageNew(
              routeArgs: WeatherRouteArgs(
                latitude: 37.55,
                longitude: 127.0,
                address: '수원시 영통구',
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('수원시 영통구'), findsOneWidget);
      expect(find.text(AppStrings.seoulKorea), findsNothing);
      expect(find.text('강풍주의보'), findsOneWidget);
      expect(find.text('마지막 업데이트 09:45 · 지연/오프라인'), findsOneWidget);
      expect(find.text('대기질 좋음'), findsOneWidget);

      // CR-09: daytime clear hero uses dark charcoal text without shadows
      final tempText = tester.widget<Text>(find.text('22°'));
      expect(tempText.style?.color, const Color(0xFF191F28));
      expect(tempText.style?.shadows, isEmpty);
    },
  );

  testWidgets(
    'WeatherPageNew isolates previous location immediately on switch (zero leak)',
    (tester) async {
      final weatherA = _sampleWeather(
        location: '제주시 연동',
        latitude: 33.489,
        longitude: 126.498,
        temperature: 29,
      );
      final weatherB = _sampleWeather(
        location: '춘천시 중앙로',
        latitude: 37.881,
        longitude: 127.730,
        temperature: 14,
      );
      final pendingB = Completer<Either<Failure, Weather>>();
      final repo = _SwitchableWeatherRepository(
        initialWeather: weatherA,
        nextLocationFuture: pendingB.future,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [weatherRepositoryProvider.overrideWithValue(repo)],
          child: const MaterialApp(
            home: WeatherPageNew(
              routeArgs: WeatherRouteArgs(
                latitude: 33.489,
                longitude: 126.498,
                address: '제주시 연동',
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('제주시 연동'), findsOneWidget);
      expect(find.text('29°'), findsOneWidget);

      // Switch to location B while B's response is still in flight
      await tester.pumpWidget(
        ProviderScope(
          overrides: [weatherRepositoryProvider.overrideWithValue(repo)],
          child: const MaterialApp(
            home: WeatherPageNew(
              routeArgs: WeatherRouteArgs(
                latitude: 37.881,
                longitude: 127.730,
                address: '춘천시 중앙로',
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      // Location A MUST NOT leak while B is loading
      expect(find.text('제주시 연동'), findsNothing);
      expect(find.text('29°'), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      // Complete B -> B renders immediately without debounce
      pendingB.complete(Right(weatherB));
      await tester.pump();

      expect(find.text('춘천시 중앙로'), findsOneWidget);
      expect(find.text('14°'), findsOneWidget);
    },
  );

  testWidgets(
    'WeatherPageNew applies 300ms debounce on same-location fallback transition',
    (tester) async {
      final liveWeather = _sampleWeather(
        location: '대전시 서구',
        latitude: 36.350,
        longitude: 127.384,
        condition: 'sunny',
        skyCondition: 'clear',
        skyCode: 1,
        precipitationTypeCode: 0,
      );
      final fallbackWeather = _sampleWeather(
        location: '대전시 서구',
        latitude: 36.350,
        longitude: 127.384,
        condition: 'unknown',
        skyCondition: 'unknown',
        precipitationType: 'unknown',
        skyCode: null,
        precipitationTypeCode: null,
        isStale: true,
      );
      final repo = _SwitchableWeatherRepository(initialWeather: liveWeather);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [weatherRepositoryProvider.overrideWithValue(repo)],
          child: const MaterialApp(
            home: WeatherPageNew(
              routeArgs: WeatherRouteArgs(
                latitude: 36.350,
                longitude: 127.384,
                address: '대전시 서구',
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      var stack = tester.widget<WeatherSceneStack>(find.byType(WeatherSceneStack));
      expect(stack.scene, WeatherScene.clear);

      // Trigger same-location refresh returning fallback stale weather
      repo.currentWeatherResult = Right(fallbackWeather);
      final element = tester.element(find.byType(WeatherPageNew));
      final container = ProviderScope.containerOf(element);
      await container.read(currentWeatherProvider.notifier).refreshWeather();
      await tester.pump();

      // Before 300ms debounce elapses -> remains clear
      stack = tester.widget<WeatherSceneStack>(find.byType(WeatherSceneStack));
      expect(stack.scene, WeatherScene.clear);

      // After 300ms -> switches to unknownFallback
      await tester.pump(const Duration(milliseconds: 300));
      stack = tester.widget<WeatherSceneStack>(find.byType(WeatherSceneStack));
      expect(stack.scene, WeatherScene.unknownFallback);
    },
  );

  testWidgets(
    'WeatherBackground renders 5-stage moon phase, gates celestialOpacity, and respects disableAnimations & large text / landscape',
    (tester) async {
      // Full moon date: 2000-01-21 ~14.77 days after known new moon
      final fullMoonTime = DateTime.utc(2000, 1, 21, 12, 0);
      await tester.pumpWidget(
        MaterialApp(
          home: Stack(
            children: [
              WeatherSceneStack(
                scene: WeatherScene.clear,
                band: TimeOfDayBand.night,
                now: fullMoonTime,
              ),
            ],
          ),
        ),
      );
      expect(find.byKey(const ValueKey('moon_fullMoon')), findsOneWidget);

      // Overcast suppresses celestial body completely
      await tester.pumpWidget(
        MaterialApp(
          home: Stack(
            children: [
              WeatherSceneStack(
                scene: WeatherScene.overcast,
                band: TimeOfDayBand.night,
                now: fullMoonTime,
              ),
            ],
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 550));
      expect(find.byKey(const ValueKey('celestial_opacity')), findsNothing);

      // GlassCard skips BackdropFilter when disableAnimations is true
      await tester.pumpWidget(
        const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: MaterialApp(
            home: GlassCard(
              tint: Color(0x61191F28),
              borderColor: Colors.white24,
              child: Text('reduce motion'),
            ),
          ),
        ),
      );
      expect(find.byType(BackdropFilter), findsNothing);
    },
  );

  testWidgets(
    'WeatherPageNew has zero overflow at textScaler 1.5 and compact landscape 800x360',
    (tester) async {
      final weather = _sampleWeather(
        location: '부산광역시 해운대구 우동',
        precipitation: 8.2,
        precipitationType: 'rain',
        precipitationTypeCode: 1,
        windSpeed: 11.2,
        windDirection: 90,
        airQuality: AirQuality.fromMeasurements(
          pm10: 65,
          pm25: 32,
          stationName: '해운대',
        ),
      );
      final repo = _SwitchableWeatherRepository(initialWeather: weather);

      // 1) Portrait + textScaler 1.5
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
          child: ProviderScope(
            overrides: [weatherRepositoryProvider.overrideWithValue(repo)],
            child: const MaterialApp(
              home: WeatherPageNew(
                routeArgs: WeatherRouteArgs(
                  latitude: 37.5665,
                  longitude: 126.9780,
                  address: '부산광역시 해운대구 우동',
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);

      // 2) Compact landscape 800x360
      tester.view.physicalSize = const Size(800, 360);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [weatherRepositoryProvider.overrideWithValue(repo)],
          child: const MaterialApp(
            home: WeatherPageNew(
              routeArgs: WeatherRouteArgs(
                latitude: 37.5665,
                longitude: 126.9780,
                address: '부산광역시 해운대구 우동',
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    },
  );
}

class _SwitchableWeatherRepository implements WeatherRepository {
  Either<Failure, Weather> currentWeatherResult;
  final Future<Either<Failure, Weather>>? nextLocationFuture;
  int _calls = 0;

  _SwitchableWeatherRepository({
    required Weather initialWeather,
    this.nextLocationFuture,
  }) : currentWeatherResult = Right(initialWeather);

  @override
  Future<Either<Failure, Weather>> getCurrentLocationWeather({
    bool forceRefresh = false,
  }) async => currentWeatherResult;

  @override
  Future<Either<Failure, Weather>> getCurrentWeather(
    String location, {
    bool forceRefresh = false,
  }) async => currentWeatherResult;

  @override
  Future<Either<Failure, Weather>> getCurrentWeatherByCoordinates(
    double lat,
    double lon, {
    String? address,
    bool forceRefresh = false,
  }) async {
    _calls++;
    if (_calls > 1 && nextLocationFuture != null) {
      return nextLocationFuture!;
    }
    return currentWeatherResult;
  }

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
