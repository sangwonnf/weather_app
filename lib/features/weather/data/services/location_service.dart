import 'dart:convert';

import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

import '../../../../core/utils/logger_utils.dart';
import '../../../../shared/location/location.dart';

/// Adapter for device location and VWorld geocoding/search APIs.
///
/// SDK objects and decoded maps stop at this boundary. Callers receive only
/// app-owned location values.
class LocationService {
  static const _searchResultLimit = 20;
  static const _searchCandidateLimit = _searchResultLimit * 2;

  final http.Client _client;
  final bool _ownsClient;
  final String _apiKey;

  LocationService({http.Client? client, String? apiKey})
    : _client = client ?? http.Client(),
      _ownsClient = client == null,
      _apiKey = apiKey ?? const String.fromEnvironment('VWORLD_API_KEY');

  void dispose() {
    if (_ownsClient) _client.close();
  }

  Future<bool> requestLocationPermission() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      LoggerUtils.info(
        '위치 서비스 상태 확인',
        tag: 'LOCATION',
        data: {'serviceEnabled': serviceEnabled},
      );
      if (!serviceEnabled) {
        LoggerUtils.warning(
          '위치 서비스가 꺼져 있습니다',
          tag: 'LOCATION',
        );
        return false;
      }

      var permission = await Geolocator.checkPermission();
      LoggerUtils.info(
        '위치 권한 상태 확인',
        tag: 'LOCATION',
        data: {'permission': permission.toString()},
      );
      if (permission == LocationPermission.denied) {
        LoggerUtils.info('위치 권한 요청 시작', tag: 'LOCATION');
        permission = await Geolocator.requestPermission();
        LoggerUtils.info(
          '위치 권한 요청 결과',
          tag: 'LOCATION',
          data: {'permission': permission.toString()},
        );
      }

