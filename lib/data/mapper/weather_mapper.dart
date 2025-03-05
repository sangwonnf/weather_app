import 'package:weather_app/data/dto/home/weather_module/coord/coord.dto.dart';
import 'package:weather_app/data/dto/home/weather_module/sys/sys.dto.dart';
import 'package:weather_app/domain/model/weather_module/main/main.model.dart';
import 'package:weather_app/domain/model/weather_module/weather/weather.model.dart';

import '../../domain/model/weather_module/clouds/clouds.model.dart';
import '../../domain/model/weather_module/coord/coord.model.dart';
import '../../domain/model/weather_module/sys/sys.model.dart';
import '../../domain/model/weather_module/weather_result/weather_result.model.dart';
import '../../domain/model/weather_module/wind/wind.model.dart';
import '../dto/home/weather_module/clouds/clouds.dto.dart';
import '../dto/home/weather_module/main/main.dto.dart';
import '../dto/home/weather_module/weather/weather.dto.dart';
import '../dto/home/weather_module/weather_result/weather_result.dto.dart';
import '../dto/home/weather_module/wind/wind.dto.dart';

extension WeatherResultEx on WeatherResultDto {
  WeatherResult toModel() {
    return WeatherResult(
      coord: coord.toModel(),
      weather: weather.map((dto) => dto.toModel()).toList(),
      base: base,
      main: main.toModel(),
      visibility: visibility,
      wind: wind.toModel(),
      clouds: clouds.toModel(),
      dt: dt,
      sys: sys.toModel(),
      timezone: timezone,
      id: id,
      name: name,
      cod: cod,
      message: message,
    );
  }
}

extension CoordEx on CoordDto {
  Coord toModel() {
    return Coord(
      lon: lon,
      lat: lat,
    );
  }
}

extension WeatherEx on WeatherDto {
  Weather toModel() {
    return Weather(
      id: id,
      main: main,
      description: description,
      icon: icon,
    );
  }
}

extension MainEx on MainDto {
  Main toModel() {
    return Main(
      temp: temp,
      feelsLike: feelsLike,
      tempMin: tempMin,
      tempMax: tempMax,
      pressure: pressure,
      humidity: humidity,
      seaLevel: seaLevel,
      grndLevel: grndLevel,
    );
  }
}

extension WindEx on WindDto {
  Wind toModel() {
    return Wind(
      speed: speed,
      deg: deg,
      gust: gust,
    );
  }
}

extension SysEx on SysDto {
  Sys toModel() {
    return Sys(
      type: type,
      id: id,
      country: '',
      sunrise: sunrise,
      sunset: sunset,
    );
  }
}

extension CloudsEx on CloudsDto {
  Clouds toModel() {
    return Clouds(
      all: all,
    );
  }
}
