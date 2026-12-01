import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../domain/entities/weather.dart';
import '../../domain/entities/weather_forecast.dart';
import '../../domain/ports/air_quality_port.dart';
import '../../domain/ports/weather_radar_port.dart';
import '../../domain/repositories/weather_repository.dart';
import '../../domain/entities/weather_radar_frame.dart';

part 'weather_providers.g.dart';

enum _WeatherRequestKind { gps, location, coordinates }

class _LastWeatherRequest {
  final _WeatherRequestKind kind;
  final String? location;
  final double? latitude;
  final double? longitude;
  final String? address;

  const _LastWeatherRequest.gps()
    : kind = _WeatherRequestKind.gps,
      location = null,
      latitude = null,
      longitude = null,
      address = null;

  const _LastWeatherRequest.location(String this.location)
    : kind = _WeatherRequestKind.location,
      latitude = null,
      longitude = null,
      address = null;

  const _LastWeatherRequest.coordinates(
    double this.latitude,
    double this.longitude, {
    this.address,
  }) : kind = _WeatherRequestKind.coordinates,
       location = null;
}

/// Composition token. The app bootstrap supplies the concrete repository.
final weatherRepositoryProvider = Provider<WeatherRepository>((ref) {
  throw StateError('WeatherRepository has not been configured.');
});

final weatherRadarPortProvider = Provider<WeatherRadarPort>((ref) {
  throw StateError('WeatherRadarPort has not been configured.');
});

final airQualityPortProvider = Provider<AirQualityPort>((ref) {
  throw StateError('AirQualityPort has not been configured.');
});

/// Opens this app's page in the OS settings. The app bootstrap supplies it.
final openAppSettingsProvider = Provider<Future<bool> Function()>((ref) {
  throw StateError('openAppSettings has not been configured.');
});

final weatherRadarFramesProvider = FutureProvider.autoDispose<List<WeatherRadarFrame>>((
  ref,
) async {
  final result = await ref.read(weatherRadarPortProvider).getForecastFrames();
  return result.fold((failure) => throw failure, (frames) => frames);
});

@Riverpod()
class CurrentWeather extends _$CurrentWeather {
  var _requestId = 0;
  var _disposed = false;
  _LastWeatherRequest _lastRequest = const _LastWeatherRequest.gps();

  @override
  FutureOr<Weather?> build() {
    ref.onDispose(() => _disposed = true);
    return null;
  }

  Future<void> loadWeatherByLocation(
    String location, {
    bool forceRefresh = false,
  }) async {
    _lastRequest = _LastWeatherRequest.location(location);
    final requestId = ++_requestId;
    state = const AsyncValue.loading();

    try {
      final result = await ref
          .read(weatherRepositoryProvider)
          .getCurrentWeather(location, forceRefresh: forceRefresh);
      if (!_canApply(requestId)) return;
      await result.fold(
        (failure) async => state = AsyncValue.error(failure, StackTrace.current),
        (weather) async {
          state = AsyncValue.data(weather);
          await ref
              .read(weatherForecastNotifierProvider.notifier)
              .loadForecastByCoordinates(
                weather.latitude,
                weather.longitude,
                forceRefresh: forceRefresh,
              );
        },
      );
    } catch (error, stackTrace) {
      if (_canApply(requestId)) {
        state = AsyncValue.error(error, stackTrace);
      }
    }
  }

  Future<void> loadWeatherByCoordinates(
    double latitude,
    double longitude, {
    String? address,
    bool forceRefresh = false,
  }) async {
    _lastRequest = _LastWeatherRequest.coordinates(
      latitude,
      longitude,
      address: address,
    );
    final requestId = ++_requestId;
    state = const AsyncValue.loading();

    try {
      final result = await ref
          .read(weatherRepositoryProvider)
          .getCurrentWeatherByCoordinates(
            latitude,
            longitude,
            address: address,
            forceRefresh: forceRefresh,
          );
      if (!_canApply(requestId)) return;
      await result.fold(
        (failure) async => state = AsyncValue.error(failure, StackTrace.current),
        (weather) async {
          state = AsyncValue.data(weather);
          await ref
              .read(weatherForecastNotifierProvider.notifier)
              .loadForecastByCoordinates(
                latitude,
                longitude,
                forceRefresh: forceRefresh,
              );
        },
      );
    } catch (error, stackTrace) {
      if (_canApply(requestId)) {
        state = AsyncValue.error(error, stackTrace);
      }
    }
  }

