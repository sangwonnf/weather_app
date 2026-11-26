import 'package:dartz/dartz.dart';
import '../../../../shared/errors/failures.dart';
import '../../../../shared/errors/exceptions.dart';
import '../../domain/entities/weather.dart';
import '../../domain/entities/weather_forecast.dart';
import '../../domain/repositories/weather_repository.dart';
import '../services/real_weather_service.dart';
import '../services/location_service.dart';
import '../../../../core/utils/logger_utils.dart';
import '../../../../shared/location/location.dart';

/// 날씨 데이터 저장소 구현체
///
/// 로컬 데이터 소스와 외부 API를 통해 날씨 정보를 관리합니다.
/// 모든 메서드는 Either 타입을 반환하여 에러 안전성을 보장합니다.
class WeatherRepositoryImpl implements WeatherRepository {
  final LocationService locationService;
  final RealWeatherService weatherService;

  const WeatherRepositoryImpl({
    required this.locationService,
    required this.weatherService,
  });

  static Failure _mapExceptionToFailure(Object error) {
    if (error is PermissionException) {
      return PermissionFailure(message: error.message);
    }
    if (error is LocationException) {
      return LocationFailure(message: error.message);
    }
    if (error is ValidationException) {
      return ValidationFailure(message: error.message, errors: error.errors);
    }
    if (error is CacheException) {
      return CacheFailure(message: error.message);
    }
    if (error is ServerException) {
      return ServerFailure(message: error.message, statusCode: error.statusCode);
    }
    if (error is NetworkException) {
      return NetworkFailure(message: error.message);
    }
    return const UnknownFailure();
  }

  /// 지역명으로 현재 날씨 조회
  ///
  /// [location] 조회할 지역명 (예: "서울", "부산")
  ///
  /// 로컬 데이터 소스에서 날씨 정보를 가져옵니다.
  /// 실패 시 적절한 Failure 타입을 반환합니다.
  @override
  Future<Either<Failure, Weather>> getCurrentWeather(
    String location, {
    bool forceRefresh = false,
  }) async {
    try {
      LoggerUtils.info(
        '지역별 날씨 조회 시작',
        data: {
          'hasLocation': location.trim().isNotEmpty,
          'forceRefresh': forceRefresh,
        },
      );

      final isCurrentLocationQuery = location.trim().isEmpty;
      final AddressedLocation? locationInfo = isCurrentLocationQuery
          ? await locationService.getCurrentLocationInfo()
          : await locationService.getCoordinatesFromAddress(location);
      if (locationInfo == null) {
        return const Left(LocationFailure());
      }

      final weather = await weatherService.getWeatherForCoordinates(
        latitude: locationInfo.latitude,
        longitude: locationInfo.longitude,
        address: locationInfo.address,
        forceRefresh: forceRefresh,
      );
      if (weather == null) {
        return const Left(NetworkFailure());
      }

      LoggerUtils.info('지역별 날씨 조회 성공');
      return Right(weather);
    } catch (e, stackTrace) {
      LoggerUtils.error(
        '지역별 날씨 조회 중 에러 발생',
        error: e,
        stackTrace: stackTrace,
      );
      return Left(_mapExceptionToFailure(e));
    }
  }

  /// 지역명으로 날씨 예보 조회
  ///
  /// [location] 조회할 지역명
  ///
  /// 5일간의 날씨 예보 정보를 가져옵니다.
  @override
  Future<Either<Failure, List<WeatherForecast>>> getWeatherForecast(
    String location, {
    bool forceRefresh = false,
  }) async {
    try {
      LoggerUtils.info(
        '지역별 날씨 예보 조회 시작',
        data: {
          'hasLocation': location.trim().isNotEmpty,
          'forceRefresh': forceRefresh,
        },
      );

      final AddressedLocation? locationInfo = location.trim().isEmpty
          ? await locationService.getCurrentLocationInfo()
          : await locationService.getCoordinatesFromAddress(location);
      if (locationInfo == null) {
        return const Left(LocationFailure());
      }

      final forecast = await weatherService.getDailyForecastForCoordinates(
        latitude: locationInfo.latitude,
        longitude: locationInfo.longitude,
        forceRefresh: forceRefresh,
      );

      LoggerUtils.info(
        '지역별 날씨 예보 조회 성공',
        data: {'dayCount': forecast.length},
      );
      return Right(forecast);
    } catch (e, stackTrace) {
      LoggerUtils.error(
        '지역별 날씨 예보 조회 중 에러 발생',
        error: e,
        stackTrace: stackTrace,
      );
      return Left(_mapExceptionToFailure(e));
    }
  }

