import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../domain/entities/weather.dart';
import '../../domain/entities/weather_forecast.dart';
import '../../domain/repositories/weather_repository.dart';
import '../ports/air_quality_port.dart';
import '../ports/weather_radar_port.dart';
import '../../domain/entities/weather_radar_frame.dart';

part 'weather_providers.g.dart';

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

  @override
  FutureOr<Weather?> build() {
    ref.onDispose(() => _disposed = true);
    return null;
  }

  Future<void> loadWeatherByLocation(String location) async {
    final requestId = ++_requestId;
    state = const AsyncValue.loading();

    try {
      final result = await ref
          .read(weatherRepositoryProvider)
          .getCurrentWeather(location);
      if (!_canApply(requestId)) return;
      result.fold(
        (failure) => state = AsyncValue.error(failure, StackTrace.current),
        (weather) => state = AsyncValue.data(weather),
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
  }) async {
    final requestId = ++_requestId;
    state = const AsyncValue.loading();

    try {
      final result = await ref
          .read(weatherRepositoryProvider)
          .getCurrentWeatherByCoordinates(latitude, longitude, address: address);
      if (!_canApply(requestId)) return;
      await result.fold(
        (failure) async => state = AsyncValue.error(failure, StackTrace.current),
        (weather) async {
          state = AsyncValue.data(weather);
          await ref
              .read(weatherForecastNotifierProvider.notifier)
              .loadForecastByCoordinates(latitude, longitude);
        },
      );
    } catch (error, stackTrace) {
      if (_canApply(requestId)) {
        state = AsyncValue.error(error, stackTrace);
      }
    }
  }

  Future<void> loadCurrentLocationWeather() async {
    final requestId = ++_requestId;
    state = const AsyncValue.loading();

    try {
      final result = await ref
          .read(weatherRepositoryProvider)
          .getCurrentLocationWeather();
      if (!_canApply(requestId)) return;
      await result.fold(
        (failure) async => state = AsyncValue.error(failure, StackTrace.current),
        (weather) async {
          state = AsyncValue.data(weather);
          await ref
              .read(weatherForecastNotifierProvider.notifier)
              .loadForecastByCoordinates(weather.latitude, weather.longitude);
        },
      );
    } catch (error, stackTrace) {
      if (_canApply(requestId)) {
        state = AsyncValue.error(error, stackTrace);
      }
    }
  }

  Future<void> refreshWeather() async {
    final weather = state.valueOrNull;
    if (weather == null) return;
    await loadWeatherByCoordinates(
      weather.latitude,
      weather.longitude,
      address: weather.location.isNotEmpty ? weather.location : null,
    );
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

  @override
  FutureOr<List<WeatherForecast>> build() {
    ref.onDispose(() => _disposed = true);
    return const [];
  }

  Future<void> loadForecastByLocation(String location) async {
    final requestId = ++_requestId;
    state = const AsyncValue.loading();

    try {
      final result = await ref
          .read(weatherRepositoryProvider)
          .getWeatherForecast(location);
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
    double longitude,
  ) async {
    final requestId = ++_requestId;
    state = const AsyncValue.loading();

    try {
      final result = await ref
          .read(weatherRepositoryProvider)
          .getWeatherForecastByCoordinates(latitude, longitude);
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
    final forecast = state.valueOrNull;
    if (forecast == null || forecast.isEmpty) return;

    final weather = ref.read(currentWeatherProvider).valueOrNull;
    if (weather != null) {
      await loadForecastByCoordinates(weather.latitude, weather.longitude);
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