  Future<void> loadCurrentLocationWeather({bool forceRefresh = false}) async {
    _lastRequest = const _LastWeatherRequest.gps();
    final requestId = ++_requestId;
    state = const AsyncValue.loading();

    try {
      final result = await ref
          .read(weatherRepositoryProvider)
          .getCurrentLocationWeather(forceRefresh: forceRefresh);
      if (!_canApply(requestId)) return;
      await result.fold(
        (failure) async => state = AsyncValue.error(failure, StackTrace.current),
        (weather) async {
          state = AsyncValue.data(weather);
          await ref
              .read(weatherForecastNotifierProvider.notifier)
              .loadForecastByCoordinates(
                weather.latitude,
                weather.longitude,
                forceRefresh: forceRefresh,
              );
        },
      );
    } catch (error, stackTrace) {
      if (_canApply(requestId)) {
        state = AsyncValue.error(error, stackTrace);
      }
    }
  }

  Future<void> refreshWeather() async {
    switch (_lastRequest.kind) {
      case _WeatherRequestKind.gps:
        await loadCurrentLocationWeather(forceRefresh: true);
      case _WeatherRequestKind.location:
        final loc = _lastRequest.location;
        if (loc != null && loc.isNotEmpty) {
          await loadWeatherByLocation(loc, forceRefresh: true);
        } else {
          await loadCurrentLocationWeather(forceRefresh: true);
        }
      case _WeatherRequestKind.coordinates:
        final lat = _lastRequest.latitude;
        final lon = _lastRequest.longitude;
        if (lat != null && lon != null) {
          final currentLocation = state.valueOrNull?.location;
          final resolvedAddress = (currentLocation != null && currentLocation.isNotEmpty)
              ? currentLocation
              : _lastRequest.address;
          await loadWeatherByCoordinates(
            lat,
            lon,
            address: resolvedAddress,
            forceRefresh: true,
          );
        } else {
          await loadCurrentLocationWeather(forceRefresh: true);
        }
    }
  }

  void clearWeather() {
    ++_requestId;
    state = const AsyncValue.data(null);
  }

  bool _canApply(int requestId) => !_disposed && requestId == _requestId;
}

@Riverpod()
class WeatherForecastNotifier extends _$WeatherForecastNotifier {
  var _requestId = 0;
  var _disposed = false;
  (double, double)? _lastCoordinates;
  String? _lastLocation;

  @override
  FutureOr<List<WeatherForecast>> build() {
    ref.onDispose(() => _disposed = true);
    return const [];
  }

  Future<void> loadForecastByLocation(
    String location, {
    bool forceRefresh = false,
  }) async {
    _lastLocation = location;
    _lastCoordinates = null;
    final requestId = ++_requestId;
    state = const AsyncValue.loading();

    try {
      final result = await ref
          .read(weatherRepositoryProvider)
          .getWeatherForecast(location, forceRefresh: forceRefresh);
      if (!_canApply(requestId)) return;
      result.fold(
        (failure) => state = AsyncValue.error(failure, StackTrace.current),
        (forecast) => state = AsyncValue.data(forecast),
      );
    } catch (error, stackTrace) {
      if (_canApply(requestId)) {
        state = AsyncValue.error(error, stackTrace);
      }
    }
  }

