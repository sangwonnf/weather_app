// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'weather_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$currentWeatherHash() => r'6745f1c74288b4341de6d2dc6e0dfa3ba09f8599';

/// See also [CurrentWeather].
@ProviderFor(CurrentWeather)
final currentWeatherProvider =
    AutoDisposeAsyncNotifierProvider<CurrentWeather, Weather?>.internal(
      CurrentWeather.new,
      name: r'currentWeatherProvider',
      debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
          ? null
          : _$currentWeatherHash,
      dependencies: null,
      allTransitiveDependencies: null,
    );

typedef _$CurrentWeather = AutoDisposeAsyncNotifier<Weather?>;
String _$weatherForecastNotifierHash() =>
    r'bb6a9a7a270398aedce343fdd688396bbb153018';

/// See also [WeatherForecastNotifier].
@ProviderFor(WeatherForecastNotifier)
final weatherForecastNotifierProvider =
    AutoDisposeAsyncNotifierProvider<
      WeatherForecastNotifier,
      List<WeatherForecast>
    >.internal(
      WeatherForecastNotifier.new,
      name: r'weatherForecastNotifierProvider',
      debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
          ? null
          : _$weatherForecastNotifierHash,
      dependencies: null,
      allTransitiveDependencies: null,
    );

typedef _$WeatherForecastNotifier =
    AutoDisposeAsyncNotifier<List<WeatherForecast>>;
String _$weatherSearchHistoryHash() =>
    r'b51f7fc0fa1f231d9eaa23443794c4201783af8f';

/// See also [WeatherSearchHistory].
@ProviderFor(WeatherSearchHistory)
final weatherSearchHistoryProvider =
    AutoDisposeNotifierProvider<WeatherSearchHistory, List<String>>.internal(
      WeatherSearchHistory.new,
      name: r'weatherSearchHistoryProvider',
      debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
          ? null
          : _$weatherSearchHistoryHash,
      dependencies: null,
      allTransitiveDependencies: null,
    );

typedef _$WeatherSearchHistory = AutoDisposeNotifier<List<String>>;
String _$weatherUnitPreferencesHash() =>
    r'ec097a2475cdac3844d1b71c108850d193153465';

/// See also [WeatherUnitPreferences].
@ProviderFor(WeatherUnitPreferences)
final weatherUnitPreferencesProvider =
    AutoDisposeNotifierProvider<WeatherUnitPreferences, WeatherUnits>.internal(
      WeatherUnitPreferences.new,
      name: r'weatherUnitPreferencesProvider',
      debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
          ? null
          : _$weatherUnitPreferencesHash,
      dependencies: null,
      allTransitiveDependencies: null,
    );

typedef _$WeatherUnitPreferences = AutoDisposeNotifier<WeatherUnits>;
String _$powerSaveGlassHash() => r'21e6a3b15b3ea591631ff574ed762317da9d62d8';

/// See also [PowerSaveGlass].
@ProviderFor(PowerSaveGlass)
final powerSaveGlassProvider =
    AutoDisposeNotifierProvider<PowerSaveGlass, bool>.internal(
      PowerSaveGlass.new,
      name: r'powerSaveGlassProvider',
      debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
          ? null
          : _$powerSaveGlassHash,
      dependencies: null,
      allTransitiveDependencies: null,
    );

typedef _$PowerSaveGlass = AutoDisposeNotifier<bool>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member, deprecated_member_use_from_same_package
