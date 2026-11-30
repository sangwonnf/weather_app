import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/utils/logger_utils.dart';
import '../../domain/entities/air_quality.dart';
import '../../domain/ports/air_quality_port.dart';
import 'geo_datum_converter.dart';
import 'sido_name_mapper.dart';

class _AirKoreaStation {
  final String stationName;
  final double distanceKm;

  const _AirKoreaStation({
    required this.stationName,
    required this.distanceKm,
  });

  Map<String, dynamic> toJson() => {
    'stationName': stationName,
    'distanceKm': distanceKm,
  };

  static _AirKoreaStation? fromJson(Map<String, dynamic> json) {
    final name = json['stationName']?.toString().trim();
    if (name == null || name.isEmpty) return null;
    final dist = (json['distanceKm'] as num?)?.toDouble() ?? 0.0;
    return _AirKoreaStation(stationName: name, distanceKm: dist);
  }
}

class _StationReading {
  final String stationName;
  final int? pm10;
  final int? pm25;
  final String? pm10Grade1h;
  final String? pm25Grade1h;
  final DateTime? measuredAt;

  const _StationReading({
    required this.stationName,
    this.pm10,
    this.pm25,
    this.pm10Grade1h,
    this.pm25Grade1h,
    this.measuredAt,
  });

  Map<String, dynamic> toJson() => {
    'stationName': stationName,
    'pm10': pm10,
    'pm25': pm25,
    'pm10Grade1h': pm10Grade1h,
    'pm25Grade1h': pm25Grade1h,
    'measuredAt': measuredAt?.toIso8601String(),
  };

  static _StationReading? fromJson(Map<String, dynamic> json) {
    final name = json['stationName']?.toString().trim();
    if (name == null || name.isEmpty) return null;
    return _StationReading(
      stationName: name,
      pm10: (json['pm10'] as num?)?.toInt(),
      pm25: (json['pm25'] as num?)?.toInt(),
      pm10Grade1h: json['pm10Grade1h']?.toString(),
      pm25Grade1h: json['pm25Grade1h']?.toString(),
      measuredAt: json['measuredAt'] != null
          ? DateTime.tryParse(json['measuredAt'].toString())
          : null,
    );
  }
}

class _RateLimitException implements Exception {
  final String reason;
  const _RateLimitException(this.reason);
}

/// AirKorea adapter (`MsrstnInfoInqireSvc` + `ArpltnInforInqireSvc`) with:
/// - WGS84 -> Bessel EPSG:2097 TM conversion
/// - `0.02°` grid quantized station lookup persisted with 7-day TTL
/// - Sido batch query (`numOfRows=200`, `ver=1.3`) when VWorld `level1` is
///   available, and automatic coordinate bypass (`getMsrstnAcctoRltmMesureDnsty`)
///   when `level1` is absent
/// - Independent PM10/PM2.5 validation and 2nd/3rd station partial rescue
/// - 60m fresh / 3h stale in-memory + SharedPreferences caching, single-flight
///   in-flight deduplication, and 20m cooldown backoff on HTTP 429 / resultCode 22.
class AirKoreaService implements AirQualityPort {
  static const String _defaultApiKey = String.fromEnvironment('AIRKOREA_API_KEY');
  static const String _fallbackApiKey = String.fromEnvironment(
    'KOREA_WEATHER_API_KEY',
  );
  static const String _nearbyStationsUrl =
      'https://apis.data.go.kr/B552584/MsrstnInfoInqireSvc/getNearbyMsrstnList';
  static const String _sidoMeasurementsUrl =
      'https://apis.data.go.kr/B552584/ArpltnInforInqireSvc/getCtprvnRltmMesureDnsty';
  static const String _stationMeasurementsUrl =
      'https://apis.data.go.kr/B552584/ArpltnInforInqireSvc/getMsrstnAcctoRltmMesureDnsty';

