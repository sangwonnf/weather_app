import 'dart:convert';

import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

import '../../../../core/utils/logger_utils.dart';
import '../../../../shared/errors/exceptions.dart';
import '../../../../shared/location/location.dart';
import 'admin_dong_locator.dart';

/// Adapter for device location and VWorld geocoding/search APIs.
///
/// SDK objects and decoded maps stop at this boundary. Callers receive only
/// app-owned location values.
class LocationService {
  static const _searchResultLimit = 20;
  static const _searchCandidateLimit = _searchResultLimit * 2;
  static const _maxReverseGeocodeFallbacks = 5;

  final http.Client _client;
  final bool _ownsClient;
  final String _apiKey;
  final AdminDongLocator _adminDongLocator;

  LocationService({
    http.Client? client,
    String? apiKey,
    AdminDongLocator? adminDongLocator,
  }) : _client = client ?? http.Client(),
       _ownsClient = client == null,
       _apiKey = apiKey ?? const String.fromEnvironment('VWORLD_API_KEY'),
       _adminDongLocator = adminDongLocator ?? AdminDongLocator();

  /// Opens this app's page in the OS settings so a denied location permission
  /// can be granted again.
  Future<bool> openAppSettings() => Geolocator.openAppSettings();

  void dispose() {
    if (_ownsClient) _client.close();
  }

