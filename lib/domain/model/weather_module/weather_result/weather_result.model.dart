import 'package:freezed_annotation/freezed_annotation.dart';
import '../clouds/clouds.model.dart';
import '../coord/coord.model.dart';
import '../main/main.model.dart';
import '../sys/sys.model.dart';
import '../weather/weather.model.dart';
import '../wind/wind.model.dart';

part 'weather_result.model.freezed.dart';

part 'weather_result.model.g.dart';

@freezed
class WeatherResult with _$WeatherResult {
  const factory WeatherResult({
    required Coord coord,
    required List<Weather> weather,
    required String base,
    required Main main,
    required int visibility,
    required Wind wind,
    required Clouds clouds,
    required int dt,
    required Sys sys,
    required int timezone,
    required int id,
    required String name,
    required int cod,
    required String message,
  }) = _Weather;

  factory WeatherResult.fromJson(Map<String, dynamic> json) =>
      _$WeatherResultFromJson(json);
}
