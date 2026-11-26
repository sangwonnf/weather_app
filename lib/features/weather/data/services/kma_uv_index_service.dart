import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;

import '../../../../core/utils/logger_utils.dart';
import '../../../../shared/errors/exceptions.dart';
import 'sido_name_mapper.dart';

class _RegionArea {
  final String sido;
  final String areaNo;
  final double latitude;
  final double longitude;

  const _RegionArea({
    required this.sido,
    required this.areaNo,
    required this.latitude,
    required this.longitude,
  });
}

/// KMA Living Weather Index service (`LivingWthrIdxServiceV5/getUVIdxV5`).
///
/// Replaces discontinued V4 endpoints (`getSenTaIdxV4` ended 2026-05-11)
/// and must never call V4.
/// - Uses 8s request timeout and 60m TTL cache keyed by 10-digit `areaNo`.
/// - Returns `null` on failure / `NO_DATA (03)` so callers fall back to
///   `DerivedWeatherMetrics.uvIndex` (`ObservationProvenance.heuristicEstimated`).
class KmaUvIndexService {
  static const String _defaultApiKey = String.fromEnvironment(
    'KOREA_WEATHER_API_KEY',
  );
  static const String _endpoint =
      'https://apis.data.go.kr/1360000/LivingWthrIdxServiceV5/getUVIdxV5';
  static const Duration _cacheTtl = Duration(minutes: 60);
  static const Duration _staleTtl = Duration(hours: 3);
  static const Duration _rateLimitCooldown = Duration(minutes: 20);
  static const Duration _requestTimeout = Duration(seconds: 8);
  static const int _maxCacheEntries = 24;

  static const List<_RegionArea> _regions = [
    _RegionArea(
      sido: '서울',
      areaNo: '1100000000',
      latitude: 37.5665,
      longitude: 126.9780,
    ),
    _RegionArea(
      sido: '부산',
      areaNo: '2600000000',
      latitude: 35.1796,
      longitude: 129.0756,
    ),
    _RegionArea(
      sido: '대구',
      areaNo: '2700000000',
      latitude: 35.8714,
      longitude: 128.6014,
    ),
    _RegionArea(
      sido: '인천',
      areaNo: '2800000000',
      latitude: 37.4563,
      longitude: 126.7052,
    ),
    _RegionArea(
      sido: '광주',
      areaNo: '2900000000',
      latitude: 35.1595,
      longitude: 126.8526,
    ),
    _RegionArea(
      sido: '대전',
      areaNo: '3000000000',
      latitude: 36.3504,
      longitude: 127.3845,
    ),
    _RegionArea(
      sido: '울산',
      areaNo: '3100000000',
      latitude: 35.5384,
      longitude: 129.3114,
    ),
    _RegionArea(
      sido: '세종',
      areaNo: '3611000000',
      latitude: 36.4800,
      longitude: 127.2890,
    ),
    _RegionArea(
      sido: '경기',
      areaNo: '4100000000',
      latitude: 37.2636,
      longitude: 127.0286,
    ),
    _RegionArea(
      sido: '강원',
      areaNo: '5100000000',
      latitude: 37.8813,
      longitude: 127.7298,
    ),
    _RegionArea(
      sido: '충북',
      areaNo: '4300000000',
      latitude: 36.6424,
      longitude: 127.4890,
    ),
    _RegionArea(
      sido: '충남',
      areaNo: '4400000000',
      latitude: 36.6588,
      longitude: 126.6728,
    ),
    _RegionArea(
      sido: '전북',
      areaNo: '5200000000',
      latitude: 35.8242,
      longitude: 127.1480,
    ),
    _RegionArea(
      sido: '전남',
      areaNo: '4600000000',
      latitude: 34.8161,
      longitude: 126.4629,
    ),
    _RegionArea(
      sido: '경북',
      areaNo: '4700000000',
      latitude: 36.5760,
      longitude: 128.5056,
    ),
    _RegionArea(
      sido: '경남',
      areaNo: '4800000000',
      latitude: 35.2383,
      longitude: 128.6924,
    ),
    _RegionArea(
      sido: '제주',
      areaNo: '5000000000',
      latitude: 33.4996,
      longitude: 126.5312,
    ),
  ];

  final http.Client _client;
  final bool _ownsClient;
  final String _apiKey;
  final DateTime Function() _now;

  final Map<String, ({DateTime fetchedAt, Map<int, int> hourlyUv, DateTime baseTime})>
  _cache = {};
  final Map<String, Future<int?>> _inFlight = {};
  DateTime? _cooldownUntil;

  KmaUvIndexService({
    http.Client? client,
    String? apiKey,
    DateTime Function()? nowProvider,
  }) : _client = client ?? http.Client(),
       _ownsClient = client == null,
       _apiKey = apiKey ?? _defaultApiKey,
       _now = nowProvider ?? DateTime.now;

