import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:weather_app/common/utils/logger.dart';

import '../../../../../common/utils/constants.dart';

part 'location_event.dart';

part 'location_state.dart';

part 'location_bloc.freezed.dart';

class LocationBloc extends Bloc<LocationEvent, LocationState> {
  LocationBloc() : super(LocationState()) {
    on<GetCurrentLocation>(getCurrentLocation);
  }

  ///현재위치 가져오기
  Future<void> getCurrentLocation(
    GetCurrentLocation event,
    Emitter<LocationState> emit,
  ) async {
    emit(state.copyWith(status: Status.loading));

    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      emit(state.copyWith(status: Status.error));
      CustomLogger.logger.e('위치정보 허용안함');
      return;
    }

    LocationPermission permission = await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        emit(state.copyWith(status: Status.error));
        CustomLogger.logger.e('위치 권한이 거부되었습니다.');
        return;
      }
    }

    //현재 위치 구하기
    Position position = await Geolocator.getCurrentPosition();
    final address =
        await getAddressFromLatLon(position.latitude, position.longitude);

    emit(state.copyWith(
      status: Status.success,
      latitude: position.latitude,
      longitude: position.longitude,
      address: address,
    ));

    CustomLogger.logger.d('위도 / 경도 => ${position.latitude} / ${position.longitude}');
  }

  /// 위경도를 주소로 변환 메서드
  Future<String> getAddressFromLatLon(double latitude, double longitude) async {
    try {
      List<Placemark> placeMarks =
          await placemarkFromCoordinates(latitude, longitude);
      if (placeMarks.isNotEmpty) {
        Placemark place = placeMarks.first;
        CustomLogger.logger.d('Address => ${place.street}');

        return place.street.toString(); //TODO: 주소를 알맞게 잘라서 사용해야됨..
      } else {
        return '';
      }
    } catch (e) {
      CustomLogger.logger.e('getAddressFromLatLon - error => $e');
      return '';
    }
  }
}
