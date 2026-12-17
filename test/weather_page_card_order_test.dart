import 'dart:convert';

import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weather_app/core/constants/app_sizes.dart';
import 'package:weather_app/features/weather/api/weather_route.dart';
import 'package:weather_app/features/weather/application/providers/weather_providers.dart';
import 'package:weather_app/features/weather/domain/entities/air_quality.dart';
import 'package:weather_app/features/weather/domain/entities/hourly_weather.dart';
import 'package:weather_app/features/weather/domain/entities/weather.dart';
import 'package:weather_app/features/weather/domain/entities/weather_forecast.dart';
import 'package:weather_app/features/weather/domain/entities/weather_radar_frame.dart';
import 'package:weather_app/features/weather/domain/repositories/weather_repository.dart';
import 'package:weather_app/features/weather/presentation/pages/weather_page_new.dart';
import 'package:weather_app/features/weather/presentation/widgets/air_quality_card.dart';
import 'package:weather_app/features/weather/presentation/widgets/forecast_card.dart';
import 'package:weather_app/features/weather/presentation/widgets/hourly_forecast_card.dart';
import 'package:weather_app/features/weather/presentation/widgets/weather_details_card.dart';
import 'package:weather_app/features/weather/presentation/widgets/weather_radar_card.dart';
import 'package:weather_app/shared/errors/failures.dart';

class _FakeWeatherRepository implements WeatherRepository {
  final Weather weather;
  final List<WeatherForecast> forecast;

  const _FakeWeatherRepository({
    required this.weather,
    required this.forecast,
  });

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
  }) async => Right(forecast);

  @override
  Future<Either<Failure, List<WeatherForecast>>> getWeatherForecastByCoordinates(
    double lat,
    double lon, {
    bool forceRefresh = false,
  }) async => Right(forecast);
}

final _pngBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
);

Weather _sampleWeather({bool includeHourly = true}) {
  final now = DateTime.now();
  return Weather(
    location: '서울특별시 종로구 사직동',
    latitude: 37.5759,
    longitude: 126.9768,
    temperature: 14,
    condition: 'clear',
    description: '맑음',
    maxTemperature: 18,
    minTemperature: 8,
    feelsLike: 13,
    humidity: 48,
    windSpeed: 2.5,
    windDirection: 270,
    pressure: 1016,
    visibility: 10.0,
    uvIndex: 4,
    precipitation: 0,
    precipitationProbability: 10,
    precipitationType: 'none',
    precipitationTypeCode: 0,
    skyCondition: 'clear',
    skyCode: 1,
    sunrise: now.subtract(const Duration(hours: 5)),
    sunset: now.add(const Duration(hours: 6)),
    icon: 'clear',
    lastUpdated: now,
    dataSource: 'korea_weather_api',
    airQuality: AirQuality.fromMeasurements(
      pm10: 24,
      pm25: 12,
      stationName: '종로구',
    ),
    hourlyForecast: includeHourly
        ? [
            HourlyWeather(
              time: DateTime(2026, 7, 15, 13, 0),
              temperature: 14,
              condition: 'clear',
              precipitationProbability: 10,
            ),
            HourlyWeather(
              time: DateTime(2026, 7, 15, 14, 0),
              temperature: 15,
              condition: 'clear',
              precipitationProbability: 10,
            ),
          ]
        : const [],
  );
}

List<WeatherForecast> _sampleForecast(Weather weather) {
  return [
    WeatherForecast(
      date: DateTime(2026, 7, 15),
      minTemperature: 8,
      maxTemperature: 18,
      condition: 'clear',
      description: '맑음',
      icon: 'clear',
      humidity: 48,
      windSpeed: 2.5,
      hourlyForecast: weather.hourlyForecast,
    ),
    WeatherForecast(
      date: DateTime(2026, 7, 16),
      minTemperature: 10,
      maxTemperature: 20,
      condition: 'cloudy',
      description: '구름 많음',
      icon: 'cloudy',
      humidity: 55,
      windSpeed: 2.0,
      hourlyForecast: weather.hourlyForecast,
    ),
  ];
}

List<WeatherRadarFrame> _sampleRadarFrames() {
  return [
    WeatherRadarFrame(
      time: DateTime(2026, 7, 15, 13, 0),
      imageBytes: _pngBytes,
    ),
  ];
}

