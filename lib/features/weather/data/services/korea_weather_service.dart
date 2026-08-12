import 'dart:convert';
import 'dart:math' as math;
import 'package:http/http.dart' as http;

import '../../domain/entities/hourly_weather.dart';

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

  ///
  static Map<String, dynamic> _parseWeatherData(List items) {
    final weatherData = <String, dynamic>{
      //
      'temperature': 0.0, //   (TMP)
      'maxTemp': null, //  (TMX)
      'minTemp': null, //  (TMN)
      //
      'humidity': 50, //  (REH)
      'precipitation': 0.0, // 1  (PCP)
      'precipitationType': 'none', //  (PTY)
      'pop': 0, //  (POP)
      //
      'windSpeed': 0.0, //  (WSD)
      'windDirection': 0, //  (VEC)
      'windGust': 0.0, //  ( )
      //
      'skyCondition': 'clear', //  (SKY)
      'visibility': 10.0, //
      'uvIndex': 5, //  (UVI,  )
      //  / ( API   )
      'sunrise': null,
      'sunset': null,

      //
      'pressure': 1013.25, //  (,   )
      'dewPoint': null, //  (   )
      'feelsLike': null, //  (, ,  )
    };

    print('    : ${items.length} ');

    //
    final now = DateTime.now();
    final currentHour = now.hour;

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
            final temp = double.tryParse(fcstValue) ?? 0.0;
            weatherData['temperature'] = temp;
            print(' : ${temp}°C');
            break;

          case 'REH': //
            final humidity = int.tryParse(fcstValue) ?? 50;
            weatherData['humidity'] = humidity;
            print(' : $humidity%');
            break;

          case 'WSD': //  (m/s)
            final windSpeed = double.tryParse(fcstValue) ?? 0.0;
            weatherData['windSpeed'] = windSpeed;
            print(' : ${windSpeed}m/s');
            break;

          case 'VEC': //  (deg)
            final windDirection = int.tryParse(fcstValue) ?? 0;
            weatherData['windDirection'] = windDirection;
            print(
              ' : ${windDirection} (${_getWindDirectionName(windDirection)})',
            );
            break;

          case 'PCP': // 1
            final precipitation = _parseRainfall(fcstValue);
            weatherData['precipitation'] = precipitation;
            print(' : ${precipitation}mm');
            break;

          case 'PTY': //
            final precipitationType = _parseRainType(fcstValue);
            weatherData['precipitationType'] = precipitationType;
            print(' : $precipitationType');
            break;

          case 'SKY': //
            final skyCondition = _parseSkyCondition(fcstValue);
            weatherData['skyCondition'] = skyCondition;
            print(' : $skyCondition');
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
            final pop = int.tryParse(fcstValue) ?? 0;
            weatherData['pop'] = pop;
            print(' : $pop%');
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
        values['PTY']?.toString() ?? '0',
      );
      final skyCondition = _parseSkyCondition(values['SKY']?.toString() ?? '1');

      return HourlyWeather(
        time: entry.key,
        temperature: double.tryParse(values['TMP'].toString()) ?? 0,
        condition: _conditionFor(skyCondition, precipitationType),
        precipitationProbability:
            int.tryParse(values['POP']?.toString() ?? '') ?? 0,
      );
    }).toList();
  }

  static String _conditionFor(String skyCondition, String precipitationType) {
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
        return 'sunny';
    }
  }

  ///    ( )
  static double _parseRainfall(String value) {
    if (value == '' || value == '0.0') return 0.0;
    if (value == '1.0mm ') return 0.5;
    if (value.contains('mm ')) {
      final num = value.replaceAll('mm ', '').trim();
      return double.tryParse(num) ?? 0.0;
    }
    return double.tryParse(value.replaceAll('mm', '')) ?? 0.0;
  }

  ///
  static String _parseRainType(String code) {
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
        return 'none';
    }
  }

  ///
  static String _parseSkyCondition(String code) {
    switch (code) {
      case '1':
        return 'clear';
      case '3':
        return 'partly_cloudy';
      case '4':
        return 'cloudy';
      default:
        return 'clear';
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
    final temperature = weatherData['temperature'] as double;
    final humidity = weatherData['humidity'] as int;
    final windSpeed = weatherData['windSpeed'] as double;

    //    (Heat Index / Wind Chill)
    if (temperature >= 27.0) {
      //    (Heat Index)
      final hi = _calculateHeatIndex(temperature, humidity.toDouble());
      weatherData['feelsLike'] = hi;
      print('  (Heat Index): ${hi.toStringAsFixed(1)}°C');
    } else if (temperature <= 10.0 && windSpeed > 1.34) {
      //    (Wind Chill)
      final wc = _calculateWindChill(temperature, windSpeed);
      weatherData['feelsLike'] = wc;
      print('  (Wind Chill): ${wc.toStringAsFixed(1)}°C');
    } else {
      //
      weatherData['feelsLike'] = temperature;
    }

    //
    final dewPoint = _calculateDewPoint(temperature, humidity.toDouble());
    weatherData['dewPoint'] = dewPoint;
    print(' : ${dewPoint.toStringAsFixed(1)}°C');

    //  UV   (  )
    final uvIndex = _estimateUVIndex(weatherData['skyCondition'] as String);
    weatherData['uvIndex'] = uvIndex;
    print(' UV  (): $uvIndex');

    //    ( 1.5 )
    final windGust = windSpeed * 1.5;
    weatherData['windGust'] = windGust;
    if (windGust > 0) {
      print('  (): ${windGust.toStringAsFixed(1)}m/s');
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

  ///  UV   ( )
  static int _estimateUVIndex(String skyCondition) {
    final hour = DateTime.now().hour;

    //  UV  0
    if (hour < 6 || hour > 18) return 0;

    //   UV
    int baseUV;
    if (hour >= 11 && hour <= 14) {
      baseUV = 8; //
    } else if (hour >= 9 && hour <= 16) {
      baseUV = 6; // /
    } else {
      baseUV = 3; //  /
    }

    //
    switch (skyCondition) {
      case 'clear':
        return baseUV;
      case 'partly_cloudy':
        return (baseUV * 0.8).round();
      case 'cloudy':
        return (baseUV * 0.5).round();
      default:
        return baseUV;
    }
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
          math.tan(math.pi * 0.25 + slat2 * 0.5) /
              math.tan(math.pi * 0.25 + slat1 * 0.5),
        );
    final double sf =
        math.pow(math.tan(math.pi * 0.25 + slat1 * 0.5), sn) *
        math.cos(slat1) /
        sn;
    final double ro =
        re * sf / math.pow(math.tan(math.pi * 0.25 + olat * 0.5), sn);

    final double ra =
        re *
        sf /
        math.pow(math.tan(math.pi * 0.25 + latitude * DEGRAD * 0.5), sn);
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
}