  /// Throws [LocationException] when the device location service is off and
  /// [PermissionException] when permission is denied, so callers can show the
  /// right guidance instead of a generic error.
  Future<void> _ensureLocationAccess() async {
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
        throw const LocationException(message: 'location_service_disabled');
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
        throw PermissionException(
          message: permission == LocationPermission.deniedForever
              ? 'permission_denied_forever'
              : 'permission_denied',
        );
      }
    } on PermissionException {
      rethrow;
    } on LocationException {
      rethrow;
    } catch (error, stackTrace) {
      LoggerUtils.error(
        '위치 권한 확인 중 예외 발생',
        tag: 'LOCATION',
        data: {'errorType': error.runtimeType.toString()},
        stackTrace: stackTrace,
      );
      throw const LocationException(message: 'location_check_failed');
    }
  }

  Future<ResolvedLocation?> getCurrentLocationInfo() async {
    LoggerUtils.info('현재 위치 조회 시작', tag: 'LOCATION');
    try {
      await _ensureLocationAccess();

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
    } on PermissionException {
      rethrow;
    } on LocationException {
      rethrow;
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

  /// Beaches, breakwaters and island shores often sit outside every parcel and
  /// road, so VWorld answers NOT_FOUND. Probe a few nearby points (~300m, ~1km)
  /// before giving up; open sea still resolves to null.
  static const _nearbyProbeOffsetsDeg = [
    (0.003, 0.0),
    (-0.003, 0.0),
    (0.0, 0.0035),
    (0.0, -0.0035),
    (0.009, 0.0),
    (-0.009, 0.0),
    (0.0, 0.011),
    (0.0, -0.011),
  ];

  Future<String?> getAddressFromCoordinates({
    required double latitude,
    required double longitude,
  }) async {
    final exact = await _reverseGeocode(latitude: latitude, longitude: longitude);
    if (!exact.notFound) return exact.address;
    for (final (dLat, dLon) in _nearbyProbeOffsetsDeg) {
      final nearby = await _reverseGeocode(
        latitude: latitude + dLat,
        longitude: longitude + dLon,
        // Rivers and reservoirs still belong to a 행정동; name the original point.
        adminDongPoint: (latitude: latitude, longitude: longitude),
      );
      if (!nearby.notFound) return nearby.address;
    }
    return null;
  }

  Future<({String? address, bool notFound})> _reverseGeocode({
    required double latitude,
    required double longitude,
    ({double latitude, double longitude})? adminDongPoint,
  }) async {
    if (_apiKey.isEmpty) {
      LoggerUtils.warning(
        'VWorld 역지오코딩 생략: API 키가 설정되지 않았습니다',
        tag: 'VWORLD',
      );
      return (address: null, notFound: false);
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
        return (address: null, notFound: false);
      }

      final decoded = json.decode(
        utf8.decode(response.bodyBytes, allowMalformed: true),
      );
      if (decoded is! Map<String, dynamic>) return (address: null, notFound: false);
      final responseData = decoded['response'];
      if (responseData is! Map<String, dynamic>) {
        LoggerUtils.warning(
          'VWorld 역지오코딩 실패: response 형식 오류',
          tag: 'VWORLD',
        );
        return (address: null, notFound: false);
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
      if (status == 'NOT_FOUND') return (address: null, notFound: true);
      if (status != 'OK') {
        LoggerUtils.warning(
          'VWorld 역지오코딩 실패: API가 요청을 거부했습니다',
          tag: 'VWORLD',
          data: {'status': status},
        );
        return (address: null, notFound: false);
      }

      if (rawResults is! List || rawResults.isEmpty) {
        return (address: null, notFound: false);
      }
      final firstResult = rawResults.first;
      if (firstResult is! Map<String, dynamic>) return (address: null, notFound: false);
      final structure = firstResult['structure'];
      if (structure is! Map<String, dynamic>) return (address: null, notFound: false);

      // Bundled boundaries first: VWorld often leaves level4A empty and mixes
      // '거제제1동'/'거제1동' styles, so one source keeps a 행정동 named alike.
      final eupmyeondong =
          await _adminDongName(
            latitude: adminDongPoint?.latitude ?? latitude,
            longitude: adminDongPoint?.longitude ?? longitude,
            legalCode: structure['level4LC']?.toString() ?? '',
          ) ??
          [
                structure['level4A'],
                structure['level4L'],
                structure['level3'],
              ]
              .map((value) => value?.toString().trim() ?? '')
              .firstWhere(
                (value) => _isEupmyeondong(value),
                orElse: () => '',
              )
              // VWorld writes 종로1.2.3.4가동; the official name uses '·'.
              .replaceAll('.', '·');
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
      return (address: address, notFound: false);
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
      return (address: null, notFound: false);
    }
  }

  /// 행정동 from bundled boundaries. The
  /// 시군구 code prefix must match VWorld's 법정동 code, otherwise a point on a
  /// simplified border could pair one 시군구 with a neighbour's 행정동.
  Future<String?> _adminDongName({
    required double latitude,
    required double longitude,
    required String legalCode,
  }) async {
    if (legalCode.length < 5) return null;
    final adminDong = await _adminDongLocator.find(
      latitude: latitude,
      longitude: longitude,
    );
    if (adminDong == null || !adminDong.code.startsWith(legalCode.substring(0, 5))) {
      return null;
    }
    return adminDong.name;
  }

  Future<List<LocationSearchResult>> searchAddresses(String query) async {
    final trimmedQuery = query.trim();
    if (trimmedQuery.isEmpty || _apiKey.isEmpty) return const [];

    try {
      Future<
        List<
          ({
            LocationSearchResult candidate,
            String? directAddress,
            String legalCode,
          })
        >
      >
      search({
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

        final decoded = json.decode(
          utf8.decode(response.bodyBytes, allowMalformed: true),
        );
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
              if (_mapSearchCandidate(item) case final mapped?) mapped,
        ];
      }

      final groupedResults = await Future.wait([
        search(type: 'address', category: 'road'),
        search(type: 'address', category: 'parcel'),
        search(type: 'place'),
      ]);
      final candidates =
          <
            String,
            ({
              LocationSearchResult candidate,
              String? directAddress,
              String legalCode,
            })
          >{};
      for (final item in groupedResults.expand((items) => items)) {
        final key = '${item.candidate.latitude},${item.candidate.longitude}';
        final existing = candidates[key];
        if (existing == null ||
            (existing.directAddress == null && item.directAddress != null)) {
          candidates[key] = item;
        }
      }

      final uniqueAddresses = <String, LocationSearchResult>{};
      final fallbackCandidates = <LocationSearchResult>[];
      final seenFallbackKeys = <String>{};

      for (final entry in candidates.values.take(_searchCandidateLimit)) {
        final direct = await _withAdminDong(
          entry.directAddress,
          coordinates: entry.candidate.coordinates,
          legalCode: entry.legalCode,
        );
        if (direct != null && _isEupmyeondong(direct)) {
          uniqueAddresses.putIfAbsent(
            direct,
            () => LocationSearchResult(
              address: direct,
              coordinates: entry.candidate.coordinates,
            ),
          );
          if (uniqueAddresses.length >= _searchResultLimit) {
            return uniqueAddresses.values.take(_searchResultLimit).toList();
          }
        } else {
          final coordKey =
              '${entry.candidate.latitude.toStringAsFixed(5)},${entry.candidate.longitude.toStringAsFixed(5)}';
          if (seenFallbackKeys.add(coordKey)) {
            fallbackCandidates.add(entry.candidate);
          }
        }
      }

      if (fallbackCandidates.isNotEmpty && uniqueAddresses.length < _searchResultLimit) {
        final resolved = await Future.wait(
          fallbackCandidates.take(_maxReverseGeocodeFallbacks).map((
            candidate,
          ) async {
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

        for (final result in resolved.whereType<LocationSearchResult>()) {
          uniqueAddresses.putIfAbsent(result.address, () => result);
        }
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

  ({LocationSearchResult candidate, String? directAddress, String legalCode})?
  _mapSearchCandidate(
    Map<String, dynamic> item,
  ) {
    final point = item['point'];
    if (point is! Map<String, dynamic>) return null;

    final latitude = double.tryParse(point['y']?.toString() ?? '');
    final longitude = double.tryParse(point['x']?.toString() ?? '');
    if (latitude == null || longitude == null) return null;

    final addressData = item['address'];
    final road = addressData is Map<String, dynamic>
        ? addressData['road']?.toString().trim()
        : null;
    final parcel = addressData is Map<String, dynamic>
        ? addressData['parcel']?.toString().trim()
        : null;
    final title = item['title']?.toString().trim();

    final rawAddress = (road != null && road.isNotEmpty)
        ? road
        : (parcel != null && parcel.isNotEmpty)
        ? parcel
        : title;
    if (rawAddress == null || rawAddress.isEmpty) return null;

    final directAddress =
        _extractNormalizedAdminAddress(parcel) ??
        _extractNormalizedAdminAddress(road) ??
        _extractNormalizedAdminAddress(title);

    return (
      candidate: LocationSearchResult(
        address: directAddress ?? rawAddress,
        coordinates: LocationCoordinates(
          latitude: latitude,
          longitude: longitude,
        ),
      ),
      directAddress: directAddress,
      // Address items carry the 19-digit PNU; its first 10 digits are the 법정동 code.
      legalCode: switch (item['id']?.toString()) {
        final id? when RegExp(r'^\d{19}$').hasMatch(id) => id.substring(0, 10),
        _ => '',
      },
    );
  }

  /// Swaps the 법정동 of a search address for the 행정동 the reverse geocoder
  /// would show, so a saved favorite and its weather header use one name.
  Future<String?> _withAdminDong(
    String? address, {
    required LocationCoordinates coordinates,
    required String legalCode,
  }) async {
    if (address == null) return null;
    final adminDong = await _adminDongName(
      latitude: coordinates.latitude,
      longitude: coordinates.longitude,
      legalCode: legalCode,
    );
    if (adminDong == null) return address;
    final parts = address.split(' ')..removeLast();
    return [...parts, adminDong].join(' ');
  }

  String? _extractNormalizedAdminAddress(String? rawText) {
    if (rawText == null || rawText.trim().isEmpty) return null;
    final cleaned = rawText
        .replaceAll(RegExp(r'<[^>]*>'), ' ')
        .replaceAll(RegExp(r'[(),]'), ' ')
        .trim();
    if (cleaned.isEmpty) return null;

    final tokens = cleaned
        .split(RegExp(r'\s+'))
        .map((t) => t.trim())
        .where((t) => t.isNotEmpty)
        .toList();
    if (tokens.length < 2) return null;

    final first = tokens[0];
    final isSido =
        first.endsWith('특별시') ||
        first.endsWith('광역시') ||
        first.endsWith('특별자치시') ||
        first.endsWith('특별자치도') ||
        first.endsWith('도') ||
        const {
          '서울',
          '부산',
          '대구',
          '인천',
          '광주',
          '대전',
          '울산',
          '세종',
          '경기',
          '강원',
          '충북',
          '충남',
          '전북',
          '전남',
          '경북',
          '경남',
          '제주',
        }.contains(first);
    if (!isSido) return null;

    final adminParts = <String>[first];
    for (var i = 1; i < tokens.length; i++) {
      final token = tokens[i];
      // Reject pure numbers or building/jibun numbers
      if (RegExp(r'^\d+(-\d+)?$').hasMatch(token)) continue;
      if (_isEupmyeondongToken(token)) {
        adminParts.add(token);
        return adminParts.join(' ');
      }
      if ((token.endsWith('시') || token.endsWith('군') || token.endsWith('구')) &&
          adminParts.length < 3) {
        adminParts.add(token);
      }
    }
    return null;
  }

  bool _isEupmyeondongToken(String token) {
    if (token.length < 2) return false;
    // Exclude road names like '...로', '...길', '...번길'
    if (token.endsWith('로') || token.endsWith('길')) return false;
    // Exclude pure numeric prefix + '가'/'동' without a Korean place name
    if (!RegExp(r'[가-힣]').hasMatch(token.substring(0, token.length - 1))) {
      return false;
    }
    return token.endsWith('읍') ||
        token.endsWith('면') ||
        token.endsWith('동') ||
        token.endsWith('가') ||
        token.endsWith('리');
  }

  bool _isEupmyeondong(String? address) {
    if (address == null || address.trim().isEmpty) return false;
    final lastPart = address.trim().split(RegExp(r'\s+')).last;
    return _isEupmyeondongToken(lastPart);
  }
}
