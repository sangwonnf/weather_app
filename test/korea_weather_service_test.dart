import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:weather_app/features/weather/application/ports/air_quality_port.dart';
import 'package:weather_app/features/weather/data/models/korea_weather_data.dart';
import 'package:weather_app/features/weather/data/services/korea_weather_service.dart';
import 'package:weather_app/features/weather/data/services/location_service.dart';
import 'package:weather_app/features/weather/data/services/real_weather_service.dart';
import 'package:weather_app/features/weather/domain/derived_weather_metrics.dart';
import 'package:weather_app/features/weather/domain/entities/air_quality.dart';
import 'package:weather_app/features/weather/domain/entities/observation_provenance.dart';
import 'package:weather_app/features/weather/domain/entities/weather_condition_type.dart';
import 'package:weather_app/shared/errors/exceptions.dart';
import 'package:weather_app/shared/location/location.dart';

class _FakeLocationService extends LocationService {
  static const _address = '서울특별시 중구';

  _FakeLocationService()
    : super(client: MockClient((_) async => http.Response('{}', 200)), apiKey: '');

  @override
  Future<String?> getAddressFromCoordinates({
    required double latitude,
    required double longitude,
  }) async {
    return _address;
  }

  @override
  Future<ResolvedLocation?> getCurrentLocationInfo() async {
    return ResolvedLocation(
      coordinates: const LocationCoordinates(
        latitude: 37.5665,
        longitude: 126.9780,
      ),
      address: _address,
    );
  }
}

class _FakeAirQualityPort implements AirQualityPort {
  final Future<AirQuality> Function() handler;
  _FakeAirQualityPort(this.handler);

  @override
  Future<AirQuality> getAirQuality({
    required double latitude,
    required double longitude,
    String? address,
  }) => handler();
}

Map<String, dynamic> _fcstItem(
  String date,
  String time,
  String category,
  String value,
) => {
  'fcstDate': date,
  'fcstTime': time,
  'category': category,
  'fcstValue': value,
};

Map<String, dynamic> _ncstItem(String category, String value) => {
  'category': category,
  'obsrValue': value,
};

String _kmaSuccessJson(
  List<Map<String, dynamic>> items, {
  int? totalCount,
  int pageNo = 1,
}) {
  return json.encode({
    'response': {
      'header': {'resultCode': '00', 'resultMsg': 'NORMAL_SERVICE'},
      'body': {
        'dataType': 'JSON',
        'items': {'item': items},
        'pageNo': pageNo,
        'numOfRows': 1000,
        'totalCount': totalCount ?? items.length,
      },
    },
  });
}

String _kmaErrorJson(String resultCode, String msg) {
  return json.encode({
    'response': {
      'header': {'resultCode': resultCode, 'resultMsg': msg},
    },
  });
}

