import 'package:flutter/foundation.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:weather_app/data/dto/home/weather_module/weather/weather.dto.dart';

import '../clouds/clouds.dto.dart';
import '../coord/coord.dto.dart';
import '../main/main.dto.dart';
import '../sys/sys.dto.dart';
import '../wind/wind.dto.dart';

part 'weather_result.dto.freezed.dart';

part 'weather_result.dto.g.dart';

@freezed
class WeatherResultDto with _$WeatherResultDto {
  const factory WeatherResultDto({
    @Default(CoordDto()) CoordDto coord,
    @Default(<WeatherDto>[]) List<WeatherDto> weather,
    @Default('') String base,
    @Default(MainDto()) MainDto main,
    @Default(-1) int visibility,
    @Default(WindDto()) WindDto wind,
    @Default(CloudsDto()) CloudsDto clouds,
    @Default(-1) int dt,
    @Default(SysDto()) SysDto sys,
    @Default(-1) int timezone,
    @Default(-1) int id,
    @Default('') String name,
    @Default(-1) int cod,
    @Default('') String message,
  }) = _WeatherDto;

  factory WeatherResultDto.fromJson(Map<String, dynamic> json) =>
      _$WeatherResultDtoFromJson(json);
}
