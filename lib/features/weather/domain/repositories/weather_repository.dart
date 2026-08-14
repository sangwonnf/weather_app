import 'package:dartz/dartz.dart';
import '../../../../shared/errors/failures.dart';
import '../entities/weather.dart';
import '../entities/weather_forecast.dart';

abstract class WeatherRepository {
  Future<Either<Failure, Weather>> getCurrentWeather(String location);
  Future<Either<Failure, List<WeatherForecast>>> getWeatherForecast(String location);
  Future<Either<Failure, Weather>> getCurrentWeatherByCoordinates(
    double lat,
    double lon, {
    String? address,
  });
  Future<Either<Failure, List<WeatherForecast>>> getWeatherForecastByCoordinates(
    double lat,
    double lon,
  );

  ///        ( API)
  Future<Either<Failure, Weather>> getCurrentLocationWeather();
}
