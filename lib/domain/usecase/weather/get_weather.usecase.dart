import 'package:weather_app/domain/repository/home_repository.dart';
import 'package:weather_app/domain/usecase/remote/remote.usecase.dart';

class GetWeatherUsecase implements RemoteUsecase<HomeRepository>{
  final String lat;
  final String long;
  GetWeatherUsecase(this.lat, this.long);
  
  @override
  Future call(HomeRepository repository) {
    return repository.fetchWeather(lat, long);
   }
}