  static const Duration _stationFreshTtl = Duration(days: 7);
  static const Duration _stationStaleTtl = Duration(days: 30);
  static const Duration _measurementFreshTtl = Duration(minutes: 60);
  static const Duration _measurementStaleTtl = Duration(hours: 3);
  static const Duration _rateLimitCooldown = Duration(minutes: 20);
  static const Duration _requestTimeout = Duration(seconds: 10);
  static const int _maxMemoryCacheEntries = 32;

  final http.Client _client;
  final bool _ownsClient;
  final String _apiKey;
  final SharedPreferences? _injectedPrefs;
  final DateTime Function() _now;

  SharedPreferences? _resolvedPrefs;
  bool _prefsAttempted = false;
  DateTime? _cooldownUntil;

  final Map<String, ({DateTime cachedAt, List<_AirKoreaStation> stations})>
  _stationMemoryCache = {};
  final Map<String, ({DateTime cachedAt, Map<String, _StationReading> readings})>
  _sidoMemoryCache = {};
  final Map<String, ({DateTime cachedAt, _StationReading reading})>
  _stationReadingMemoryCache = {};
  final Map<String, Future<Object?>> _inFlight = {};

  static void _putBoundedCache<V>(
    Map<String, V> cache,
    String key,
    V value,
    DateTime Function(V) cachedAtOf, {
    required DateTime now,
    required Duration ttl,
  }) {
    cache.remove(key);
    cache.removeWhere((_, entry) => now.difference(cachedAtOf(entry)) >= ttl);
    while (cache.length >= _maxMemoryCacheEntries && cache.isNotEmpty) {
      String? oldestKey;
      DateTime? oldestTime;
      for (final entry in cache.entries) {
        final ts = cachedAtOf(entry.value);
        if (oldestTime == null || ts.isBefore(oldestTime)) {
          oldestTime = ts;
          oldestKey = entry.key;
        }
      }
      if (oldestKey == null) break;
      cache.remove(oldestKey);
    }
    cache[key] = value;
  }

  AirKoreaService({
    http.Client? client,
    String? apiKey,
    SharedPreferences? prefs,
    DateTime Function()? nowProvider,
  }) : _client = client ?? http.Client(),
       _ownsClient = client == null,
       _apiKey =
           apiKey ??
           (_defaultApiKey.trim().isNotEmpty ? _defaultApiKey : _fallbackApiKey),
       _injectedPrefs = prefs,
       _now = nowProvider ?? DateTime.now;

  void dispose() {
    if (_ownsClient) _client.close();
  }

  @override
  Future<AirQuality> getAirQuality({
    required double latitude,
    required double longitude,
    String? address,
  }) async {
    if (_apiKey.trim().isEmpty) {
      return const AirQuality.unavailable();
    }

    final currentNow = _now();
    try {
      final stations = await _getNearbyStations(
        latitude: latitude,
        longitude: longitude,
        now: currentNow,
      );
      if (stations.isEmpty) {
        return const AirQuality.unavailable();
      }

      final sidoName = SidoNameMapper.fromAddress(address);
      if (sidoName != null) {
        final sidoResult = await _getFromSidoBatch(
          sidoName: sidoName,
          stations: stations,
          now: currentNow,
        );
        if (sidoResult.pm10 != null && sidoResult.pm25 != null) {
          return sidoResult;
        }
        // Nearby stations across a sido border are absent from the batch, so a
        // missing PM10/PM2.5 is rescued by per-station lookup.
        final direct = await _getFromStationDirect(
          stations: stations,
          now: currentNow,
        );
        return _pollutantCount(direct) > _pollutantCount(sidoResult)
            ? direct
            : sidoResult;
      }

      // Bypass / fallback directly to station-by-station lookup when VWorld
      // level1 is missing or sido batch didn't contain the nearby stations.
      return await _getFromStationDirect(stations: stations, now: currentNow);
    } catch (error, stackTrace) {
      LoggerUtils.warning(
        'AirKorea 대기질 조회 실패: unavailable 폴백',
        tag: 'AIRKOREA',
        data: {'errorType': error.runtimeType.toString()},
        stackTrace: stackTrace,
      );
      return const AirQuality.unavailable();
    }
  }

