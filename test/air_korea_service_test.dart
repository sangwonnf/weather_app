import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:weather_app/features/weather/data/services/air_korea_service.dart';
import 'package:weather_app/features/weather/data/services/geo_datum_converter.dart';
import 'package:weather_app/features/weather/data/services/sido_name_mapper.dart';
import 'package:weather_app/features/weather/domain/entities/air_quality.dart';

const _utf8JsonHeaders = {'content-type': 'application/json; charset=utf-8'};

http.Response _airKoreaSuccessResponse(List<Map<String, dynamic>> items) {
  return http.Response(
    json.encode({
      'response': {
        'header': {'resultCode': '00', 'resultMsg': 'NORMAL_CODE'},
        'body': {
          'items': items,
          'totalCount': items.length,
          'pageNo': 1,
          'numOfRows': items.length,
        },
      },
    }),
    200,
    headers: _utf8JsonHeaders,
  );
}

http.Response _airKoreaErrorResponse(String code, String msg) {
  return http.Response(
    json.encode({
      'response': {
        'header': {'resultCode': code, 'resultMsg': msg},
      },
    }),
    200,
    headers: _utf8JsonHeaders,
  );
}

void main() {
  group('GeoDatumConverter (WGS84 -> Bessel EPSG:2097)', () {
    test('converts Seoul City Hall within 100m of EPSG:2097 reference', () {
      // Seoul City Hall WGS84: 37.566535, 126.977969
      // EPSG:2097 Central Origin Bessel reference: ~(198242, 451580)
      final tm = GeoDatumConverter.wgs84ToTm2097(37.566535, 126.977969);
      final dx = tm.tmX - 198242.0;
      final dy = tm.tmY - 451580.0;
      final errorMeters = math.sqrt(dx * dx + dy * dy);
      expect(errorMeters, lessThan(100.0));
    });

    test('converts Busan City Hall within 100m of EPSG:2097 reference', () {
      // Busan City Hall WGS84: 35.179554, 129.075641
      // EPSG:2097 Central Origin Bessel reference: ~(389267, 188689)
      final tm = GeoDatumConverter.wgs84ToTm2097(35.179554, 129.075641);
      final dx = tm.tmX - 389267.0;
      final dy = tm.tmY - 188689.0;
      final errorMeters = math.sqrt(dx * dx + dy * dy);
      expect(errorMeters, lessThan(100.0));
    });
  });

  group('SidoNameMapper', () {
    test(
      'maps all 17 VWorld level1 administrative divisions and legacy names',
      () {
        const expected = {
          '서울특별시': '서울',
          '부산광역시': '부산',
          '대구광역시': '대구',
          '인천광역시': '인천',
          '광주광역시': '광주',
          '대전광역시': '대전',
          '울산광역시': '울산',
          '세종특별자치시': '세종',
          '경기도': '경기',
          '강원특별자치도': '강원',
          '강원도': '강원',
          '충청북도': '충북',
          '충청남도': '충남',
          '전북특별자치도': '전북',
          '전라북도': '전북',
          '전라남도': '전남',
          '경상북도': '경북',
          '경상남도': '경남',
          '제주특별자치도': '제주',
          '전남광주통합특별시': '전남광주',
        };

        for (final entry in expected.entries) {
          expect(
            SidoNameMapper.mapLevel1(entry.key),
            entry.value,
            reason: 'Failed for ${entry.key}',
          );
          expect(
            SidoNameMapper.fromAddress('${entry.key} 시청구 테스트동'),
            entry.value,
          );
        }

        expect(SidoNameMapper.mapLevel1('Unknown Province'), isNull);
        expect(SidoNameMapper.fromAddress(''), isNull);
        expect(SidoNameMapper.fromAddress(null), isNull);
      },
    );
  });

  group('AirQuality MoE 1h grading logic', () {
    test(
      'enforces PM10 & PM2.5 grade boundaries and worst-of-valid overallGrade',
      () {
        expect(
          AirQuality.fromMeasurements(pm10: 30, pm25: 15).overallGrade,
          AirQualityGrade.good,
        );
        expect(
          AirQuality.fromMeasurements(pm10: 31, pm25: 10).pm10Grade,
          AirQualityGrade.moderate,
        );
        expect(
          AirQuality.fromMeasurements(pm10: 80, pm25: 35).overallGrade,
          AirQualityGrade.moderate,
        );
        expect(
          AirQuality.fromMeasurements(pm10: 81, pm25: 10).overallGrade,
          AirQualityGrade.bad,
        );
        expect(
          AirQuality.fromMeasurements(pm10: 20, pm25: 36).overallGrade,
          AirQualityGrade.bad,
        );
        expect(
          AirQuality.fromMeasurements(pm10: 150, pm25: 75).overallGrade,
          AirQualityGrade.bad,
        );
        expect(
          AirQuality.fromMeasurements(pm10: 151, pm25: 10).overallGrade,
          AirQualityGrade.veryBad,
        );
        expect(
          AirQuality.fromMeasurements(pm10: 10, pm25: 76).overallGrade,
          AirQualityGrade.veryBad,
        );

        // Single valid item still produces a valid overallGrade
        final onlyPm10 = AirQuality.fromMeasurements(pm10: 25, pm25: null);
        expect(onlyPm10.pm10Grade, AirQualityGrade.good);
        expect(onlyPm10.pm25Grade, AirQualityGrade.unavailable);
        expect(onlyPm10.overallGrade, AirQualityGrade.good);
        expect(onlyPm10.isAvailable, isTrue);

        // Uses grade1h when provided and falls back to numeric threshold when missing
        final withGrade1h = AirQuality.fromMeasurements(
          pm10: 20,
          pm25: 20,
          pm10Grade1hCode: '3',
          pm25Grade1hCode: null,
        );
        expect(withGrade1h.pm10Grade, AirQualityGrade.bad);
        expect(withGrade1h.pm25Grade, AirQualityGrade.moderate);
        expect(withGrade1h.overallGrade, AirQualityGrade.bad);
      },
    );
  });

  group('AirKoreaService caching, rescue, VWorld bypass, backoff', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test(
      'returns unavailable immediately when AIRKOREA_API_KEY is empty',
      () async {
        var httpCalls = 0;
        final client = MockClient((_) async {
          httpCalls++;
          return http.Response('{}', 200, headers: _utf8JsonHeaders);
        });
        final service = AirKoreaService(client: client, apiKey: '');

        final result = await service.getAirQuality(
          latitude: 37.5665,
          longitude: 126.9780,
          address: '서울특별시 중구',
        );
        expect(result.overallGrade, AirQualityGrade.unavailable);
        expect(result.isAvailable, isFalse);
        expect(httpCalls, 0);
      },
    );

    test(
      'queries sido batch (numOfRows=200, ver=1.3), rescues missing PM2.5 from 2nd station, and persists 7d/60m cache',
      () async {
        var stationCalls = 0;
        var sidoCalls = 0;
        final now = DateTime(2026, 8, 13, 14, 25);

        final client = MockClient((request) async {
          if (request.url.path.endsWith('/getNearbyMsrstnList')) {
            stationCalls++;
            expect(request.url.queryParameters['ver'], '1.1');
            expect(request.url.queryParameters['tmX'], isNotEmpty);
            expect(request.url.queryParameters['tmY'], isNotEmpty);
            return _airKoreaSuccessResponse([
              {'stationName': '중구', 'tm': '0.4'},
              {'stationName': '종로구', 'tm': '1.2'},
              {'stationName': '용산구', 'tm': '2.1'},
            ]);
          }
          if (request.url.path.endsWith('/getCtprvnRltmMesureDnsty')) {
            sidoCalls++;
            expect(request.url.queryParameters['sidoName'], '서울');
            expect(request.url.queryParameters['numOfRows'], '200');
            expect(request.url.queryParameters['ver'], '1.3');
            return _airKoreaSuccessResponse([
              {
                'stationName': '중구',
                'pm10Value': '24',
                'pm25Value': '-',
                'pm10Grade1h': '1',
                'pm25Flag': '점검및교정',
                'dataTime': '2026-08-13 14:00',
              },
              {
                'stationName': '종로구',
                'pm10Value': '38',
                'pm25Value': '18',
                'pm10Grade1h': '2',
                'pm25Grade1h': '2',
                'dataTime': '2026-08-13 14:00',
              },
            ]);
          }
          return http.Response('unexpected ${request.url.path}', 404);
        });

        final prefs = await SharedPreferences.getInstance();
        final service = AirKoreaService(
          client: client,
          apiKey: 'dummy_airkorea_key',
          prefs: prefs,
          nowProvider: () => now,
        );

        final first = await service.getAirQuality(
          latitude: 37.5665,
          longitude: 126.9780,
          address: '서울특별시 중구',
        );

        expect(stationCalls, 1);
        expect(sidoCalls, 1);
        expect(first.stationName, '중구');
        expect(first.pm10, 24);
        // PM2.5 rescued from 2nd nearest station (종로구)
        expect(first.pm25, 18);
        expect(first.pm10Grade, AirQualityGrade.good);
        expect(first.pm25Grade, AirQualityGrade.moderate);
        expect(first.overallGrade, AirQualityGrade.moderate);
        expect(first.isStale, isFalse);

        // Fresh SharedPreferences cache hit on a brand-new AirKoreaService instance
        // with slightly shifted coordinates inside same 0.02° grid cell
        final service2 = AirKoreaService(
          client: client,
          apiKey: 'dummy_airkorea_key',
          prefs: prefs,
          nowProvider: () => now.add(const Duration(minutes: 30)),
        );
        final cached = await service2.getAirQuality(
          latitude: 37.5620,
          longitude: 126.9820,
          address: '서울특별시 중구',
        );
        expect(stationCalls, 1);
        expect(sidoCalls, 1);
        expect(cached.pm10, 24);
        expect(cached.pm25, 18);
      },
    );

    test(
      'rescues a missing pollutant from a nearby station across the sido border',
      () async {
        final client = MockClient((request) async {
          final path = request.url.path;
          if (path.endsWith('/getNearbyMsrstnList')) {
            return _airKoreaSuccessResponse([
              {'stationName': '남해읍', 'tm': '0.4'},
              {'stationName': '월내동', 'tm': '15.2'},
            ]);
          }
          if (path.endsWith('/getCtprvnRltmMesureDnsty')) {
            // 경남 batch only knows 남해읍, whose PM10 is under inspection.
            return _airKoreaSuccessResponse([
              {
                'stationName': '남해읍',
                'pm10Value': '-',
                'pm10Flag': '점검및교정',
                'pm25Value': '27',
                'dataTime': '2026-12-01 07:00',
              },
            ]);
          }
          final station = request.url.queryParameters['stationName'];
          return _airKoreaSuccessResponse([
            station == '남해읍'
                ? {
                    'pm10Value': '-',
                    'pm10Flag': '점검및교정',
                    'pm25Value': '27',
                    'dataTime': '2026-12-01 07:00',
                  }
                : {'pm10Value': '41', 'pm25Value': '20', 'dataTime': '2026-12-01 07:00'},
          ]);
        });
        final service = AirKoreaService(
          client: client,
          apiKey: 'dummy_airkorea_key',
          prefs: await SharedPreferences.getInstance(),
          nowProvider: () => DateTime(2026, 12, 1, 7, 20),
        );

        final result = await service.getAirQuality(
          latitude: 34.8376,
          longitude: 127.8924,
          address: '경상남도 남해군 남해읍',
        );

        expect(result.pm25, 27);
        expect(result.pm10, 41);
        expect(result.stationName, '남해읍');
        expect(result.stationDistanceKm, 0.4);
      },
    );

    test('skips a station whose last reading is hours old (stopped reporting)', () async {
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/getNearbyMsrstnList')) {
          return _airKoreaSuccessResponse([
            {'stationName': '천천동', 'tm': '1.1'},
            {'stationName': '신풍동', 'tm': '3.3'},
          ]);
        }
        return _airKoreaSuccessResponse([
          {
            'stationName': '천천동',
            'pm10Value': '30',
            'pm25Value': '9',
            'dataTime': '2026-11-30 12:00',
          },
          {
            'stationName': '신풍동',
            'pm10Value': '44',
            'pm25Value': '21',
            'dataTime': '2026-12-01 08:00',
          },
        ]);
      });
      final service = AirKoreaService(
        client: client,
        apiKey: 'dummy_airkorea_key',
        prefs: await SharedPreferences.getInstance(),
        nowProvider: () => DateTime(2026, 12, 1, 8, 15),
      );

      final result = await service.getAirQuality(
        latitude: 37.29,
        longitude: 127.0,
        address: '경기도 수원시 장안구 율천동',
      );

      expect(result.stationName, '신풍동');
      expect(result.pm10, 44);
      expect(result.measuredAt, DateTime(2026, 12, 1, 8));
    });

    test(
      'bypasses sido query to getMsrstnAcctoRltmMesureDnsty when VWorld level1 is missing',
      () async {
        final paths = <String>[];
        final client = MockClient((request) async {
          paths.add(request.url.path);
          if (request.url.path.endsWith('/getNearbyMsrstnList')) {
            return _airKoreaSuccessResponse([
              {'stationName': '강남구', 'tm': '0.5'},
              {'stationName': '서초구', 'tm': '1.8'},
            ]);
          }
          if (request.url.path.endsWith('/getMsrstnAcctoRltmMesureDnsty')) {
            expect(request.url.queryParameters['dataTerm'], 'DAILY');
            expect(request.url.queryParameters['ver'], '1.3');
            final station = request.url.queryParameters['stationName'];
            if (station == '강남구') {
              return _airKoreaSuccessResponse([
                {
                  'stationName': '강남구',
                  'pm10Value': '85',
                  'pm25Value': '40',
                  'pm10Flag': '',
                  'pm25Flag': '',
                  'dataTime': '2026-08-13 14:00',
                },
              ]);
            }
          }
          return http.Response('unexpected', 404);
        });

        final service = AirKoreaService(
          client: client,
          apiKey: 'dummy_airkorea_key',
          nowProvider: () => DateTime(2026, 8, 13, 14, 25),
        );

        final aq = await service.getAirQuality(
          latitude: 37.4979,
          longitude: 127.0276,
          address: null,
        );

        expect(
          paths.any((p) => p.endsWith('/getCtprvnRltmMesureDnsty')),
          isFalse,
        );
        expect(
          paths.any((p) => p.endsWith('/getMsrstnAcctoRltmMesureDnsty')),
          isTrue,
        );
        expect(aq.stationName, '강남구');
        expect(aq.pm10, 85);
        expect(aq.pm25, 40);
        expect(aq.overallGrade, AirQualityGrade.bad);
      },
    );

    test(
      'deduplicates concurrent in-flight requests (single-flight)',
      () async {
        var stationCalls = 0;
        var sidoCalls = 0;

        final client = MockClient((request) async {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          if (request.url.path.endsWith('/getNearbyMsrstnList')) {
            stationCalls++;
            return _airKoreaSuccessResponse([
              {'stationName': '중구', 'tm': '0.3'},
            ]);
          }
          sidoCalls++;
          return _airKoreaSuccessResponse([
            {
              'stationName': '중구',
              'pm10Value': '20',
              'pm25Value': '10',
              'dataTime': '2026-08-13 14:00',
            },
          ]);
        });

        final service = AirKoreaService(
          client: client,
          apiKey: 'dummy_airkorea_key',
          nowProvider: () => DateTime(2026, 8, 13, 14, 25),
        );

        final results = await Future.wait([
          service.getAirQuality(
            latitude: 37.5665,
            longitude: 126.9780,
            address: '서울특별시 중구',
          ),
          service.getAirQuality(
            latitude: 37.5665,
            longitude: 126.9780,
            address: '서울특별시 중구',
          ),
          service.getAirQuality(
            latitude: 37.5665,
            longitude: 126.9780,
            address: '서울특별시 중구',
          ),
        ]);

        expect(stationCalls, 1);
        expect(sidoCalls, 1);
        for (final res in results) {
          expect(res.pm10, 20);
          expect(res.overallGrade, AirQualityGrade.good);
        }
      },
    );

    test(
      'engages 20m cooldown on HTTP 429 / resultCode 22 and serves stale cache up to 3h',
      () async {
        var now = DateTime(2026, 8, 13, 14, 25);
        var mode = 'ok';
        var sidoCalls = 0;

        final client = MockClient((request) async {
          if (request.url.path.endsWith('/getNearbyMsrstnList')) {
            return _airKoreaSuccessResponse([
              {'stationName': '중구', 'tm': '0.3'},
            ]);
          }
          sidoCalls++;
          if (mode == '429') {
            return http.Response('Too Many Requests', 429);
          }
          if (mode == 'code22') {
            return _airKoreaErrorResponse('22', 'LIMITED_SERVICE');
          }
          return _airKoreaSuccessResponse([
            {
              'stationName': '중구',
              'pm10Value': '45',
              'pm25Value': '22',
              'dataTime': '2026-08-13 14:00',
            },
          ]);
        });

        final service = AirKoreaService(
          client: client,
          apiKey: 'dummy_airkorea_key',
          nowProvider: () => now,
        );

        final live = await service.getAirQuality(
          latitude: 37.5665,
          longitude: 126.9780,
          address: '서울특별시 중구',
        );
        expect(live.pm10, 45);
        expect(live.isStale, isFalse);
        expect(sidoCalls, 1);

        // Advance past 60m fresh TTL -> server returns resultCode 22
        now = now.add(const Duration(minutes: 70));
        mode = 'code22';
        final onCode22 = await service.getAirQuality(
          latitude: 37.5665,
          longitude: 126.9780,
          address: '서울특별시 중구',
        );
        expect(sidoCalls, 2);
        expect(service.isInRateLimitCooldown, isTrue);
        expect(onCode22.pm10, 45);
        expect(onCode22.isStale, isTrue);

        // Within 20m cooldown -> no HTTP attempt, returns stale cache
        now = now.add(const Duration(minutes: 5));
        final duringCooldown = await service.getAirQuality(
          latitude: 37.5665,
          longitude: 126.9780,
          address: '서울특별시 중구',
        );
        expect(sidoCalls, 2);
        expect(duringCooldown.pm10, 45);
        expect(duringCooldown.isStale, isTrue);

        // After 3h stale TTL expires, triggers HTTP 429 once -> returns unavailable
        now = now.add(const Duration(hours: 3));
        mode = '429';
        final afterStale = await service.getAirQuality(
          latitude: 37.5665,
          longitude: 126.9780,
          address: '서울특별시 중구',
        );
        expect(sidoCalls, 3);
        expect(afterStale.overallGrade, AirQualityGrade.unavailable);
        expect(afterStale.isAvailable, isFalse);
      },
    );

    test(
      'skips inspection rows in single-station lookup and attributes primaryStationName to first contributing station',
      () async {
        final now = DateTime(2026, 8, 13, 14, 25);
        final client = MockClient((request) async {
          if (request.url.path.endsWith('/getNearbyMsrstnList')) {
            return _airKoreaSuccessResponse([
              {'stationName': '중구', 'tm': '0.3'},
              {'stationName': '종로구', 'tm': '1.1'},
            ]);
          }
          if (request.url.path.endsWith('/getMsrstnAcctoRltmMesureDnsty')) {
            final station = request.url.queryParameters['stationName'];
            if (station == '중구') {
              // All rows under inspection -> should not cache empty reading or attribute stationName
              return _airKoreaSuccessResponse([
                {
                  'stationName': '중구',
                  'pm10Value': '-',
                  'pm25Value': '-',
                  'pm10Flag': '점검및교정',
                  'pm25Flag': '점검및교정',
                  'dataTime': '2026-08-13 14:00',
                },
              ]);
            }
            if (station == '종로구') {
              // First row under inspection, second row valid -> rescued from row 2
              return _airKoreaSuccessResponse([
                {
                  'stationName': '종로구',
                  'pm10Value': '-',
                  'pm25Value': '-',
                  'pm10Flag': '점검및교정',
                  'pm25Flag': '점검및교정',
                  'dataTime': '2026-08-13 14:00',
                },
                {
                  'stationName': '종로구',
                  'pm10Value': '32',
                  'pm25Value': '16',
                  'dataTime': '2026-08-13 13:00',
                },
              ]);
            }
          }
          return http.Response('unexpected', 404);
        });

        final service = AirKoreaService(
          client: client,
          apiKey: 'dummy_airkorea_key',
          nowProvider: () => now,
        );

        final aq = await service.getAirQuality(
          latitude: 37.5665,
          longitude: 126.9780,
          address: null,
        );

        expect(aq.isAvailable, isTrue);
        expect(aq.stationName, '종로구');
        expect(aq.pm10, 32);
        expect(aq.pm25, 16);
        expect(aq.measuredAt, DateTime(2026, 8, 13, 13, 0));
      },
    );
  });
}