void main() {
  group('BUG-01 condition mapping & WeatherConditionType', () {
    test('clear maps to sunny and handles granular conditions', () {
      expect(KoreaWeatherService.conditionFor('clear', 'none'), 'sunny');
      expect(
        KoreaWeatherService.conditionFor('partly_cloudy', 'none'),
        'partly_cloudy',
      );
      expect(KoreaWeatherService.conditionFor('cloudy', 'none'), 'cloudy');
      expect(KoreaWeatherService.conditionFor(null, 'none'), 'unknown');
      expect(KoreaWeatherService.conditionFor('cloudy', 'showers'), 'showers');
      expect(KoreaWeatherService.conditionFor('cloudy', 'drizzle'), 'drizzle');
      expect(KoreaWeatherService.conditionFor('cloudy', 'sleet'), 'sleet');
      expect(
        KoreaWeatherService.conditionFor('cloudy', 'snow_flurry'),
        'snow_flurry',
      );
    });

    test('fog requires realtimeObserved provenance and visibility < 5km', () {
      expect(
        KoreaWeatherService.conditionFor(
          'clear',
          'none',
          visibilityProvenance: ObservationProvenance.heuristicEstimated,
          visibilityKm: 1.5,
        ),
        'sunny',
      );
      expect(
        KoreaWeatherService.conditionFor(
          'clear',
          'none',
          visibilityProvenance: ObservationProvenance.realtimeObserved,
          visibilityKm: 3.0,
        ),
        'fog',
      );
      expect(
        WeatherConditionType.resolve(
          skyCondition: 'clear',
          precipitationType: 'none',
          precipitationTypeCode: 0,
          visibilityProvenance: ObservationProvenance.realtimeObserved,
          visibilityKm: 4.9,
        ),
        WeatherConditionType.fog,
      );
      expect(
        WeatherConditionType.resolve(
          skyCondition: 'clear',
          precipitationType: 'none',
          precipitationTypeCode: 0,
          visibilityProvenance: ObservationProvenance.heuristicEstimated,
          visibilityKm: 2.0,
        ),
        WeatherConditionType.clear,
      );
    });
  });

  group('BUG-03 ASOS vs unit fix', () {
    test('KoreaSurfaceObservation converts 10m units to km (vs / 100)', () {
      expect(
        KoreaSurfaceObservation.fromItem({'vs': '50', 'ps': '1013.2'}).visibility,
        closeTo(0.5, 1e-6),
      );
      expect(
        KoreaSurfaceObservation.fromItem({'vs': '2300'}).visibility,
        closeTo(23.0, 1e-6),
      );
      expect(KoreaSurfaceObservation.fromItem({'vs': '0'}).visibility, isNull);
    });
  });

  group('BUG-04 & BUG-05 & GAP-01 base_time calculations', () {
    test('getCurrentObservationBaseTime applies +10m buffer and midnight rollover', () {
      expect(
        KoreaWeatherService.getCurrentObservationBaseTime(
          now: DateTime(2026, 8, 13, 14, 5),
        ),
        {'baseDate': '20260813', 'baseTime': '1300'},
      );
      expect(
        KoreaWeatherService.getCurrentObservationBaseTime(
          now: DateTime(2026, 8, 13, 14, 10),
        ),
        {'baseDate': '20260813', 'baseTime': '1400'},
      );
      expect(
        KoreaWeatherService.getCurrentObservationBaseTime(
          now: DateTime(2026, 8, 13, 14, 55),
        ),
        {'baseDate': '20260813', 'baseTime': '1400'},
      );
      expect(
        KoreaWeatherService.getCurrentObservationBaseTime(
          now: DateTime(2026, 8, 13, 0, 5),
        ),
        {'baseDate': '20260812', 'baseTime': '2300'},
      );
    });

    test('getCurrentBaseTime enforces +10m buffer on 3-hourly KMA times', () {
      expect(
        KoreaWeatherService.getCurrentBaseTime(
          now: DateTime(2026, 8, 13, 5, 5),
        ),
        {'baseDate': '20260813', 'baseTime': '0200'},
      );
      expect(
        KoreaWeatherService.getCurrentBaseTime(
          now: DateTime(2026, 8, 13, 5, 10),
        ),
        {'baseDate': '20260813', 'baseTime': '0500'},
      );
      expect(
        KoreaWeatherService.getCurrentBaseTime(
          now: DateTime(2026, 8, 13, 1, 0),
        ),
        {'baseDate': '20260812', 'baseTime': '2300'},
      );
      expect(
        KoreaWeatherService.getCurrentBaseTime(
          now: DateTime(2026, 8, 13, 2, 9),
        ),
        {'baseDate': '20260812', 'baseTime': '2300'},
      );
      expect(
        KoreaWeatherService.getCurrentBaseTime(
          now: DateTime(2026, 8, 13, 2, 10),
        ),
        {'baseDate': '20260813', 'baseTime': '0200'},
      );
      expect(
        KoreaWeatherService.getCurrentBaseTime(
          now: DateTime(2026, 8, 13, 23, 15),
        ),
        {'baseDate': '20260813', 'baseTime': '2300'},
      );
    });

    test('getCurrentUltraShortForecastBaseTime enforces HH30 after +45m', () {
      expect(
        KoreaWeatherService.getCurrentUltraShortForecastBaseTime(
          now: DateTime(2026, 8, 13, 14, 30),
        ),
        {'baseDate': '20260813', 'baseTime': '1330'},
      );
      expect(
        KoreaWeatherService.getCurrentUltraShortForecastBaseTime(
          now: DateTime(2026, 8, 13, 14, 45),
        ),
        {'baseDate': '20260813', 'baseTime': '1430'},
      );
      expect(
        KoreaWeatherService.getCurrentUltraShortForecastBaseTime(
          now: DateTime(2026, 8, 13, 0, 20),
        ),
        {'baseDate': '20260812', 'baseTime': '2330'},
      );
    });
  });

  group('BUG-06 pagination loop & HTTP 429 / resultCode 22', () {
    test('loops pageNo when totalCount > 1000 and merges all items', () async {
      final seenPages = <String>[];
      final client = MockClient((request) async {
        final pageNo = request.url.queryParameters['pageNo']!;
        seenPages.add(pageNo);
        if (pageNo == '1') {
          final page1Items = <Map<String, dynamic>>[
            _fcstItem('20260813', '1500', 'TMP', '26'),
            _fcstItem('20260813', '1500', 'SKY', '1'),
            _fcstItem('20260813', '1500', 'PTY', '0'),
            // Pad up to 1000 items to mimic large KMA page
            for (var i = 0; i < 997; i++) _fcstItem('20260814', '0000', 'POP', '10'),
          ];
          return http.Response(
            _kmaSuccessJson(page1Items, totalCount: 1088, pageNo: 1),
            200,
          );
        }
        final page2Items = <Map<String, dynamic>>[
          _fcstItem('20260815', '1200', 'TMP', '29'),
          _fcstItem('20260815', '1200', 'TMX', '31'),
          _fcstItem('20260815', '1200', 'TMN', '22'),
          _fcstItem('20260815', '1200', 'SKY', '3'),
          _fcstItem('20260815', '1200', 'PTY', '0'),
        ];
        return http.Response(
          _kmaSuccessJson(page2Items, totalCount: 1088, pageNo: 2),
          200,
        );
      });

      final result = await KoreaWeatherService.getWeatherForecast(
        nx: 60,
        ny: 127,
        baseDate: '20260813',
        baseTime: '1400',
        client: client,
        apiKey: 'dummy_key',
        now: DateTime(2026, 8, 13, 14, 30),
      );

      expect(seenPages, ['1', '2']);
      expect(result.temperature, 26.0);
      expect(
        result.dailyForecast.any((d) => d.date == DateTime(2026, 8, 15)),
        isTrue,
      );
    });

    test('keeps page 1 when a later page fails (KMA stall)', () async {
      final client = MockClient((request) async {
        if (request.url.queryParameters['pageNo'] == '2') {
          throw http.ClientException('connection reset');
        }
        return http.Response(
          _kmaSuccessJson([
            _fcstItem('20260813', '1500', 'TMP', '26'),
            _fcstItem('20260813', '1500', 'SKY', '1'),
            _fcstItem('20260813', '1500', 'PTY', '0'),
            for (var i = 0; i < 997; i++) _fcstItem('20260814', '0000', 'POP', '10'),
          ], totalCount: 1088),
          200,
        );
      });

      final result = await KoreaWeatherService.getWeatherForecast(
        nx: 60,
        ny: 127,
        baseDate: '20260813',
        baseTime: '1400',
        client: client,
        apiKey: 'dummy_key',
        now: DateTime(2026, 8, 13, 14, 30),
      );

      expect(result.temperature, 26.0);
    });

    test('throws ServerException(429) on HTTP 429 or resultCode 22', () async {
      final client429 = MockClient(
        (_) async => http.Response('Too Many Requests', 429),
      );
      await expectLater(
        KoreaWeatherService.getWeatherForecast(
          nx: 60,
          ny: 127,
          baseDate: '20260813',
          baseTime: '1400',
          client: client429,
          apiKey: 'dummy_key',
        ),
        throwsA(
          isA<ServerException>().having((e) => e.statusCode, 'statusCode', 429),
        ),
      );

      final clientCode22 = MockClient(
        (_) async => http.Response(
          _kmaErrorJson('22', 'LIMITED_NUMBER_OF_SERVICE_REQUESTS_EXCEEDS_ERROR'),
          200,
        ),
      );
      await expectLater(
        KoreaWeatherService.getWeatherForecast(
          nx: 60,
          ny: 127,
          baseDate: '20260813',
          baseTime: '1400',
          client: clientCode22,
          apiKey: 'dummy_key',
        ),
        throwsA(
          isA<ServerException>().having((e) => e.statusCode, 'statusCode', 429),
        ),
      );
    });
  });

  group('BUG-07 & BUG-11 precipitation, snow, wind & qualitative codes', () {
    test('parseRainfall & normalizePrecipitationAmount handle KMA strings', () {
      expect(KoreaWeatherService.parseRainfall('강수없음'), 0.0);
      expect(
        KoreaWeatherService.normalizePrecipitationAmount('강수없음', 'PCP'),
        isNull,
      );
      expect(
        KoreaWeatherService.normalizePrecipitationAmount('적설없음', 'SNO'),
        isNull,
      );

      expect(KoreaWeatherService.parseRainfall('1mm 미만'), 0.5);
      expect(KoreaWeatherService.parseRainfall('1.0mm 미만'), 0.5);
      expect(
        KoreaWeatherService.normalizePrecipitationAmount('1.0mm 미만', 'RN1'),
        '1mm 미만',
      );

      // BUG-07: '1.0~29.9mm' must be 5.0 (< 15.0) to avoid false heavy rain
      expect(KoreaWeatherService.parseRainfall('1.0~29.9mm'), 5.0);
      expect(KoreaWeatherService.parseRainfall('30.0~50.0mm'), 30.0);
      expect(KoreaWeatherService.parseRainfall('50.0mm 이상'), 50.0);
    });

    test('extended +4/+5d qualitative PCP/SNO/WSD codes decode accurately', () {
      // PCP 0/1/2/3
      expect(
        KoreaWeatherService.parseRainfall('0', allowQualitativeCode: true),
        0.0,
      );
      expect(
        KoreaWeatherService.parseRainfall('1', allowQualitativeCode: true),
        1.5,
      );
      expect(
        KoreaWeatherService.parseRainfall('2', allowQualitativeCode: true),
        8.0,
      );
      expect(
        KoreaWeatherService.parseRainfall('3', allowQualitativeCode: true),
        15.0,
      );
      expect(
        KoreaWeatherService.normalizePrecipitationAmount('1', 'PCP'),
        '3mm 미만',
      );
      expect(
        KoreaWeatherService.normalizePrecipitationAmount('2', 'PCP'),
        '3~15mm',
      );
      expect(
        KoreaWeatherService.normalizePrecipitationAmount('3', 'PCP'),
        '15mm 이상',
      );

      // SNO 0/1/2
      expect(
        KoreaWeatherService.parseSnowfall('0', allowQualitativeCode: true),
        0.0,
      );
      expect(
        KoreaWeatherService.parseSnowfall('1', allowQualitativeCode: true),
        0.5,
      );
      expect(
        KoreaWeatherService.parseSnowfall('2', allowQualitativeCode: true),
        5.0,
      );
      expect(
        KoreaWeatherService.normalizePrecipitationAmount('1', 'SNO'),
        '1cm 미만',
      );
      expect(
        KoreaWeatherService.normalizePrecipitationAmount('2', 'SNO'),
        '1cm 이상',
      );

      // WSD 1/2/3
      final w1 = KoreaWeatherService.parseWindSpeed('1', isExtendedSlot: true);
      final w2 = KoreaWeatherService.parseWindSpeed('2', isExtendedSlot: true);
      final w3 = KoreaWeatherService.parseWindSpeed('3', isExtendedSlot: true);
      expect(w1.speedMs, 2.0);
      expect(w1.label, '약함(<4m/s)');
      expect(w2.speedMs, 6.5);
      expect(w2.label, '약간 강함(4~9m/s)');
      expect(w3.speedMs, 11.0);
      expect(w3.label, '강함(>=9m/s)');
    });
  });

  group('BUG-08 sentinel filtering (>= 900 || <= -900)', () {
    test('parseDouble, parseInt, and builders drop ±900 sentinels', () {
      expect(KoreaWeatherService.parseDouble('899.9'), 899.9);
      expect(KoreaWeatherService.parseDouble('900'), isNull);
      expect(KoreaWeatherService.parseDouble('900.0'), isNull);
      expect(KoreaWeatherService.parseDouble('-900'), isNull);
      expect(KoreaWeatherService.parseDouble('-999'), isNull);
      expect(KoreaWeatherService.parseInt('-998'), isNull);
      expect(KoreaWeatherService.parseInt('999'), isNull);
      expect(KoreaWeatherService.parseInt('899'), 899);

      final obs = KoreaWeatherService.parseCurrentObservation([
        _ncstItem('T1H', '-999'),
        _ncstItem('REH', '-998'),
        _ncstItem('WSD', '999'),
        _ncstItem('RN1', '-999'),
      ]);
      expect(obs, isEmpty);

      final fcst = KoreaWeatherService.parseWeatherData([
        _fcstItem('20260813', '1500', 'TMP', '-999'),
        _fcstItem('20260813', '1500', 'TMX', '999'),
        _fcstItem('20260813', '1500', 'TMN', '-999'),
        _fcstItem('20260813', '1500', 'REH', '999'),
        _fcstItem('20260813', '1500', 'SKY', '1'),
      ], now: DateTime(2026, 8, 13, 14, 50));
      expect(fcst.temperature, isNull);
      expect(fcst.maxTemperature, isNull);
      expect(fcst.minTemperature, isNull);
      expect(fcst.humidity, isNull);
    });
  });

  group('BUG-09 & BUG-10 PTY 4/5/6/7, SNO, SKY=2, minute matching', () {
    test('maps PTY 4/5/6/7 and resolves snow intensity & TC-043 boundaries', () {
      expect(KoreaWeatherService.parseRainType('4'), 'showers');
      expect(KoreaWeatherService.parseRainType('5'), 'drizzle');
      expect(KoreaWeatherService.parseRainType('6'), 'sleet');
      expect(KoreaWeatherService.parseRainType('7'), 'snow_flurry');
      expect(KoreaWeatherService.parseSkyCondition('2'), 'partly_cloudy');

      // TC-043: 1.0~29.9mm (parsed as 5.0mm) is ordinary rain, NOT rain_heavy
      final lightRainCond = WeatherConditionType.resolve(
        skyCondition: 'cloudy',
        precipitationType: 'rain',
        precipitationTypeCode: 1,
        precipitationMm: KoreaWeatherService.parseRainfall('1.0~29.9mm'),
      );
      expect(lightRainCond, WeatherConditionType.rain);

      final heavyRainCond = WeatherConditionType.resolve(
        skyCondition: 'cloudy',
        precipitationType: 'rain',
        precipitationTypeCode: 1,
        precipitationMm: KoreaWeatherService.parseRainfall('30.0~50.0mm'),
      );
      expect(heavyRainCond, WeatherConditionType.rainHeavy);

      // Snow depth thresholds (<0.5 light, 0.5-4.9 snow, >=5.0 heavy)
      expect(
        KoreaWeatherService.conditionFor('cloudy', 'snow', snowDepthCm: 0.2),
        'snow_light',
      );
      expect(
        KoreaWeatherService.conditionFor('cloudy', 'snow', snowDepthCm: 2.5),
        'snowy',
      );
      expect(
        KoreaWeatherService.conditionFor('cloudy', 'snow', snowDepthCm: 5.0),
        'snow_heavy',
      );
    });

    test('selects closest minute-level slot (14:50 selects 15:00 over 14:00)', () {
      final parsed = KoreaWeatherService.parseWeatherData([
        _fcstItem('20260813', '1400', 'TMP', '22'),
        _fcstItem('20260813', '1400', 'TMN', '19'),
        _fcstItem('20260813', '1500', 'TMP', '27'),
        _fcstItem('20260813', '1500', 'TMX', '30'),
        _fcstItem('20260813', '1500', 'SKY', '3'),
        _fcstItem('20260813', '1500', 'PTY', '0'),
      ], now: DateTime(2026, 8, 13, 14, 50));

      expect(parsed.temperature, 27.0);
      expect(parsed.maxTemperature, 30.0);
      expect(parsed.minTemperature, 19.0);
    });
  });

  group('BUG-12 KMA seasonal feels-like & mergeObservation recalculation', () {
    test('applies Stull Tw formula in summer (May-Sep) & wind chill in winter', () {
      final summer = DerivedWeatherMetrics.feelsLike(
        temperatureC: 30.0,
        month: 8,
        humidity: 70,
        windSpeedMs: 2.0,
      );
      // Must differ meaningfully from 30.0 with Stull humidity correction
      expect(summer, greaterThan(30.0));
      expect(summer, lessThan(34.0));

      // Summer with null humidity falls back to Ta
      expect(
        DerivedWeatherMetrics.feelsLike(
          temperatureC: 30.0,
          month: 8,
          humidity: null,
        ),
        30.0,
      );

      // Winter (Oct-Apr): wind chill applies when Ta <= 10.0 && WSD >= 1.3
      final winterChill = DerivedWeatherMetrics.feelsLike(
        temperatureC: 0.0,
        month: 1,
        humidity: 40,
        windSpeedMs: 5.0, // 18 km/h
      );
      expect(winterChill, lessThan(-3.0));

      // Winter with light wind (< 1.3 m/s) returns Ta unchanged
      expect(
        DerivedWeatherMetrics.feelsLike(
          temperatureC: 0.0,
          month: 1,
          humidity: 40,
          windSpeedMs: 1.0,
        ),
        0.0,
      );
    });

    test('mergeObservation recalculates feelsLike with observed values', () {
      final base = KoreaWeatherData(
        temperature: 25.0,
        humidity: 40,
        windSpeed: 1.0,
        feelsLike: 25.0,
      );
      final merged = base.mergeObservation(
        const KoreaObservationData(
          temperature: 32.0,
          humidity: 80,
          windSpeed: 1.5,
        ),
        now: DateTime(2026, 8, 13, 14, 0),
      );
      expect(merged.temperature, 32.0);
      expect(merged.humidity, 80);
      expect(
        merged.feelsLike,
        closeTo(
          DerivedWeatherMetrics.feelsLike(
            temperatureC: 32.0,
            month: 8,
            humidity: 80,
            windSpeedMs: 1.5,
          ),
          1e-9,
        ),
      );
    });
  });

  group('GAP-01 & RealWeatherService non-SPOF / cache / cooldown', () {
    test('uses the short forecast condition with its hourly precipitation amount', () {
      const date = '20261123';
      final now = DateTime(2026, 11, 23, 8, 24);
      final short = KoreaWeatherService.parseWeatherData([
        for (final (time, amount) in [('0900', '1mm 미만'), ('1000', '3.0mm')]) ...[
          _fcstItem(date, time, 'TMP', '7'),
          _fcstItem(date, time, 'SKY', '4'),
          _fcstItem(date, time, 'PTY', '1'),
          _fcstItem(date, time, 'POP', '60'),
          _fcstItem(date, time, 'PCP', amount),
        ],
      ], now: now);
      final ultraShort = KoreaWeatherService.parseUltraShortForecast([
        for (final time in ['0900', '1000']) ...[
          _fcstItem(date, time, 'T1H', '6'),
          _fcstItem(date, time, 'SKY', '4'),
          _fcstItem(date, time, 'PTY', '0'),
          _fcstItem(date, time, 'RN1', '강수없음'),
        ],
      ], now: now);

      final hours = short.mergeUltraShortForecast(ultraShort, now: now).hourlyForecast;
      expect(hours.map((hour) => hour.condition), ['drizzle', 'rainy']);
      expect(hours.map((hour) => hour.resolvedCondition), [
        WeatherConditionType.drizzle,
        WeatherConditionType.rain,
      ]);
      expect(hours.map((hour) => hour.precipitationTypeCode), [1, 1]);
      expect(hours.map((hour) => hour.precipitationType), ['rain', 'rain']);
      expect(hours.map((hour) => hour.precipitationAmount), ['1mm 미만', '3.0mm']);
      expect(hours.map((hour) => hour.precipitationMm), [0.5, 3.0]);
      expect(hours.map((hour) => hour.precipitationProbability), [60, 60]);
      expect(hours.map((hour) => hour.temperature), [6.0, 6.0]);
    });

    test(
      'merges getUltraSrtNcst > getUltraSrtFcst (SKY, LGT) > getVilageFcst without ASOS',
      () async {
        final requestedPaths = <String>[];
        final client = MockClient((request) async {
          requestedPaths.add(request.url.path);
          if (request.url.path.endsWith('/getVilageFcst')) {
            return http.Response(
              _kmaSuccessJson([
                _fcstItem('20260813', '1500', 'TMP', '24'),
                _fcstItem('20260813', '1500', 'TMX', '29'),
                _fcstItem('20260813', '1500', 'TMN', '20'),
                _fcstItem('20260813', '1500', 'SKY', '1'),
                _fcstItem('20260813', '1500', 'PTY', '0'),
                _fcstItem('20260813', '1500', 'POP', '60'),
              ]),
              200,
            );
          }
          if (request.url.path.endsWith('/getUltraSrtFcst')) {
            return http.Response(
              _kmaSuccessJson([
                _fcstItem('20260813', '1500', 'T1H', '26'),
                _fcstItem('20260813', '1500', 'SKY', '4'),
                _fcstItem('20260813', '1500', 'PTY', '1'),
                _fcstItem('20260813', '1500', 'RN1', '12.0'),
                _fcstItem('20260813', '1500', 'LGT', '3.5'),
                _fcstItem('20260813', '1600', 'T1H', '25'),
                _fcstItem('20260813', '1600', 'SKY', '4'),
                _fcstItem('20260813', '1600', 'PTY', '1'),
              ]),
              200,
            );
          }
          if (request.url.path.endsWith('/getUltraSrtNcst')) {
            return http.Response(
              _kmaSuccessJson([
                _ncstItem('T1H', '27.5'),
                _ncstItem('REH', '75'),
                _ncstItem('WSD', '3.2'),
                _ncstItem('VEC', '210'),
                _ncstItem('PTY', '1'),
                _ncstItem('RN1', '8.0'),
              ]),
              200,
            );
          }
          return http.Response('Not found', 404);
        });

        final service = RealWeatherService(
          locationService: _FakeLocationService(),
          airQualityPort: _FakeAirQualityPort(
            () async => AirQuality.fromMeasurements(
              pm10: 22,
              pm25: 12,
              stationName: '중구',
            ),
          ),
          httpClient: client,
          kmaApiKey: 'dummy_kma_key',
          nowProvider: () => DateTime(2026, 8, 13, 14, 50),
        );

        final weather = await service.getWeatherForCoordinates(
          latitude: 37.5665,
          longitude: 126.9780,
          address: '서울특별시 중구',
        );

        expect(weather, isNotNull);
        // Never calls D-1 ASOS (BUG-02)
        expect(
          requestedPaths.any((p) => p.contains('AsosHourlyInfoService')),
          isFalse,
        );
        // Precedence: Ncst T1H overrides Fcst/Vilage
        expect(weather!.temperature, 27.5);
        expect(weather.humidity, 75);
        // SKY & LGT come from UltraSrtFcst (4 -> cloudy, LGT=3.5 + PTY=1 -> thunderstorm)
        expect(weather.skyCondition, 'cloudy');
        expect(weather.lightningStrength, 3.5);
        expect(weather.condition, 'thunderstorm');
        expect(weather.normalizedCondition, WeatherConditionType.thunderstorm);
        // Daily min/max/POP retained from VilageFcst
        expect(weather.maxTemperature, 29.0);
        expect(weather.minTemperature, 20.0);
        expect(weather.precipitationProbability, 60);
        // Provenance checks
        expect(weather.pressure, isNull);
        expect(weather.pressureProvenance, ObservationProvenance.unavailable);
        expect(
          weather.visibilityProvenance,
          ObservationProvenance.heuristicEstimated,
        );
        expect(weather.uvProvenance, ObservationProvenance.heuristicEstimated);
        // Air quality wired cleanly
        expect(weather.airQuality?.stationName, '중구');
        expect(weather.airQuality?.overallGrade, AirQualityGrade.good);
        expect(weather.isStale, isFalse);
      },
    );

    test(
      'retries the previous base time when KMA has not published yet (NO_DATA 03)',
      () async {
        final ncstBaseTimes = <String>[];
        final client = MockClient((request) async {
          final baseTime = request.url.queryParameters['base_time'];
          if (request.url.path.endsWith('/getUltraSrtNcst')) {
            ncstBaseTimes.add(baseTime!);
            if (baseTime == '1400') {
              return http.Response(_kmaErrorJson('03', 'NO_DATA'), 200);
            }
            return http.Response(
              _kmaSuccessJson([_ncstItem('T1H', '18.5'), _ncstItem('PTY', '0')]),
              200,
            );
          }
          return http.Response(_kmaErrorJson('03', 'NO_DATA'), 200);
        });

        final service = RealWeatherService(
          locationService: _FakeLocationService(),
          httpClient: client,
          kmaApiKey: 'dummy_kma_key',
          nowProvider: () => DateTime(2026, 8, 13, 14, 12),
        );

        final weather = await service.getWeatherForCoordinates(
          latitude: 37.5665,
          longitude: 126.9780,
          address: '서울특별시 중구',
        );

        expect(ncstBaseTimes, ['1400', '1300']);
        expect(weather?.temperature, 18.5);
      },
    );

    test(
      'survives getVilageFcst HTTP 500 failure (non-SPOF) using Ncst + UltraSrtFcst',
      () async {
        final client = MockClient((request) async {
          if (request.url.path.endsWith('/getVilageFcst')) {
            return http.Response('Internal Error', 500);
          }
          if (request.url.path.endsWith('/getUltraSrtFcst')) {
            return http.Response(
              _kmaSuccessJson([
                _fcstItem('20260813', '1500', 'T1H', '21'),
                _fcstItem('20260813', '1500', 'SKY', '3'),
                _fcstItem('20260813', '1500', 'PTY', '0'),
                _fcstItem('20260813', '1600', 'T1H', '20'),
                _fcstItem('20260813', '1600', 'SKY', '3'),
                _fcstItem('20260813', '1600', 'PTY', '0'),
              ]),
              200,
            );
          }
          if (request.url.path.endsWith('/getUltraSrtNcst')) {
            return http.Response(
              _kmaSuccessJson([
                _ncstItem('T1H', '22.0'),
                _ncstItem('REH', '50'),
                _ncstItem('WSD', '2.0'),
                _ncstItem('PTY', '0'),
                _ncstItem('RN1', '0'),
              ]),
              200,
            );
          }
          return http.Response('Not found', 404);
        });

        final service = RealWeatherService(
          locationService: _FakeLocationService(),
          httpClient: client,
          kmaApiKey: 'dummy_kma_key',
          nowProvider: () => DateTime(2026, 8, 13, 14, 50),
        );

        final weather = await service.getWeatherForCoordinates(
          latitude: 37.5665,
          longitude: 126.9780,
          address: '서울특별시 중구',
        );

        expect(weather, isNotNull);
        expect(weather!.temperature, 22.0);
        expect(weather.condition, 'partly_cloudy');
        expect(weather.hourlyForecast.length, 2);
        expect(weather.isStale, isFalse);
      },
    );

    test(
      'falls back to stale cache up to 3h on outage and respects 429 cooldown',
      () async {
        var now = DateTime(2026, 8, 13, 14, 50);
        var return429 = false;
        var networkCalls = 0;

        final client = MockClient((request) async {
          networkCalls++;
          if (return429) {
            return http.Response('Rate Limit', 429);
          }
          if (request.url.path.endsWith('/getVilageFcst')) {
            return http.Response(
              _kmaSuccessJson([
                _fcstItem('20260813', '1500', 'TMP', '23'),
                _fcstItem('20260813', '1500', 'SKY', '1'),
                _fcstItem('20260813', '1500', 'PTY', '0'),
              ]),
              200,
            );
          }
          if (request.url.path.endsWith('/getUltraSrtFcst')) {
            return http.Response(
              _kmaSuccessJson([
                _fcstItem('20260813', '1500', 'T1H', '23'),
                _fcstItem('20260813', '1500', 'SKY', '1'),
                _fcstItem('20260813', '1500', 'PTY', '0'),
              ]),
              200,
            );
          }
          return http.Response(
            _kmaSuccessJson([
              _ncstItem('T1H', '23.0'),
              _ncstItem('PTY', '0'),
            ]),
            200,
          );
        });

        final service = RealWeatherService(
          locationService: _FakeLocationService(),
          httpClient: client,
          kmaApiKey: 'dummy_kma_key',
          nowProvider: () => now,
        );

        // Initial live fetch (3 requests)
        final first = await service.getWeatherForCoordinates(
          latitude: 37.5665,
          longitude: 126.9780,
          address: '서울특별시 중구',
        );
        expect(first?.temperature, 23.0);
        expect(first?.isStale, isFalse);
        expect(networkCalls, 3);

        // Advance past fresh TTLs (> 60m) and trigger HTTP 429 on all endpoints
        now = now.add(const Duration(minutes: 65));
        return429 = true;
        final during429 = await service.getWeatherForCoordinates(
          latitude: 37.5665,
          longitude: 126.9780,
          address: '서울특별시 중구',
        );
        expect(networkCalls, 6);
        // Should return endpoint/weather stale cache with isStale=true
        expect(during429, isNotNull);
        expect(during429!.isStale, isTrue);

        // Call again 5 minutes later (within 20m cooldown): 0 new HTTP requests!
        now = now.add(const Duration(minutes: 5));
        final duringCooldown = await service.getWeatherForCoordinates(
          latitude: 37.5665,
          longitude: 126.9780,
          address: '서울특별시 중구',
        );
        expect(networkCalls, 6);
        expect(duringCooldown?.isStale, isTrue);

        // Advance past 6h stale TTL -> cache expired -> returns null
        now = now.add(const Duration(hours: 7));
        final expired = await service.getWeatherForCoordinates(
          latitude: 37.5665,
          longitude: 126.9780,
          address: '서울특별시 중구',
        );
        expect(expired, isNull);
      },
    );

    test(
      'non-blocking AirKorea error returns weather with AirQuality.unavailable',
      () async {
        final client = MockClient((request) async {
          if (request.url.path.endsWith('/getUltraSrtNcst')) {
            return http.Response(
              _kmaSuccessJson([_ncstItem('T1H', '19.5')]),
              200,
            );
          }
          return http.Response('err', 500);
        });

        final service = RealWeatherService(
          locationService: _FakeLocationService(),
          airQualityPort: _FakeAirQualityPort(
            () => Future.error(StateError('airkorea failed')),
          ),
          httpClient: client,
          kmaApiKey: 'dummy_kma_key',
          nowProvider: () => DateTime(2026, 8, 13, 14, 50),
        );

        final weather = await service.getWeatherForCoordinates(
          latitude: 37.5665,
          longitude: 126.9780,
          address: '서울특별시 중구',
        );

        expect(weather, isNotNull);
        expect(weather!.temperature, 19.5);
        expect(weather.airQuality?.overallGrade, AirQualityGrade.unavailable);
        expect(weather.airQuality?.isAvailable, isFalse);
      },
    );

    test(
      'preserves today temperature bounds at 23:30 and clears stale forecast precip when Ncst PTY is 0',
      () {
        // At 23:30 on 2026-08-13, getVilageFcst first slot is 2026-08-14 00:00
        final parsed = KoreaWeatherService.parseWeatherData([
          _fcstItem('20260814', '0000', 'TMP', '24'),
          _fcstItem('20260814', '0000', 'SKY', '3'),
          _fcstItem('20260814', '0000', 'PTY', '1'),
          _fcstItem('20260814', '0000', 'PCP', '3.5mm'),
          _fcstItem('20260814', '0000', 'SNO', '1.2cm'),
        ], now: DateTime(2026, 8, 13, 23, 30));

        // Even with 0 slots on 20260813, maxTemperature/minTemperature fall back to selected TMP (24.0)
        expect(parsed.maxTemperature, 24.0);
        expect(parsed.minTemperature, 24.0);

        // When realtime observation reports PTY=0 (no precip) and T1H=26.0,
        // maxTemperature expands to 26.0 and forecast precipitation/snowDepthCm are cleared.
        final afterObs = parsed.mergeObservation(
          const KoreaObservationData(
            temperature: 26.0,
            precipitationTypeCode: 0,
            precipitationType: 'none',
          ),
          now: DateTime(2026, 8, 13, 23, 30),
        );
        expect(afterObs.maxTemperature, 26.0);
        expect(afterObs.minTemperature, 24.0);
        expect(afterObs.precipitation, 0.0);
        expect(afterObs.snowDepthCm, isNull);
      },
    );
  });

  test('convertToGrid matches KMA reference grid points incl. islands', () {
    const cases = [
      (37.5665, 126.9780, 60, 127), // 서울
      (35.1796, 129.0756, 98, 76), // 부산
      (33.4996, 126.5312, 53, 38), // 제주
      (37.4845, 130.9057, 127, 127), // 울릉
      (37.2414, 131.8650, 144, 123), // 독도
    ];
    for (final (lat, lon, nx, ny) in cases) {
      final grid = KoreaWeatherService.convertToGrid(lat, lon);
      expect((grid['nx'], grid['ny']), (nx, ny), reason: '$lat,$lon');
    }
  });
}