  static int _pollutantCount(AirQuality value) =>
      (value.pm10 == null ? 0 : 1) + (value.pm25 == null ? 0 : 1);

  /// Quantizes `(latitude, longitude)` to `0.02° x 0.02°` grid key.
  static String stationGridCacheKey(double latitude, double longitude) {
    final qLat = (latitude / 0.02).round() * 0.02;
    final qLon = (longitude / 0.02).round() * 0.02;
    return 'airkorea_stations_v1_${qLat.toStringAsFixed(2)}_${qLon.toStringAsFixed(2)}';
  }

  bool get isInRateLimitCooldown {
    final until = _cooldownUntil;
    return until != null && _now().isBefore(until);
  }

  Future<SharedPreferences?> _getPrefs() async {
    if (_injectedPrefs != null) return _injectedPrefs;
    if (_prefsAttempted) return _resolvedPrefs;
    _prefsAttempted = true;
    try {
      _resolvedPrefs = await SharedPreferences.getInstance();
    } catch (_) {
      _resolvedPrefs = null;
    }
    return _resolvedPrefs;
  }

  Future<List<_AirKoreaStation>> _getNearbyStations({
    required double latitude,
    required double longitude,
    required DateTime now,
  }) async {
    final cacheKey = stationGridCacheKey(latitude, longitude);
    final mem = _stationMemoryCache[cacheKey];
    if (mem != null && now.difference(mem.cachedAt) < _stationFreshTtl) {
      return mem.stations;
    }

    final prefs = await _getPrefs();
    final persisted = _readPersistedStations(prefs, cacheKey);
    if (persisted != null && now.difference(persisted.cachedAt) < _stationFreshTtl) {
      _putBoundedCache(
        _stationMemoryCache,
        cacheKey,
        persisted,
        (e) => e.cachedAt,
        now: now,
        ttl: _stationStaleTtl,
      );
      return persisted.stations;
    }

    final staleStations = (mem != null && now.difference(mem.cachedAt) < _stationStaleTtl)
        ? mem.stations
        : (persisted != null && now.difference(persisted.cachedAt) < _stationStaleTtl)
        ? persisted.stations
        : null;

    if (isInRateLimitCooldown) {
      return staleStations ?? const [];
    }

    final existing = _inFlight[cacheKey];
    if (existing != null) {
      final result = await existing;
      return (result as List<_AirKoreaStation>?) ?? staleStations ?? const [];
    }

    final future = () async {
      try {
        final tm = GeoDatumConverter.wgs84ToTm2097(latitude, longitude);
        final uri = Uri.parse(_nearbyStationsUrl).replace(
          queryParameters: {
            'serviceKey': _apiKey,
            'returnType': 'json',
            'tmX': tm.tmX.toStringAsFixed(6),
            'tmY': tm.tmY.toStringAsFixed(6),
            'ver': '1.1',
          },
        );
        final items = await _performAirKoreaRequest(uri);
        final stations = <_AirKoreaStation>[];
        for (final item in items) {
          final name = item['stationName']?.toString().trim();
          if (name == null || name.isEmpty) continue;
          final dist = double.tryParse(item['tm']?.toString() ?? '') ?? 999.0;
          stations.add(_AirKoreaStation(stationName: name, distanceKm: dist));
        }
        stations.sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
        final topStations = stations.take(3).toList();
        if (topStations.isNotEmpty) {
          final entry = (cachedAt: now, stations: topStations);
          _putBoundedCache(
            _stationMemoryCache,
            cacheKey,
            entry,
            (e) => e.cachedAt,
            now: now,
            ttl: _stationStaleTtl,
          );
          await _writePersistedStations(prefs, cacheKey, entry);
        }
        return topStations;
      } on _RateLimitException {
        _engageCooldown(now);
        return staleStations ?? const <_AirKoreaStation>[];
      } catch (_) {
        return staleStations ?? const <_AirKoreaStation>[];
      } finally {
        _inFlight.remove(cacheKey);
      }
    }();

    _inFlight[cacheKey] = future;
    return await future;
  }