Widget _buildTestApp({
  required WeatherRepository repo,
  bool radarFails = false,
}) {
  return ProviderScope(
    overrides: [
      weatherRepositoryProvider.overrideWithValue(repo),
      weatherRadarFramesProvider.overrideWith(
        (_) async => radarFails ? throw const NetworkFailure() : _sampleRadarFrames(),
      ),
    ],
    child: const MaterialApp(
      home: WeatherPageNew(
        routeArgs: WeatherRouteArgs(
          latitude: 37.5759,
          longitude: 126.9768,
          address: '서울특별시 종로구 사직동',
        ),
      ),
    ),
  );
}

void main() {
  testWidgets(
    'portrait layout places WeatherDetailsCard immediately below ForecastCard with uniform spacing',
    (tester) async {
      tester.view.physicalSize = const Size(390, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final weather = _sampleWeather();
      final repo = _FakeWeatherRepository(
        weather: weather,
        forecast: _sampleForecast(weather),
      );

      await tester.pumpWidget(_buildTestApp(repo: repo));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      final hourlyRect = tester.getRect(find.byType(HourlyForecastCard));
      final forecastRect = tester.getRect(find.byType(ForecastCard));
      final detailsRect = tester.getRect(find.byType(WeatherDetailsCard));
      final summaryRect = tester.getRect(find.byType(WeatherSummaryCard));
      final airQualityRect = tester.getRect(find.byType(AirQualityCard));
      final radarRect = tester.getRect(find.byType(WeatherRadarCard));
      final licensesRect = tester.getRect(
        find.byKey(const ValueKey('data_licenses_button')),
      );

      expect(
        forecastRect.top - hourlyRect.bottom,
        closeTo(AppSizes.spaceM, 0.5),
      );
      expect(
        detailsRect.top - forecastRect.bottom,
        closeTo(AppSizes.spaceM, 0.5),
      );
      expect(
        summaryRect.top - detailsRect.bottom,
        closeTo(AppSizes.spaceM, 0.5),
      );
      expect(
        airQualityRect.top - summaryRect.bottom,
        closeTo(AppSizes.spaceM, 0.5),
      );
      expect(
        radarRect.top - airQualityRect.bottom,
        closeTo(AppSizes.spaceM, 0.5),
      );
      expect(
        licensesRect.top - radarRect.bottom,
        closeTo(AppSizes.spaceM, 0.5),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'compact landscape layout places WeatherDetailsCard immediately below ForecastCard',
    (tester) async {
      tester.view.physicalSize = const Size(800, 360);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final weather = _sampleWeather();
      final repo = _FakeWeatherRepository(
        weather: weather,
        forecast: _sampleForecast(weather),
      );

      await tester.pumpWidget(_buildTestApp(repo: repo));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // Verify compact landscape branch (left SingleChildScrollView + right CustomScrollView).
      expect(find.byType(SingleChildScrollView), findsOneWidget);
      final customScrollViewFinder = find.byType(CustomScrollView);
      expect(customScrollViewFinder, findsOneWidget);

      final customScrollView = tester.widget<CustomScrollView>(
        customScrollViewFinder,
      );
      final cardTypes = customScrollView.slivers
          .whereType<SliverToBoxAdapter>()
          .map((sliver) => sliver.child.runtimeType)
          .where(
            (type) =>
                type == HourlyForecastCard ||
                type == ForecastCard ||
                type == WeatherDetailsCard ||
                type == WeatherSummaryCard ||
                type == AirQualityCard,
          )
          .toList();
      expect(
        cardTypes,
        [
          HourlyForecastCard,
          ForecastCard,
          WeatherDetailsCard,
          WeatherSummaryCard,
          AirQualityCard,
        ],
      );

      final rightScrollable = find.descendant(
        of: customScrollViewFinder,
        matching: find.byWidgetPredicate(
          (widget) => widget is Scrollable && widget.axisDirection == AxisDirection.down,
        ),
      );
      final scrollPosition = tester.state<ScrollableState>(rightScrollable).position;

      Future<Rect> measureInScrollDocument(Finder target) async {
        await tester.scrollUntilVisible(
          target,
          100,
          scrollable: rightScrollable,
        );
        await tester.pump();
        final viewportRect = tester.getRect(target);
        return viewportRect.shift(Offset(0, scrollPosition.pixels));
      }

      final hourlyDocRect = await measureInScrollDocument(
        find.byType(HourlyForecastCard),
      );
      final forecastDocRect = await measureInScrollDocument(
        find.byType(ForecastCard),
      );
      final detailsDocRect = await measureInScrollDocument(
        find.byType(WeatherDetailsCard),
      );
      final summaryDocRect = await measureInScrollDocument(
        find.byType(WeatherSummaryCard),
      );
      final airQualityDocRect = await measureInScrollDocument(
        find.byType(AirQualityCard),
      );
      final radarDocRect = await measureInScrollDocument(
        find.byType(WeatherRadarCard),
      );
      final licensesDocRect = await measureInScrollDocument(
        find.byKey(const ValueKey('data_licenses_button')),
      );

      expect(
        forecastDocRect.top - hourlyDocRect.bottom,
        closeTo(AppSizes.spaceM, 0.5),
      );
      expect(
        detailsDocRect.top - forecastDocRect.bottom,
        closeTo(AppSizes.spaceM, 0.5),
      );
      expect(
        summaryDocRect.top - detailsDocRect.bottom,
        closeTo(AppSizes.spaceM, 0.5),
      );
      expect(
        airQualityDocRect.top - summaryDocRect.bottom,
        closeTo(AppSizes.spaceM, 0.5),
      );
      expect(
        radarDocRect.top - airQualityDocRect.bottom,
        closeTo(AppSizes.spaceM, 0.5),
      );
      expect(
        licensesDocRect.top - radarDocRect.bottom,
        closeTo(AppSizes.spaceM, 0.5),
      );

      // Center the boundary between ForecastCard and WeatherDetailsCard in the 360px viewport
      // so both cards are visible simultaneously and directly adjacent.
      scrollPosition.jumpTo(
        (forecastDocRect.bottom - 180).clamp(
          0.0,
          scrollPosition.maxScrollExtent,
        ),
      );
      await tester.pump();
      expect(
        tester.getRect(find.byType(WeatherDetailsCard)).top -
            tester.getRect(find.byType(ForecastCard)).bottom,
        closeTo(AppSizes.spaceM, 0.5),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'conditional cards (missing forecasts and radar failure) avoid duplicate or missing gaps',
    (tester) async {
      tester.view.physicalSize = const Size(390, 2200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final weather = _sampleWeather(includeHourly: false);
      final repo = _FakeWeatherRepository(
        weather: weather,
        forecast: const [],
      );

      await tester.pumpWidget(_buildTestApp(repo: repo, radarFails: true));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byType(HourlyForecastCard), findsNothing);
      expect(find.byType(ForecastCard), findsNothing);
      expect(find.byType(WeatherRadarCard), findsNothing);

      final detailsRect = tester.getRect(find.byType(WeatherDetailsCard));
      final summaryRect = tester.getRect(find.byType(WeatherSummaryCard));
      final airQualityRect = tester.getRect(find.byType(AirQualityCard));
      final licensesRect = tester.getRect(
        find.byKey(const ValueKey('data_licenses_button')),
      );

      expect(
        summaryRect.top - detailsRect.bottom,
        closeTo(AppSizes.spaceM, 0.5),
      );
      expect(
        airQualityRect.top - summaryRect.bottom,
        closeTo(AppSizes.spaceM, 0.5),
      );
      // Hidden radar thumbnail must not leave a doubled spaceM gap above licenses button.
      expect(
        licensesRect.top - airQualityRect.bottom,
        closeTo(AppSizes.spaceM, 0.5),
      );

      // Ensure no consecutive SizedBox spacers exist inside CustomScrollView slivers.
      final customScrollView = tester.widget<CustomScrollView>(
        find.byType(CustomScrollView),
      );
      var previousWasSpacer = false;
      for (final sliver in customScrollView.slivers) {
        final isSpacer = sliver is SliverToBoxAdapter && sliver.child is SizedBox;
        expect(isSpacer && previousWasSpacer, isFalse);
        previousWasSpacer = isSpacer;
      }
      expect(tester.takeException(), isNull);
    },
  );
}
