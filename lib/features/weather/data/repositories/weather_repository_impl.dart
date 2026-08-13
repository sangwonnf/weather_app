import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/errors/exceptions.dart';
import '../../domain/entities/weather.dart';
import '../../domain/entities/weather_forecast.dart';
import '../../domain/repositories/weather_repository.dart';
import '../datasources/weather_local_datasource.dart';
import '../services/real_weather_service.dart';
import '../services/korea_weather_service.dart';
import '../services/location_service.dart';
import '../../../../core/utils/logger_utils.dart';

/// 날씨 데이터 저장소 구현체
///
/// 로컬 데이터 소스와 외부 API를 통해 날씨 정보를 관리합니다.
/// 모든 메서드는 Either 타입을 반환하여 에러 안전성을 보장합니다.
class WeatherRepositoryImpl implements WeatherRepository {
  final WeatherLocalDataSource localDataSource;

  const WeatherRepositoryImpl({required this.localDataSource});

  /// 지역명으로 현재 날씨 조회
  ///
  /// [location] 조회할 지역명 (예: "서울", "부산")
  ///
  /// 로컬 데이터 소스에서 날씨 정보를 가져옵니다.
  /// 실패 시 적절한 Failure 타입을 반환합니다.
  @override
  Future<Either<Failure, Weather>> getCurrentWeather(String location) async {
    try {
      LoggerUtils.info('지역별 날씨 조회 시작: $location');

      final locationInfo = location.trim().isEmpty
          ? await LocationService.getCurrentLocationInfo()
          : await LocationService.getCoordinatesFromAddress(location);
      if (locationInfo == null) {
        return Left(NetworkFailure(message: '$location 위치를 찾을 수 없습니다.'));
      }

      final weather = await RealWeatherService.getWeatherForCoordinates(
        latitude: locationInfo['latitude'] as double,
        longitude: locationInfo['longitude'] as double,
        address: locationInfo['address'] as String?,
      );
      if (weather == null) {
        return Left(NetworkFailure(message: '$location 날씨를 불러올 수 없습니다.'));
      }

      LoggerUtils.info('지역별 날씨 조회 성공: $location');
      return Right(weather);
    } on CacheException catch (e, stackTrace) {
      LoggerUtils.error(
        '캐시 에러 발생: $location',
        error: e,
        stackTrace: stackTrace,
      );
      return Left(CacheFailure(message: e.message));
    } on NetworkException catch (e, stackTrace) {
      LoggerUtils.error(
        '네트워크 에러 발생: $location',
        error: e,
        stackTrace: stackTrace,
      );
      return Left(NetworkFailure(message: e.message));
    } on ServerException catch (e, stackTrace) {
      LoggerUtils.error(
        '서버 에러 발생: $location',
        error: e,
        stackTrace: stackTrace,
      );
      return Left(ServerFailure(message: e.message, statusCode: e.statusCode));
    } catch (e, stackTrace) {
      LoggerUtils.error(
        '예상치 못한 에러 발생: $location',
        error: e,
        stackTrace: stackTrace,
      );
      return Left(UnknownFailure(message: 'An unexpected error occurred: $e'));
    }
  }