  Future<AirQuality> _getFromSidoBatch({
    required String sidoName,
    required List<_AirKoreaStation> stations,
    required DateTime now,
  }) async {
    final cacheKey = 'airkorea_sido_v1_$sidoName';
    final mem = _sidoMemoryCache[cacheKey];
    if (mem != null && now.difference(mem.cachedAt) < _measurementFreshTtl) {
      return _assembleFromReadings(
        stations: stations,
        readingsByStation: mem.readings,
        isStale: false,
      );
    }

    final prefs = await _getPrefs();
    final persisted = _readPersistedSido(prefs, cacheKey);
    if (persisted != null && now.difference(persisted.cachedAt) < _measurementFreshTtl) {
      _putBoundedCache(
        _sidoMemoryCache,
        cacheKey,
        persisted,
        (e) => e.cachedAt,
        now: now,
        ttl: _measurementStaleTtl,
      );
      return _assembleFromReadings(
        stations: stations,
        readingsByStation: persisted.readings,
        isStale: false,
      );
    }

    final staleEntry = _pickNewestStale(
      mem,
      persisted,
      now,
      _measurementStaleTtl,
    );

    if (isInRateLimitCooldown) {
      if (staleEntry != null) {
        return _assembleFromReadings(
          stations: stations,
          readingsByStation: staleEntry.readings,
          isStale: true,
        );
      }
      return const AirQuality.unavailable();
    }

    final existing = _inFlight[cacheKey];
    if (existing != null) {
      final result = await existing;
      final map = result as Map<String, _StationReading>?;
      if (map != null && map.isNotEmpty) {
        return _assembleFromReadings(
          stations: stations,
          readingsByStation: map,
          isStale: false,
        );
      }
      if (staleEntry != null) {
        return _assembleFromReadings(
          stations: stations,
          readingsByStation: staleEntry.readings,
          isStale: true,
        );
      }
      return const AirQuality.unavailable();
    }

    final future = () async {
      try {
        final uri = Uri.parse(_sidoMeasurementsUrl).replace(
          queryParameters: {
            'serviceKey': _apiKey,
            'returnType': 'json',
            'numOfRows': '200',
            'pageNo': '1',
            'sidoName': sidoName,
            'ver': '1.3',
          },
        );
        final items = await _performAirKoreaRequest(uri);
        final readings = <String, _StationReading>{};
        for (final item in items) {
          final parsed = _parseReadingItem(item, now: now);
          if (parsed != null) {
            readings[parsed.stationName] = parsed;
          }
        }
        if (readings.isNotEmpty) {
          final entry = (cachedAt: now, readings: readings);
          _putBoundedCache(
            _sidoMemoryCache,
            cacheKey,
            entry,
            (e) => e.cachedAt,
            now: now,
            ttl: _measurementStaleTtl,
          );
          await _writePersistedSido(prefs, cacheKey, entry);
        }
        return readings;
      } on _RateLimitException {
        _engageCooldown(now);
        return null;
      } catch (_) {
        return null;
      } finally {
        _inFlight.remove(cacheKey);
      }
    }();

    _inFlight[cacheKey] = future;
    final fetched = await future;
    if (fetched != null && fetched.isNotEmpty) {
      return _assembleFromReadings(
        stations: stations,
        readingsByStation: fetched,
        isStale: false,
      );
    }
    if (staleEntry != null) {
      return _assembleFromReadings(
        stations: stations,
        readingsByStation: staleEntry.readings,
        isStale: true,
      );
    }
    return const AirQuality.unavailable();
  }

