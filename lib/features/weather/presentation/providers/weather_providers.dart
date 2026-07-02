import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/weather.dart';
import '../../domain/entities/weather_forecast.dart';
import '../../domain/repositories/weather_repository.dart';
import '../../data/repositories/weather_repository_impl.dart';
import '../../data/datasources/weather_local_datasource.dart';
import '../../../../core/utils/logger_utils.dart';

part 'weather_providers.g.dart';

/// 날씨 로컬 데이터 소스 Provider
///
/// 로컬 캐시와 데이터베이스 접근을 담당하는 데이터 소스를 제공합니다.
/// 앱 전체에서 싱글톤으로 유지됩니다.
@Riverpod(keepAlive: true)
WeatherLocalDataSource weatherLocalDataSource(WeatherLocalDataSourceRef ref) {
  LoggerUtils.info('WeatherLocalDataSource 인스턴스 생성');
  return WeatherLocalDataSourceImpl();
}

/// 날씨 서비스 접근을 위한 Repository Provider
///
/// 의존성 주입을 통해 WeatherRepository 인스턴스를 제공합니다.
/// 로컬 데이터 소스 의존성을 주입받아 생성됩니다.
@Riverpod(keepAlive: true)
WeatherRepository weatherRepository(WeatherRepositoryRef ref) {
  final localDataSource = ref.watch(weatherLocalDataSourceProvider);

  LoggerUtils.info('WeatherRepository 인스턴스 생성 (의존성 주입 완료)');
  return WeatherRepositoryImpl(localDataSource: localDataSource);
}

/// 현재 날씨 상태 관리 Provider
///
/// 현재 위치의 날씨 정보를 관리하고 UI에 제공합니다.
/// AsyncValue를 사용하여 로딩, 성공, 에러 상태를 추적합니다.
@Riverpod()
class CurrentWeather extends _$CurrentWeather {
  /// Provider 초기 상태 설정
  /// 앱 시작 시 날씨 데이터가 없는 상태로 초기화
  @override
  FutureOr<Weather?> build() async {
    return null;
  }

  /// 지정된 지역의 날씨 정보를 조회
  ///
  /// [location] 조회할 지역명 (예: "서울", "부산")
  ///
  /// **동작 과정:**
  /// - 상태를 로딩으로 변경
  /// - Repository를 통해 API 호출
  /// - 성공/실패에 따라 상태 업데이트
  Future<void> loadWeatherByLocation(String location) async {
    // UI에 로딩 상태 표시
    state = const AsyncValue.loading();

    try {
      final repository = ref.read(weatherRepositoryProvider);
      final result = await repository.getCurrentWeather(location);

      result.fold(
        (failure) {
          // API 호출 실패 시 에러 상태로 설정
          state = AsyncValue.error(failure.message, StackTrace.current);
        },
        (weather) {
          // 성공 시 날씨 데이터를 상태에 저장
          state = AsyncValue.data(weather);
        },
      );
    } catch (error, stackTrace) {
      // 예외 발생 시 에러 처리
      state = AsyncValue.error(error, stackTrace);
    }
  }

  /// GPS 좌표를 이용한 날씨 정보 조회
  ///
  /// [latitude] 위도 좌표
  /// [longitude] 경도 좌표
  ///
  /// **특징:** GPS로 얻은 정확한 좌표를 사용
  Future<void> loadWeatherByCoordinates(
    double latitude,
    double longitude,
  ) async {
    state = const AsyncValue.loading();

    try {
      final repository = ref.read(weatherRepositoryProvider);
      final result = await repository.getCurrentWeatherByCoordinates(
        latitude,
        longitude,
      );

      result.fold(
        (failure) {
          state = AsyncValue.error(failure.message, StackTrace.current);
        },
        (weather) {
          state = AsyncValue.data(weather);

          // 현재 날씨 조회 성공 시 해당 지역의 예보도 자동 로드
          ref
              .read(weatherForecastNotifierProvider.notifier)
              .loadForecastByCoordinates(latitude, longitude);
        },
      );
    } catch (error, stackTrace) {
      state = AsyncValue.error(error, stackTrace);
    }
  }

  /// 현재 위치 기반 날씨 정보 자동 조회 (위치 서비스 + API)
  ///
  /// GPS 권한을 요청하고 현재 좌표를 얻어 날씨를 조회합니다.
  /// 위치 API와 날씨 API를 연속으로 호출하는 통합 메서드입니다.
  Future<void> loadCurrentLocationWeather() async {
    state = const AsyncValue.loading();

    try {
      final repository = ref.read(weatherRepositoryProvider);
      final result = await repository.getCurrentLocationWeather();

      result.fold(
        (failure) {
          state = AsyncValue.error(failure.message, StackTrace.current);
        },
        (weather) {
          state = AsyncValue.data(weather);

          // 현재 위치의 날씨 조회 성공 시 예보 데이터도 자동 로드
          ref
              .read(weatherForecastNotifierProvider.notifier)
              .loadForecastByCoordinates(weather.latitude, weather.longitude);
        },
      );
    } catch (error, stackTrace) {
      state = AsyncValue.error(error, stackTrace);
    }
  }

