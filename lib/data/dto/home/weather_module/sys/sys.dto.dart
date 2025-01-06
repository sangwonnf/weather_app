

import 'package:flutter/foundation.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'sys.dto.freezed.dart';
part 'sys.dto.g.dart';

@freezed
class SysDto with _$SysDto {
  const factory SysDto({
    @Default(-1) int type,
    @Default(-1) int id,
    @Default('') String country,
    @Default(-1) int sunrise,
    @Default(-1) int sunset,
  }) = _SysDto;

  factory SysDto.fromJson(Map<String, dynamic> json) => _$SysDtoFromJson(json);
}