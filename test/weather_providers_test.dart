import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:weather_app/features/weather/application/providers/weather_providers.dart';
import 'package:weather_app/features/weather/domain/entities/weather.dart';
import 'package:weather_app/features/weather/domain/entities/weather_forecast.dart';
import 'package:weather_app/features/weather/domain/repositories/weather_repository.dart';
import 'package:weather_app/shared/errors/failures.dart';

void main() {
  test('current weather notifier maps a repository success to data state', () async {
    final weather = _weather();
    final container = ProviderContainer(
      overrides: [
        weatherRepositoryProvider.overrideWithValue(
          _FakeWeatherRepository(weather),
        ),
      ],
    );
    addTearDown(container.dispose);

    final notifier = container.read(currentWeatherProvider.notifier);
    await notifier.loadWeatherByCoordinates(37.5, 127.0);

    expect(container.read(currentWeatherProvider).value, weather);
    expect(container.read(weatherForecastNotifierProvider).value, isEmpty);
  });

  test('current weather notifier preserves the selected search address', () async {
    final repository = _AddressRecordingWeatherRepository();
    final container = ProviderContainer(
      overrides: [weatherRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);

    await container
        .read(currentWeatherProvider.notifier)
        .loadWeatherByCoordinates(35.18, 129.07, address: '부산광역시 연제구 연산제5동');

    expect(repository.address, '부산광역시 연제구 연산제5동');
  });

  test('current weather notifier ignores a stale request completion', () async {
    final repository = _SequencedWeatherRepository();
    final container = ProviderContainer(
      overrides: [weatherRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);

    final subscription = container.listen(
      currentWeatherProvider,
      (_, __) {},
      fireImmediately: true,
    );
    addTearDown(subscription.close);

    final notifier = container.read(currentWeatherProvider.notifier);
    final firstRequest = notifier.loadWeatherByCoordinates(1, 2);
    final secondRequest = notifier.loadWeatherByCoordinates(3, 4);

    await secondRequest;
    expect(container.read(currentWeatherProvider).value, repository.secondWeather);

    repository.firstRequest.complete(Right(repository.firstWeather));
    await firstRequest;

    expect(container.read(currentWeatherProvider).value, repository.secondWeather);
  });

  test('current weather notifier ignores completion after disposal', () async {
    final repository = _SequencedWeatherRepository();
    final container = ProviderContainer(
      overrides: [weatherRepositoryProvider.overrideWithValue(repository)],
    );

    final notifier = container.read(currentWeatherProvider.notifier);
    final request = notifier.loadWeatherByCoordinates(1, 2);
    container.dispose();

    repository.firstRequest.complete(Right(repository.firstWeather));
    await request;
  });

  test('refreshWeather preserves current weather location address', () async {
    final repository = _AddressRecordingWeatherRepository();
    final container = ProviderContainer(
      overrides: [weatherRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);

    final notifier = container.read(currentWeatherProvider.notifier);
    await notifier.loadWeatherByCoordinates(
      37.5,
      127.0,
      address: '서울특별시 중구 명동',
    );
    repository.address = null;

    await notifier.refreshWeather();
    expect(repository.address, '서울특별시');
  });
}

Weather _weather({double latitude = 37.5, double longitude = 127.0}) {
  return Weather(
    location: '서울특별시',
    latitude: latitude,
    longitude: longitude,
    temperature: 23,
    condition: 'sunny',
    description: '맑음',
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
    lastUpdated: DateTime(2026, 8, 13),
    dataSource: 'test',
  );
}

class _FakeWeatherRepository implements WeatherRepository {
  final Weather weather;

  const _FakeWeatherRepository(this.weather);

  @override
  Future<Either<Failure, Weather>> getCurrentLocationWeather({
    bool forceRefresh = false,
  }) async => Right(weather);

  @override
  Future<Either<Failure, Weather>> getCurrentWeather(
    String location, {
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

class _SequencedWeatherRepository extends _FakeWeatherRepository {
  final firstRequest = Completer<Either<Failure, Weather>>();
  final firstWeather = _weather(latitude: 1, longitude: 2);
  final secondWeather = _weather(latitude: 3, longitude: 4);

  _SequencedWeatherRepository() : super(_weather());

  @override
  Future<Either<Failure, Weather>> getCurrentWeatherByCoordinates(
    double lat,
    double lon, {
    String? address,
    bool forceRefresh = false,
  }) {
    if (lat == 1 && lon == 2) return firstRequest.future;
    return Future.value(Right(secondWeather));
  }
}

class _AddressRecordingWeatherRepository extends _FakeWeatherRepository {
  String? address;

  _AddressRecordingWeatherRepository() : super(_weather());

  @override
  Future<Either<Failure, Weather>> getCurrentWeatherByCoordinates(
    double lat,
    double lon, {
    String? address,
    bool forceRefresh = false,
  }) async {
    this.address = address;
    return Right(weather);
  }
}
