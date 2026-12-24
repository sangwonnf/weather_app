import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../../core/utils/logger_utils.dart';
import '../../../../shared/errors/exceptions.dart';
import '../../domain/entities/weather_warning.dart';
import 'sido_name_mapper.dart';

class _RawWarningEntry {
  final WeatherWarning warning;
  final String areasRaw;

  const _RawWarningEntry({
    required this.warning,
    required this.areasRaw,
  });
}

/// KMA Weather Warning service (`WthrWrnInfoService/getPwnStatus`).
///
/// - Uses 8s request timeout and 15m TTL global cache with single-flight dedup.
/// - Treats `resultCode == '03'` (NO_DATA) as an empty warning list without error.
/// - Activates 20m cooldown on HTTP 429 or KMA `resultCode == '22'`.
class KmaWarningService {
  static const String _defaultApiKey = String.fromEnvironment(
    'KOREA_WEATHER_API_KEY',
  );
  static const String _pwnStatusUrl =
      'https://apis.data.go.kr/1360000/WthrWrnInfoService/getPwnStatus';
  static const Duration _cacheTtl = Duration(minutes: 15);
  static const Duration _rateLimitCooldown = Duration(minutes: 20);
  static const Duration _requestTimeout = Duration(seconds: 8);

  final http.Client _client;
  final bool _ownsClient;
  final String _apiKey;
  final DateTime Function() _now;

  DateTime? _cachedAt;
  List<_RawWarningEntry>? _cachedEntries;
  Future<List<_RawWarningEntry>>? _inFlight;
  DateTime? _cooldownUntil;

