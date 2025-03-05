import 'package:weather_app/common/common.dart';
import 'package:weather_app/domain/model/weather_module/weather_result/weather_result.model.dart';
import 'package:weather_app/domain/repository/home_repository.dart';
import 'package:weather_app/domain/usecase/remote/remote.usecase.dart';

import '../../model/common/result.dart';

class GetWeatherUsecase implements RemoteUsecase<HomeRepository> {
  final String lat;
  final String long;

  GetWeatherUsecase(this.lat, this.long);

  @override
  Future<Result<WeatherResult>> call(HomeRepository repository) async {
    final result = await repository.fetchWeather(lat, long);
    return (result.cod == 200)
        ? Result.success(result)
        : Result.failure(ErrorResponse(
            status: 'error',
            code: result.cod.toString(),
            message: result.message,
          ));
  }
}
