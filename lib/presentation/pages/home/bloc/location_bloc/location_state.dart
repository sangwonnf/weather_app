part of 'location_bloc.dart';

@freezed
class LocationState with _$LocationState {
  factory LocationState({
    @Default(Status.initial) Status status,
    @Default(-1) double latitude,
    @Default(-1) double longitude,
    @Default('') String address,
    @Default(false) bool isPermission,
  }) = _LocationState;
}