  /// 지역명으로 날씨 예보 조회
  ///
  /// [location] 조회할 지역명
  ///
  /// 5일간의 날씨 예보 정보를 가져옵니다.
  @override
  Future<Either<Failure, List<WeatherForecast>>> getWeatherForecast(
    String location,
  ) async {
    try {
      LoggerUtils.info('지역별 날씨 예보 조회 시작: $location');

      final locationInfo = location.trim().isEmpty
          ? await LocationService.getCurrentLocationInfo()
          : await LocationService.getCoordinatesFromAddress(location);
      if (locationInfo == null) {
        return Left(NetworkFailure(message: '$location 위치를 찾을 수 없습니다.'));
      }

      final forecast = await KoreaWeatherService.getForecast(
        latitude: locationInfo['latitude'] as double,
        longitude: locationInfo['longitude'] as double,
      );

      LoggerUtils.info('지역별 날씨 예보 조회 성공: $location (${forecast.length}일)');
      return Right(forecast);
    } on CacheException catch (e, stackTrace) {
      LoggerUtils.error(
        '캐시 에러 발생 (예보): $location',
        error: e,
        stackTrace: stackTrace,
      );
      return Left(CacheFailure(message: e.message));
    } on NetworkException catch (e, stackTrace) {
      LoggerUtils.error(
        '네트워크 에러 발생 (예보): $location',
        error: e,
        stackTrace: stackTrace,
      );
      return Left(NetworkFailure(message: e.message));
    } on ServerException catch (e, stackTrace) {
      LoggerUtils.error(
        '서버 에러 발생 (예보): $location',
        error: e,
        stackTrace: stackTrace,
      );
      return Left(ServerFailure(message: e.message, statusCode: e.statusCode));
    } catch (e, stackTrace) {
      LoggerUtils.error(
        '예상치 못한 에러 발생 (예보): $location',
        error: e,
        stackTrace: stackTrace,
      );
      return Left(UnknownFailure(message: 'An unexpected error occurred: $e'));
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
    double lon,
  ) async {
    try {
      LoggerUtils.info('좌표별 날씨 조회 시작: ($lat, $lon)');

      final weather = await RealWeatherService.getWeatherForCoordinates(
        latitude: lat,
        longitude: lon,
      );
      if (weather == null) {
        return Left(NetworkFailure(message: '해당 위치의 날씨를 불러올 수 없습니다.'));
      }

      LoggerUtils.info('좌표별 날씨 조회 성공: ($lat, $lon)');
      return Right(weather);
    } on CacheException catch (e, stackTrace) {
      LoggerUtils.error(
        '캐시 에러 발생 (좌표): ($lat, $lon)',
        error: e,
        stackTrace: stackTrace,
      );
      return Left(CacheFailure(message: e.message));
    } on NetworkException catch (e, stackTrace) {
      LoggerUtils.error(
        '네트워크 에러 발생 (좌표): ($lat, $lon)',
        error: e,
        stackTrace: stackTrace,
      );
      return Left(NetworkFailure(message: e.message));
    } on ServerException catch (e, stackTrace) {
      LoggerUtils.error(
        '서버 에러 발생 (좌표): ($lat, $lon)',
        error: e,
        stackTrace: stackTrace,
      );
      return Left(ServerFailure(message: e.message, statusCode: e.statusCode));
    } catch (e, stackTrace) {
      LoggerUtils.error(
        '예상치 못한 에러 발생 (좌표): ($lat, $lon)',
        error: e,
        stackTrace: stackTrace,
      );
      return Left(UnknownFailure(message: 'An unexpected error occurred: $e'));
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
    double lon,
  ) async {
    try {
      LoggerUtils.info('좌표별 날씨 예보 조회 시작: ($lat, $lon)');

      final forecast = await KoreaWeatherService.getForecast(
        latitude: lat,
        longitude: lon,
      );

      LoggerUtils.info('좌표별 날씨 예보 조회 성공: ($lat, $lon) (${forecast.length}일)');
      return Right(forecast);
    } on CacheException catch (e, stackTrace) {
      LoggerUtils.error(
        '캐시 에러 발생 (좌표 예보): ($lat, $lon)',
        error: e,
        stackTrace: stackTrace,
      );
      return Left(CacheFailure(message: e.message));
    } on NetworkException catch (e, stackTrace) {
      LoggerUtils.error(
        '네트워크 에러 발생 (좌표 예보): ($lat, $lon)',
        error: e,
        stackTrace: stackTrace,
      );
      return Left(NetworkFailure(message: e.message));
    } on ServerException catch (e, stackTrace) {
      LoggerUtils.error(
        '서버 에러 발생 (좌표 예보): ($lat, $lon)',
        error: e,
        stackTrace: stackTrace,
      );
      return Left(ServerFailure(message: e.message, statusCode: e.statusCode));
    } catch (e, stackTrace) {
      LoggerUtils.error(
        '예상치 못한 에러 발생 (좌표 예보): ($lat, $lon)',
        error: e,
        stackTrace: stackTrace,
      );
      return Left(UnknownFailure(message: 'An unexpected error occurred: $e'));
    }
  }

  /// GPS 기반 현재 위치 날씨 조회
  ///
  /// 사용자의 현재 위치를 기반으로 실시간 날씨 정보를 가져옵니다.
  /// 위치 권한과 네트워크 연결이 필요합니다.
  @override
  Future<Either<Failure, Weather>> getCurrentLocationWeather() async {
    try {
      LoggerUtils.info('현재 위치 기반 날씨 조회 시작');

      // 실제 API 호출을 통한 현재 위치 날씨 조회
      final weather = await RealWeatherService.getCurrentLocationWeather();

      if (weather != null) {
        LoggerUtils.info('현재 위치 날씨 조회 성공: ${weather.location}');
        return Right(weather);
      } else {
        LoggerUtils.warning('현재 위치 날씨 조회 실패: null 반환');
        return Left(
          NetworkFailure(
            message: '현재 위치의 날씨를 불러올 수 없습니다.\n\n확인사항:\n• 위치 권한 허용\n• 인터넷 연결 상태',
          ),
        );
      }
    } catch (e, stackTrace) {
      LoggerUtils.error(
        '현재 위치 날씨 조회 중 에러 발생',
        error: e,
        stackTrace: stackTrace,
      );
      return Left(
        NetworkFailure(message: '날씨 조회 중 오류가 발생했습니다.\n\n잠시 후 다시 시도해주세요.'),
      );
    }
  }
}
