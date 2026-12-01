import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;

import '../../../../core/utils/logger_utils.dart';
import '../../../../shared/errors/exceptions.dart';
import '../../domain/derived_weather_metrics.dart';
import '../../domain/entities/hourly_weather.dart';
import '../../domain/entities/observation_provenance.dart';
import '../../domain/entities/weather_condition_type.dart';
import '../../domain/entities/weather_forecast.dart';
import '../asos_stations.dart';
import '../models/korea_weather_data.dart';

/// KMA VilageFcstInfoService_2.0 adapter (`getVilageFcst`, `getUltraSrtNcst`,
/// `getUltraSrtFcst`).
class KoreaWeatherService {
  static const String _apiKey = String.fromEnvironment('KOREA_WEATHER_API_KEY');
  static const String _baseUrl =
      'https://apis.data.go.kr/1360000/VilageFcstInfoService_2.0';
  static const String _asosUrl =
      'https://apis.data.go.kr/1360000/AsosHourlyInfoService/getWthrDataList';
  static const int _pageSize = 1000;
  static const int _maxPages = 10;

  /// Normalizes [dt] to Korea Standard Time (UTC+9) wall-clock components.
  static DateTime toKst(DateTime dt) {
    if (!dt.isUtc && dt.timeZoneOffset == const Duration(hours: 9)) {
      return DateTime(
        dt.year,
        dt.month,
        dt.day,
        dt.hour,
        dt.minute,
        dt.second,
        dt.millisecond,
        dt.microsecond,
      );
    }
    final u = dt.toUtc().add(const Duration(hours: 9));
    return DateTime(
      u.year,
      u.month,
      u.day,
      u.hour,
      u.minute,
      u.second,
      u.millisecond,
      u.microsecond,
    );
  }

  static String _decodeBodyText(http.Response response) {
    final bodyText = utf8.decode(response.bodyBytes, allowMalformed: true);
    if (bodyText.trimLeft().startsWith('<')) {
      if (bodyText.contains('<returnReasonCode>22</returnReasonCode>') ||
          bodyText.contains('<resultCode>22</resultCode>')) {
        throw const ServerException(
          message: 'KMA API rate limit exceeded (code 22)',
          statusCode: 429,
        );
      }
    }
    return bodyText;
  }

