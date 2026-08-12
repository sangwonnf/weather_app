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
            final eupmyeondong =
                [
                      structure['level3'],
                      structure['level4A'],
                      structure['level4LC'],
                    ]
                    .map((value) => value?.toString().trim() ?? '')
                    .firstWhere((value) => value.isNotEmpty, orElse: () => '');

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

  ///    VWorld  (  )
  static Future<List<Map<String, dynamic>>> searchAddresses(
    String query,
  ) async {
    final trimmedQuery = query.trim();
    if (trimmedQuery.isEmpty) return const [];

    try {
      const apiKey = String.fromEnvironment('VWORLD_API_KEY');
      if (apiKey.isEmpty) {
        print(' VWorld API key is not configured');
        return const [];
      }

      Future<List<Map<String, dynamic>>> search({
        required String type,
        String? category,
      }) async {
        final parameters = <String, String>{
          'service': 'search',
          'request': 'search',
          'version': '2.0',
          'crs': 'EPSG:4326',
          'format': 'json',
          'type': type,
          'query': trimmedQuery,
          'size': '5',
          'page': '1',
          'key': apiKey,
        };
        if (category != null) parameters['category'] = category;

        final uri = Uri.https('api.vworld.kr', '/req/search', parameters);
        final response = await http
            .get(uri)
            .timeout(const Duration(seconds: 10));
        if (response.statusCode != 200) return const [];

        final jsonData = json.decode(response.body) as Map<String, dynamic>;
        final responseData = jsonData['response'] as Map<String, dynamic>?;
        if (responseData?['status'] != 'OK') return const [];

        final result = responseData?['result'] as Map<String, dynamic>?;
        final items = result?['items'] as List<dynamic>?;
        if (items == null || items.isEmpty) return const [];

        return [
          for (final rawItem in items)
            if (rawItem is Map<String, dynamic>)
              if (_mapSearchResult(rawItem) case final result?) result,
        ];
      }

      final searchResults = await Future.wait([
        search(type: 'address', category: 'road'),
        search(type: 'address', category: 'parcel'),
        search(type: 'place'),
      ]);
      final candidates = searchResults.expand((results) => results).toList();
      final uniqueCandidates = <String, Map<String, dynamic>>{};
      for (final candidate in candidates) {
        final key = '${candidate['latitude']},${candidate['longitude']}';
        uniqueCandidates[key] = candidate;
      }

      final resolvedCandidates = await Future.wait(
        uniqueCandidates.values.take(15).map((candidate) async {
          final administrativeAddress = await getAddressFromCoordinates(
            latitude: candidate['latitude'] as double,
            longitude: candidate['longitude'] as double,
          );
          if (!_isEupmyeondong(administrativeAddress)) return null;

          return {...candidate, 'address': administrativeAddress};
        }),
      );

      final uniqueAddresses = <String, Map<String, dynamic>>{};
      for (final candidate
          in resolvedCandidates.whereType<Map<String, dynamic>>()) {
        final address = candidate['address'] as String;
        uniqueAddresses.putIfAbsent(address, () => candidate);
      }
      return uniqueAddresses.values.take(5).toList();
    } catch (e) {
      print('    : $e');
      return const [];
    }
  }

  ///    VWorld  (  )
  static Future<Map<String, dynamic>?> getCoordinatesFromAddress(
    String query,
  ) async {
    final results = await searchAddresses(query);
    return results.isEmpty ? null : results.first;
  }

  static Map<String, dynamic>? _mapSearchResult(Map<String, dynamic> item) {
    final point = item['point'] as Map<String, dynamic>?;
    final latitude = double.tryParse(point?['y']?.toString() ?? '');
    final longitude = double.tryParse(point?['x']?.toString() ?? '');
    if (latitude == null || longitude == null) return null;

    final addressData = item['address'] as Map<String, dynamic>?;
    final address =
        addressData?['road']?.toString() ??
        addressData?['parcel']?.toString() ??
        item['title']?.toString() ??
        '';
    if (address.isEmpty) return null;

    return {'latitude': latitude, 'longitude': longitude, 'address': address};
  }

  static bool _isEupmyeondong(String? address) {
    if (address == null || address.trim().isEmpty) return false;
    final lastPart = address.trim().split(RegExp(r'\s+')).last;
    return lastPart.endsWith('읍') ||
        lastPart.endsWith('면') ||
        lastPart.endsWith('동');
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
