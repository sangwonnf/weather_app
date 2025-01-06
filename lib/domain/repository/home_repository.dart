import 'package:weather_app/domain/repository/repository.dart';

import '../model/weather_module/weather_result/weather_result.model.dart';

abstract class HomeRepository implements Repository {
  Future<WeatherResult> fetchWeather(String lat, String long);
}