  void dispose() {
    if (_ownsClient) _client.close();
  }

  bool get isInRateLimitCooldown {
    final until = _cooldownUntil;
    return until != null && _now().isBefore(until);
  }

  /// Resolves a 10-digit administrative `areaNo` from [address] or nearest
  /// regional reference coordinate when address is unavailable.
  static String resolveAreaNo({
    required double latitude,
    required double longitude,
    String? address,
  }) {
    final sido = SidoNameMapper.fromAddress(address);
    if (sido != null) {
      for (final region in _regions) {
        if (region.sido == sido) return region.areaNo;
      }
    }

    var best = _regions.first;
    var bestDist = double.infinity;
    for (final region in _regions) {
      final dLat = latitude - region.latitude;
      final dLon = longitude - region.longitude;
      final dist = dLat * dLat + dLon * dLon;
      if (dist < bestDist) {
        bestDist = dist;
        best = region;
      }
    }
    return best.areaNo;
  }

  static DateTime _toKst(DateTime time) {
    final kst = time.toUtc().add(const Duration(hours: 9));
    return DateTime(
      kst.year,
      kst.month,
      kst.day,
      kst.hour,
      kst.minute,
      kst.second,
      kst.millisecond,
      kst.microsecond,
    );
  }

  /// Computes KMA `getUVIdxV5` `time` query parameter (`yyyyMMddHH`, 06/18 KST).
  static String issueTimeParam(DateTime now) {
    final kstNow = _toKst(now);
    final DateTime base;
    if (kstNow.hour >= 18) {
      base = DateTime(kstNow.year, kstNow.month, kstNow.day, 18);
    } else if (kstNow.hour >= 6) {
      base = DateTime(kstNow.year, kstNow.month, kstNow.day, 6);
    } else {
      final yesterday = kstNow.subtract(const Duration(days: 1));
      base = DateTime(yesterday.year, yesterday.month, yesterday.day, 18);
    }

    return '${base.year}${base.month.toString().padLeft(2, '0')}'
        '${base.day.toString().padLeft(2, '0')}'
        '${base.hour.toString().padLeft(2, '0')}';
  }

  /// Fetches forecasted UV index from `LivingWthrIdxServiceV5/getUVIdxV5`.
  ///
  /// Returns `null` when key is missing, `NO_DATA`, timeout, or request failure.
  Future<int?> getUvIndex({
    required double latitude,
    required double longitude,
    String? address,
  }) async {
    if (_apiKey.trim().isEmpty) {
      return null;
    }

    final currentNow = _now();
    final kstNow = _toKst(currentNow);
    final areaNo = resolveAreaNo(
      latitude: latitude,
      longitude: longitude,
      address: address,
    );

    final cached = _cache[areaNo];
    if (cached != null && currentNow.difference(cached.fetchedAt) < _cacheTtl) {
      return _selectUvForTime(cached.hourlyUv, cached.baseTime, kstNow);
    }

    if (_cooldownUntil != null && currentNow.isBefore(_cooldownUntil!)) {
      if (cached != null && currentNow.difference(cached.fetchedAt) <= _staleTtl) {
        return _selectUvForTime(cached.hourlyUv, cached.baseTime, kstNow);
      }
      return null;
    }

    final existing = _inFlight[areaNo];
    if (existing != null) return existing;

    final future = () async {
      try {
        final timeParam = issueTimeParam(kstNow);
        final uri = Uri.parse(_endpoint).replace(
          queryParameters: {
            'serviceKey': _apiKey,
            'pageNo': '1',
            'numOfRows': '10',
            'dataType': 'JSON',
            'areaNo': areaNo,
            'time': timeParam,
          },
        );

        final response = await _client.get(uri).timeout(_requestTimeout);
        if (response.statusCode == 429) {
          _cooldownUntil = currentNow.add(_rateLimitCooldown);
          return _staleFallback(areaNo, currentNow);
        }
        if (response.statusCode != 200) {
          throw ServerException(
            message: 'KMA UV index request failed.',
            statusCode: response.statusCode,
          );
        }

        final bodyText = utf8.decode(response.bodyBytes, allowMalformed: true);
        if (bodyText.trimLeft().startsWith('<')) {
          if (bodyText.contains('<returnReasonCode>22</returnReasonCode>') ||
              bodyText.contains('<resultCode>22</resultCode>')) {
            _cooldownUntil = currentNow.add(_rateLimitCooldown);
          }
          return _staleFallback(areaNo, currentNow);
        }

        final decoded = json.decode(bodyText);
        if (decoded is! Map<String, dynamic>) return null;
        final responseMap = decoded['response'];
        if (responseMap is! Map<String, dynamic>) return null;

        final header = responseMap['header'] as Map<String, dynamic>? ?? const {};
        final resultCode = header['resultCode']?.toString().trim();
        if (resultCode == '22') {
          _cooldownUntil = currentNow.add(_rateLimitCooldown);
          return _staleFallback(areaNo, currentNow);
        }
        if (resultCode == '03') {
          return null;
        }
        if (resultCode != '00') {
          throw ServerException(
            message: 'KMA UV index API rejected request ($resultCode).',
          );
        }

        final body = responseMap['body'] as Map<String, dynamic>? ?? const {};
        final itemsContainer = body['items'];
        final rawItems = itemsContainer is Map<String, dynamic>
            ? itemsContainer['item']
            : null;
        final items = _asItemList(rawItems);
        if (items.isEmpty) return null;

        final first = items.first;
        final baseTime =
            _parseDateHour(first['date']?.toString() ?? timeParam) ??
            _parseDateHour(timeParam) ??
            kstNow;
        final hourlyUv = _extractHourlyUvMap(first);
        if (hourlyUv.isEmpty) return null;

        _putCache(
          areaNo,
          (
            fetchedAt: currentNow,
            hourlyUv: hourlyUv,
            baseTime: baseTime,
          ),
          now: currentNow,
        );
        return _selectUvForTime(hourlyUv, baseTime, kstNow);
      } catch (error) {
        LoggerUtils.warning(
          'KMA 자외선지수(V5) 조회 비차단 폴백 (heuristic)',
          tag: 'KMA_UV',
          data: {'errorType': error.runtimeType.toString()},
        );
        return _staleFallback(areaNo, currentNow);
      } finally {
        unawaited(_inFlight.remove(areaNo));
      }
    }();

    _inFlight[areaNo] = future;
    return future;
  }

