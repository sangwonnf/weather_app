import 'dart:convert';
import 'dart:math' as math;
import 'package:http/http.dart' as http;

import '../../domain/entities/hourly_weather.dart';
import '../../domain/entities/weather_forecast.dart';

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

  ///    (// )
  ///
  /// [nx]:  X
  /// [ny]:  Y
  /// [baseDate]:   (YYYYMMDD)
  ///
  /// [baseTime]:   (HHMM)
  static Future<Map<String, dynamic>> getWeatherForecast({
    required int nx,
    required int ny,
    required String baseDate,
    required String baseTime,
  }) async {
    try {
      if (_apiKey.isEmpty) {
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

      final logUri = uri.replace(
        queryParameters: {...uri.queryParameters, 'serviceKey': '***'},
      );
      print('  API : $logUri');

      final response = await http.get(uri).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final responseBody = response.body;
        print(
          '  API : ${responseBody.substring(0, math.min(500, responseBody.length))}...',
        );

        try {
          final jsonData = json.decode(responseBody);

          //  OpenAPI
          if (jsonData['response']['header']['resultCode'] == '00') {
            final items = jsonData['response']['body']['items']['item'] as List;
            print(' JSON  : ${items.length} ');
            return _parseWeatherData(items);
          } else {
            final resultMsg =
                jsonData['response']['header']['resultMsg'] ?? 'Unknown error';
            throw Exception(' API : $resultMsg');
          }
        } catch (e) {
          print(' JSON  : $e');
          print(
            '   ( 200): ${responseBody.length > 200 ? responseBody.substring(0, 200) : responseBody}',
          );
          throw Exception('JSON  : $e');
        }
      } else {
        throw Exception('HTTP : ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('   : $e');
    }
  }

  /// 기상청 초단기실황 조회.
  static Future<Map<String, dynamic>> getCurrentObservation({
    required int nx,
    required int ny,
    required String baseDate,
    required String baseTime,
  }) async {
    if (_apiKey.isEmpty) {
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
    if (response.statusCode != 200) {
      throw Exception('KMA observation HTTP ${response.statusCode}');
    }

    final jsonData = json.decode(response.body) as Map<String, dynamic>;
    final header = jsonData['response']['header'] as Map<String, dynamic>;
    if (header['resultCode'] != '00') {
      throw Exception('KMA observation API: ${header['resultMsg']}');
    }

    final items = jsonData['response']['body']['items']['item'] as List;
    return _parseCurrentObservation(items);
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
    return (weatherData['dailyForecast'] as List<dynamic>?)
            ?.whereType<WeatherForecast>()
            .toList() ??
        const [];
  }

  ///
  static Map<String, dynamic> _parseWeatherData(List items) {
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

    print('    : ${items.length} ');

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
      print('  : ${weatherData['maxTemp']}°C / ${weatherData['minTemp']}°C');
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
      print('  : $bestTimeKey (${minTimeDiff} )');

      //
      selectedData.forEach((category, fcstValue) {
        switch (category) {
          case 'TMP': // 1
            final temp = double.tryParse(fcstValue);
            if (temp != null) {
              weatherData['temperature'] = temp;
              print(' : ${temp}°C');
            }
            break;

          case 'REH': //
            final humidity = int.tryParse(fcstValue);
            if (humidity != null) {
              weatherData['humidity'] = humidity;
              print(' : $humidity%');
            }
            break;

          case 'WSD': //  (m/s)
            final windSpeed = double.tryParse(fcstValue);
            if (windSpeed != null) {
              weatherData['windSpeed'] = windSpeed;
              print(' : ${windSpeed}m/s');
            }
            break;

          case 'VEC': //  (deg)
            final windDirection = int.tryParse(fcstValue);
            if (windDirection != null) {
              weatherData['windDirection'] = windDirection;
              print(
                ' : ${windDirection} (${_getWindDirectionName(windDirection)})',
              );
            }
            break;

          case 'PCP': // 1
            final precipitation = _parseRainfall(fcstValue);
            if (precipitation != null) {
              weatherData['precipitation'] = precipitation;
              print(' : ${precipitation}mm');
            }
            break;

          case 'PTY': //
            final precipitationType = _parseRainType(fcstValue);
            if (precipitationType != null) {
              weatherData['precipitationType'] = precipitationType;
              print(' : $precipitationType');
            }
            break;

          case 'SKY': //
            final skyCondition = _parseSkyCondition(fcstValue);
            if (skyCondition != null) {
              weatherData['skyCondition'] = skyCondition;
              print(' : $skyCondition');
            }
            break;

          case 'TMX': //
            final maxTemp = double.tryParse(fcstValue) ?? null;
            if (maxTemp != null) {
              weatherData['maxTemp'] = maxTemp;
              print(' : ${maxTemp}°C');
            }
            break;

          case 'TMN': //
            final minTemp = double.tryParse(fcstValue) ?? null;
            if (minTemp != null) {
              weatherData['minTemp'] = minTemp;
              print(' : ${minTemp}°C');
            }
            break;

          case 'POP': //
            final pop = int.tryParse(fcstValue);
            if (pop != null) {
              weatherData['pop'] = pop;
              print(' : $pop%');
            }
            break;

          case 'WAV': //  ()
            print(' : ${fcstValue}m');
            break;

          case 'UUU': //
          case 'VVV': //
            //    ( )
            break;

          default:
            print('    : $category = $fcstValue');
            break;
        }
      });

      //
      _calculateAdditionalData(weatherData);
    } else {
      print('      .');
    }

    print('    ');
    return weatherData;
  }

  static List<HourlyWeather> _buildHourlyForecast(
    Map<String, Map<String, dynamic>> timeData,
    DateTime now,
  ) {
    final slots =
        timeData.entries
            .map((entry) {
              final parts = entry.key.split('_');
              final date = parts[0];
              final time = parts[1];
              return MapEntry(
                DateTime(
                  int.parse(date.substring(0, 4)),
                  int.parse(date.substring(4, 6)),
                  int.parse(date.substring(6, 8)),
                  int.parse(time.substring(0, 2)),
                ),
                entry.value,
              );
            })
            .where(
              (entry) =>
                  !entry.key.isBefore(now.subtract(const Duration(hours: 1))) &&
                  entry.value['TMP'] != null,
            )
            .toList()
          ..sort((a, b) => a.key.compareTo(b.key));

    return slots.take(8).map((entry) {
      final values = entry.value;
      final precipitationType = _parseRainType(
        values['PTY']?.toString(),
      );
      final skyCondition = _parseSkyCondition(values['SKY']?.toString());

      return HourlyWeather(
        time: entry.key,
        temperature: double.tryParse(values['TMP'].toString())!,
        condition: _conditionFor(skyCondition, precipitationType),
        precipitationProbability: int.tryParse(
          values['POP']?.toString() ?? '',
        ),
      );
    }).toList();
  }

  static List<WeatherForecast> _buildDailyForecast(
    Map<String, Map<String, dynamic>> timeData,
  ) {
    final byDate = <String, List<Map<String, dynamic>>>{};
    for (final entry in timeData.entries) {
      final date = entry.key.split('_').first;
      byDate.putIfAbsent(date, () => []).add(entry.value);
    }

    return byDate.entries
        .map((entry) {
          final values = entry.value;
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
          final date = DateTime(
            int.parse(entry.key.substring(0, 4)),
            int.parse(entry.key.substring(4, 6)),
            int.parse(entry.key.substring(6, 8)),
          );
          return WeatherForecast(
            date: date,
            maxTemperature: maxTemperature,
            minTemperature: minTemperature,
            condition: condition,
            description: _descriptionFor(condition),
            humidity: _firstInt(values, 'REH'),
            windSpeed: _firstNumber(values, 'WSD'),
            icon: condition,
          );
        })
        .whereType<WeatherForecast>()
        .toList();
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

  ///
  static String _getWindDirectionName(int degree) {
    if (degree >= 337.5 || degree < 22.5) return '';
    if (degree >= 22.5 && degree < 67.5) return '';
    if (degree >= 67.5 && degree < 112.5) return '';
    if (degree >= 112.5 && degree < 157.5) return '';
    if (degree >= 157.5 && degree < 202.5) return '';
    if (degree >= 202.5 && degree < 247.5) return '';
    if (degree >= 247.5 && degree < 292.5) return '';
    if (degree >= 292.5 && degree < 337.5) return '';
    return '';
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
      print('  (Heat Index): ${hi.toStringAsFixed(1)}°C');
    } else if (temperature <= 10.0 && windSpeed != null && windSpeed > 1.34) {
      //    (Wind Chill)
      final wc = _calculateWindChill(temperature, windSpeed);
      weatherData['feelsLike'] = wc;
      print('  (Wind Chill): ${wc.toStringAsFixed(1)}°C');
    } else {
      //
      weatherData['feelsLike'] = temperature;
    }

    //
    if (humidity != null) {
      final dewPoint = _calculateDewPoint(temperature, humidity);
      weatherData['dewPoint'] = dewPoint;
      print(' : ${dewPoint.toStringAsFixed(1)}°C');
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
    const double RE = 6371.00877; //   (km)
    const double GRID = 5.0; //   (km)
    const double SLAT1 = 30.0; //  1 (degree)
    const double SLAT2 = 60.0; //  2 (degree)
    const double OLON = 126.0; //   (degree)
    const double OLAT = 38.0; //   (degree)
    const double XO = 43; //  X (GRID)
    const double YO = 136; //  Y (GRID)

    //      ( )
    final double DEGRAD = 3.141592653589793 / 180.0;
    final double re = RE / GRID;
    final double slat1 = SLAT1 * DEGRAD;
    final double slat2 = SLAT2 * DEGRAD;
    final double olon = OLON * DEGRAD;
    final double olat = OLAT * DEGRAD;

    final double sn =
        math.log(math.cos(slat1) / math.cos(slat2)) /
        math.log(
          math.tan(math.pi * 0.25 + slat2 * 0.5) / math.tan(math.pi * 0.25 + slat1 * 0.5),
        );
    final double sf =
        math.pow(math.tan(math.pi * 0.25 + slat1 * 0.5), sn) * math.cos(slat1) / sn;
    final double ro = re * sf / math.pow(math.tan(math.pi * 0.25 + olat * 0.5), sn);

    final double ra =
        re * sf / math.pow(math.tan(math.pi * 0.25 + latitude * DEGRAD * 0.5), sn);
    var theta = longitude * DEGRAD - olon;
    if (theta > math.pi) theta -= 2 * math.pi;
    if (theta < -math.pi) theta += 2 * math.pi;
    theta *= sn;

    final int nx = ((ra * math.sin(theta)) + XO + 0.5).floor();
    final int ny = (ro - ra * math.cos(theta) + YO + 0.5).floor();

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
