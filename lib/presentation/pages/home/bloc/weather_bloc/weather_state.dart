part of 'weather_bloc.dart';

@freezed
class WeatherState with _$WeatherState {
  const factory WeatherState({
    @Default(null) WeatherResult? weatherResult,
  }) = _WeatherState;
}