  Future<AirQuality> _getFromStationDirect({
    required List<_AirKoreaStation> stations,
    required DateTime now,
  }) async {
    int? pm10;
    String? pm10Grade1h;
    int? pm25;
    String? pm25Grade1h;
    String? primaryStationName;
    double? primaryDistanceKm;
    DateTime? measuredAt;
    var anyStale = false;

    for (final station in stations.take(3)) {
      final result = await _fetchSingleStationReading(
        stationName: station.stationName,
        now: now,
      );
      final reading = result.reading;
      if (reading == null) continue;

      var contributed = false;
      if (pm10 == null && reading.pm10 != null) {
        pm10 = reading.pm10;
        pm10Grade1h = reading.pm10Grade1h;
        contributed = true;
      }
      if (pm25 == null && reading.pm25 != null) {
        pm25 = reading.pm25;
        pm25Grade1h = reading.pm25Grade1h;
        contributed = true;
      }

      if (contributed) {
        if (result.isStale) anyStale = true;
        primaryDistanceKm ??= station.distanceKm;
        primaryStationName ??= reading.stationName;
        measuredAt ??= reading.measuredAt;
      }

      if (pm10 != null && pm25 != null) break;
    }

    if (pm10 == null && pm25 == null) {
      return const AirQuality.unavailable();
    }

    return AirQuality.fromMeasurements(
      pm10: pm10,
      pm25: pm25,
      pm10Grade1hCode: pm10Grade1h,
      pm25Grade1hCode: pm25Grade1h,
      stationName: primaryStationName,
      stationDistanceKm: primaryDistanceKm,
      measuredAt: measuredAt,
      isStale: anyStale,
    );
  }

  Future<({_StationReading? reading, bool isStale})> _fetchSingleStationReading({
    required String stationName,
    required DateTime now,
  }) async {
    final cacheKey = 'airkorea_station_v1_$stationName';
    final mem = _stationReadingMemoryCache[cacheKey];
    if (mem != null && now.difference(mem.cachedAt) < _measurementFreshTtl) {
      return (reading: mem.reading, isStale: false);
    }

    final prefs = await _getPrefs();
    final persisted = _readPersistedSingleStation(prefs, cacheKey);
    if (persisted != null && now.difference(persisted.cachedAt) < _measurementFreshTtl) {
      _putBoundedCache(
        _stationReadingMemoryCache,
        cacheKey,
        persisted,
        (e) => e.cachedAt,
        now: now,
        ttl: _measurementStaleTtl,
      );
      return (reading: persisted.reading, isStale: false);
    }

    final stale = (mem != null && now.difference(mem.cachedAt) < _measurementStaleTtl)
        ? mem.reading
        : (persisted != null && now.difference(persisted.cachedAt) < _measurementStaleTtl)
        ? persisted.reading
        : null;

    if (isInRateLimitCooldown) {
      return (reading: stale, isStale: stale != null);
    }

    final existing = _inFlight[cacheKey];
    if (existing != null) {
      final res = await existing;
      final reading = res as _StationReading?;
      if (reading != null) return (reading: reading, isStale: false);
      return (reading: stale, isStale: stale != null);
    }

    final future = () async {
      try {
        final uri = Uri.parse(_stationMeasurementsUrl).replace(
          queryParameters: {
            'serviceKey': _apiKey,
            'returnType': 'json',
            'numOfRows': '5',
            'pageNo': '1',
            'stationName': stationName,
            'dataTerm': 'DAILY',
            'ver': '1.3',
          },
        );
        final items = await _performAirKoreaRequest(uri);
        for (final item in items) {
          final parsed = _parseReadingItem(
            item,
            fallbackStationName: stationName,
            now: now,
          );
          if (parsed != null) {
            final entry = (cachedAt: now, reading: parsed);
            _putBoundedCache(
              _stationReadingMemoryCache,
              cacheKey,
              entry,
              (e) => e.cachedAt,
              now: now,
              ttl: _measurementStaleTtl,
            );
            await _writePersistedSingleStation(prefs, cacheKey, entry);
            return parsed;
          }
        }
        return null;
      } on _RateLimitException {
        _engageCooldown(now);
        return null;
      } catch (_) {
        return null;
      } finally {
        _inFlight.remove(cacheKey);
      }
    }();

    _inFlight[cacheKey] = future;
    final fetched = await future;
    if (fetched != null) return (reading: fetched, isStale: false);
    return (reading: stale, isStale: stale != null);
  }

