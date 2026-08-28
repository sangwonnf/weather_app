// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:weather_app/app/bootstrap/app_provider_overrides.dart';
import 'package:weather_app/features/weather/api/weather_route.dart';
import 'package:weather_app/features/weather/application/providers/weather_providers.dart';
import 'package:weather_app/features/weather/domain/entities/weather.dart';
import 'package:weather_app/features/weather/domain/entities/weather_forecast.dart';
import 'package:weather_app/features/weather/domain/repositories/weather_repository.dart';
import 'package:weather_app/features/weather/presentation/pages/weather_page_new.dart';
import 'package:weather_app/main.dart';
import 'package:weather_app/shared/errors/failures.dart';

void main() {
  testWidgets('Weather app smoke test', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(
      ProviderScope(
        overrides: appProviderOverrides,
        child: const WeatherApp(),
      ),
    );

    // Verify that the app loads
    expect(find.byType(MaterialApp), findsOneWidget);
  });

  testWidgets('selected search address reloads weather on the existing home page', (
    WidgetTester tester,
  ) async {
    final repository = _RecordingWeatherRepository();
    const first = WeatherRouteArgs(
      latitude: 35.1859,
      longitude: 129.0797,
      address: '부산광역시 연제구 연산제5동',
    );
    const second = WeatherRouteArgs(
      latitude: 37.5509,
      longitude: 127.1478,
      address: '서울특별시 강동구 암사제1동',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [weatherRepositoryProvider.overrideWithValue(repository)],
        child: const MaterialApp(home: WeatherPageNew(routeArgs: first)),
      ),
    );
    await tester.pump();
    expect(find.text(first.address), findsOneWidget);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [weatherRepositoryProvider.overrideWithValue(repository)],
        child: const MaterialApp(home: WeatherPageNew(routeArgs: second)),
      ),
    );
    await tester.pump();

    expect(find.text(second.address), findsOneWidget);
    expect(repository.addresses, [first.address, second.address]);
  });

  testWidgets('hero shows high/low above feels-like temperature', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          weatherRepositoryProvider.overrideWithValue(
            _RecordingWeatherRepository(),
          ),
        ],
        child: const MaterialApp(
          home: WeatherPageNew(
            routeArgs: WeatherRouteArgs(
              latitude: 37.5665,
              longitude: 126.9780,
              address: '서울특별시',
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final highLow = tester.getTopLeft(find.text('오늘 최고 28° / 최저 21°'));
    final feelsLike = tester.getTopLeft(find.text('체감온도 25°'));
    expect(feelsLike.dy, greaterThan(highLow.dy));
  });
}

class _RecordingWeatherRepository implements WeatherRepository {
  final addresses = <String>[];

  @override
  Future<Either<Failure, Weather>> getCurrentLocationWeather() async =>
      const Left(NetworkFailure());

  @override
  Future<Either<Failure, Weather>> getCurrentWeather(String location) async =>
      const Left(NetworkFailure());

  @override
  Future<Either<Failure, Weather>> getCurrentWeatherByCoordinates(
    double lat,
    double lon, {
    String? address,
  }) async {
    final resolvedAddress = address ?? '';
    addresses.add(resolvedAddress);
    return Right(
      Weather(
        location: resolvedAddress,
        latitude: lat,
        longitude: lon,
        temperature: 23,
        condition: 'sunny',
        description: '맑음',
        maxTemperature: 28,
        minTemperature: 21,
        feelsLike: 25,
        humidity: 50,
        windSpeed: 1.2,
        windDirection: 180,
        pressure: 1012,
        visibility: 10,
        uvIndex: 4,
        precipitation: 0,
        precipitationType: 'none',
        skyCondition: 'clear',
        sunrise: null,
        sunset: null,
        icon: 'sunny',
        lastUpdated: DateTime(2026, 8, 14),
        dataSource: 'test',
      ),
    );
  }

  @override
  Future<Either<Failure, List<WeatherForecast>>> getWeatherForecast(
    String location,
  ) async => const Right([]);

  @override
  Future<Either<Failure, List<WeatherForecast>>> getWeatherForecastByCoordinates(
    double lat,
    double lon,
  ) async => const Right([]);
}