  /// 좌표로 현재 날씨 조회
  ///
  /// [lat] 위도
  /// [lon] 경도
  ///
  /// GPS 좌표를 이용한 정확한 위치의 날씨 정보를 가져옵니다.
  @override
  Future<Either<Failure, Weather>> getCurrentWeatherByCoordinates(
    double lat,
    double lon, {
    String? address,
    bool forceRefresh = false,
  }) async {
    try {
      LoggerUtils.info(
        '좌표별 날씨 조회 시작',
        data: {
          'addressProvided': address?.isNotEmpty == true,
          'forceRefresh': forceRefresh,
        },
      );

      final weather = await weatherService.getWeatherForCoordinates(
        latitude: lat,
        longitude: lon,
        address: address,
        forceRefresh: forceRefresh,
      );
      if (weather == null) {
        return const Left(NetworkFailure());
      }

      LoggerUtils.info('좌표별 날씨 조회 성공');
      return Right(weather);
    } catch (e, stackTrace) {
      LoggerUtils.error(
        '좌표별 날씨 조회 중 에러 발생',
        error: e,
        stackTrace: stackTrace,
      );
      return Left(_mapExceptionToFailure(e));
    }
  }

  /// 좌표로 날씨 예보 조회
  ///
  /// [lat] 위도
  /// [lon] 경도
  ///
  /// GPS 좌표를 이용한 5일 날씨 예보를 가져옵니다.
  @override
  Future<Either<Failure, List<WeatherForecast>>> getWeatherForecastByCoordinates(
    double lat,
    double lon, {
    bool forceRefresh = false,
  }) async {
    try {
      LoggerUtils.info(
        '좌표별 날씨 예보 조회 시작',
        data: {'forceRefresh': forceRefresh},
      );

      final forecast = await weatherService.getDailyForecastForCoordinates(
        latitude: lat,
        longitude: lon,
        forceRefresh: forceRefresh,
      );

      LoggerUtils.info(
        '좌표별 날씨 예보 조회 성공',
        data: {'dayCount': forecast.length},
      );
      return Right(forecast);
    } catch (e, stackTrace) {
      LoggerUtils.error(
        '좌표별 날씨 예보 조회 중 에러 발생',
        error: e,
        stackTrace: stackTrace,
      );
      return Left(_mapExceptionToFailure(e));
    }
  }

  /// GPS 기반 현재 위치 날씨 조회
  ///
  /// 사용자의 현재 위치를 기반으로 실시간 날씨 정보를 가져옵니다.
  /// 위치 권한과 네트워크 연결이 필요합니다.
  @override
  Future<Either<Failure, Weather>> getCurrentLocationWeather({
    bool forceRefresh = false,
  }) async {
    try {
      LoggerUtils.info(
        '현재 위치 기반 날씨 조회 시작',
        data: {'forceRefresh': forceRefresh},
      );

      final weather = await weatherService.getCurrentLocationWeather(
        forceRefresh: forceRefresh,
      );

      if (weather != null) {
        LoggerUtils.info('현재 위치 날씨 조회 성공');
        return Right(weather);
      } else {
        LoggerUtils.warning('현재 위치 날씨 조회 실패: null 반환');
        return const Left(LocationFailure());
      }
    } catch (e, stackTrace) {
      LoggerUtils.error(
        '현재 위치 날씨 조회 중 에러 발생',
        error: e,
        stackTrace: stackTrace,
      );
      return Left(_mapExceptionToFailure(e));
    }
  }
}