  AirQuality _assembleFromReadings({
    required List<_AirKoreaStation> stations,
    required Map<String, _StationReading> readingsByStation,
    required bool isStale,
  }) {
    int? pm10;
    String? pm10Grade1h;
    int? pm25;
    String? pm25Grade1h;
    String? primaryStationName;
    double? primaryDistanceKm;
    DateTime? measuredAt;

    for (final station in stations.take(3)) {
      final reading = readingsByStation[station.stationName];
      if (reading == null) continue;

      var contributed = false;
      if (pm10 == null && reading.pm10 != null) {
        pm10 = reading.pm10;
        pm10Grade1h = reading.pm10Grade1h;
        contributed = true;
      }
      if (pm25 == null && reading.pm25 != null) {
        pm25 = reading.pm25;
        pm25Grade1h = reading.pm25Grade1h;
        contributed = true;
      }

      if (contributed) {
        primaryDistanceKm ??= station.distanceKm;
        primaryStationName ??= reading.stationName;
        measuredAt ??= reading.measuredAt;
      }

      if (pm10 != null && pm25 != null) break;
    }

    if (pm10 == null && pm25 == null) {
      return const AirQuality.unavailable();
    }

    return AirQuality.fromMeasurements(
      pm10: pm10,
      pm25: pm25,
      pm10Grade1hCode: pm10Grade1h,
      pm25Grade1hCode: pm25Grade1h,
      stationName: primaryStationName,
      stationDistanceKm: primaryDistanceKm,
      measuredAt: measuredAt,
      isStale: isStale,
    );
  }

  Future<List<Map<String, dynamic>>> _performAirKoreaRequest(Uri uri) async {
    final response = await _client.get(uri).timeout(_requestTimeout);
    if (response.statusCode == 429) {
      throw const _RateLimitException('HTTP 429');
    }
    if (response.statusCode != 200) {
      throw Exception('AirKorea HTTP ${response.statusCode}');
    }

    final bodyText = utf8.decode(response.bodyBytes, allowMalformed: true);
    if (bodyText.trimLeft().startsWith('<')) {
      if (bodyText.contains('<returnReasonCode>22</returnReasonCode>') ||
          bodyText.contains('<resultCode>22</resultCode>')) {
        throw const _RateLimitException('XML resultCode 22');
      }
      throw const FormatException('Unexpected XML response from AirKorea');
    }

    final decoded = json.decode(bodyText);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid AirKorea JSON payload');
    }

    final responseEnvelope = decoded['response'];
    if (responseEnvelope is! Map<String, dynamic>) {
      throw const FormatException('Missing AirKorea response envelope');
    }

    final header = responseEnvelope['header'] as Map<String, dynamic>?;
    final resultCode = header?['resultCode']?.toString().trim();
    if (resultCode == '22') {
      throw const _RateLimitException('JSON resultCode 22');
    }
    if (resultCode != null && resultCode != '00') {
      throw Exception('AirKorea API rejected request ($resultCode)');
    }

