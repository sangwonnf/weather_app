import 'dart:ui';

import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weather_app/core/constants/app_colors.dart';
import 'package:weather_app/features/weather/api/weather_route.dart';
import 'package:weather_app/features/weather/application/providers/weather_providers.dart';
import 'package:weather_app/features/weather/domain/entities/air_quality.dart';
import 'package:weather_app/features/weather/domain/entities/hourly_weather.dart';
import 'package:weather_app/features/weather/domain/entities/weather.dart';
import 'package:weather_app/features/weather/domain/entities/weather_forecast.dart';
import 'package:weather_app/features/weather/domain/repositories/weather_repository.dart';
import 'package:weather_app/features/weather/presentation/pages/weather_page_new.dart';
import 'package:weather_app/features/weather/presentation/widgets/glass_card.dart';
import 'package:weather_app/shared/errors/failures.dart';

class _CountingFakeWeatherRepository implements WeatherRepository {
  final Weather weather;
  final List<WeatherForecast> forecast;
  int forceRefreshCount = 0;

  _CountingFakeWeatherRepository({
    required this.weather,
    required this.forecast,
  });

  @override
  Future<Either<Failure, Weather>> getCurrentWeather(
    String location, {
    bool forceRefresh = false,
  }) async {
    if (forceRefresh) forceRefreshCount++;
    return Right(weather);
  }

  @override
  Future<Either<Failure, Weather>> getCurrentLocationWeather({
    bool forceRefresh = false,
  }) async {
    if (forceRefresh) forceRefreshCount++;
    return Right(weather);
  }

  @override
  Future<Either<Failure, Weather>> getCurrentWeatherByCoordinates(
    double lat,
    double lon, {
    String? address,
    bool forceRefresh = false,
  }) async {
    if (forceRefresh) forceRefreshCount++;
    return Right(weather);
  }

  @override
  Future<Either<Failure, List<WeatherForecast>>> getWeatherForecast(
    String location, {
    bool forceRefresh = false,
  }) async => Right(forecast);

  @override
  Future<Either<Failure, List<WeatherForecast>>> getWeatherForecastByCoordinates(
    double lat,
    double lon, {
    bool forceRefresh = false,
  }) async => Right(forecast);
}

Weather _sampleWeather() {
  final now = DateTime.now();
  return Weather(
    location: '서울특별시 영등포구 당산1동',
    latitude: 37.526,
    longitude: 126.901,
    temperature: 8,
    condition: 'drizzle',
    description: '이슬비',
    maxTemperature: 12,
    minTemperature: 5,
    feelsLike: 6,
    humidity: 78,
    windSpeed: 3.1,
    windDirection: 270,
    pressure: 1011,
    visibility: 8.5,
    uvIndex: 2,
    precipitation: 1.2,
    precipitationProbability: 70,
    precipitationType: 'rain',
    precipitationTypeCode: 1,
    skyCondition: 'cloudy',
    skyCode: 4,
    sunrise: now.subtract(const Duration(hours: 5)),
    sunset: now.add(const Duration(hours: 6)),
    icon: 'drizzle',
    lastUpdated: now,
    dataSource: 'korea_weather_api',
    airQuality: AirQuality.fromMeasurements(
      pm10: 28,
      pm25: 14,
      stationName: '영등포구',
    ),
    hourlyForecast: [
      HourlyWeather(
        time: DateTime(2026, 7, 15, 13, 0),
        temperature: 8,
        condition: 'drizzle',
        precipitationProbability: 70,
      ),
      HourlyWeather(
        time: DateTime(2026, 7, 15, 14, 0),
        temperature: 9,
        condition: 'rain',
        precipitationProbability: 80,
      ),
    ],
  );
}

List<WeatherForecast> _sampleForecast(Weather weather) {
  return [
    WeatherForecast(
      date: DateTime(2026, 7, 15),
      minTemperature: 5,
      maxTemperature: 12,
      condition: 'rain',
      description: '비',
      icon: 'rain',
      humidity: 75,
      windSpeed: 3.1,
      hourlyForecast: weather.hourlyForecast,
    ),
    WeatherForecast(
      date: DateTime(2026, 7, 16),
      minTemperature: 7,
      maxTemperature: 16,
      condition: 'cloudy',
      description: '구름 많음',
      icon: 'cloudy',
      humidity: 60,
      windSpeed: 2.4,
      hourlyForecast: weather.hourlyForecast,
    ),
  ];
}

Widget _buildAndroidM3WeatherPage(WeatherRepository repo) {
  return ProviderScope(
    overrides: [weatherRepositoryProvider.overrideWithValue(repo)],
    child: MaterialApp(
      theme: ThemeData(
        useMaterial3: true,
        platform: TargetPlatform.android,
      ),
      home: const WeatherPageNew(
        routeArgs: WeatherRouteArgs(
          latitude: 37.526,
          longitude: 126.901,
          address: '서울특별시 영등포구 당산1동',
        ),
      ),
    ),
  );
}

