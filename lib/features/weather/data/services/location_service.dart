import 'dart:convert';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

///
///
///    //
class LocationService {
  ///
  static Future<bool> requestLocationPermission() async {
    bool serviceEnabled;
    LocationPermission permission;

    //
    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      print('    .');
      return false;
    }

    //
    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        print('   .');
        return false;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      print('    .');
      return false;
    }

    return true;
  }

  ///   GPS
  static Future<Position?> getCurrentPosition() async {
    try {
      //
      final hasPermission = await requestLocationPermission();
      if (!hasPermission) return null;

      print('     ... ( 15)');

      try {
        //     ( ,   )
        final position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.best,
          timeLimit: const Duration(seconds: 15),
          forceAndroidLocationManager: false, // Google Play Services
        );

        print('    : ${position.latitude}, ${position.longitude}');
        print('  : ${position.accuracy}m, : ${position.timestamp}');
        return position;
      } catch (e) {
        print('   ,    : $e');

        //
        final lastPosition = await Geolocator.getLastKnownPosition();
        if (lastPosition != null) {
          print('   : ${lastPosition.latitude}, ${lastPosition.longitude}');
          return lastPosition;
        }

        throw e;
      }
    } catch (e) {
      print('    : $e');
      return null;
    }
  }

  ///  GPS  //
  ///
  /// VWorld Reverse Geocoding API
  static Future<String?> getAddressFromCoordinates({
    required double latitude,
    required double longitude,
  }) async {
    try {
      //  VWorld Reverse Geocoding API
      const baseUrl = 'https://api.vworld.kr/req/address';
      const apiKey = String.fromEnvironment('VWORLD_API_KEY');
      if (apiKey.isEmpty) {
        print(' VWorld API key is not configured');
        return null;
      }

      final uri = Uri.parse(baseUrl).replace(
        queryParameters: {
          'service': 'address',
          'request': 'getAddress',
          'version': '2.0',
          'crs': 'epsg:4326',
          'point': '${longitude},${latitude}', // ,
          'format': 'json',
          'type': 'both',
          'zipcode': 'true',
          'simple': 'false',
          'key': apiKey,
        },
      );

      final logUri = uri.replace(
        queryParameters: {...uri.queryParameters, 'key': '***'},
      );
      print(' VWorld Reverse Geocoding : $logUri');

      final response = await http.get(uri).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final jsonData = json.decode(response.body);

        if (jsonData['response']['status'] == 'OK') {
          final result = jsonData['response']['result'];
          if (result != null && result.isNotEmpty) {
            final firstResult = result[0];
            final structure = firstResult['structure'];

            //  //
            final sido = structure['level1'] ?? '';
            final sigungu = structure['level2'] ?? '';
            final eupmyeondong = structure['level3'] ?? '';

            final address = '$sido $sigungu $eupmyeondong'.trim();
            print('  : $address');
            return address;
          }
        }
      }

      print('   ');
      return null;
    } catch (e) {
      print('   : $e');
      return null;
    }
  }

  ///    //   ( )
  static Future<Map<String, dynamic>?> getCurrentLocationInfo() async {
    try {
      //   GPS
      final position = await getCurrentPosition();
      if (position == null) return null;

      //
      final address = await getAddressFromCoordinates(
        latitude: position.latitude,
        longitude: position.longitude,
      );

      return {
        'latitude': position.latitude,
        'longitude': position.longitude,
        'address': address ?? '현재 위치',
        'accuracy': position.accuracy,
        'timestamp': position.timestamp,
      };
    } catch (e) {
      print('     : $e');
      return null;
    }
  }
}
