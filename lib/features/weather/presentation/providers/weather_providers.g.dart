// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'weather_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$weatherLocalDataSourceHash() =>
    r'6a383d4b15c5f48ec32cd09a2821c8ce5e3c7ff9';

/// 날씨 로컬 데이터 소스 Provider
///
/// 로컬 캐시와 데이터베이스 접근을 담당하는 데이터 소스를 제공합니다.
/// 앱 전체에서 싱글톤으로 유지됩니다.
///
/// Copied from [weatherLocalDataSource].
@ProviderFor(weatherLocalDataSource)
final weatherLocalDataSourceProvider =
    Provider<WeatherLocalDataSource>.internal(
      weatherLocalDataSource,
      name: r'weatherLocalDataSourceProvider',
      debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
          ? null
          : _$weatherLocalDataSourceHash,
      dependencies: null,
      allTransitiveDependencies: null,
    );

typedef WeatherLocalDataSourceRef = ProviderRef<WeatherLocalDataSource>;
String _$weatherRepositoryHash() => r'34bc5f761345e28fb4afbf713c170e44b79432a0';

/// 날씨 서비스 접근을 위한 Repository Provider
///
/// 의존성 주입을 통해 WeatherRepository 인스턴스를 제공합니다.
/// 로컬 데이터 소스 의존성을 주입받아 생성됩니다.
///
/// Copied from [weatherRepository].
@ProviderFor(weatherRepository)
final weatherRepositoryProvider = Provider<WeatherRepository>.internal(
  weatherRepository,
  name: r'weatherRepositoryProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$weatherRepositoryHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef WeatherRepositoryRef = ProviderRef<WeatherRepository>;
String _$currentWeatherHash() => r'c2211a166b3069da8e4f9209d969aef32515bd35';

/// 현재 날씨 상태 관리 Provider
///
/// 현재 위치의 날씨 정보를 관리하고 UI에 제공합니다.
/// AsyncValue를 사용하여 로딩, 성공, 에러 상태를 추적합니다.
///
/// Copied from [CurrentWeather].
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
    r'd05373c7e7f596e33cd6028e25ff63a12f53c6a8';

///  Weather Forecast State Provider
///
///     .
///        .
///
/// Copied from [WeatherForecastNotifier].
@ProviderFor(WeatherForecastNotifier)
final weatherForecastNotifierProvider =
    AsyncNotifierProvider<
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

typedef _$WeatherForecastNotifier = AsyncNotifier<List<WeatherForecast>>;
String _$weatherSearchHistoryHash() =>
    r'004aef7f767f629d4b18f4eadbeaeaad4c61b065';

///  Weather Search History Provider
///
///     .
///          .
///
/// Copied from [WeatherSearchHistory].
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
    r'e41b9719e2ddbdf7075be75e2c7b8649dac77264';

///  Weather Unit Preferences Provider
///
///     .
/// (: /, : m/s, km/h, mph )
///
/// Copied from [WeatherUnitPreferences].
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
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