  Future<void> loadForecastByCoordinates(
    double latitude,
    double longitude, {
    bool forceRefresh = false,
  }) async {
    _lastCoordinates = (latitude, longitude);
    _lastLocation = null;
    final requestId = ++_requestId;
    state = const AsyncValue.loading();

    try {
      final result = await ref
          .read(weatherRepositoryProvider)
          .getWeatherForecastByCoordinates(
            latitude,
            longitude,
            forceRefresh: forceRefresh,
          );
      if (!_canApply(requestId)) return;
      result.fold(
        (failure) => state = AsyncValue.error(failure, StackTrace.current),
        (forecast) => state = AsyncValue.data(forecast),
      );
    } catch (error, stackTrace) {
      if (_canApply(requestId)) {
        state = AsyncValue.error(error, stackTrace);
      }
    }
  }

  Future<void> refreshForecast() async {
    final weather = ref.read(currentWeatherProvider).valueOrNull;
    if (weather != null) {
      await loadForecastByCoordinates(
        weather.latitude,
        weather.longitude,
        forceRefresh: true,
      );
      return;
    }
    final coords = _lastCoordinates;
    if (coords != null) {
      await loadForecastByCoordinates(
        coords.$1,
        coords.$2,
        forceRefresh: true,
      );
      return;
    }
    final loc = _lastLocation;
    if (loc != null && loc.isNotEmpty) {
      await loadForecastByLocation(loc, forceRefresh: true);
    }
  }

  void clearForecast() {
    ++_requestId;
    state = const AsyncValue.data([]);
  }

  bool _canApply(int requestId) => !_disposed && requestId == _requestId;
}

@Riverpod()
class WeatherSearchHistory extends _$WeatherSearchHistory {
  static const _maxHistoryCount = 10;

  @override
  List<String> build() => const [];

  void addSearchHistory(String location) {
    final updated = [...state]..remove(location);
    updated.insert(0, location);
    if (updated.length > _maxHistoryCount) {
      updated.removeRange(_maxHistoryCount, updated.length);
    }
    state = updated;
  }

  void removeSearchHistory(String location) {
    state = state.where((item) => item != location).toList();
  }

  void clearSearchHistory() {
    state = const [];
  }
}

@Riverpod()
class WeatherUnitPreferences extends _$WeatherUnitPreferences {
  @override
  WeatherUnits build() => const WeatherUnits();

  void setTemperatureUnit(TemperatureUnit unit) {
    state = state.copyWith(temperatureUnit: unit);
  }

  void setWindSpeedUnit(WindSpeedUnit unit) {
    state = state.copyWith(windSpeedUnit: unit);
  }

  void setPressureUnit(PressureUnit unit) {
    state = state.copyWith(pressureUnit: unit);
  }
}

class WeatherUnits {
  final TemperatureUnit temperatureUnit;
  final WindSpeedUnit windSpeedUnit;
  final PressureUnit pressureUnit;

  const WeatherUnits({
    this.temperatureUnit = TemperatureUnit.celsius,
    this.windSpeedUnit = WindSpeedUnit.metersPerSecond,
    this.pressureUnit = PressureUnit.hectopascal,
  });

  WeatherUnits copyWith({
    TemperatureUnit? temperatureUnit,
    WindSpeedUnit? windSpeedUnit,
    PressureUnit? pressureUnit,
  }) {
    return WeatherUnits(
      temperatureUnit: temperatureUnit ?? this.temperatureUnit,
      windSpeedUnit: windSpeedUnit ?? this.windSpeedUnit,
      pressureUnit: pressureUnit ?? this.pressureUnit,
    );
  }
}

enum TemperatureUnit {
  celsius('°C'),
  fahrenheit('°F');

  const TemperatureUnit(this.symbol);
  final String symbol;
}

enum WindSpeedUnit {
  metersPerSecond('m/s'),
  kilometersPerHour('km/h'),
  milesPerHour('mph');

  const WindSpeedUnit(this.symbol);
  final String symbol;
}

enum PressureUnit {
  hectopascal('hPa'),
  millibar('mbar'),
  inchesOfMercury('inHg');

  const PressureUnit(this.symbol);
  final String symbol;
}

@Riverpod()
class PowerSaveGlass extends _$PowerSaveGlass {
  @override
  bool build() => false;

  void toggle() => state = !state;

  void setEnabled(bool enabled) => state = enabled;
}