      final allowed =
          permission != LocationPermission.denied &&
          permission != LocationPermission.deniedForever;
      if (!allowed) {
        LoggerUtils.warning(
          '위치 권한이 허용되지 않았습니다',
          tag: 'LOCATION',
          data: {'permission': permission.toString()},
        );
      }
      return allowed;
    } catch (error, stackTrace) {
      LoggerUtils.error(
        '위치 권한 확인 중 예외 발생',
        tag: 'LOCATION',
        data: {'errorType': error.runtimeType.toString()},
        stackTrace: stackTrace,
      );
      return false;
    }
  }

  Future<ResolvedLocation?> getCurrentLocationInfo() async {
    LoggerUtils.info('현재 위치 조회 시작', tag: 'LOCATION');
    try {
      if (!await requestLocationPermission()) {
        LoggerUtils.warning(
          '현재 위치 조회 중단: 권한 또는 위치 서비스 문제',
          tag: 'LOCATION',
        );
        return null;
      }

      final position = await _getCurrentPosition();
      if (position == null) {
        LoggerUtils.warning(
          '현재 위치 조회 실패: 현재 위치와 마지막 위치가 모두 없습니다',
          tag: 'LOCATION',
        );
        return null;
      }

      LoggerUtils.info(
        '기기 위치 수신 완료',
        tag: 'LOCATION',
        data: {
          'accuracyMeters': position.accuracy,
          'ageSeconds': DateTime.now().difference(position.timestamp).inSeconds,
        },
      );

      final address = await getAddressFromCoordinates(
        latitude: position.latitude,
        longitude: position.longitude,
      );
      LoggerUtils.info(
        '현재 위치 역지오코딩 완료',
        tag: 'LOCATION',
        data: {'addressResolved': address?.isNotEmpty == true},
      );

      final resolvedLocation = ResolvedLocation(
        coordinates: LocationCoordinates(
          latitude: position.latitude,
          longitude: position.longitude,
        ),
        address: address ?? '',
        accuracy: position.accuracy,
        timestamp: position.timestamp,
      );
      LoggerUtils.info(
        '현재 위치 조회 성공',
        tag: 'LOCATION',
        data: {'addressResolved': resolvedLocation.address.isNotEmpty},
      );
      return resolvedLocation;
    } catch (error, stackTrace) {
      LoggerUtils.error(
        '현재 위치 조회 중 예외 발생',
        tag: 'LOCATION',
        data: {'errorType': error.runtimeType.toString()},
        stackTrace: stackTrace,
      );
      return null;
    }
  }

  Future<Position?> _getCurrentPosition() async {
    LoggerUtils.info(
      '현재 위치 센서 조회 시작',
      tag: 'LOCATION',
      data: {'timeLimitSeconds': 15},
    );
    try {
      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.best,
        timeLimit: const Duration(seconds: 15),
        forceAndroidLocationManager: false,
      );
      LoggerUtils.info('현재 위치 센서 조회 성공', tag: 'LOCATION');
      return position;
    } catch (error, stackTrace) {
      LoggerUtils.warning(
        '현재 위치 센서 조회 실패: 마지막 위치로 대체 시도',
        tag: 'LOCATION',
        data: {'errorType': error.runtimeType.toString()},
        stackTrace: stackTrace,
      );
      try {
        final lastKnownPosition = await Geolocator.getLastKnownPosition();
        LoggerUtils.info(
          '마지막 위치 조회 결과',
          tag: 'LOCATION',
          data: {'available': lastKnownPosition != null},
        );
        return lastKnownPosition;
      } catch (fallbackError, fallbackStackTrace) {
        LoggerUtils.error(
          '마지막 위치 조회 중 예외 발생',
          tag: 'LOCATION',
          data: {'errorType': fallbackError.runtimeType.toString()},
          stackTrace: fallbackStackTrace,
        );
        return null;
      }
    }
  }

  Future<String?> getAddressFromCoordinates({
    required double latitude,
    required double longitude,
  }) async {
    if (_apiKey.isEmpty) {
      LoggerUtils.warning(
        'VWorld 역지오코딩 생략: API 키가 설정되지 않았습니다',
        tag: 'VWORLD',
      );
      return null;
    }

    final stopwatch = Stopwatch()..start();
    LoggerUtils.info(
      'VWorld 역지오코딩 요청 시작',
      tag: 'VWORLD',
      data: {'apiKeyConfigured': true},
    );
    try {
      final uri = Uri.https('api.vworld.kr', '/req/address', {
        'service': 'address',
        'request': 'getAddress',
        'version': '2.0',
        'crs': 'epsg:4326',
        'point': '$longitude,$latitude',
        'format': 'json',
        'type': 'both',
        'zipcode': 'true',
        'simple': 'false',
        'key': _apiKey,
      });
      final response = await _client.get(uri).timeout(const Duration(seconds: 10));
      LoggerUtils.info(
        'VWorld 역지오코딩 응답 수신',
        tag: 'VWORLD',
        data: {
          'statusCode': response.statusCode,
          'durationMs': stopwatch.elapsedMilliseconds,
          'responseBytes': response.bodyBytes.length,
        },
      );
      if (response.statusCode != 200) {
        LoggerUtils.warning(
          'VWorld 역지오코딩 실패: HTTP 상태 코드 오류',
          tag: 'VWORLD',
          data: {'statusCode': response.statusCode},
        );
        return null;
      }

      final decoded = json.decode(response.body);
      if (decoded is! Map<String, dynamic>) return null;
      final responseData = decoded['response'];
      if (responseData is! Map<String, dynamic>) {
        LoggerUtils.warning(
          'VWorld 역지오코딩 실패: response 형식 오류',
          tag: 'VWORLD',
        );
        return null;
      }
      final status = responseData['status']?.toString();
      final rawResults = responseData['result'];
      LoggerUtils.info(
        'VWorld 역지오코딩 응답 구조 확인',
        tag: 'VWORLD',
        data: {
          'status': status,
          'resultCount': rawResults is List ? rawResults.length : 0,
        },
      );
      if (status != 'OK') {
        LoggerUtils.warning(
          'VWorld 역지오코딩 실패: API가 요청을 거부했습니다',
          tag: 'VWORLD',
          data: {'status': status},
        );
        return null;
      }

      if (rawResults is! List || rawResults.isEmpty) return null;
      final firstResult = rawResults.first;
      if (firstResult is! Map<String, dynamic>) return null;
      final structure = firstResult['structure'];
      if (structure is! Map<String, dynamic>) return null;

      final eupmyeondong =
          [
                structure['level4A'],
                structure['level4L'],
                structure['level3'],
              ]
              .map((value) => value?.toString().trim() ?? '')
              .firstWhere(
                (value) => _isEupmyeondong(value),
                orElse: () => '',
              );
      final parts = [
        structure['level1']?.toString().trim() ?? '',
        structure['level2']?.toString().trim() ?? '',
        eupmyeondong,
      ].where((value) => value.isNotEmpty).toList();
      final address = parts.join(' ');
      LoggerUtils.info(
        'VWorld 역지오코딩 처리 완료',
        tag: 'VWORLD',
        data: {
          'addressResolved': address.isNotEmpty,
          'durationMs': stopwatch.elapsedMilliseconds,
        },
      );
      return address;
    } catch (error, stackTrace) {
      LoggerUtils.error(
        'VWorld 역지오코딩 중 예외 발생',
        tag: 'VWORLD',
        data: {
          'errorType': error.runtimeType.toString(),
          'durationMs': stopwatch.elapsedMilliseconds,
        },
        stackTrace: stackTrace,
      );
      return null;
    }
  }

  Future<List<LocationSearchResult>> searchAddresses(String query) async {
    final trimmedQuery = query.trim();
    if (trimmedQuery.isEmpty || _apiKey.isEmpty) return const [];

    try {
      Future<List<LocationSearchResult>> search({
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
          'size': '$_searchResultLimit',
          'page': '1',
          'key': _apiKey,
        };
        if (category != null) parameters['category'] = category;

        final response = await _client
            .get(Uri.https('api.vworld.kr', '/req/search', parameters))
            .timeout(const Duration(seconds: 10));
        if (response.statusCode != 200) return const [];

        final decoded = json.decode(response.body);
        if (decoded is! Map<String, dynamic>) return const [];
        final responseData = decoded['response'];
        if (responseData is! Map<String, dynamic> || responseData['status'] != 'OK') {
          return const [];
        }
        final result = responseData['result'];
        if (result is! Map<String, dynamic>) return const [];
        final items = result['items'];
        if (items is! List) return const [];

        return [
          for (final item in items)
            if (item is Map<String, dynamic>)
              if (_mapSearchResult(item) case final mapped?) mapped,
        ];
      }

      final groupedResults = await Future.wait([
        search(type: 'address', category: 'road'),
        search(type: 'address', category: 'parcel'),
        search(type: 'place'),
      ]);
      final candidates = <String, LocationSearchResult>{};
      for (final result in groupedResults.expand((items) => items)) {
        final key = '${result.latitude},${result.longitude}';
        candidates[key] = result;
      }

      final resolved = await Future.wait(
        candidates.values.take(_searchCandidateLimit).map((candidate) async {
          final address = await getAddressFromCoordinates(
            latitude: candidate.latitude,
            longitude: candidate.longitude,
          );
          if (!_isEupmyeondong(address)) return null;
          return LocationSearchResult(
            address: address!,
            coordinates: candidate.coordinates,
          );
        }),
      );

      final uniqueAddresses = <String, LocationSearchResult>{};
      for (final result in resolved.whereType<LocationSearchResult>()) {
        uniqueAddresses.putIfAbsent(result.address, () => result);
      }
      return uniqueAddresses.values.take(_searchResultLimit).toList();
    } catch (_) {
      return const [];
    }
  }

  Future<LocationSearchResult?> getCoordinatesFromAddress(String query) async {
    final results = await searchAddresses(query);
    return results.isEmpty ? null : results.first;
  }

  LocationSearchResult? _mapSearchResult(Map<String, dynamic> item) {
    final point = item['point'];
    if (point is! Map<String, dynamic>) return null;

    final latitude = double.tryParse(point['y']?.toString() ?? '');
    final longitude = double.tryParse(point['x']?.toString() ?? '');
    if (latitude == null || longitude == null) return null;

    final addressData = item['address'];
    final address = addressData is Map<String, dynamic>
        ? addressData['road']?.toString() ?? addressData['parcel']?.toString()
        : item['title']?.toString();
    if (address == null || address.isEmpty) return null;

    return LocationSearchResult(
      address: address,
      coordinates: LocationCoordinates(
        latitude: latitude,
        longitude: longitude,
      ),
    );
  }

  bool _isEupmyeondong(String? address) {
    if (address == null || address.trim().isEmpty) return false;
    final lastPart = address.trim().split(RegExp(r'\s+')).last;
    return lastPart.endsWith('읍') || lastPart.endsWith('면') || lastPart.endsWith('동');
  }
}
