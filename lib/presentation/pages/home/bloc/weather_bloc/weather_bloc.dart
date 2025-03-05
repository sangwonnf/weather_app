import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:weather_app/common/utils/logger.dart';
import 'package:weather_app/domain/usecase/home.usecase.dart';
import 'package:weather_app/domain/usecase/weather/get_weather.usecase.dart';

import '../../../../../common/utils/constants.dart';
import '../../../../../common/utils/error.response.dart';
import '../../../../../domain/model/common/result.dart';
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
    emit(state.copyWith(status: Status.loading));

    String lat = event.lat;
    String long = event.long;

    Result<WeatherResult> response = await _homeUsecase.execute(usecase: GetWeatherUsecase(lat, long));
    CustomLogger.logger.i(response);

    response.when(
      success: (data) {
        emit(state.copyWith(
          status: Status.success,
          weatherResult: data,
        ));
      },
      failure: (ErrorResponse error) {
        emit(state.copyWith(
          status: Status.error,
        ));
      },
    );
   /// 에러 부분 재정의 및 구현해야됨
  }
}
