import 'package:flutter/foundation.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'wind.dto.freezed.dart';
part 'wind.dto.g.dart';

@freezed
class WindDto with _$WindDto {
  const factory WindDto({
    @Default(-1) double speed,
    @Default(-1) int deg,
    @Default(-1) double gust,
  }) = _WindDto;

  factory WindDto.fromJson(Map<String, dynamic> json) => _$WindDtoFromJson(json);
}