  /// KMA short-term village forecast (`getVilageFcst`), with `pageNo`
  /// pagination when `totalCount > pageNo * 1000` (BUG-06).
  static Future<KoreaWeatherData> getWeatherForecast({
    required int nx,
    required int ny,
    required String baseDate,
    required String baseTime,
    http.Client? client,
    String? apiKey,
    DateTime? now,
  }) async {
    final stopwatch = Stopwatch()..start();
    final key = apiKey ?? _apiKey;
    LoggerUtils.info(
      'KMA 단기예보 요청 시작',
      tag: 'KMA',
      data: {
        'endpoint': 'getVilageFcst',
        'apiKeyConfigured': key.isNotEmpty,
        'nx': nx,
        'ny': ny,
        'baseDate': baseDate,
        'baseTime': baseTime,
      },
    );

    final ownsClient = client == null;
    final httpClient = client ?? http.Client();
    try {
      if (key.isEmpty) {
        LoggerUtils.error(
          'KMA 단기예보 요청 중단: API 키가 설정되지 않았습니다',
          tag: 'KMA',
        );
        throw const ValidationException(
          message: 'KOREA_WEATHER_API_KEY dart-define is not configured',
        );
      }

      final allItems = <Map<String, dynamic>>[];
      var pageNo = 1;

      while (true) {
        final uri = Uri.parse('$_baseUrl/getVilageFcst').replace(
          queryParameters: {
            'serviceKey': key,
            'pageNo': '$pageNo',
            'numOfRows': '$_pageSize',
            'dataType': 'JSON',
            'base_date': baseDate,
            'base_time': baseTime,
            'nx': nx.toString(),
            'ny': ny.toString(),
          },
        );

        final http.Response response;
        try {
          response = await httpClient
              .get(uri)
              .timeout(Duration(seconds: pageNo == 1 ? 15 : 6));
        } catch (error) {
          // Later pages only extend the far-day tail; keep page 1 when they stall.
          if (pageNo == 1) rethrow;
          LoggerUtils.warning(
            'KMA 단기예보 추가 페이지 실패: 수신한 페이지로 계속합니다',
            tag: 'KMA',
            data: {'pageNo': pageNo, 'errorType': error.runtimeType.toString()},
          );
          break;
        }
        LoggerUtils.info(
          'KMA 단기예보 HTTP 응답 수신',
          tag: 'KMA',
          data: {
            'pageNo': pageNo,
            'statusCode': response.statusCode,
            'durationMs': stopwatch.elapsedMilliseconds,
            'responseBytes': response.bodyBytes.length,
          },
        );

        if (response.statusCode == 429) {
          throw const ServerException(
            message: 'KMA forecast rate limit exceeded (429).',
            statusCode: 429,
          );
        }
        if (response.statusCode != 200) {
          LoggerUtils.warning(
            'KMA 단기예보 실패: HTTP 상태 코드 오류',
            tag: 'KMA',
            data: {'statusCode': response.statusCode, 'pageNo': pageNo},
          );
          throw ServerException(
            message: 'KMA forecast request failed.',
            statusCode: response.statusCode,
          );
        }

        final bodyText = _decodeBodyText(response);
        final jsonData = json.decode(bodyText);
        if (jsonData is! Map<String, dynamic>) {
          throw const FormatException('Invalid KMA forecast JSON payload');
        }
        final responseMap = jsonData['response'];
        if (responseMap is! Map<String, dynamic>) {
          throw const FormatException('Missing KMA response envelope');
        }
        final header = responseMap['header'] as Map<String, dynamic>? ?? const {};
        final resultCode = header['resultCode']?.toString();
        final resultMessage = header['resultMsg']?.toString();
        LoggerUtils.info(
          'KMA 단기예보 응답 헤더 확인',
          tag: 'KMA',
          data: {
            'pageNo': pageNo,
            'resultCode': resultCode,
            'resultMessage': _safeLogText(resultMessage),
          },
        );
        if (resultCode == '22') {
          throw const ServerException(
            message: 'KMA forecast daily limit exceeded (resultCode: 22).',
            statusCode: 429,
          );
        }
        if (resultCode != '00') {
          LoggerUtils.warning(
            'KMA 단기예보 실패: API가 요청을 거부했습니다',
            tag: 'KMA',
            data: {'resultCode': resultCode, 'pageNo': pageNo},
          );
          throw ServerException(
            message: 'KMA forecast API rejected the request ($resultCode).',
          );
        }

        final body = responseMap['body'] as Map<String, dynamic>? ?? const {};
        final itemsContainer = body['items'];
        final rawItems = itemsContainer is Map<String, dynamic>
            ? itemsContainer['item']
            : null;
        final pageItems = _asItemList(rawItems);
        allItems.addAll(pageItems);

        final totalCount =
            int.tryParse(body['totalCount']?.toString() ?? '') ?? allItems.length;
        if (totalCount <= pageNo * _pageSize ||
            pageItems.isEmpty ||
            pageNo >= _maxPages) {
          break;
        }
        pageNo++;
      }

      LoggerUtils.info(
        'KMA 단기예보 데이터 파싱 시작',
        tag: 'KMA',
        data: {'itemCount': allItems.length},
      );
      final baseDateTime = _tryParseBaseDateTime(baseDate, baseTime);
      final weatherData = parseWeatherData(
        allItems,
        now: now,
        baseDateTime: baseDateTime,
      );
      LoggerUtils.info(
        'KMA 단기예보 데이터 파싱 완료',
        tag: 'KMA',
        data: {
          'temperatureAvailable': weatherData.temperature != null,
          'hourlyCount': weatherData.hourlyForecast.length,
          'dailyCount': weatherData.dailyForecast.length,
        },
      );
      return weatherData;
    } catch (error, stackTrace) {
      LoggerUtils.error(
        'KMA 단기예보 요청 실패',
        tag: 'KMA',
        data: {
          'apiKeyConfigured': key.isNotEmpty,
          'durationMs': stopwatch.elapsedMilliseconds,
          'errorType': error.runtimeType.toString(),
          'errorMessage': _safeLogText(error),
        },
        stackTrace: stackTrace,
      );
      if (error is FormatException ||
          error is ServerException ||
          error is ValidationException) {
        rethrow;
      }
      throw const NetworkException(message: 'KMA forecast request failed.');
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  /// KMA ultra-short-term observation (`getUltraSrtNcst`).
  static Future<KoreaObservationData> getCurrentObservation({
    required int nx,
    required int ny,
    required String baseDate,
    required String baseTime,
    http.Client? client,
    String? apiKey,
  }) async {
    final stopwatch = Stopwatch()..start();
    final key = apiKey ?? _apiKey;
    LoggerUtils.info(
      'KMA 초단기실황 요청 시작',
      tag: 'KMA',
      data: {
        'endpoint': 'getUltraSrtNcst',
        'apiKeyConfigured': key.isNotEmpty,
        'nx': nx,
        'ny': ny,
        'baseDate': baseDate,
        'baseTime': baseTime,
      },
    );

    final ownsClient = client == null;
    final httpClient = client ?? http.Client();
    try {
      if (key.isEmpty) {
        LoggerUtils.error(
          'KMA 초단기실황 요청 중단: API 키가 설정되지 않았습니다',
          tag: 'KMA',
        );
        throw const ValidationException(
          message: 'KOREA_WEATHER_API_KEY dart-define is not configured',
        );
      }

      final uri = Uri.parse('$_baseUrl/getUltraSrtNcst').replace(
        queryParameters: {
          'serviceKey': key,
          'pageNo': '1',
          'numOfRows': '1000',
          'dataType': 'JSON',
          'base_date': baseDate,
          'base_time': baseTime,
          'nx': nx.toString(),
          'ny': ny.toString(),
        },
      );
      final response = await httpClient.get(uri).timeout(const Duration(seconds: 10));
      LoggerUtils.info(
        'KMA 초단기실황 HTTP 응답 수신',
        tag: 'KMA',
        data: {
          'statusCode': response.statusCode,
          'durationMs': stopwatch.elapsedMilliseconds,
          'responseBytes': response.bodyBytes.length,
        },
      );
      if (response.statusCode == 429) {
        throw const ServerException(
          message: 'KMA observation rate limit exceeded (429).',
          statusCode: 429,
        );
      }
      if (response.statusCode != 200) {
        throw ServerException(
          message: 'KMA observation request failed.',
          statusCode: response.statusCode,
        );
      }

      final bodyText = _decodeBodyText(response);
      final jsonData = json.decode(bodyText) as Map<String, dynamic>;
      final header = jsonData['response']['header'] as Map<String, dynamic>;
      final resultCode = header['resultCode']?.toString();
      LoggerUtils.info(
        'KMA 초단기실황 응답 헤더 확인',
        tag: 'KMA',
        data: {
          'resultCode': resultCode,
          'resultMessage': _safeLogText(header['resultMsg']),
        },
      );
      if (resultCode == '22') {
        throw const ServerException(
          message: 'KMA observation daily limit exceeded (resultCode: 22).',
          statusCode: 429,
        );
      }
      if (resultCode != '00') {
        throw ServerException(
          message: 'KMA observation request was rejected ($resultCode).',
        );
      }

      final items = _asItemList(
        jsonData['response']?['body']?['items']?['item'],
      );
      LoggerUtils.info(
        'KMA 초단기실황 데이터 파싱 완료',
        tag: 'KMA',
        data: {'itemCount': items.length},
      );
      return parseCurrentObservationData(items);
    } catch (error, stackTrace) {
      LoggerUtils.error(
        'KMA 초단기실황 요청 실패',
        tag: 'KMA',
        data: {
          'apiKeyConfigured': key.isNotEmpty,
          'durationMs': stopwatch.elapsedMilliseconds,
          'errorType': error.runtimeType.toString(),
          'errorMessage': _safeLogText(error),
        },
        stackTrace: stackTrace,
      );
      rethrow;
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  /// KMA ultra-short-term 6h forecast (`getUltraSrtFcst`), providing `SKY`,
  /// `RN1`, `PTY`, `T1H`, `REH`, `VEC`, `WSD`, and `LGT` (GAP-01).
  static Future<KoreaUltraShortForecastData> getUltraShortForecast({
    required int nx,
    required int ny,
    String? baseDate,
    String? baseTime,
    http.Client? client,
    String? apiKey,
    DateTime? now,
  }) async {
    final stopwatch = Stopwatch()..start();
    final currentNow = toKst(now ?? DateTime.now());
    final resolvedBase = baseDate != null && baseTime != null
        ? {'baseDate': baseDate, 'baseTime': baseTime}
        : getCurrentUltraShortForecastBaseTime(now: currentNow);
    final key = apiKey ?? _apiKey;

    LoggerUtils.info(
      'KMA 초단기예보 요청 시작',
      tag: 'KMA',
      data: {
        'endpoint': 'getUltraSrtFcst',
        'apiKeyConfigured': key.isNotEmpty,
        'nx': nx,
        'ny': ny,
        'baseDate': resolvedBase['baseDate'],
        'baseTime': resolvedBase['baseTime'],
      },
    );

    final ownsClient = client == null;
    final httpClient = client ?? http.Client();
    try {
      if (key.isEmpty) {
        throw const ValidationException(
          message: 'KOREA_WEATHER_API_KEY dart-define is not configured',
        );
      }

      final uri = Uri.parse('$_baseUrl/getUltraSrtFcst').replace(
        queryParameters: {
          'serviceKey': key,
          'pageNo': '1',
          'numOfRows': '1000',
          'dataType': 'JSON',
          'base_date': resolvedBase['baseDate']!,
          'base_time': resolvedBase['baseTime']!,
          'nx': nx.toString(),
          'ny': ny.toString(),
        },
      );

      final response = await httpClient.get(uri).timeout(const Duration(seconds: 10));
      if (response.statusCode == 429) {
        throw const ServerException(
          message: 'KMA ultra-short forecast rate limit exceeded (429).',
          statusCode: 429,
        );
      }
      if (response.statusCode != 200) {
        throw ServerException(
          message: 'KMA ultra-short forecast request failed.',
          statusCode: response.statusCode,
        );
      }

      final bodyText = _decodeBodyText(response);
      final jsonData = json.decode(bodyText) as Map<String, dynamic>;
      final header = jsonData['response']?['header'] as Map<String, dynamic>?;
      final resultCode = header?['resultCode']?.toString();
      if (resultCode == '22') {
        throw const ServerException(
          message: 'KMA ultra-short forecast daily limit exceeded (resultCode: 22).',
          statusCode: 429,
        );
      }
      if (resultCode != '00') {
        throw ServerException(
          message: 'KMA ultra-short forecast rejected ($resultCode).',
        );
      }

      final items = _asItemList(
        jsonData['response']?['body']?['items']?['item'],
      );
      return parseUltraShortForecast(items, now: currentNow);
    } catch (error, stackTrace) {
      LoggerUtils.error(
        'KMA 초단기예보 요청 실패',
        tag: 'KMA',
        data: {
          'apiKeyConfigured': key.isNotEmpty,
          'durationMs': stopwatch.elapsedMilliseconds,
          'errorType': error.runtimeType.toString(),
          'errorMessage': _safeLogText(error),
        },
        stackTrace: stackTrace,
      );
      rethrow;
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  /// Parses `getUltraSrtFcst` items into [KoreaUltraShortForecastData].
  static KoreaUltraShortForecastData parseUltraShortForecast(
    List<dynamic> items, {
    DateTime? now,
  }) {
    final currentNow = toKst(now ?? DateTime.now());
    final timeData = <String, Map<String, dynamic>>{};

    for (final rawItem in items) {
      if (rawItem is! Map<String, dynamic>) continue;
      final category = rawItem['category']?.toString();
      final fcstValue = rawItem['fcstValue']?.toString();
      final fcstDate = rawItem['fcstDate']?.toString();
      final fcstTime = rawItem['fcstTime']?.toString();
      if (category == null || fcstValue == null || fcstDate == null || fcstTime == null) {
        continue;
      }
      final timeKey = '${fcstDate}_$fcstTime';
      timeData.putIfAbsent(timeKey, () => {})[category] = fcstValue;
    }

    if (timeData.isEmpty) {
      return const KoreaUltraShortForecastData();
    }

    final slots =
        timeData.entries
            .map((entry) {
              final dt = _tryParseForecastDateTime(entry.key);
              return dt == null ? null : MapEntry(dt, entry.value);
            })
            .whereType<MapEntry<DateTime, Map<String, dynamic>>>()
            .toList()
          ..sort((a, b) => a.key.compareTo(b.key));

    if (slots.isEmpty) {
      return const KoreaUltraShortForecastData();
    }

    // Prefer the closest future 1h slot (>= currentNow), falling back to the
    // closest slot overall if all slots are slightly in the past.
    final futureSlots = slots.where((s) => !s.key.isBefore(currentNow)).toList();
    final selectedSlot = futureSlots.isNotEmpty
        ? futureSlots.first
        : _closestSlot(slots, currentNow);
    final selectedValues = selectedSlot.value;

    final ptyCode = parseInt(selectedValues['PTY']);
    final pty = parseRainType(selectedValues['PTY']?.toString());
    final skyCode = parseInt(selectedValues['SKY']);
    final sky = parseSkyCondition(selectedValues['SKY']?.toString());
    final rn1Raw = selectedValues['RN1']?.toString();
    final rn1Value = parseRainfall(rn1Raw, allowQualitativeCode: false);
    final rn1Text = normalizePrecipitationAmount(rn1Raw, 'RN1');
    final lgt = parseDouble(selectedValues['LGT']);

    final hourlyForecast = <HourlyWeather>[];
    for (final slot in slots.take(6)) {
      final v = slot.value;
      final temp = parseDouble(v['T1H']);
      if (temp == null) continue;
      final slotPtyCode = parseInt(v['PTY']);
      final slotPty = parseRainType(v['PTY']?.toString());
      final slotSkyCode = parseInt(v['SKY']);
      final slotSky = parseSkyCondition(v['SKY']?.toString());
      final slotRn1Raw = v['RN1']?.toString();
      final slotRn1 = parseRainfall(slotRn1Raw, allowQualitativeCode: false);
      final slotRn1Text = normalizePrecipitationAmount(slotRn1Raw, 'RN1');
      final slotLgt = parseDouble(v['LGT']);
      final slotWsd = parseDouble(v['WSD']);
      final slotVec = parseInt(v['VEC']);
      final cond = conditionFor(
        slotSky,
        slotPty,
        precipitationMm: slotRn1,
        lightningStrength: slotLgt,
      );
      final norm = WeatherConditionType.resolve(
        condition: cond,
        skyCondition: slotSky,
        precipitationType: slotPty,
        precipitationTypeCode: slotPtyCode,
        precipitationMm: slotRn1,
        lightningStrength: slotLgt,
      );
      hourlyForecast.add(
        HourlyWeather(
          time: slot.key,
          temperature: temp,
          condition: cond,
          precipitationProbability: DerivedWeatherMetrics.precipitationProbability(
            precipitation: slotRn1,
            precipitationType: slotPty ?? 'unknown',
            skyCondition: slotSky ?? 'unknown',
          ),
          precipitationAmount: slotRn1Text,
          windSpeed: slotWsd,
          windDirection: slotVec,
          precipitationType: slotPty,
          precipitationTypeCode: slotPtyCode,
          skyCondition: slotSky,
          skyCode: slotSkyCode,
          precipitationMm: slotRn1,
          lightningStrength: slotLgt,
          normalizedCondition: norm,
        ),
      );
    }

    return KoreaUltraShortForecastData(
      temperature: parseDouble(selectedValues['T1H']),
      humidity: parseInt(selectedValues['REH']),
      windSpeed: parseDouble(selectedValues['WSD']),
      windDirection: parseInt(selectedValues['VEC']),
      precipitation: rn1Value,
      precipitationText: rn1Text,
      precipitationType: pty,
      precipitationTypeCode: ptyCode,
      skyCondition: sky,
      skyCode: skyCode,
      lightningStrength: lgt,
      hourlyForecast: hourlyForecast,
    );
  }

  /// Historical D-1 ASOS observation lookup (P2 / non-realtime only; BUG-02
  /// removed this from the realtime weather pipeline).
  static Future<KoreaSurfaceObservation> getSurfaceObservation({
    required double latitude,
    required double longitude,
    DateTime? now,
  }) async {
    final stopwatch = Stopwatch()..start();
    LoggerUtils.info(
      'KMA ASOS 관측 요청 시작',
      tag: 'KMA',
      data: {
        'endpoint': 'getWthrDataList',
        'apiKeyConfigured': _apiKey.isNotEmpty,
      },
    );
    try {
      if (_apiKey.isEmpty) {
        LoggerUtils.error(
          'KMA ASOS 관측 요청 중단: API 키가 설정되지 않았습니다',
          tag: 'KMA',
        );
        throw Exception('KOREA_WEATHER_API_KEY dart-define is not configured');
      }

      final station = nearestAsosStation(latitude, longitude);
      final current = toKst(now ?? DateTime.now());
      for (final window in _asosWindows(current)) {
        final observation = await _fetchAsosObservation(
          stationId: station.id,
          start: window.$1,
          end: window.$2,
        );
        if (observation != null) {
          LoggerUtils.info(
            'KMA ASOS 관측 데이터 확인',
            tag: 'KMA',
            data: {
              'stationId': station.id,
              'pressureAvailable': observation.pressure != null,
              'visibilityAvailable': observation.visibility != null,
              'durationMs': stopwatch.elapsedMilliseconds,
            },
          );
          return observation;
        }
      }
      throw Exception('KMA ASOS observation is unavailable');
    } catch (error, stackTrace) {
      LoggerUtils.error(
        'KMA ASOS 관측 요청 실패',
        tag: 'KMA',
        data: {
          'apiKeyConfigured': _apiKey.isNotEmpty,
          'durationMs': stopwatch.elapsedMilliseconds,
          'errorType': error.runtimeType.toString(),
          'errorMessage': _safeLogText(error),
        },
        stackTrace: stackTrace,
      );
      rethrow;
    }
  }

  static List<(DateTime, DateTime)> _asosWindows(DateTime now) {
    final kstNow = toKst(now);
    final yesterday = DateTime(kstNow.year, kstNow.month, kstNow.day).subtract(
      const Duration(days: 1),
    );
    return [
      (kstNow.subtract(const Duration(hours: 6)), kstNow),
      (yesterday, yesterday.add(const Duration(hours: 23))),
    ];
  }

  static Future<KoreaSurfaceObservation?> _fetchAsosObservation({
    required String stationId,
    required DateTime start,
    required DateTime end,
  }) async {
    final stopwatch = Stopwatch()..start();
    try {
      final uri = Uri.parse(_asosUrl).replace(
        queryParameters: {
          'serviceKey': _apiKey,
          'pageNo': '1',
          'numOfRows': '24',
          'dataType': 'JSON',
          'dataCd': 'ASOS',
          'dateCd': 'HR',
          'startDt': _yyyyMmDd(start),
          'startHh': start.hour.toString().padLeft(2, '0'),
          'endDt': _yyyyMmDd(end),
          'endHh': end.hour.toString().padLeft(2, '0'),
          'stnIds': stationId,
        },
      );
      final response = await http.get(uri).timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) return null;

      final bodyText = _decodeBodyText(response);
      final jsonData = json.decode(bodyText);
      if (jsonData is! Map<String, dynamic>) return null;
      final header = jsonData['response']?['header'] as Map<String, dynamic>?;
      if (header?['resultCode']?.toString() != '00') return null;

      final rawItems = jsonData['response']?['body']?['items']?['item'];
      final items = _asItemList(rawItems);
      for (final item in items.reversed) {
        final observation = KoreaSurfaceObservation.fromItem(item);
        if (observation.hasData) return observation;
      }
      return null;
    } catch (error, stackTrace) {
      LoggerUtils.error(
        'KMA ASOS 세부 요청 중 예외 발생',
        tag: 'KMA',
        data: {
          'stationId': stationId,
          'durationMs': stopwatch.elapsedMilliseconds,
          'errorType': error.runtimeType.toString(),
          'errorMessage': _safeLogText(error),
        },
        stackTrace: stackTrace,
      );
      rethrow;
    }
  }

  static List<Map<String, dynamic>> _asItemList(dynamic rawItems) {
    if (rawItems is List) {
      return rawItems.whereType<Map<String, dynamic>>().toList();
    }
    if (rawItems is Map<String, dynamic>) return [rawItems];
    return const [];
  }

  static String _yyyyMmDd(DateTime value) {
    return '${value.year}${value.month.toString().padLeft(2, '0')}${value.day.toString().padLeft(2, '0')}';
  }

  static String _safeLogText(Object? value) {
    if (value == null) return '';

    final sanitized = value.toString().replaceAll(
      RegExp(
        r'(serviceKey|key|token|authorization|password)=([^&\s]+)',
        caseSensitive: false,
      ),
      r'$1=<redacted>',
    );
    return sanitized.length > 200 ? '${sanitized.substring(0, 200)}...' : sanitized;
  }

  /// Parses `getUltraSrtNcst` items into [KoreaObservationData] with `±900`
  /// sentinel filtering (BUG-08).
  static KoreaObservationData parseCurrentObservationData(List items) {
    double? temperature;
    int? humidity;
    double? windSpeed;
    int? windDirection;
    double? precipitation;
    String? precipitationType;
    int? precipitationTypeCode;

    for (final rawItem in items) {
      if (rawItem is! Map<String, dynamic>) continue;
      final category = rawItem['category']?.toString();
      final value = rawItem['obsrValue']?.toString();
      switch (category) {
        case 'T1H':
          final parsed = parseDouble(value);
          if (parsed != null) temperature = parsed;
          break;
        case 'REH':
          final parsed = parseInt(value);
          if (parsed != null) humidity = parsed;
          break;
        case 'WSD':
          final parsed = parseDouble(value);
          if (parsed != null) windSpeed = parsed;
          break;
        case 'VEC':
          final parsed = parseInt(value);
          if (parsed != null) windDirection = parsed;
          break;
        case 'RN1':
          final parsed = parseRainfall(
            value,
            allowQualitativeCode: false,
          );
          if (parsed != null) precipitation = parsed;
          break;
        case 'PTY':
          final code = parseInt(value);
          final type = parseRainType(value);
          if (code != null) precipitationTypeCode = code;
          if (type != null) precipitationType = type;
          break;
      }
    }

    return KoreaObservationData(
      temperature: temperature,
      humidity: humidity,
      windSpeed: windSpeed,
      windDirection: windDirection,
      precipitation: precipitation,
      precipitationType: precipitationType,
      precipitationTypeCode: precipitationTypeCode,
    );
  }

  /// Parses `getUltraSrtNcst` items with `±900` sentinel filtering (BUG-08).
  static Map<String, dynamic> parseCurrentObservation(List items) {
    final parsed = parseCurrentObservationData(items);
    return <String, dynamic>{
      if (parsed.temperature != null) 'temperature': parsed.temperature,
      if (parsed.humidity != null) 'humidity': parsed.humidity,
      if (parsed.windSpeed != null) 'windSpeed': parsed.windSpeed,
      if (parsed.windDirection != null) 'windDirection': parsed.windDirection,
      if (parsed.precipitation != null) 'precipitation': parsed.precipitation,
      if (parsed.precipitationTypeCode != null)
        'precipitationTypeCode': parsed.precipitationTypeCode,
      if (parsed.precipitationType != null) 'precipitationType': parsed.precipitationType,
    };
  }

  /// Coordinate-based KMA short-term forecast (daily summary).
  static Future<List<WeatherForecast>> getForecast({
    required double latitude,
    required double longitude,
    http.Client? client,
    String? apiKey,
    DateTime? now,
  }) async {
    final grid = convertToGrid(latitude, longitude);
    final baseTime = getCurrentBaseTime(now: now);
    final weatherData = await getWeatherForecast(
      nx: grid['nx']!,
      ny: grid['ny']!,
      baseDate: baseTime['baseDate']!,
      baseTime: baseTime['baseTime']!,
      client: client,
      apiKey: apiKey,
      now: now,
    );
    return weatherData.dailyForecast;
  }

  /// Parses `getVilageFcst` items into [KoreaWeatherData] with sentinel filtering,
  /// accurate rainfall/snowfall/wind parsing, and KMA seasonal feels-like.
  static KoreaWeatherData parseWeatherData(
    List items, {
    DateTime? now,
    DateTime? baseDateTime,
  }) {
    double? temperature;
    double? maxTemp;
    double? minTemp;
    int? humidity;
    double? precipitation;
    String? precipitationType;
    int? precipitationTypeCode;
    int? pop;
    double? windSpeed;
    int? windDirection;
    String? windSpeedLabel;
    String? skyCondition;
    int? skyCode;
    double? snowDepthCm;
    double? feelsLike;

    final currentNow = toKst(now ?? DateTime.now());
    final Map<String, Map<String, dynamic>> timeData = {};

    for (final rawItem in items) {
      if (rawItem is! Map<String, dynamic>) continue;
      final category = rawItem['category']?.toString();
      final fcstValue = rawItem['fcstValue']?.toString();
      final fcstDate = rawItem['fcstDate']?.toString();
      final fcstTime = rawItem['fcstTime']?.toString();
      if (category == null || fcstValue == null || fcstDate == null || fcstTime == null) {
        continue;
      }
      final timeKey = '${fcstDate}_$fcstTime';
      timeData.putIfAbsent(timeKey, () => {})[category] = fcstValue;
    }

    final hourlyForecast = _buildHourlyForecast(
      timeData,
      currentNow,
      baseDateTime: baseDateTime,
    );
    final dailyForecast = _buildDailyForecast(
      timeData,
      currentNow,
      baseDateTime: baseDateTime,
    );

    final todayKey = _yyyyMmDd(currentNow);
    final todayTemperatures = <double>[];
    final todayMaxCandidates = <double>[];
    final todayMinCandidates = <double>[];
    for (final entry in timeData.entries) {
      if (!entry.key.startsWith('${todayKey}_')) continue;

      final tmp = parseDouble(entry.value['TMP']);
      if (tmp != null) todayTemperatures.add(tmp);

      final tmx = parseDouble(entry.value['TMX']);
      if (tmx != null) todayMaxCandidates.add(tmx);

      final tmn = parseDouble(entry.value['TMN']);
      if (tmn != null) todayMinCandidates.add(tmn);
    }

    if (todayMaxCandidates.isNotEmpty || todayTemperatures.isNotEmpty) {
      maxTemp = [
        ...todayMaxCandidates,
        ...todayTemperatures,
      ].reduce(math.max);
    }
    if (todayMinCandidates.isNotEmpty || todayTemperatures.isNotEmpty) {
      minTemp = [
        ...todayMinCandidates,
        ...todayTemperatures,
      ].reduce(math.min);
    }

    // BUG-10: Use minute-level difference so 50m vs 1h resolves accurately.
    String? bestTimeKey;
    int? minTimeDiffMinutes;

    for (final timeKey in timeData.keys) {
      final dataTime = _tryParseForecastDateTime(timeKey);
      if (dataTime == null) continue;
      final timeDiffMinutes = (dataTime.difference(currentNow).inMinutes).abs();

      if (minTimeDiffMinutes == null || timeDiffMinutes < minTimeDiffMinutes) {
        minTimeDiffMinutes = timeDiffMinutes;
        bestTimeKey = timeKey;
      }
    }

    if (bestTimeKey != null && timeData.containsKey(bestTimeKey)) {
      final selectedData = timeData[bestTimeKey]!;
      final selectedTime = _tryParseForecastDateTime(bestTimeKey)!;
      final isExtended = _isExtendedQualitativeSlot(
        selectedData,
        selectedTime,
        currentNow,
        baseDateTime: baseDateTime,
      );

      selectedData.forEach((category, rawValue) {
        final fcstValue = rawValue?.toString();
        switch (category) {
          case 'TMP':
            final temp = parseDouble(fcstValue);
            if (temp != null) temperature = temp;
            break;
          case 'REH':
            final parsedHumidity = parseInt(fcstValue);
            if (parsedHumidity != null) humidity = parsedHumidity;
            break;
          case 'WSD':
            final wind = parseWindSpeed(fcstValue, isExtendedSlot: isExtended);
            if (wind.speedMs != null) windSpeed = wind.speedMs;
            if (wind.label != null) windSpeedLabel = wind.label;
            break;
          case 'VEC':
            final parsedVec = parseInt(fcstValue);
            if (parsedVec != null) windDirection = parsedVec;
            break;
          case 'PCP':
            final parsedPcp = parseRainfall(
              fcstValue,
              allowQualitativeCode: isExtended,
            );
            if (parsedPcp != null) precipitation = parsedPcp;
            break;
          case 'SNO':
            final parsedSnow = parseSnowfall(
              fcstValue,
              allowQualitativeCode: isExtended,
            );
            if (parsedSnow != null) snowDepthCm = parsedSnow;
            break;
          case 'PTY':
            final code = parseInt(fcstValue);
            final type = parseRainType(fcstValue);
            if (code != null) precipitationTypeCode = code;
            if (type != null) precipitationType = type;
            break;
          case 'SKY':
            final code = parseInt(fcstValue);
            final sky = parseSkyCondition(fcstValue);
            if (code != null) skyCode = code;
            if (sky != null) skyCondition = sky;
            break;
          case 'POP':
            final parsedPop = parseInt(fcstValue);
            if (parsedPop != null) pop = parsedPop;
            break;
        }
      });

      final temp = temperature;
      if (temp != null) {
        maxTemp = maxTemp == null ? temp : math.max(maxTemp, temp);
        minTemp = minTemp == null ? temp : math.min(minTemp, temp);
        feelsLike = DerivedWeatherMetrics.feelsLike(
          temperatureC: temp,
          month: currentNow.month,
          humidity: humidity,
          windSpeedMs: windSpeed,
        );
      }
    }

    return KoreaWeatherData(
      temperature: temperature,
      maxTemperature: maxTemp,
      minTemperature: minTemp,
      humidity: humidity,
      precipitation: precipitation,
      precipitationType: precipitationType,
      precipitationTypeCode: precipitationTypeCode,
      precipitationProbability: pop,
      windSpeed: windSpeed,
      windDirection: windDirection,
      windSpeedLabel: windSpeedLabel,
      skyCondition: skyCondition,
      skyCode: skyCode,
      snowDepthCm: snowDepthCm,
      feelsLike: feelsLike,
      hourlyForecast: hourlyForecast,
      dailyForecast: dailyForecast,
    );
  }

  static List<HourlyWeather> _buildHourlyForecast(
    Map<String, Map<String, dynamic>> timeData,
    DateTime now, {
    DateTime? baseDateTime,
  }) {
    return _forecastSlots(timeData)
        .where(
          (entry) => !entry.key.isBefore(now.subtract(const Duration(hours: 1))),
        )
        .take(24)
        .map(
          (entry) => _hourlyWeatherFor(
            entry.key,
            entry.value,
            now,
            baseDateTime: baseDateTime,
          ),
        )
        .whereType<HourlyWeather>()
        .toList();
  }

  static List<WeatherForecast> _buildDailyForecast(
    Map<String, Map<String, dynamic>> timeData,
    DateTime now, {
    DateTime? baseDateTime,
  }) {
    final byDate = <DateTime, List<MapEntry<DateTime, Map<String, dynamic>>>>{};
    for (final entry in _forecastSlots(timeData)) {
      final date = DateTime(entry.key.year, entry.key.month, entry.key.day);
      byDate.putIfAbsent(date, () => []).add(entry);
    }

    return byDate.entries
        .map((entry) {
          final slots = [...entry.value]..sort((a, b) => a.key.compareTo(b.key));
          final values = slots.map((slot) => slot.value).toList();
          final temperatures = values
              .map((value) => parseDouble(value['TMP']))
              .whereType<double>()
              .toList();
          final maxTemperature =
              _firstNumber(values, 'TMX') ??
              (temperatures.isEmpty ? null : temperatures.reduce(math.max));
          final minTemperature =
              _firstNumber(values, 'TMN') ??
              (temperatures.isEmpty ? null : temperatures.reduce(math.min));
          if (maxTemperature == null || minTemperature == null) return null;

          final condition = _dailyCondition(
            slots,
            now,
            baseDateTime: baseDateTime,
          );
          final firstSlot = slots.first;
          final firstExtended = _isExtendedQualitativeSlot(
            firstSlot.value,
            firstSlot.key,
            now,
            baseDateTime: baseDateTime,
          );
          final firstWind = _firstWind(values, isExtended: firstExtended);
          final norm = WeatherConditionType.fromConditionString(condition);

          return WeatherForecast(
            date: entry.key,
            maxTemperature: maxTemperature,
            minTemperature: minTemperature,
            condition: condition,
            description: descriptionFor(condition),
            humidity: _firstInt(values, 'REH'),
            windSpeed: firstWind.speedMs,
            windSpeedLabel: firstWind.label,
            precipitationAmount: _dailyPrecipitationAmount(
              slots,
              condition,
              now,
              baseDateTime: baseDateTime,
            ),
            icon: condition,
            normalizedCondition: norm,
            hourlyForecast: slots
                .map(
                  (slot) => _hourlyWeatherFor(
                    slot.key,
                    slot.value,
                    now,
                    baseDateTime: baseDateTime,
                  ),
                )
                .whereType<HourlyWeather>()
                .toList(),
          );
        })
        .whereType<WeatherForecast>()
        .toList();
  }

  static List<MapEntry<DateTime, Map<String, dynamic>>> _forecastSlots(
    Map<String, Map<String, dynamic>> timeData,
  ) {
    final result = <MapEntry<DateTime, Map<String, dynamic>>>[];
    for (final entry in timeData.entries) {
      if (entry.value['TMP'] == null) continue;
      final dt = _tryParseForecastDateTime(entry.key);
      if (dt == null) continue;
      result.add(MapEntry(dt, entry.value));
    }
    result.sort((a, b) => a.key.compareTo(b.key));
    return result;
  }

  static DateTime? _tryParseForecastDateTime(String timeKey) {
    final parts = timeKey.split('_');
    if (parts.length != 2) return null;
    final date = parts[0];
    final time = parts[1];
    if (date.length != 8 || time.length < 2) return null;
    final year = int.tryParse(date.substring(0, 4));
    final month = int.tryParse(date.substring(4, 6));
    final day = int.tryParse(date.substring(6, 8));
    final hour = int.tryParse(time.substring(0, 2));
    if (year == null || month == null || day == null || hour == null) {
      return null;
    }
    return DateTime(year, month, day, hour);
  }

  static DateTime? _tryParseBaseDateTime(String baseDate, String baseTime) {
    if (baseDate.length != 8 || baseTime.length < 4) return null;
    final year = int.tryParse(baseDate.substring(0, 4));
    final month = int.tryParse(baseDate.substring(4, 6));
    final day = int.tryParse(baseDate.substring(6, 8));
    final hour = int.tryParse(baseTime.substring(0, 2));
    final minute = int.tryParse(baseTime.substring(2, 4));
    if (year == null || month == null || day == null || hour == null || minute == null) {
      return null;
    }
    return DateTime(year, month, day, hour, minute);
  }

  static HourlyWeather? _hourlyWeatherFor(
    DateTime time,
    Map<String, dynamic> values,
    DateTime now, {
    DateTime? baseDateTime,
  }) {
    final temperature = parseDouble(values['TMP']);
    if (temperature == null) return null;

    final isExtended = _isExtendedQualitativeSlot(
      values,
      time,
      now,
      baseDateTime: baseDateTime,
    );

    final precipitationTypeCode = parseInt(values['PTY']);
    final precipitationType = parseRainType(values['PTY']?.toString());
    final skyCode = parseInt(values['SKY']);
    final skyCondition = parseSkyCondition(values['SKY']?.toString());
    final pcpRaw = values['PCP']?.toString();
    final snoRaw = values['SNO']?.toString();
    final pcpMm = parseRainfall(
      pcpRaw,
      allowQualitativeCode: isExtended,
    );
    final snoCm = parseSnowfall(
      snoRaw,
      allowQualitativeCode: isExtended,
    );
    final wind = parseWindSpeed(values['WSD'], isExtendedSlot: isExtended);
    final windDirection = parseInt(values['VEC']);

    final condition = conditionFor(
      skyCondition,
      precipitationType,
      precipitationMm: pcpMm,
      snowDepthCm: snoCm,
    );
    final norm = WeatherConditionType.resolve(
      condition: condition,
      skyCondition: skyCondition,
      precipitationType: precipitationType,
      precipitationTypeCode: precipitationTypeCode,
      precipitationMm: pcpMm,
      snowDepthCm: snoCm,
    );

    return HourlyWeather(
      time: time,
      temperature: temperature,
      condition: condition,
      precipitationProbability:
          parseInt(values['POP']) ??
          DerivedWeatherMetrics.precipitationProbability(
            precipitation: pcpMm,
            precipitationType: precipitationType ?? 'unknown',
            skyCondition: skyCondition ?? 'unknown',
          ),
      precipitationAmount: _precipitationAmount(
        values,
        condition,
        isExtendedSlot: isExtended,
      ),
      windSpeed: wind.speedMs,
      windDirection: windDirection,
      windSpeedLabel: wind.label,
      precipitationType: precipitationType,
      precipitationTypeCode: precipitationTypeCode,
      skyCondition: skyCondition,
      skyCode: skyCode,
      precipitationMm: pcpMm,
      snowDepthCm: snoCm,
      normalizedCondition: norm,
    );
  }

  static double? _firstNumber(
    List<Map<String, dynamic>> values,
    String category,
  ) {
    for (final value in values) {
      final parsed = parseDouble(value[category]);
      if (parsed != null) return parsed;
    }
    return null;
  }

  static ({double? speedMs, String? label}) _firstWind(
    List<Map<String, dynamic>> values, {
    required bool isExtended,
  }) {
    for (final value in values) {
      final parsed = parseWindSpeed(value['WSD'], isExtendedSlot: isExtended);
      if (parsed.speedMs != null) return parsed;
    }
    return (speedMs: null, label: null);
  }

  static int? _firstInt(List<Map<String, dynamic>> values, String category) {
    for (final value in values) {
      final parsed = parseInt(value[category]);
      if (parsed != null) return parsed;
    }
    return null;
  }

  static String? _precipitationAmount(
    Map<String, dynamic> values,
    String condition, {
    bool isExtendedSlot = false,
  }) {
    final isSnow =
        condition == 'snowy' ||
        condition == 'snow_light' ||
        condition == 'snow_heavy' ||
        condition == 'snow_flurry' ||
        condition == 'sleet';
    final isRain =
        condition == 'rainy' ||
        condition == 'drizzle' ||
        condition == 'showers' ||
        condition == 'rain_heavy' ||
        condition == 'thunderstorm';
    if (!isSnow && !isRain) return null;

    final primaryCategory = isSnow ? 'SNO' : 'PCP';
    final secondaryCategory = isSnow ? 'PCP' : 'SNO';
    return normalizePrecipitationAmount(
          values[primaryCategory],
          primaryCategory,
          isExtendedSlot: isExtendedSlot,
        ) ??
        normalizePrecipitationAmount(
          values[secondaryCategory],
          secondaryCategory,
          isExtendedSlot: isExtendedSlot,
        );
  }

  static String? _dailyPrecipitationAmount(
    List<MapEntry<DateTime, Map<String, dynamic>>> slots,
    String condition,
    DateTime now, {
    DateTime? baseDateTime,
  }) {
    String? largest;
    for (final slot in slots) {
      final isExtended = _isExtendedQualitativeSlot(
        slot.value,
        slot.key,
        now,
        baseDateTime: baseDateTime,
      );
      final candidate = _precipitationAmount(
        slot.value,
        condition,
        isExtendedSlot: isExtended,
      );
      if (candidate == null) continue;

      if (largest == null ||
          (_precipitationMagnitude(candidate) ?? 0) >
              (_precipitationMagnitude(largest) ?? 0)) {
        largest = candidate;
      }
    }
    return largest;
  }

  /// Normalizes KMA `PCP`, `SNO`, `RN1` strings for UI display (BUG-07).
  static String? normalizePrecipitationAmount(
    Object? rawValue,
    String category, {
    bool isExtendedSlot = true,
  }) {
    final value = rawValue?.toString().trim();
    if (value == null ||
        value.isEmpty ||
        value == '-' ||
        value == 'null' ||
        value.contains('없음') ||
        RegExp(r'^0+(?:\.0+)?\s*(?:mm|cm)?$').hasMatch(value)) {
      return null;
    }

    final numericCheck = double.tryParse(value);
    if (numericCheck != null && (numericCheck >= 900 || numericCheck <= -900)) {
      return null;
    }

    if (isExtendedSlot) {
      if (category == 'PCP') {
        switch (value) {
          case '0':
            return null;
          case '1':
            return '3mm 미만';
          case '2':
            return '3~15mm';
          case '3':
            return '15mm 이상';
        }
      } else if (category == 'SNO') {
        switch (value) {
          case '0':
            return null;
          case '1':
            return '1cm 미만';
          case '2':
            return '1cm 이상';
        }
      }
    }

    if (value == '1.0mm 미만' || value == '1mm 미만') return '1mm 미만';
    if (value.contains('mm') || value.contains('cm')) return value;
    return '$value${category == 'SNO' ? 'cm' : 'mm'}';
  }

  static double? _precipitationMagnitude(String value) {
    if (value == '1mm 미만' || value == '1.0mm 미만') return 0.5;
    if (value == '1.0~29.9mm') return 5.0;
    if (value == '30.0~50.0mm') return 30.0;
    if (value == '50.0mm 이상') return 50.0;
    if (value == '3mm 미만') return 1.5;
    if (value == '3~15mm') return 8.0;
    if (value == '15mm 이상') return 15.0;
    if (value == '0.5cm 미만') return 0.2;
    if (value == '1cm 미만') return 0.5;
    if (value == '1cm 이상') return 5.0;
    final match = RegExp(r'\d+(?:\.\d+)?').firstMatch(value);
    return double.tryParse(match?.group(0) ?? '');
  }

  static String _dailyCondition(
    List<MapEntry<DateTime, Map<String, dynamic>>> slots,
    DateTime now, {
    DateTime? baseDateTime,
  }) {
    var best = 'sunny';
    var bestRank = 0;

    int rankFor(String cond) {
      switch (cond) {
        case 'sunny':
          return 1;
        case 'partly_cloudy':
          return 2;
        case 'cloudy':
          return 3;
        case 'drizzle':
          return 4;
        case 'showers':
          return 5;
        case 'rainy':
          return 6;
        case 'rain_heavy':
          return 7;
        case 'sleet':
          return 8;
        case 'snow_flurry':
        case 'snow_light':
          return 9;
        case 'snowy':
          return 10;
        case 'snow_heavy':
          return 11;
        case 'thunderstorm':
          return 12;
        default:
          return 0;
      }
    }

    for (final slot in slots) {
      final values = slot.value;
      final isExtended = _isExtendedQualitativeSlot(
        values,
        slot.key,
        now,
        baseDateTime: baseDateTime,
      );
      final pcpRaw = values['PCP']?.toString();
      final snoRaw = values['SNO']?.toString();
      final current = conditionFor(
        parseSkyCondition(values['SKY']?.toString()),
        parseRainType(values['PTY']?.toString()),
        precipitationMm: parseRainfall(
          pcpRaw,
          allowQualitativeCode: isExtended,
        ),
        snowDepthCm: parseSnowfall(
          snoRaw,
          allowQualitativeCode: isExtended,
        ),
      );
      final rank = rankFor(current);
      if (rank > bestRank) {
        bestRank = rank;
        best = current;
      }
    }
    return bestRank == 0 ? 'unknown' : best;
  }

  static String descriptionFor(String condition) {
    switch (condition) {
      case 'rainy':
      case 'rain':
        return '비';
      case 'drizzle':
        return '이슬비';
      case 'showers':
        return '소나기';
      case 'rain_heavy':
        return '강한 비';
      case 'sleet':
        return '진눈깨비';
      case 'snow_flurry':
        return '눈날림';
      case 'snow_light':
        return '약한 눈';
      case 'snowy':
      case 'snow':
        return '눈';
      case 'snow_heavy':
        return '많은 눈';
      case 'thunderstorm':
        return '천둥번개';
      case 'fog':
      case 'foggy':
        return '안개';
      case 'partly_cloudy':
        return '구름 조금';
      case 'cloudy':
        return '흐림';
      case 'sunny':
      case 'clear':
        return '맑음';
      default:
        return '정보 없음';
    }
  }

  /// Resolves granular condition string from sky, precipitation type, amounts,
  /// lightning, and realtime visibility (BUG-01, BUG-09, BUG-10, Sec 2.1).
  static String conditionFor(
    String? skyCondition,
    String? precipitationType, {
    double? precipitationMm,
    double? snowDepthCm,
    double? lightningStrength,
    ObservationProvenance visibilityProvenance = ObservationProvenance.unavailable,
    double? visibilityKm,
    bool isHeavyRainWarning = false,
    bool isHeavySnowWarning = false,
  }) {
    final hasPrecipitation =
        precipitationType != null &&
        precipitationType != 'none' &&
        precipitationType != 'unknown';

    if (lightningStrength != null &&
        lightningStrength > 0 &&
        (hasPrecipitation || skyCondition == 'cloudy')) {
      return 'thunderstorm';
    }

    switch (precipitationType) {
      case 'rain_snow':
      case 'drizzle_snow':
      case 'sleet':
        return 'sleet';
      case 'snow_flurry':
        return 'snow_flurry';
      case 'heavy_snow':
        return 'snow_heavy';
      case 'snow':
        if (isHeavySnowWarning || (snowDepthCm != null && snowDepthCm >= 5.0)) {
          return 'snow_heavy';
        }
        if (snowDepthCm != null && snowDepthCm < 0.5) {
          return 'snow_light';
        }
        return 'snowy';
      case 'drizzle':
        return 'drizzle';
      case 'showers':
        if (isHeavyRainWarning || (precipitationMm != null && precipitationMm >= 15.0)) {
          return 'rain_heavy';
        }
        return 'showers';
      case 'rain':
        if (isHeavyRainWarning || (precipitationMm != null && precipitationMm >= 15.0)) {
          return 'rain_heavy';
        }
        if (precipitationMm != null && precipitationMm >= 0.0 && precipitationMm < 3.0) {
          return 'drizzle';
        }
        return 'rainy';
    }

    if ((precipitationType == 'none' || precipitationType == null) &&
        visibilityProvenance == ObservationProvenance.realtimeObserved &&
        visibilityKm != null &&
        visibilityKm < 5.0) {
      return 'fog';
    }

    switch (skyCondition) {
      case 'clear':
        return 'sunny';
      case 'partly_cloudy':
        return 'partly_cloudy';
      case 'cloudy':
        return 'cloudy';
      default:
        return 'unknown';
    }
  }

  /// Sentinel-filtered double parser (`>= 900 || <= -900 -> null`, BUG-08).
  static double? parseDouble(Object? rawValue) {
    final text = rawValue?.toString().trim();
    if (text == null || text.isEmpty) return null;
    final parsed = double.tryParse(text);
    if (parsed == null || parsed.isNaN || parsed.isInfinite) return null;
    if (parsed >= 900 || parsed <= -900) return null;
    return parsed;
  }

  /// Sentinel-filtered int parser (`>= 900 || <= -900 -> null`, BUG-08).
  static int? parseInt(Object? rawValue) {
    final text = rawValue?.toString().trim();
    if (text == null || text.isEmpty) return null;
    final parsed = int.tryParse(text);
    if (parsed != null) {
      if (parsed >= 900 || parsed <= -900) return null;
      return parsed;
    }
    final asDouble = double.tryParse(text);
    if (asDouble == null || asDouble.isNaN || asDouble.isInfinite) return null;
    if (asDouble >= 900 || asDouble <= -900) return null;
    return asDouble.round();
  }

  /// Parses KMA rainfall/precipitation string (`RN1`, `PCP`) to numeric mm.
  /// - `'강수없음'` -> `0.0`
  /// - `'1mm 미만'` / `'1.0mm 미만'` -> `0.5`
  /// - `'1.0~29.9mm'` -> `5.0` (always `< 15.0` so ordinary rain isn't misclassified as heavy)
  /// - `'30.0~50.0mm'` -> `30.0`
  /// - `'50.0mm 이상'` -> `50.0`
  /// - Extended qualitative `PCP` (`allowQualitativeCode: true`): `0->0.0`, `1->1.5`, `2->8.0`, `3->15.0`
  /// - Sentinels (`>= 900 || <= -900`) -> `null`
  static double? parseRainfall(
    String? rawValue, {
    bool allowQualitativeCode = false,
  }) {
    final value = rawValue?.trim();
    if (value == null || value.isEmpty || value == '-' || value == 'null') {
      return null;
    }

    final directNumeric = double.tryParse(value);
    if (directNumeric != null) {
      if (directNumeric >= 900 || directNumeric <= -900) return null;
      if (allowQualitativeCode) {
        switch (value) {
          case '0':
            return 0.0;
          case '1':
            return 1.5;
          case '2':
            return 8.0;
          case '3':
            return 15.0;
        }
      }
      return directNumeric;
    }

    if (value.contains('강수없음') || value == '없음') return 0.0;
    if (value == '1mm 미만' || value == '1.0mm 미만') return 0.5;
    if (value == '1.0~29.9mm') return 5.0;
    if (value == '30.0~50.0mm') return 30.0;
    if (value == '50.0mm 이상') return 50.0;
    if (value == '3mm 미만') return 1.5;
    if (value == '3~15mm') return 8.0;
    if (value == '15mm 이상') return 15.0;

    if (value.contains('~')) {
      final firstPart = value.split('~').first.replaceAll('mm', '').trim();
      final lower = parseDouble(firstPart);
      if (lower != null) return lower == 1.0 ? 5.0 : lower;
    }

    if (value.contains('mm 미만')) {
      final numStr = value.replaceAll('mm 미만', '').trim();
      final bound = parseDouble(numStr);
      if (bound != null) return bound * 0.5;
    }
    if (value.contains('mm 이상')) {
      final numStr = value.replaceAll('mm 이상', '').trim();
      return parseDouble(numStr);
    }

    return parseDouble(value.replaceAll('mm', '').trim());
  }

  /// Parses KMA snowfall string (`SNO`) to numeric cm.
  static double? parseSnowfall(
    String? rawValue, {
    bool allowQualitativeCode = false,
  }) {
    final value = rawValue?.trim();
    if (value == null || value.isEmpty || value == '-' || value == 'null') {
      return null;
    }

    final directNumeric = double.tryParse(value);
    if (directNumeric != null) {
      if (directNumeric >= 900 || directNumeric <= -900) return null;
      if (allowQualitativeCode) {
        switch (value) {
          case '0':
            return 0.0;
          case '1':
            return 0.5;
          case '2':
            return 5.0;
        }
      }
      return directNumeric;
    }

    if (value.contains('적설없음') || value == '없음') return 0.0;
    if (value == '0.5cm 미만') return 0.2;
    if (value == '1cm 미만' || value == '1.0cm 미만') return 0.5;
    if (value == '0.5~4.9cm' || value == '1.0~4.9cm') return 2.5;
    if (value == '5.0cm 이상' || value == '5cm 이상') return 5.0;
    if (value == '1cm 이상') return 5.0;

    if (value.contains('~')) {
      final parts = value.replaceAll('cm', '').split('~');
      final lower = parseDouble(parts.first.trim());
      final upper = parts.length > 1 ? parseDouble(parts[1].trim()) : null;
      if (lower != null && upper != null) return (lower + upper) / 2;
      if (lower != null) return lower;
    }

    if (value.contains('cm 미만')) {
      final numStr = value.replaceAll('cm 미만', '').trim();
      final bound = parseDouble(numStr);
      if (bound != null) return bound * 0.4;
    }
    if (value.contains('cm 이상')) {
      final numStr = value.replaceAll('cm 이상', '').trim();
      return parseDouble(numStr);
    }

    return parseDouble(value.replaceAll('cm', '').trim());
  }

  /// Parses `WSD` handling both numeric m/s and extended +4/+5d qualitative codes
  /// (`1 -> 2.0 '약함(<4m/s)'`, `2 -> 6.5 '약간 강함(4~9m/s)'`, `3 -> 11.0 '강함(>=9m/s)'`).
  static ({double? speedMs, String? label}) parseWindSpeed(
    Object? rawValue, {
    bool isExtendedSlot = false,
  }) {
    final text = rawValue?.toString().trim();
    if (text == null || text.isEmpty) return (speedMs: null, label: null);

    if (isExtendedSlot) {
      switch (text) {
        case '1':
          return (speedMs: 2.0, label: '약함(<4m/s)');
        case '2':
          return (speedMs: 6.5, label: '약간 강함(4~9m/s)');
        case '3':
          return (speedMs: 11.0, label: '강함(>=9m/s)');
      }
    }

    return (speedMs: parseDouble(text), label: null);
  }

  static bool _isQualitativeCode(String? rawValue, {required int maxCode}) {
    if (rawValue == null) return false;
    final trimmed = rawValue.trim();
    final parsed = int.tryParse(trimmed);
    return parsed != null && parsed >= 0 && parsed <= maxCode && !trimmed.contains('.');
  }

  static bool _isExtendedQualitativeSlot(
    Map<String, dynamic> values,
    DateTime slotTime,
    DateTime now, {
    DateTime? baseDateTime,
  }) {
    final reference = baseDateTime ?? now;
    if (slotTime.difference(reference).inHours < 72 ||
        values['UUU'] != null ||
        values['VVV'] != null ||
        values['WAV'] != null) {
      return false;
    }

    final pcp = values['PCP']?.toString().trim();
    if (_isQualitativeCode(pcp, maxCode: 3)) return true;

    final sno = values['SNO']?.toString().trim();
    if (_isQualitativeCode(sno, maxCode: 2)) return true;

    final wsd = values['WSD']?.toString().trim();
    if (_isQualitativeCode(wsd, maxCode: 3) && wsd != '0') return true;

    return false;
  }

  /// Parses KMA `PTY` codes (BUG-09):
  /// `0->none`, `1->rain`, `2->sleet`, `3->snow`, `4->showers`,
  /// `5->drizzle`, `6->sleet`, `7->snow_flurry`.
  static String? parseRainType(String? code) {
    switch (code?.trim()) {
      case '0':
        return 'none';
      case '1':
        return 'rain';
      case '2':
        return 'sleet';
      case '3':
        return 'snow';
      case '4':
        return 'showers';
      case '5':
        return 'drizzle';
      case '6':
        return 'sleet';
      case '7':
        return 'snow_flurry';
      default:
        return null;
    }
  }

  /// Parses KMA `SKY` codes (`1->clear`, retired `2->partly_cloudy`,
  /// `3->partly_cloudy`, `4->cloudy`).
  static String? parseSkyCondition(String? code) {
    switch (code?.trim()) {
      case '1':
        return 'clear';
      case '2': // Retired 2019.06; handled gracefully if encountered.
      case '3':
        return 'partly_cloudy';
      case '4':
        return 'cloudy';
      default:
        return null;
    }
  }

  static MapEntry<DateTime, Map<String, dynamic>> _closestSlot(
    List<MapEntry<DateTime, Map<String, dynamic>>> slots,
    DateTime now,
  ) {
    var best = slots.first;
    var bestDiff = (best.key.difference(now).inMinutes).abs();
    for (final slot in slots.skip(1)) {
      final diff = (slot.key.difference(now).inMinutes).abs();
      if (diff < bestDiff) {
        best = slot;
        bestDiff = diff;
      }
    }
    return best;
  }

  /// Converts WGS84 coordinates to KMA 5km Lambert Conformal Conic grid.
  static Map<String, int> convertToGrid(double latitude, double longitude) {
    const double reEarth = 6371.00877;
    const double gridSize = 5.0;
    const double standardLatitude1 = 30.0;
    const double standardLatitude2 = 60.0;
    const double originLongitude = 126.0;
    const double originLatitude = 38.0;
    const double originX = 43;
    const double originY = 136;

    const double degreeToRadian = 3.141592653589793 / 180.0;
    final double re = reEarth / gridSize;
    final double slat1 = standardLatitude1 * degreeToRadian;
    final double slat2 = standardLatitude2 * degreeToRadian;
    final double olon = originLongitude * degreeToRadian;
    final double olat = originLatitude * degreeToRadian;

    final double sn =
        math.log(math.cos(slat1) / math.cos(slat2)) /
        math.log(
          math.tan(math.pi * 0.25 + slat2 * 0.5) / math.tan(math.pi * 0.25 + slat1 * 0.5),
        );
    final double sf =
        math.pow(math.tan(math.pi * 0.25 + slat1 * 0.5), sn) * math.cos(slat1) / sn;
    final double ro = re * sf / math.pow(math.tan(math.pi * 0.25 + olat * 0.5), sn);

    final double ra =
        re *
        sf /
        math.pow(math.tan(math.pi * 0.25 + latitude * degreeToRadian * 0.5), sn);
    var theta = longitude * degreeToRadian - olon;
    if (theta > math.pi) theta -= 2 * math.pi;
    if (theta < -math.pi) theta += 2 * math.pi;
    theta *= sn;

    final int nx = ((ra * math.sin(theta)) + originX + 0.5).floor();
    final int ny = (ro - ra * math.cos(theta) + originY + 0.5).floor();

    return {'nx': nx, 'ny': ny};
  }

  /// KMA `getVilageFcst` base time (02, 05, 08, 11, 14, 17, 20, 23 + 10m buffer; BUG-05).
  static Map<String, String> getCurrentBaseTime({DateTime? now}) {
    final current = toKst(now ?? DateTime.now());
    const baseHours = [23, 20, 17, 14, 11, 8, 5, 2];

    for (final hour in baseHours) {
      final availableAt = DateTime(
        current.year,
        current.month,
        current.day,
        hour,
        10,
      );
      if (!current.isBefore(availableAt)) {
        return {
          'baseDate': _yyyyMmDd(current),
          'baseTime': '${hour.toString().padLeft(2, '0')}00',
        };
      }
    }

    final yesterday = current.subtract(const Duration(days: 1));
    return {
      'baseDate': _yyyyMmDd(yesterday),
      'baseTime': '2300',
    };
  }

  /// KMA `getUltraSrtNcst` base time (`HH00` after +10m buffer; BUG-04).
  static Map<String, String> getCurrentObservationBaseTime({DateTime? now}) {
    final current = toKst(now ?? DateTime.now()).subtract(
      const Duration(minutes: 10),
    );
    return {
      'baseDate': _yyyyMmDd(current),
      'baseTime': '${current.hour.toString().padLeft(2, '0')}00',
    };
  }

  /// KMA `getUltraSrtFcst` base time (`HH30` after +45m buffer; GAP-01).
  static Map<String, String> getCurrentUltraShortForecastBaseTime({
    DateTime? now,
  }) {
    final current = toKst(now ?? DateTime.now()).subtract(
      const Duration(minutes: 45),
    );
    return {
      'baseDate': _yyyyMmDd(current),
      'baseTime': '${current.hour.toString().padLeft(2, '0')}30',
    };
  }
}