void main() {
  testWidgets(
    'Android M3 portrait WeatherPageNew disables StretchingOverscrollIndicator while keeping RefreshIndicator outside ScrollConfiguration',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final weather = _sampleWeather();
      final repo = _CountingFakeWeatherRepository(
        weather: weather,
        forecast: _sampleForecast(weather),
      );

      await tester.pumpWidget(_buildAndroidM3WeatherPage(repo));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byType(CustomScrollView), findsOneWidget);
      expect(find.byType(StretchingOverscrollIndicator), findsNothing);
      expect(find.byType(GlowingOverscrollIndicator), findsNothing);

      // RefreshIndicator stays outside ScrollConfiguration wrapping CustomScrollView.
      final scrollConfigUnderRefresh = find.descendant(
        of: find.byType(RefreshIndicator),
        matching: find.byType(ScrollConfiguration),
      );
      expect(scrollConfigUnderRefresh, findsOneWidget);
      expect(
        find.descendant(
          of: scrollConfigUnderRefresh,
          matching: find.byType(CustomScrollView),
        ),
        findsOneWidget,
      );

      // RefreshIndicator pull-to-refresh triggers forceRefresh on portrait viewport.
      await tester.drag(find.byType(CustomScrollView), const Offset(0, 350));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(repo.forceRefreshCount, greaterThanOrEqualTo(1));

      // Overscroll drag at the bottom still never mounts StretchingOverscrollIndicator.
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -1600));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(StretchingOverscrollIndicator), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Android M3 compact landscape WeatherPageNew disables StretchingOverscrollIndicator on both scroll views and groups GlassCard blur',
    (tester) async {
      tester.view.physicalSize = const Size(800, 360);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final weather = _sampleWeather();
      final repo = _CountingFakeWeatherRepository(
        weather: weather,
        forecast: _sampleForecast(weather),
      );

      await tester.pumpWidget(_buildAndroidM3WeatherPage(repo));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byType(SingleChildScrollView), findsOneWidget);
      expect(find.byType(CustomScrollView), findsOneWidget);
      expect(find.byType(StretchingOverscrollIndicator), findsNothing);
      expect(find.byType(GlowingOverscrollIndicator), findsNothing);

      final groupFinder = find.byType(BackdropGroup);
      expect(groupFinder, findsOneWidget);
      final groupKey = tester.widget<BackdropGroup>(groupFinder).backdropKey;

      final filterFinder = find.descendant(
        of: find.byType(GlassCard),
        matching: find.byType(BackdropFilter),
      );
      expect(filterFinder, findsWidgets);
      for (final element in filterFinder.evaluate()) {
        final renderFilter = element.renderObject! as RenderBackdropFilter;
        expect(renderFilter.backdropKey, same(groupKey));
      }
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'WeatherPageNew mounts BackdropGroup and shares a single stable BackdropKey across all GlassCards',
    (tester) async {
      tester.view.physicalSize = const Size(390, 1800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final weather = _sampleWeather();
      final repo = _CountingFakeWeatherRepository(
        weather: weather,
        forecast: _sampleForecast(weather),
      );

      await tester.pumpWidget(_buildAndroidM3WeatherPage(repo));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      final groupFinder = find.byType(BackdropGroup);
      expect(groupFinder, findsOneWidget);
      final groupKey = tester.widget<BackdropGroup>(groupFinder).backdropKey;

      final filterFinder = find.descendant(
        of: find.byType(GlassCard),
        matching: find.byType(BackdropFilter),
      );
      final elements = filterFinder.evaluate().toList();
      expect(elements.length, greaterThanOrEqualTo(3));

      final expectedFilter = ImageFilter.blur(
        sigmaX: 16,
        sigmaY: 16,
        tileMode: TileMode.clamp,
      );
      for (final element in elements) {
        final widget = element.widget as BackdropFilter;
        expect(widget.filter, expectedFilter);
        final renderFilter = element.renderObject! as RenderBackdropFilter;
        expect(renderFilter.backdropKey, same(groupKey));
      }

      // Trigger a rebuild via RefreshIndicator pull-to-refresh (>25% of 1800px viewport)
      // and ensure BackdropKey stays stable.
      await tester.drag(find.byType(CustomScrollView), const Offset(0, 700));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));

      expect(repo.forceRefreshCount, greaterThanOrEqualTo(1));
      final groupKeyAfter = tester.widget<BackdropGroup>(groupFinder).backdropKey;
      expect(groupKeyAfter, same(groupKey));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'RefreshIndicator works properly in compact landscape layout',
    (tester) async {
      tester.view.physicalSize = const Size(800, 360);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final weather = _sampleWeather();
      final repo = _CountingFakeWeatherRepository(
        weather: weather,
        forecast: _sampleForecast(weather),
      );

      await tester.pumpWidget(_buildAndroidM3WeatherPage(repo));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      await tester.drag(find.byType(CustomScrollView), const Offset(0, 300));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));

      expect(repo.forceRefreshCount, greaterThanOrEqualTo(1));
      expect(find.byType(StretchingOverscrollIndicator), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Standalone GlassCard works safely without BackdropGroup and respects disableAnimations',
    (tester) async {
      // 1) Standalone without BackdropGroup -> ungrouped BackdropFilter with null backdropKey.
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: GlassCard(
                tint: AppColors.lightGlassTint,
                borderColor: Colors.white24,
                child: Text('Standalone glass'),
              ),
            ),
          ),
        ),
      );

      expect(find.byType(BackdropGroup), findsNothing);
      final filterFinder = find.byType(BackdropFilter);
      expect(filterFinder, findsOneWidget);
      final backdropFilter = tester.widget<BackdropFilter>(filterFinder);
      expect(
        backdropFilter.filter,
        ImageFilter.blur(sigmaX: 16, sigmaY: 16, tileMode: TileMode.clamp),
      );
      final renderFilter = tester.renderObject<RenderBackdropFilter>(filterFinder);
      expect(renderFilter.backdropKey, isNull);
      expect(tester.takeException(), isNull);

      // 2) With disableAnimations -> BackdropFilter is omitted cleanly.
      await tester.pumpWidget(
        const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: MaterialApp(
            home: Scaffold(
              body: Center(
                child: GlassCard(
                  tint: AppColors.lightGlassTint,
                  borderColor: Colors.white24,
                  child: Text('Reduced motion glass'),
                ),
              ),
            ),
          ),
        ),
      );
      expect(find.byType(BackdropFilter), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