    final rawItems = responseEnvelope['body']?['items'];
    if (rawItems is List) {
      return rawItems.whereType<Map<String, dynamic>>().toList();
    }
    if (rawItems is Map<String, dynamic>) {
      final inner = rawItems['item'];
      if (inner is List) {
        return inner.whereType<Map<String, dynamic>>().toList();
      }
      if (inner is Map<String, dynamic>) {
        return [inner];
      }
      return [rawItems];
    }
    return const [];
  }

  _StationReading? _parseReadingItem(
    Map<String, dynamic> item, {
    String? fallbackStationName,
    required DateTime now,
  }) {
    final stationName = item['stationName']?.toString().trim().isNotEmpty == true
        ? item['stationName'].toString().trim()
        : fallbackStationName;
    if (stationName == null || stationName.isEmpty) return null;

    final pm10 = _parseValidPollutantValue(
      item['pm10Value']?.toString(),
      item['pm10Flag']?.toString(),
    );
    final pm25 = _parseValidPollutantValue(
      item['pm25Value']?.toString(),
      item['pm25Flag']?.toString(),
    );
    if (pm10 == null && pm25 == null) return null;

    final pm10Grade1h = item['pm10Grade1h']?.toString().trim();
    final pm25Grade1h = item['pm25Grade1h']?.toString().trim();
    final measuredAt = _parseDataTime(item['dataTime']?.toString());
    // A station that stopped reporting keeps its last value in the sido batch
    // (e.g. 천천동 20h old); treat it as missing so the next station is used.
    if (measuredAt != null && now.difference(measuredAt) > _measurementStaleTtl) {
      return null;
    }

    return _StationReading(
      stationName: stationName,
      pm10: pm10,
      pm25: pm25,
      pm10Grade1h: pm10Grade1h,
      pm25Grade1h: pm25Grade1h,
      measuredAt: measuredAt,
    );
  }

  static int? _parseValidPollutantValue(String? rawValue, String? rawFlag) {
    if (_isAbnormalFlag(rawFlag)) return null;
    final trimmed = rawValue?.trim();
    if (trimmed == null ||
        trimmed.isEmpty ||
        trimmed == '-' ||
        trimmed.toLowerCase() == 'null') {
      return null;
    }
    final parsed = int.tryParse(trimmed) ?? double.tryParse(trimmed)?.round();
    if (parsed == null || parsed < 0) return null;
    return parsed;
  }

  static bool _isAbnormalFlag(String? rawFlag) {
    final flag = rawFlag?.trim();
    if (flag == null || flag.isEmpty || flag.toLowerCase() == 'null') {
      return false;
    }
    if (flag == '정상') return false;
    return flag.contains('점검') ||
        flag.contains('교정') ||
        flag.contains('통신') ||
        flag.contains('장애') ||
        flag.contains('이상') ||
        flag.contains('없음') ||
        flag.isNotEmpty;
  }

  static DateTime? _parseDataTime(String? raw) {
    final text = raw?.trim();
    if (text == null || text.isEmpty) return null;
    // Formats like "2026-11-17 12:00" or "2026-11-17 24:00"
    final match = RegExp(
      r'^(\d{4})-(\d{2})-(\d{2})\s+(\d{2}):(\d{2})$',
    ).firstMatch(text);
    if (match != null) {
      final y = int.parse(match.group(1)!);
      final m = int.parse(match.group(2)!);
      final d = int.parse(match.group(3)!);
      final hh = int.parse(match.group(4)!);
      final mm = int.parse(match.group(5)!);
      if (hh == 24) {
        return DateTime(y, m, d).add(Duration(days: 1, minutes: mm));
      }
      return DateTime(y, m, d, hh, mm);
    }
    return DateTime.tryParse(text);
  }

  void _engageCooldown(DateTime now) {
    _cooldownUntil = now.add(_rateLimitCooldown);
  }

  ({DateTime cachedAt, Map<String, _StationReading> readings})? _pickNewestStale(
    ({DateTime cachedAt, Map<String, _StationReading> readings})? mem,
    ({DateTime cachedAt, Map<String, _StationReading> readings})? persisted,
    DateTime now,
    Duration maxAge,
  ) {
    final memValid = mem != null && now.difference(mem.cachedAt) < maxAge ? mem : null;
    final persistedValid =
        persisted != null && now.difference(persisted.cachedAt) < maxAge
        ? persisted
        : null;
    if (memValid == null) return persistedValid;
    if (persistedValid == null) return memValid;
    return memValid.cachedAt.isAfter(persistedValid.cachedAt) ? memValid : persistedValid;
  }

  ({DateTime cachedAt, List<_AirKoreaStation> stations})? _readPersistedStations(
    SharedPreferences? prefs,
    String key,
  ) {
    final raw = prefs?.getString(key);
    if (raw == null) return null;
    try {
      final map = json.decode(raw);
      if (map is! Map<String, dynamic>) return null;
      final ts = (map['cachedAtMs'] as num?)?.toInt();
      final list = map['stations'];
      if (ts == null || list is! List) return null;
      final stations = list
          .whereType<Map<String, dynamic>>()
          .map(_AirKoreaStation.fromJson)
          .whereType<_AirKoreaStation>()
          .toList();
      return (
        cachedAt: DateTime.fromMillisecondsSinceEpoch(ts),
        stations: stations,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _writePersistedStations(
    SharedPreferences? prefs,
    String key,
    ({DateTime cachedAt, List<_AirKoreaStation> stations}) entry,
  ) async {
    if (prefs == null) return;
    try {
      await prefs.setString(
        key,
        json.encode({
          'cachedAtMs': entry.cachedAt.millisecondsSinceEpoch,
          'stations': entry.stations.map((s) => s.toJson()).toList(),
        }),
      );
    } catch (_) {}
  }

  ({DateTime cachedAt, Map<String, _StationReading> readings})? _readPersistedSido(
    SharedPreferences? prefs,
    String key,
  ) {
    final raw = prefs?.getString(key);
    if (raw == null) return null;
    try {
      final map = json.decode(raw);
      if (map is! Map<String, dynamic>) return null;
      final ts = (map['cachedAtMs'] as num?)?.toInt();
      final rawReadings = map['readings'];
      if (ts == null || rawReadings is! Map<String, dynamic>) return null;
      final readings = <String, _StationReading>{};
      for (final entry in rawReadings.entries) {
        if (entry.value is Map<String, dynamic>) {
          final parsed = _StationReading.fromJson(
            entry.value as Map<String, dynamic>,
          );
          if (parsed != null) readings[entry.key] = parsed;
        }
      }
      return (
        cachedAt: DateTime.fromMillisecondsSinceEpoch(ts),
        readings: readings,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _writePersistedSido(
    SharedPreferences? prefs,
    String key,
    ({DateTime cachedAt, Map<String, _StationReading> readings}) entry,
  ) async {
    if (prefs == null) return;
    try {
      await prefs.setString(
        key,
        json.encode({
          'cachedAtMs': entry.cachedAt.millisecondsSinceEpoch,
          'readings': {
            for (final item in entry.readings.entries) item.key: item.value.toJson(),
          },
        }),
      );
    } catch (_) {}
  }

  ({DateTime cachedAt, _StationReading reading})? _readPersistedSingleStation(
    SharedPreferences? prefs,
    String key,
  ) {
    final raw = prefs?.getString(key);
    if (raw == null) return null;
    try {
      final map = json.decode(raw);
      if (map is! Map<String, dynamic>) return null;
      final ts = (map['cachedAtMs'] as num?)?.toInt();
      final readingMap = map['reading'];
      if (ts == null || readingMap is! Map<String, dynamic>) return null;
      final reading = _StationReading.fromJson(readingMap);
      if (reading == null) return null;
      return (
        cachedAt: DateTime.fromMillisecondsSinceEpoch(ts),
        reading: reading,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _writePersistedSingleStation(
    SharedPreferences? prefs,
    String key,
    ({DateTime cachedAt, _StationReading reading}) entry,
  ) async {
    if (prefs == null) return;
    try {
      await prefs.setString(
        key,
        json.encode({
          'cachedAtMs': entry.cachedAt.millisecondsSinceEpoch,
          'reading': entry.reading.toJson(),
        }),
      );
    } catch (_) {}
  }
}
