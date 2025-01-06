import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:weather_app/common/utils/logger.dart';
import 'package:weather_app/domain/usecase/home.usecase.dart';
import 'package:weather_app/domain/usecase/weather/get_weather.usecase.dart';

import '../../../../../domain/model/weather_module/weather_result/weather_result.model.dart';

part 'weather_bloc.freezed.dart';

part 'weather_state.dart';

part 'weather_event.dart';

class WeatherBloc extends Bloc<WeatherEvent, WeatherState> {
  late final HomeUsecase _homeUsecase;

  WeatherBloc(this._homeUsecase) : super(WeatherState()) {
    // 이벤트 추가
    on<FetchWeather>(_fetchWeather);
  }

  /// 날씨 API 호출
  Future<void> _fetchWeather(
    FetchWeather event,
    Emitter emit,
  ) async {
    String lat = event.lat;
    String long = event.long;

    final response = await _homeUsecase.execute(
      usecase: GetWeatherUsecase(lat, long),
    );

    CustomLogger.logger.d(response);
  }
}