  /// 현재 날씨 데이터 새로고침
  ///
  /// 마지막으로 조회한 위치의 날씨 정보를 다시 가져옵니다.
  ///
  /// **동작 과정:**
  /// - 현재 상태에서 좌표 추출
  /// - 해당 좌표로 API 재호출
  Future<void> refreshWeather() async {
    final currentWeather = state.valueOrNull;
    if (currentWeather == null) return;

    // 기존 좌표를 사용하여 데이터 갱신
    await loadWeatherByCoordinates(
      currentWeather.latitude,
      currentWeather.longitude,
    );
  }

  /// 날씨 상태 초기화
  ///
  /// 현재 날씨 데이터를 클리어합니다.
  void clearWeather() {
    state = const AsyncValue.data(null);
  }
}

///  Weather Forecast State Provider
///
///     .
///        .
@Riverpod(keepAlive: true)
class WeatherForecastNotifier extends _$WeatherForecastNotifier {
  ///  :
  @override
  FutureOr<List<WeatherForecast>> build() async {
    return [];
  }

  ///
  ///
  /// [location]
  ///
  /// ** :**
  /// - 7
  /// -
  Future<void> loadForecastByLocation(String location) async {
    state = const AsyncValue.loading();

    try {
      final repository = ref.read(weatherRepositoryProvider);
      final result = await repository.getWeatherForecast(location);

      result.fold(
        (failure) {
          state = AsyncValue.error(failure.message, StackTrace.current);
        },
        (forecast) {
          state = AsyncValue.data(forecast);
        },
      );
    } catch (error, stackTrace) {
      state = AsyncValue.error(error, stackTrace);
    }
  }

  ///
  ///
  /// [latitude]
  /// [longitude]
  Future<void> loadForecastByCoordinates(
    double latitude,
    double longitude,
  ) async {
    state = const AsyncValue.loading();

    try {
      final repository = ref.read(weatherRepositoryProvider);
      final result = await repository.getWeatherForecastByCoordinates(
        latitude,
        longitude,
      );

      result.fold(
        (failure) {
          state = AsyncValue.error(failure.message, StackTrace.current);
        },
        (forecast) {
          state = AsyncValue.data(forecast);
        },
      );
    } catch (error, stackTrace) {
      state = AsyncValue.error(error, stackTrace);
    }
  }

  ///
  ///
  ///     ,     .
  Future<void> refreshForecast() async {
    final currentState = state.valueOrNull;
    if (currentState == null || currentState.isEmpty) return;

    //
    final currentWeather = ref.read(currentWeatherProvider).valueOrNull;
    if (currentWeather != null) {
      await loadForecastByCoordinates(
        currentWeather.latitude,
        currentWeather.longitude,
      );
    }
  }

  ///
  void clearForecast() {
    state = const AsyncValue.data([]);
  }
}

///  Weather Search History Provider
///
///     .
///          .
@Riverpod()
class WeatherSearchHistory extends _$WeatherSearchHistory {
  static const int _maxHistoryCount = 10; //

  ///  :
  @override
  List<String> build() {
    return [];
  }

  ///
  ///
  /// [location]
  ///
  /// ** :**
  /// -  10
  /// -
  void addSearchHistory(String location) {
    final currentHistory = [...state];

    //
    currentHistory.remove(location);

    //
    currentHistory.insert(0, location);

    //
    if (currentHistory.length > _maxHistoryCount) {
      currentHistory.removeRange(_maxHistoryCount, currentHistory.length);
    }

    state = currentHistory;
  }

  ///
  void removeSearchHistory(String location) {
    state = state.where((item) => item != location).toList();
  }

  ///
  void clearSearchHistory() {
    state = [];
  }
}

///  Weather Unit Preferences Provider
///
///     .
/// (: /, : m/s, km/h, mph )
@Riverpod()
class WeatherUnitPreferences extends _$WeatherUnitPreferences {
  @override
  WeatherUnits build() {
    return const WeatherUnits();
  }

  ///
  void setTemperatureUnit(TemperatureUnit unit) {
    state = state.copyWith(temperatureUnit: unit);
  }

  ///
  void setWindSpeedUnit(WindSpeedUnit unit) {
    state = state.copyWith(windSpeedUnit: unit);
  }

  ///
  void setPressureUnit(PressureUnit unit) {
    state = state.copyWith(pressureUnit: unit);
  }
}

///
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

///
enum TemperatureUnit {
  celsius('°C'),
  fahrenheit('°F');

  const TemperatureUnit(this.symbol);
  final String symbol;
}

///
enum WindSpeedUnit {
  metersPerSecond('m/s'),
  kilometersPerHour('km/h'),
  milesPerHour('mph');

  const WindSpeedUnit(this.symbol);
  final String symbol;
}

///
enum PressureUnit {
  hectopascal('hPa'),
  millibar('mbar'),
  inchesOfMercury('inHg');

  const PressureUnit(this.symbol);
  final String symbol;
}
