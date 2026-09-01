import 'dart:convert';
import 'dart:math' as math;
import 'package:http/http.dart' as http;

import '../../../../core/utils/logger_utils.dart';
import '../../domain/entities/hourly_weather.dart';
import '../../domain/entities/weather_forecast.dart';
import '../asos_stations.dart';
import '../models/korea_weather_data.dart';

///   API
///
/// ()
/// - : //
/// -  : , , ,
class KoreaWeatherService {
  //   API Hub  ()
  static const String _apiKey = String.fromEnvironment('KOREA_WEATHER_API_KEY');
  static const String _baseUrl =
      'https://apis.data.go.kr/1360000/VilageFcstInfoService_2.0';
  static const String _asosUrl =
      'https://apis.data.go.kr/1360000/AsosHourlyInfoService/getWthrDataList';

  ///    (// )
  ///
  /// [nx]:  X
  /// [ny]:  Y
  /// [baseDate]:   (YYYYMMDD)
  ///
  /// [baseTime]:   (HHMM)
  static Future<KoreaWeatherData> getWeatherForecast({
    required int nx,
    required int ny,
    required String baseDate,
    required String baseTime,
  }) async {
    final stopwatch = Stopwatch()..start();
    LoggerUtils.info(
      'KMA 단기예보 요청 시작',
      tag: 'KMA',
      data: {
        'endpoint': 'getVilageFcst',
        'apiKeyConfigured': _apiKey.isNotEmpty,
        'nx': nx,
        'ny': ny,
        'baseDate': baseDate,
        'baseTime': baseTime,
      },
    );
    try {
      if (_apiKey.isEmpty) {
        LoggerUtils.error(
          'KMA 단기예보 요청 중단: API 키가 설정되지 않았습니다',
          tag: 'KMA',
        );
        throw Exception('KOREA_WEATHER_API_KEY dart-define is not configured');
      }

      //   API (JSON )
      final uri = Uri.parse('$_baseUrl/getVilageFcst').replace(
        queryParameters: {
          'serviceKey': _apiKey,
          'pageNo': '1',
          'numOfRows': '1000',
          'dataType': 'JSON',
          'base_date': baseDate,
          'base_time': baseTime,
          'nx': nx.toString(),
          'ny': ny.toString(),
        },
      );

      final response = await http.get(uri).timeout(const Duration(seconds: 15));
      LoggerUtils.info(
        'KMA 단기예보 HTTP 응답 수신',
        tag: 'KMA',
        data: {
          'statusCode': response.statusCode,
          'durationMs': stopwatch.elapsedMilliseconds,
          'responseBytes': response.bodyBytes.length,
        },
      );

      if (response.statusCode != 200) {
        LoggerUtils.warning(
          'KMA 단기예보 실패: HTTP 상태 코드 오류',
          tag: 'KMA',
          data: {'statusCode': response.statusCode},
        );
        throw Exception('KMA forecast request failed.');
      }

      final jsonData = json.decode(response.body);
      final header = jsonData['response']['header'];
      final resultCode = header['resultCode']?.toString();
      final resultMessage = header['resultMsg']?.toString();
      LoggerUtils.info(
        'KMA 단기예보 응답 헤더 확인',
        tag: 'KMA',
        data: {
          'resultCode': resultCode,
          'resultMessage': _safeLogText(resultMessage),
        },
      );
      if (resultCode != '00') {
        LoggerUtils.warning(
          'KMA 단기예보 실패: API가 요청을 거부했습니다',
          tag: 'KMA',
          data: {'resultCode': resultCode},
        );
        throw Exception('KMA forecast API rejected the request.');
      }

      final items = jsonData['response']['body']['items']['item'] as List;
      LoggerUtils.info(
        'KMA 단기예보 데이터 파싱 시작',
        tag: 'KMA',
        data: {'itemCount': items.length},
      );
      final weatherData = _parseWeatherData(items);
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
          'apiKeyConfigured': _apiKey.isNotEmpty,
          'durationMs': stopwatch.elapsedMilliseconds,
          'errorType': error.runtimeType.toString(),
          'errorMessage': _safeLogText(error),
        },
        stackTrace: stackTrace,
      );
      if (error is FormatException) {
        rethrow;
      }
      throw Exception('KMA forecast request failed.');
    }
  }

  /// 기상청 초단기실황 조회.
  static Future<KoreaObservationData> getCurrentObservation({
    required int nx,
    required int ny,
    required String baseDate,
    required String baseTime,
  }) async {
    final stopwatch = Stopwatch()..start();
    LoggerUtils.info(
      'KMA 초단기실황 요청 시작',
      tag: 'KMA',
      data: {
        'endpoint': 'getUltraSrtNcst',
        'apiKeyConfigured': _apiKey.isNotEmpty,
        'nx': nx,
        'ny': ny,
        'baseDate': baseDate,
        'baseTime': baseTime,
      },
    );
    try {
      if (_apiKey.isEmpty) {
        LoggerUtils.error(
          'KMA 초단기실황 요청 중단: API 키가 설정되지 않았습니다',
          tag: 'KMA',
        );
        throw Exception('KOREA_WEATHER_API_KEY dart-define is not configured');
      }

      final uri = Uri.parse('$_baseUrl/getUltraSrtNcst').replace(
        queryParameters: {
          'serviceKey': _apiKey,
          'pageNo': '1',
          'numOfRows': '1000',
          'dataType': 'JSON',
          'base_date': baseDate,
          'base_time': baseTime,
          'nx': nx.toString(),
          'ny': ny.toString(),
        },
      );
      final response = await http.get(uri).timeout(const Duration(seconds: 15));
      LoggerUtils.info(
        'KMA 초단기실황 HTTP 응답 수신',
        tag: 'KMA',
        data: {
          'statusCode': response.statusCode,
          'durationMs': stopwatch.elapsedMilliseconds,
          'responseBytes': response.bodyBytes.length,
        },
      );
      if (response.statusCode != 200) {
        throw Exception('KMA observation request failed.');
      }

      final jsonData = json.decode(response.body) as Map<String, dynamic>;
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
      if (resultCode != '00') {
        throw Exception('KMA observation request was rejected.');
      }

      final items = jsonData['response']['body']['items']['item'] as List;
      LoggerUtils.info(
        'KMA 초단기실황 데이터 파싱 완료',
        tag: 'KMA',
        data: {'itemCount': items.length},
      );
      return KoreaObservationData.fromDecoded(_parseCurrentObservation(items));
    } catch (error, stackTrace) {
      LoggerUtils.error(
        'KMA 초단기실황 요청 실패',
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

  /// Nearest ASOS hourly observation for sea-level pressure and visibility.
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
      final current = now ?? DateTime.now();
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
      LoggerUtils.warning(
        'KMA ASOS 관측 실패: 사용 가능한 데이터가 없습니다',
        tag: 'KMA',
        data: {
          'stationId': station.id,
          'durationMs': stopwatch.elapsedMilliseconds,
        },
      );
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
    final yesterday = DateTime(now.year, now.month, now.day).subtract(
      const Duration(days: 1),
    );
    return [
      (now.subtract(const Duration(hours: 6)), now),
      (yesterday, yesterday.add(const Duration(hours: 23))),
    ];
  }

  static Future<KoreaSurfaceObservation?> _fetchAsosObservation({
    required String stationId,
    required DateTime start,
    required DateTime end,
  }) async {
    final stopwatch = Stopwatch()..start();
    LoggerUtils.info(
      'KMA ASOS 세부 요청 시작',
      tag: 'KMA',
      data: {
        'stationId': stationId,
        'start': _yyyyMmDd(start),
        'startHour': start.hour,
        'end': _yyyyMmDd(end),
        'endHour': end.hour,
      },
    );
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
      LoggerUtils.info(
        'KMA ASOS HTTP 응답 수신',
        tag: 'KMA',
        data: {
          'stationId': stationId,
          'statusCode': response.statusCode,
          'durationMs': stopwatch.elapsedMilliseconds,
          'responseBytes': response.bodyBytes.length,
        },
      );
      if (response.statusCode != 200) {
        LoggerUtils.warning(
          'KMA ASOS 세부 요청 실패: HTTP 상태 코드 오류',
          tag: 'KMA',
          data: {'stationId': stationId, 'statusCode': response.statusCode},
        );
        return null;
      }

      final jsonData = json.decode(response.body);
      if (jsonData is! Map<String, dynamic>) return null;
      final header = jsonData['response']?['header'] as Map<String, dynamic>?;
      final resultCode = header?['resultCode']?.toString();
      LoggerUtils.info(
        'KMA ASOS 응답 헤더 확인',
        tag: 'KMA',
        data: {
          'stationId': stationId,
          'resultCode': resultCode,
          'resultMessage': _safeLogText(header?['resultMsg']),
        },
      );
      if (resultCode != '00') return null;

      final rawItems = jsonData['response']?['body']?['items']?['item'];
      final items = _asItemList(rawItems);
      LoggerUtils.info(
        'KMA ASOS 데이터 파싱 시작',
        tag: 'KMA',
        data: {'stationId': stationId, 'itemCount': items.length},
      );
      for (final item in items.reversed) {
        final observation = KoreaSurfaceObservation.fromItem(item);
        if (observation.hasData) {
          LoggerUtils.info(
            'KMA ASOS 데이터 파싱 완료',
            tag: 'KMA',
            data: {
              'stationId': stationId,
              'pressureAvailable': observation.pressure != null,
              'visibilityAvailable': observation.visibility != null,
            },
          );
          return observation;
        }
      }
      LoggerUtils.warning(
        'KMA ASOS 데이터 파싱 결과 사용 가능한 값이 없습니다',
        tag: 'KMA',
        data: {'stationId': stationId},
      );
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

  static Map<String, dynamic> _parseCurrentObservation(List items) {
    final data = <String, dynamic>{};
    for (final rawItem in items) {
      final item = rawItem as Map<String, dynamic>;
      final category = item['category']?.toString();
      final value = item['obsrValue']?.toString();
      switch (category) {
        case 'T1H':
          final temperature = double.tryParse(value ?? '');
          if (temperature != null) data['temperature'] = temperature;
          break;
        case 'REH':
          final humidity = int.tryParse(value ?? '');
          if (humidity != null) data['humidity'] = humidity;
          break;
        case 'WSD':
          final windSpeed = double.tryParse(value ?? '');
          if (windSpeed != null) data['windSpeed'] = windSpeed;
          break;
        case 'VEC':
          final windDirection = int.tryParse(value ?? '');
          if (windDirection != null) data['windDirection'] = windDirection;
          break;
        case 'RN1':
          final precipitation = _parseRainfall(value ?? '');
          if (precipitation != null) data['precipitation'] = precipitation;
          break;
        case 'PTY':
          final precipitationType = _parseRainType(value);
          if (precipitationType != null) {
            data['precipitationType'] = precipitationType;
          }
          break;
      }
    }
    return data;
  }

  /// 좌표 기준 기상청 단기예보(주간) 조회.
  static Future<List<WeatherForecast>> getForecast({
    required double latitude,
    required double longitude,
  }) async {
    final grid = convertToGrid(latitude, longitude);
    final baseTime = getCurrentBaseTime();
    final weatherData = await getWeatherForecast(
      nx: grid['nx']!,
      ny: grid['ny']!,
      baseDate: baseTime['baseDate']!,
      baseTime: baseTime['baseTime']!,
    );
    return weatherData.dailyForecast;
  }

  ///
  static KoreaWeatherData _parseWeatherData(List items) {
    final weatherData = <String, dynamic>{
      //
      'temperature': null, //   (TMP)
      'maxTemp': null, //  (TMX)
      'minTemp': null, //  (TMN)
      //
      'humidity': null, //  (REH)
      'precipitation': null, // 1  (PCP)
      'precipitationType': null, //  (PTY)
      'pop': null, //  (POP)
      //
      'windSpeed': null, //  (WSD)
      'windDirection': null, //  (VEC)
      'windGust': null, //  ( )
      //
      'skyCondition': null, //  (SKY)
      'visibility': null, //  (  API )
      'uvIndex': null, //  (  API )
      //  / ( API   )
      'sunrise': null,
      'sunset': null,

      //
      'pressure': null, //  (  API )
      'dewPoint': null, //  (   )
      'feelsLike': null, //  (, ,  )
    };

    //
    final now = DateTime.now();
    //
    final Map<String, Map<String, dynamic>> timeData = {};

    for (final item in items) {
      final category = item['category'] as String;
      final fcstValue = item['fcstValue'] as String;
      final fcstDate = item['fcstDate'] as String;
      final fcstTime = item['fcstTime'] as String;

      final timeKey = '${fcstDate}_$fcstTime';

      if (!timeData.containsKey(timeKey)) {
        timeData[timeKey] = {};
      }

      timeData[timeKey]![category] = fcstValue;
    }

    weatherData['hourlyForecast'] = _buildHourlyForecast(timeData, now);
    weatherData['dailyForecast'] = _buildDailyForecast(timeData);

    final todayKey =
        '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';
    final todayTemperatures = <double>[];
    for (final entry in timeData.entries) {
      if (!entry.key.startsWith('${todayKey}_')) continue;

      for (final category in const ['TMP', 'TMX', 'TMN']) {
        final temperature = double.tryParse(
          entry.value[category]?.toString() ?? '',
        );
        if (temperature != null) todayTemperatures.add(temperature);
      }
    }

    if (todayTemperatures.isNotEmpty) {
      weatherData['maxTemp'] = todayTemperatures.reduce(
        (current, value) => current > value ? current : value,
      );
      weatherData['minTemp'] = todayTemperatures.reduce(
        (current, value) => current < value ? current : value,
      );
    }

    //
    String? bestTimeKey;
    int minTimeDiff = 9999;

    for (final timeKey in timeData.keys) {
      final timeParts = timeKey.split('_');
      final dateStr = timeParts[0];
      final timeStr = timeParts[1];

      final year = int.parse(dateStr.substring(0, 4));
      final month = int.parse(dateStr.substring(4, 6));
      final day = int.parse(dateStr.substring(6, 8));
      final hour = int.parse(timeStr.substring(0, 2));

      final dataTime = DateTime(year, month, day, hour);
      final timeDiff = (dataTime.difference(now).inHours).abs();

      if (timeDiff < minTimeDiff) {
        minTimeDiff = timeDiff;
        bestTimeKey = timeKey;
      }
    }

    if (bestTimeKey != null && timeData.containsKey(bestTimeKey)) {
      final selectedData = timeData[bestTimeKey]!;
      //
      selectedData.forEach((category, fcstValue) {
        switch (category) {
          case 'TMP': // 1
            final temp = double.tryParse(fcstValue);
            if (temp != null) {
              weatherData['temperature'] = temp;
            }
            break;

          case 'REH': //
            final humidity = int.tryParse(fcstValue);
            if (humidity != null) {
              weatherData['humidity'] = humidity;
            }
            break;

          case 'WSD': //  (m/s)
            final windSpeed = double.tryParse(fcstValue);
            if (windSpeed != null) {
              weatherData['windSpeed'] = windSpeed;
            }
            break;

          case 'VEC': //  (deg)
            final windDirection = int.tryParse(fcstValue);
            if (windDirection != null) {
              weatherData['windDirection'] = windDirection;
            }
            break;

          case 'PCP': // 1
            final precipitation = _parseRainfall(fcstValue);
            if (precipitation != null) {
              weatherData['precipitation'] = precipitation;
            }
            break;

          case 'PTY': //
            final precipitationType = _parseRainType(fcstValue);
            if (precipitationType != null) {
              weatherData['precipitationType'] = precipitationType;
            }
            break;

          case 'SKY': //
            final skyCondition = _parseSkyCondition(fcstValue);
            if (skyCondition != null) {
              weatherData['skyCondition'] = skyCondition;
            }
            break;

          case 'TMX': //
            final maxTemp = double.tryParse(fcstValue);
            if (maxTemp != null) {
              weatherData['maxTemp'] = maxTemp;
            }
            break;

          case 'TMN': //
            final minTemp = double.tryParse(fcstValue);
            if (minTemp != null) {
              weatherData['minTemp'] = minTemp;
            }
            break;

          case 'POP': //
            final pop = int.tryParse(fcstValue);
            if (pop != null) {
              weatherData['pop'] = pop;
            }
            break;

          case 'WAV': //  ()
            break;

          case 'UUU': //
          case 'VVV': //
            //    ( )
            break;

          default:
            break;
        }
      });

      //
      _calculateAdditionalData(weatherData);
    } else {}

    return KoreaWeatherData.fromDecoded(weatherData);
  }

  static List<HourlyWeather> _buildHourlyForecast(
    Map<String, Map<String, dynamic>> timeData,
    DateTime now,
  ) {
    return _forecastSlots(timeData)
        .where(
          (entry) => !entry.key.isBefore(now.subtract(const Duration(hours: 1))),
        )
        .take(24)
        .map((entry) => _hourlyWeatherFor(entry.key, entry.value))
        .whereType<HourlyWeather>()
        .toList();
  }

  static List<WeatherForecast> _buildDailyForecast(
    Map<String, Map<String, dynamic>> timeData,
  ) {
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
              .map((value) => double.tryParse(value['TMP']?.toString() ?? ''))
              .whereType<double>()
              .toList();
          final maxTemperature =
              _firstNumber(values, 'TMX') ??
              (temperatures.isEmpty ? null : temperatures.reduce(math.max));
          final minTemperature =
              _firstNumber(values, 'TMN') ??
              (temperatures.isEmpty ? null : temperatures.reduce(math.min));
          if (maxTemperature == null || minTemperature == null) return null;

          final condition = _dailyCondition(values);
          return WeatherForecast(
            date: entry.key,
            maxTemperature: maxTemperature,
            minTemperature: minTemperature,
            condition: condition,
            description: _descriptionFor(condition),
            humidity: _firstInt(values, 'REH'),
            windSpeed: _firstNumber(values, 'WSD'),
            precipitationAmount: _dailyPrecipitationAmount(values, condition),
            icon: condition,
            hourlyForecast: slots
                .map((slot) => _hourlyWeatherFor(slot.key, slot.value))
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
    return timeData.entries
        .map((entry) => MapEntry(_parseForecastDateTime(entry.key), entry.value))
        .where((entry) => entry.value['TMP'] != null)
        .toList()
      ..sort((a, b) => a.key.compareTo(b.key));
  }

  static DateTime _parseForecastDateTime(String timeKey) {
    final parts = timeKey.split('_');
    final date = parts[0];
    final time = parts[1];
    return DateTime(
      int.parse(date.substring(0, 4)),
      int.parse(date.substring(4, 6)),
      int.parse(date.substring(6, 8)),
      int.parse(time.substring(0, 2)),
    );
  }

  static HourlyWeather? _hourlyWeatherFor(
    DateTime time,
    Map<String, dynamic> values,
  ) {
    final temperature = double.tryParse(values['TMP']?.toString() ?? '');
    if (temperature == null) return null;

    final precipitationType = _parseRainType(values['PTY']?.toString());
    final skyCondition = _parseSkyCondition(values['SKY']?.toString());
    final condition = _conditionFor(skyCondition, precipitationType);
    return HourlyWeather(
      time: time,
      temperature: temperature,
      condition: condition,
      precipitationProbability: int.tryParse(
        values['POP']?.toString() ?? '',
      ),
      precipitationAmount: _precipitationAmount(values, condition),
    );
  }

  static double? _firstNumber(
    List<Map<String, dynamic>> values,
    String category,
  ) {
    for (final value in values) {
      final parsed = double.tryParse(value[category]?.toString() ?? '');
      if (parsed != null) return parsed;
    }
    return null;
  }

  static int? _firstInt(List<Map<String, dynamic>> values, String category) {
    for (final value in values) {
      final parsed = int.tryParse(value[category]?.toString() ?? '');
      if (parsed != null) return parsed;
    }
    return null;
  }

  static String? _precipitationAmount(
    Map<String, dynamic> values,
    String condition,
  ) {
    if (condition != 'rainy' && condition != 'snowy') return null;

    final primaryCategory = condition == 'snowy' ? 'SNO' : 'PCP';
    final secondaryCategory = condition == 'snowy' ? 'PCP' : 'SNO';
    return _normalizePrecipitationAmount(
          values[primaryCategory],
          primaryCategory,
        ) ??
        _normalizePrecipitationAmount(
          values[secondaryCategory],
          secondaryCategory,
        );
  }

  static String? _dailyPrecipitationAmount(
    List<Map<String, dynamic>> values,
    String condition,
  ) {
    String? largest;
    for (final value in values) {
      final candidate = _precipitationAmount(value, condition);
      if (candidate == null) continue;

      if (largest == null ||
          (_precipitationMagnitude(candidate) ?? 0) >
              (_precipitationMagnitude(largest) ?? 0)) {
        largest = candidate;
      }
    }
    return largest;
  }

  static String? _normalizePrecipitationAmount(
    Object? rawValue,
    String category,
  ) {
    final value = rawValue?.toString().trim();
    if (value == null ||
        value.isEmpty ||
        value == '-' ||
        value.contains('없음') ||
        RegExp(r'^0+(?:\.0+)?\s*(?:mm|cm)?$').hasMatch(value)) {
      return null;
    }

    // 5  API  /  (mm / cm)  .
    if (category == 'PCP') {
      switch (value) {
        case '1':
          return '3mm ';
        case '2':
          return '3~15mm';
        case '3':
          return '15mm ';
      }
    } else if (category == 'SNO') {
      switch (value) {
        case '1':
          return '1cm ';
        case '2':
          return '1cm ';
      }
    }

    if (value.contains('mm') || value.contains('cm')) return value;
    return '$value${category == 'SNO' ? 'cm' : 'mm'}';
  }

  static double? _precipitationMagnitude(String value) {
    final match = RegExp(r'\d+(?:\.\d+)?').firstMatch(value);
    return double.tryParse(match?.group(0) ?? '');
  }

  static String _dailyCondition(List<Map<String, dynamic>> values) {
    var condition = 'sunny';
    for (final value in values) {
      final current = _conditionFor(
        _parseSkyCondition(value['SKY']?.toString()),
        _parseRainType(value['PTY']?.toString()),
      );
      if (current == 'snowy') return current;
      if (current == 'rainy') condition = current;
      if (current == 'cloudy' && condition == 'sunny') condition = current;
      if (current == 'partly_cloudy' && condition == 'sunny') {
        condition = current;
      }
    }
    return condition;
  }

  static String _descriptionFor(String condition) {
    switch (condition) {
      case 'rainy':
        return '비';
      case 'snowy':
        return '눈';
      case 'partly_cloudy':
        return '구름 조금';
      case 'cloudy':
        return '흐림';
      default:
        return '맑음';
    }
  }

  static String _conditionFor(
    String? skyCondition,
    String? precipitationType,
  ) {
    switch (precipitationType) {
      case 'rain':
      case 'drizzle':
        return 'rainy';
      case 'snow':
      case 'rain_snow':
      case 'drizzle_snow':
      case 'heavy_snow':
        return 'snowy';
    }

    switch (skyCondition) {
      case 'partly_cloudy':
        return 'partly_cloudy';
      case 'cloudy':
        return 'cloudy';
      default:
        return 'unknown';
    }
  }

  ///    ( )
  static double? _parseRainfall(String value) {
    if (value == '' || value == '0.0') return 0.0;
    if (value == '1.0mm ') return 0.5;
    if (value.contains('mm ')) {
      final num = value.replaceAll('mm ', '').trim();
      return double.tryParse(num);
    }
    return double.tryParse(value.replaceAll('mm', ''));
  }

  ///
  static String? _parseRainType(String? code) {
    switch (code) {
      case '0':
        return 'none';
      case '1':
        return 'rain';
      case '2':
        return 'rain_snow';
      case '3':
        return 'snow';
      case '5':
        return 'drizzle';
      case '6':
        return 'drizzle_snow';
      case '7':
        return 'heavy_snow';
      default:
        return null;
    }
  }

  ///
  static String? _parseSkyCondition(String? code) {
    switch (code) {
      case '1':
        return 'clear';
      case '3':
        return 'partly_cloudy';
      case '4':
        return 'cloudy';
      default:
        return null;
    }
  }

  ///     (,  )
  static void _calculateAdditionalData(Map<String, dynamic> weatherData) {
    final temperature = (weatherData['temperature'] as num?)?.toDouble();
    final humidity = (weatherData['humidity'] as num?)?.toDouble();
    final windSpeed = (weatherData['windSpeed'] as num?)?.toDouble();
    if (temperature == null) return;

    //    (Heat Index / Wind Chill)
    if (temperature >= 27.0 && humidity != null) {
      //    (Heat Index)
      final hi = _calculateHeatIndex(temperature, humidity);
      weatherData['feelsLike'] = hi;
    } else if (temperature <= 10.0 && windSpeed != null && windSpeed > 1.34) {
      //    (Wind Chill)
      final wc = _calculateWindChill(temperature, windSpeed);
      weatherData['feelsLike'] = wc;
    } else {
      //
      weatherData['feelsLike'] = temperature;
    }

    //
    if (humidity != null) {
      final dewPoint = _calculateDewPoint(temperature, humidity);
      weatherData['dewPoint'] = dewPoint;
    }
  }

  ///  Heat Index  (  )
  static double _calculateHeatIndex(double tempC, double humidity) {
    // Celsius Fahrenheit
    final tempF = tempC * 9 / 5 + 32;

    // Heat Index  (Fahrenheit)
    final hi =
        -42.379 +
        2.04901523 * tempF +
        10.14333127 * humidity -
        0.22475541 * tempF * humidity -
        6.83783e-3 * tempF * tempF -
        5.481717e-2 * humidity * humidity +
        1.22874e-3 * tempF * tempF * humidity +
        8.5282e-4 * tempF * humidity * humidity -
        1.99e-6 * tempF * tempF * humidity * humidity;

    // Fahrenheit Celsius
    return (hi - 32) * 5 / 9;
  }

  ///  Wind Chill  (  )
  static double _calculateWindChill(double tempC, double windSpeedMs) {
    // m/s km/h
    final windSpeedKmh = windSpeedMs * 3.6;

    // Wind Chill
    return 13.12 +
        0.6215 * tempC -
        11.37 * math.pow(windSpeedKmh, 0.16) +
        0.3965 * tempC * math.pow(windSpeedKmh, 0.16);
  }

  ///
  static double _calculateDewPoint(double tempC, double humidity) {
    final a = 17.27;
    final b = 237.7;
    final alpha = ((a * tempC) / (b + tempC)) + math.log(humidity / 100);
    return (b * alpha) / (a - alpha);
  }

  ///
  ///
  static Map<String, int> convertToGrid(double latitude, double longitude) {
    //  WGS84     (Lambert Conformal Conic)
    const double reEarth = 6371.00877; //   (km)
    const double gridSize = 5.0; //   (km)
    const double standardLatitude1 = 30.0; //  1 (degree)
    const double standardLatitude2 = 60.0; //  2 (degree)
    const double originLongitude = 126.0; //   (degree)
    const double originLatitude = 38.0; //   (degree)
    const double originX = 43; //  X (GRID)
    const double originY = 136; //  Y (GRID)

    //      ( )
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

  ///
  ///  3  (02, 05, 08, 11, 14, 17, 20, 23)
  static Map<String, String> getCurrentBaseTime() {
    final now = DateTime.now();
    final baseHours = [23, 20, 17, 14, 11, 8, 5, 2];

    String baseDate = '';
    String baseTime = '';

    for (final hour in baseHours) {
      final baseDateTime = DateTime(now.year, now.month, now.day, hour);
      if (now.isAfter(baseDateTime)) {
        baseDate =
            '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';
        baseTime = '${hour.toString().padLeft(2, '0')}00';
        break;
      }
    }

    //      23
    if (baseDate.isEmpty) {
      final yesterday = now.subtract(const Duration(days: 1));
      baseDate =
          '${yesterday.year}${yesterday.month.toString().padLeft(2, '0')}${yesterday.day.toString().padLeft(2, '0')}';
      baseTime = '2300';
    }

    return {'baseDate': baseDate, 'baseTime': baseTime};
  }

  /// 초단기실황 최신 발표시각(10분 단위)을 계산합니다.
  static Map<String, String> getCurrentObservationBaseTime({DateTime? now}) {
    final current = (now ?? DateTime.now()).subtract(
      const Duration(minutes: 10),
    );
    final minute = (current.minute ~/ 10) * 10;
    return {
      'baseDate':
          '${current.year}${current.month.toString().padLeft(2, '0')}${current.day.toString().padLeft(2, '0')}',
      'baseTime':
          '${current.hour.toString().padLeft(2, '0')}${minute.toString().padLeft(2, '0')}',
    };
  }
}
