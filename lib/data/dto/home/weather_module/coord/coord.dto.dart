import 'package:flutter/foundation.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'coord.dto.freezed.dart';
part 'coord.dto.g.dart';

@freezed
class CoordDto with _$CoordDto {
  const factory CoordDto({
    @Default(-1) double lon,
    @Default(-1) double lat,
  }) = _CoordDto;

  factory CoordDto.fromJson(Map<String, dynamic> json) => _$CoordDtoFromJson(json);
}