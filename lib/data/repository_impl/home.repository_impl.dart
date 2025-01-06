import 'package:weather_app/data/data_source/remote/home.api.dart';
import 'package:weather_app/data/mapper/weather_mapper.dart';
import 'package:weather_app/domain/model/weather_module/weather_result/weather_result.model.dart';
import 'package:weather_app/domain/repository/home_repository.dart';

class HomeRespositoryImpl implements HomeRepository {
  final HomeApi _homeApi;

  HomeRespositoryImpl(this._homeApi);

  @override
  Future<WeatherResult> fetchWeather(String lat, String long) async {
   final response = await _homeApi.fetchWeather('36.4323', '127.3873', 'c2671da24ff1716aaa0f267de927fca9');
   return response.toModel();
  }
}