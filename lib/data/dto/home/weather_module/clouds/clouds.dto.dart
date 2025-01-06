import 'package:flutter/foundation.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'clouds.dto.freezed.dart';
part 'clouds.dto.g.dart';

@freezed
class CloudsDto with _$CloudsDto {
  const factory CloudsDto({
    @Default(-1) int all,
  }) = _CloudsDto;

  factory CloudsDto.fromJson(Map<String, dynamic> json) => _$CloudsDtoFromJson(json);
}