  void _putCache(
    String areaNo,
    ({DateTime fetchedAt, Map<int, int> hourlyUv, DateTime baseTime}) entry, {
    required DateTime now,
  }) {
    _cache.remove(areaNo);
    _cache.removeWhere((_, v) => now.difference(v.fetchedAt) > _staleTtl);
    while (_cache.length >= _maxCacheEntries && _cache.isNotEmpty) {
      String? oldestKey;
      DateTime? oldestTime;
      for (final item in _cache.entries) {
        if (oldestTime == null || item.value.fetchedAt.isBefore(oldestTime)) {
          oldestTime = item.value.fetchedAt;
          oldestKey = item.key;
        }
      }
      if (oldestKey == null) break;
      _cache.remove(oldestKey);
    }
    _cache[areaNo] = entry;
  }

  int? _staleFallback(String areaNo, DateTime now) {
    final cached = _cache[areaNo];
    if (cached != null && now.difference(cached.fetchedAt) <= _staleTtl) {
      return _selectUvForTime(cached.hourlyUv, cached.baseTime, _toKst(now));
    }
    return null;
  }

  static Map<int, int> _extractHourlyUvMap(Map<String, dynamic> item) {
    final result = <int, int>{};
    for (final entry in item.entries) {
      final match = RegExp(r'^h(\d+)$').firstMatch(entry.key);
      if (match == null) continue;
      final hourOffset = int.tryParse(match.group(1)!);
      final rawVal = entry.value?.toString().trim() ?? '';
      if (hourOffset == null || rawVal.isEmpty) continue;
      final parsed = int.tryParse(rawVal) ?? double.tryParse(rawVal)?.round();
      if (parsed == null) continue;
      result[hourOffset] = math.max(0, math.min(15, parsed));
    }
    return result;
  }

  static int? _selectUvForTime(
    Map<int, int> hourlyUv,
    DateTime baseTime,
    DateTime now,
  ) {
    if (hourlyUv.isEmpty) return null;
    final kstNow = _toKst(now);
    final targetOffset = kstNow.difference(baseTime).inHours;
    int? bestOffset;
    int? bestDiff;

    for (final offset in hourlyUv.keys) {
      final diff = (offset - targetOffset).abs();
      if (bestDiff == null ||
          diff < bestDiff ||
          (diff == bestDiff && offset >= targetOffset)) {
        bestDiff = diff;
        bestOffset = offset;
      }
    }
    return bestOffset == null ? null : hourlyUv[bestOffset];
  }

  static DateTime? _parseDateHour(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 10) return null;
    final year = int.tryParse(digits.substring(0, 4));
    final month = int.tryParse(digits.substring(4, 6));
    final day = int.tryParse(digits.substring(6, 8));
    final hour = int.tryParse(digits.substring(8, 10));
    if (year == null || month == null || day == null || hour == null) {
      return null;
    }
    return DateTime(year, month, day, hour);
  }

  static List<Map<String, dynamic>> _asItemList(dynamic rawItems) {
    if (rawItems is List) {
      return rawItems.whereType<Map<String, dynamic>>().toList();
    }
    if (rawItems is Map<String, dynamic>) {
      return [rawItems];
    }
    return const [];
  }
}
