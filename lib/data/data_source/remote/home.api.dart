import 'package:dio/dio.dart';
import 'package:retrofit/retrofit.dart';
import 'package:weather_app/data/dto/home/weather_module/weather_result/weather_result.dto.dart';

part 'home.api.g.dart';

@RestApi(baseUrl: 'https://api.openweathermap.org')
abstract class HomeApi {
  // 1. abstract 클래스로 인터페이스를 정의
  // 2. Retrofit이 _WeatherApi라는 구현 클래스를 생성
  // 3. WeatherApi를 통해 _WeatherApi의 인스턴스를 생성하여 반환합니다.
  factory HomeApi(Dio dio, {String? baseUrl}) = _HomeApi;

  @GET('/data/2.5/weather?lat={lat}&lon={lon}&appid={appid}')
  Future<WeatherResultDto> fetchWeather(
    @Path('lat') String lat,
    @Path('lon') String lon,
    @Path('appid') String appid,
  );
}