  KmaWarningService({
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

  /// Fetches active KMA weather warnings filtered for [address] when provided.
  ///
  /// Returns an empty list on missing key, `NO_DATA (03)`, timeout, or error
  /// so auxiliary warning lookups never fail or block the main weather flow.
  Future<List<WeatherWarning>> getActiveWarnings({String? address}) async {
    if (_apiKey.trim().isEmpty) {
      return const [];
    }

    final currentNow = _now();
    try {
      final entries = await _fetchEntries(now: currentNow);
      return _filterEntriesForAddress(entries, address: address);
    } catch (error) {
      LoggerUtils.warning(
        'KMA 기상특보 조회 비차단 폴백 (empty)',
        tag: 'KMA_WRN',
        data: {'errorType': error.runtimeType.toString()},
      );
      return const [];
    }
  }

  Future<List<_RawWarningEntry>> _fetchEntries({required DateTime now}) async {
    final cached = _cachedEntries;
    final cachedAt = _cachedAt;
    if (cached != null && cachedAt != null && now.difference(cachedAt) < _cacheTtl) {
      return cached;
    }

    if (_cooldownUntil != null && now.isBefore(_cooldownUntil!)) {
      return cached ?? const [];
    }

    final existing = _inFlight;
    if (existing != null) return existing;

    final future = () async {
      try {
        final uri = Uri.parse(_pwnStatusUrl).replace(
          queryParameters: {
            'serviceKey': _apiKey,
            'pageNo': '1',
            'numOfRows': '10',
            'dataType': 'JSON',
          },
        );
        final response = await _client.get(uri).timeout(_requestTimeout);
        if (response.statusCode == 429) {
          _cooldownUntil = now.add(_rateLimitCooldown);
          return cached ?? const <_RawWarningEntry>[];
        }
        if (response.statusCode != 200) {
          throw ServerException(
            message: 'KMA warning request failed.',
            statusCode: response.statusCode,
          );
        }

        final bodyText = utf8.decode(response.bodyBytes, allowMalformed: true);
        if (bodyText.trimLeft().startsWith('<')) {
          if (bodyText.contains('<returnReasonCode>22</returnReasonCode>') ||
              bodyText.contains('<resultCode>22</resultCode>')) {
            _cooldownUntil = now.add(_rateLimitCooldown);
          }
          return cached ?? const <_RawWarningEntry>[];
        }

        final decoded = json.decode(bodyText);
        if (decoded is! Map<String, dynamic>) {
          return const <_RawWarningEntry>[];
        }

        final responseMap = decoded['response'];
        if (responseMap is! Map<String, dynamic>) {
          return const <_RawWarningEntry>[];
        }

        final header = responseMap['header'] as Map<String, dynamic>? ?? const {};
        final resultCode = header['resultCode']?.toString().trim();

        if (resultCode == '22') {
          _cooldownUntil = now.add(_rateLimitCooldown);
          return cached ?? const <_RawWarningEntry>[];
        }

        if (resultCode == '03') {
          const empty = <_RawWarningEntry>[];
          _cachedEntries = empty;
          _cachedAt = now;
          return empty;
        }

        if (resultCode != '00') {
          throw ServerException(
            message: 'KMA warning API rejected request ($resultCode).',
          );
        }

        final body = responseMap['body'] as Map<String, dynamic>? ?? const {};
        final itemsContainer = body['items'];
        final rawItems = itemsContainer is Map<String, dynamic>
            ? itemsContainer['item']
            : null;
        final itemList = _asItemList(rawItems);
        final parsed = _parseRawEntries(itemList);
        _cachedEntries = parsed;
        _cachedAt = now;
        return parsed;
      } finally {
        _inFlight = null;
      }
    }();

    _inFlight = future;
    return future;
  }

  static List<WeatherWarning> _filterEntriesForAddress(
    List<_RawWarningEntry> entries, {
    String? address,
  }) {
    if (entries.isEmpty) return const [];

    final trimmedAddress = address?.trim() ?? '';
    final filtered = <WeatherWarning>[];
    final seen = <String>{};

    for (final entry in entries) {
      if (!_matchesAddress(entry.areasRaw, trimmedAddress)) continue;
      final key = '${entry.warning.title}|${entry.warning.areaName ?? ''}';
      if (seen.add(key)) {
        filtered.add(entry.warning);
      }
    }
    return List<WeatherWarning>.unmodifiable(filtered);
  }

  static List<_RawWarningEntry> _parseRawEntries(
    List<Map<String, dynamic>> items,
  ) {
    final entries = <_RawWarningEntry>[];

    for (final item in items) {
      final issuedAt = _parseTimestamp(
        item['tmFc']?.toString() ?? item['tmEf']?.toString(),
      );

      // 1) `getPwnStatus` multi-line `t6` field
      final t6 = item['t6']?.toString().trim() ?? '';
      if (t6.isNotEmpty) {
        final lines = t6.split(RegExp(r'\r?\n'));
        for (final rawLine in lines) {
          final cleaned = rawLine
              .trim()
              .replaceFirst(RegExp(r'^[oO○●\-\*]\s*'), '')
              .trim();
          if (cleaned.isEmpty ||
              cleaned.contains('특보없음') ||
              cleaned.contains('해당없음') ||
              cleaned == '없음') {
            continue;
          }

          final colonIndex = cleaned.indexOf(':');
          final String title;
          final String areasRaw;
          if (colonIndex > 0) {
            title = cleaned.substring(0, colonIndex).trim();
            areasRaw = cleaned.substring(colonIndex + 1).trim();
          } else {
            title = cleaned;
            areasRaw = item['areaName']?.toString().trim() ?? '';
          }

          if (title.isEmpty) continue;
          final kind = classifyKind(title);
          final severity = classifySeverity(title);
          if (kind == WeatherWarningKind.other &&
              severity == WeatherWarningSeverity.unknown &&
              !title.contains('특보')) {
            continue;
          }

          entries.add(
            _RawWarningEntry(
              warning: WeatherWarning(
                title: title,
                kind: kind,
                severity: severity,
                issuedAt: issuedAt,
                areaName: areasRaw.isEmpty ? null : areasRaw,
              ),
              areasRaw: areasRaw,
            ),
          );
        }
        continue;
      }

      // 2) Structured `getWthrWrnMsg` / item fields
      final title =
          item['title']?.toString().trim() ??
          item['t1']?.toString().trim() ??
          item['warnVar']?.toString().trim() ??
          '';
      if (title.isEmpty || title.contains('특보없음') || title.contains('해당없음')) {
        continue;
      }
      final areasRaw =
          item['areaName']?.toString().trim() ?? item['t2']?.toString().trim() ?? '';

      entries.add(
        _RawWarningEntry(
          warning: WeatherWarning(
            title: title,
            kind: classifyKind(title),
            severity: classifySeverity(title),
            issuedAt: issuedAt,
            areaName: areasRaw.isEmpty ? null : areasRaw,
          ),
          areasRaw: areasRaw,
        ),
      );
    }

    return entries;
  }

  static WeatherWarningKind classifyKind(String title) {
    if (title.contains('호우')) return WeatherWarningKind.heavyRain;
    if (title.contains('대설')) return WeatherWarningKind.heavySnow;
    if (title.contains('강풍')) return WeatherWarningKind.strongWind;
    if (title.contains('폭염')) return WeatherWarningKind.heatWave;
    if (title.contains('한파')) return WeatherWarningKind.coldWave;
    if (title.contains('황사')) return WeatherWarningKind.yellowDust;
    if (title.contains('태풍')) return WeatherWarningKind.typhoon;
    if (title.contains('풍랑') || title.contains('폭풍해일')) {
      return WeatherWarningKind.stormSurge;
    }
    if (title.contains('건조')) return WeatherWarningKind.dry;
    return WeatherWarningKind.other;
  }

  static WeatherWarningSeverity classifySeverity(String title) {
    if (title.contains('경보')) return WeatherWarningSeverity.warning;
    if (title.contains('주의보')) return WeatherWarningSeverity.advisory;
    return WeatherWarningSeverity.unknown;
  }

  static const Map<String, List<String>> _seoulZones = {
    '동남권': ['강남', '서초', '송파', '강동'],
    '동북권': ['동대문', '중랑', '성북', '강북', '도봉', '노원', '성동', '광진'],
    '서남권': ['영등포', '구로', '금천', '관악', '동작', '양천', '강서'],
    '서북권': ['종로', '중구', '용산', '서대문', '마포', '은평'],
  };

  /// KMA 특보 구역명 that [SidoNameMapper] cannot resolve to the right 시·도
  /// (prefix lookup turns '전남광주통합시' into '전남').
  static const Map<String, String> _kmaRegionSido = {'전남광주통합시': '전남광주'};

  /// '서해5도' covers only 옹진군's 백령·대청(소청)·연평 islands, never the rest of 인천.
  static const String _westSeaRegion = '서해5도';
  static const List<String> _westSeaIslands = ['백령', '대청', '연평'];

  static bool _isWestSeaIslandAddress(String? sido, String address) =>
      sido == '인천' && address.contains('옹진') && _westSeaIslands.any(address.contains);

  static String? _regionSido(String name) =>
      _kmaRegionSido[name] ?? SidoNameMapper.fromAddress(name);

  static bool _matchesAddress(String areasRaw, String address) {
    final trimmedAreas = areasRaw.trim();
    if (trimmedAreas.isEmpty) return false;
    if (trimmedAreas.contains('전국')) return true;
    if (address.isEmpty) return false;

    final sido = SidoNameMapper.fromAddress(address);
    final legacySido = _legacyJeonnamGwangjuSido(address, sido);
    bool isAddressSido(String? regionSido) =>
        regionSido != null && (regionSido == sido || regionSido == legacySido);
    final tokens = _extractAddressTokens(address, sido: sido);
    final segments = _splitTopLevelComma(trimmedAreas);

    for (final segment in segments) {
      if (_isMarineSegment(segment)) continue;

      final openParen = segment.indexOf('(');
      final closeParen = segment.lastIndexOf(')');

      if (openParen > 0 && closeParen > openParen) {
        final regionName = segment.substring(0, openParen).trim();
        final subAreaText = segment.substring(openParen + 1, closeParen).trim();
        if (_isMarineSegment(regionName)) continue;

        final regionSido = _regionSido(regionName) ?? regionName;
        final regionMatchesSido = regionName == _westSeaRegion
            ? _isWestSeaIslandAddress(sido, address)
            : sido != null &&
                  (isAddressSido(regionSido) ||
                      (legacySido == null &&
                          (regionName.contains(sido) || sido.contains(regionName))));
        if (!regionMatchesSido) continue;

        if (subAreaText.isEmpty || subAreaText.contains('전역')) {
          return true;
        }
        if (tokens.isEmpty) {
          continue;
        }

        final subAreas = subAreaText
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty);
        for (final sub in subAreas) {
          if (_isMarineSegment(sub)) continue;
          // '전남광주통합시(광주)' names the former 광주광역시, i.e. every 자치구.
          if (legacySido != null && _stripAdminSuffix(sub) == legacySido) {
            return true;
          }
          final seoulDistricts = _seoulZones[sub];
          if (seoulDistricts != null) {
            if (tokens.any(
              (token) => seoulDistricts.any((d) => _tokenMatchesArea(token, d)),
            )) {
              return true;
            }
            continue;
          }
          if (tokens.any((token) => _tokenMatchesArea(token, sub))) {
            return true;
          }
        }
        continue;
      }

      if (segment == _westSeaRegion) {
        if (_isWestSeaIslandAddress(sido, address)) return true;
        continue;
      }
      final segmentSido = _regionSido(segment);
      if (sido != null &&
          (isAddressSido(segmentSido) ||
              segment == sido ||
              _stripAdminSuffix(segment) == sido)) {
        return true;
      }
      // A bare 시·도 segment ('광주') names that 시·도 only; it must not match a
      // same-named 시·군 elsewhere (경기도 광주시).
      if (segmentSido != null) continue;
      if (tokens.any((token) => _tokenMatchesArea(token, segment))) {
        return true;
      }
    }

    return false;
  }

  /// After the 2026-07 광주·전남 통합 KMA may still name 특보 구역 by the former
  /// 시·도. Former 광주광역시 areas are the 자치구; former 전라남도 areas are 시·군.
  static String? _legacyJeonnamGwangjuSido(String address, String? sido) {
    if (sido != '전남광주') return null;
    final parts = address.trim().split(RegExp(r'\s+'));
    if (parts.length < 2) return null;
    return parts[1].endsWith('구') ? '광주' : '전남';
  }

  static bool _isMarineSegment(String text) {
    return text.contains('앞바다') || text.contains('먼바다') || text.contains('해상');
  }

  static bool _tokenMatchesArea(String token, String area) {
    final cleanArea = area.trim().replaceFirst(RegExp(r'(평지|산지)$'), '').trim();
    if (cleanArea.isEmpty) return false;
    final normArea = _stripAdminSuffix(cleanArea);
    if (normArea.isEmpty) return false;

    if (token == cleanArea || token == normArea) return true;

    // 1-character district names (preserved as e.g. '중구', '동구', '서구', '남구', '북구')
    // must match exact district name or single-character sub-area (e.g. '동구' <-> '동')
    // without substring-matching unrelated districts like '강동구' or '동대문구'.
    final rawStrippedToken = _rawStripSingleSuffix(token);
    if (rawStrippedToken.length == 1) {
      return cleanArea == token || cleanArea == rawStrippedToken;
    }
    final rawStrippedArea = _rawStripSingleSuffix(cleanArea);
    if (rawStrippedArea.length == 1) {
      return token == cleanArea || token == rawStrippedArea;
    }

    return cleanArea.contains(token) || normArea.contains(token);
  }

  static List<String> _splitTopLevelComma(String input) {
    final result = <String>[];
    final buffer = StringBuffer();
    var depth = 0;

    for (var i = 0; i < input.length; i++) {
      final char = input[i];
      if (char == '(') {
        depth++;
        buffer.write(char);
      } else if (char == ')') {
        if (depth > 0) depth--;
        buffer.write(char);
      } else if (char == ',' && depth == 0) {
        final token = buffer.toString().trim();
        if (token.isNotEmpty) result.add(token);
        buffer.clear();
      } else {
        buffer.write(char);
      }
    }

    final trailing = buffer.toString().trim();
    if (trailing.isNotEmpty) result.add(trailing);
    return result;
  }

  static List<String> _extractAddressTokens(String address, {String? sido}) {
    final tokens = <String>[];
    for (final raw in address.split(RegExp(r'\s+'))) {
      final token = raw.trim();
      if (token.isEmpty) continue;
      if (sido != null && (token == sido || SidoNameMapper.mapLevel1(token) == sido)) {
        continue;
      }
      final stripped = _stripAdminSuffix(token);
      if (stripped.length >= 2) {
        tokens.add(stripped);
      }
    }
    return tokens;
  }

  static String _rawStripSingleSuffix(String value) {
    return value.trim().replaceFirst(RegExp(r'[시군구읍면동도]$'), '').trim();
  }

  static String _stripAdminSuffix(String value) {
    final trimmed = value
        .trim()
        .replaceFirst(
          RegExp(r'(특별자치시|특별자치도|특별시|광역시|평지|산지)$'),
          '',
        )
        .trim();
    final stripped = _rawStripSingleSuffix(trimmed);
    if (stripped.length < 2) {
      return trimmed;
    }
    return stripped;
  }

  static DateTime? _parseTimestamp(String? raw) {
    if (raw == null) return null;
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 10) return null;
    final year = int.tryParse(digits.substring(0, 4));
    final month = int.tryParse(digits.substring(4, 6));
    final day = int.tryParse(digits.substring(6, 8));
    final hour = int.tryParse(digits.substring(8, 10));
    final minute = digits.length >= 12 ? int.tryParse(digits.substring(10, 12)) ?? 0 : 0;
    if (year == null || month == null || day == null || hour == null) {
      return null;
    }
    return DateTime(year, month, day, hour, minute);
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
