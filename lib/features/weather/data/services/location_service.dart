import 'dart:convert';

import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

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
    if (!await Geolocator.isLocationServiceEnabled()) return false;

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    return permission != LocationPermission.denied &&
        permission != LocationPermission.deniedForever;
  }

  Future<ResolvedLocation?> getCurrentLocationInfo() async {
    try {
      if (!await requestLocationPermission()) return null;

      final position = await _getCurrentPosition();
      if (position == null) return null;

      final address = await getAddressFromCoordinates(
        latitude: position.latitude,
        longitude: position.longitude,
      );

      return ResolvedLocation(
        coordinates: LocationCoordinates(
          latitude: position.latitude,
          longitude: position.longitude,
        ),
        address: address ?? '',
        accuracy: position.accuracy,
        timestamp: position.timestamp,
      );
    } catch (_) {
      return null;
    }
  }

  Future<Position?> _getCurrentPosition() async {
    try {
      return await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.best,
        timeLimit: const Duration(seconds: 15),
        forceAndroidLocationManager: false,
      );
    } catch (_) {
      return Geolocator.getLastKnownPosition();
    }
  }

  Future<String?> getAddressFromCoordinates({
    required double latitude,
    required double longitude,
  }) async {
    if (_apiKey.isEmpty) return null;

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
      if (response.statusCode != 200) return null;

      final decoded = json.decode(response.body);
      if (decoded is! Map<String, dynamic>) return null;
      final responseData = decoded['response'];
      if (responseData is! Map<String, dynamic> || responseData['status'] != 'OK') {
        return null;
      }

      final rawResults = responseData['result'];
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
      return parts.join(' ');
    } catch (_) {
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
