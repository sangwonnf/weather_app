import 'package:dartz/dartz.dart';
import '../../../../shared/errors/failures.dart';
import '../entities/weather.dart';
import '../entities/weather_forecast.dart';

abstract class WeatherRepository {
  Future<Either<Failure, Weather>> getCurrentWeather(
    String location, {
    bool forceRefresh = false,
  });
  Future<Either<Failure, List<WeatherForecast>>> getWeatherForecast(
    String location, {
    bool forceRefresh = false,
  });
  Future<Either<Failure, Weather>> getCurrentWeatherByCoordinates(
    double lat,
    double lon, {
    String? address,
    bool forceRefresh = false,
  });
  Future<Either<Failure, List<WeatherForecast>>> getWeatherForecastByCoordinates(
    double lat,
    double lon, {
    bool forceRefresh = false,
  });

  /// 현재 위치(GPS) 날씨 조회
  Future<Either<Failure, Weather>> getCurrentLocationWeather({
    bool forceRefresh = false,
  });
}
