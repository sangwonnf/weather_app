

import 'package:flutter/foundation.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'main.dto.freezed.dart';
part 'main.dto.g.dart';

@freezed
class MainDto with _$MainDto {
  const factory MainDto({
    @Default(-1) double temp,
    @Default(-1) double feelsLike,
    @Default(-1) double tempMin,
    @Default(-1) double tempMax,
    @Default(-1) int pressure,
    @Default(-1) int humidity,
    @Default(-1) int seaLevel,
    @Default(-1) int grndLevel,
  }) = _MainDto;

  factory MainDto.fromJson(Map<String, dynamic> json) => _$MainDtoFromJson(json);
}