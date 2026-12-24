import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:weather_app/features/weather/data/services/kma_uv_index_service.dart';
import 'package:weather_app/features/weather/data/services/kma_warning_service.dart';
import 'package:weather_app/features/weather/data/services/location_service.dart';
import 'package:weather_app/features/weather/data/services/real_weather_service.dart';
import 'package:weather_app/features/weather/domain/derived_weather_metrics.dart';
import 'package:weather_app/features/weather/domain/entities/observation_provenance.dart';
import 'package:weather_app/features/weather/domain/entities/weather_condition_type.dart';
import 'package:weather_app/features/weather/domain/entities/weather_warning.dart';

class _StubLocationService extends LocationService {
  @override
  Future<String?> getAddressFromCoordinates({
    required double latitude,
    required double longitude,
  }) async {
    return '서울특별시 중구 명동';
  }
}

http.Response _jsonResponse(
  Map<String, dynamic> payload, {
  int statusCode = 200,
}) {
  return http.Response.bytes(
    utf8.encode(jsonEncode(payload)),
    statusCode,
    headers: const {'content-type': 'application/json; charset=utf-8'},
  );
}

void main() {
  group('KmaWarningService (GAP-04)', () {
    test('treats resultCode=03 (NO_DATA) as empty list and caches for 15m', () async {
      var httpCalls = 0;
      var now = DateTime(2026, 11, 17, 12, 0);
      final client = MockClient((request) async {
        httpCalls++;
        expect(request.url.path, contains('WthrWrnInfoService/getPwnStatus'));
        return _jsonResponse({
          'response': {
            'header': {'resultCode': '03', 'resultMsg': 'NO_DATA'},
            'body': {'items': ''},
          },
        });
      });

      final service = KmaWarningService(
        client: client,
        apiKey: 'dummy_kma_key',
        nowProvider: () => now,
      );

      final first = await service.getActiveWarnings(address: '서울특별시 종로구');
      expect(first, isEmpty);
      expect(httpCalls, 1);

      now = now.add(const Duration(minutes: 10));
      final second = await service.getActiveWarnings(address: '부산광역시 해운대구');
      expect(second, isEmpty);
      expect(httpCalls, 1);

      now = now.add(const Duration(minutes: 6));
      final third = await service.getActiveWarnings(address: '서울특별시 종로구');
      expect(third, isEmpty);
      expect(httpCalls, 2);
    });

    test(
      'parses t6 status lines, matches city/sigungu accurately, and shares cache',
      () async {
        var httpCalls = 0;
        final now = DateTime(2026, 11, 17, 12, 0);
        final client = MockClient((request) async {
          httpCalls++;
          return _jsonResponse({
            'response': {
              'header': {'resultCode': '00', 'resultMsg': 'NORMAL_SERVICE'},
              'body': {
                'items': {
                  'item': [
                    {
                      'tmFc': '202611171130',
                      't6':
                          'o 호우경보 : 경기도(수원시, 용인시), 서울\n'
                          'o 대설주의보 : 강원도(강릉시평지)\n'
                          'o 강풍주의보 : 부산, 제주도',
                    },
                  ],
                },
              },
            },
          });
        });

        final service = KmaWarningService(
          client: client,
          apiKey: 'dummy_kma_key',
          nowProvider: () => now,
        );

        final seoulWarnings = await service.getActiveWarnings(
          address: '서울특별시 종로구 세종로',
        );
        expect(seoulWarnings, hasLength(1));
        expect(seoulWarnings.first.title, '호우경보');
        expect(seoulWarnings.first.kind, WeatherWarningKind.heavyRain);
        expect(seoulWarnings.first.severity, WeatherWarningSeverity.warning);

        final suwonWarnings = await service.getActiveWarnings(
          address: '경기도 수원시 영통구',
        );
        expect(suwonWarnings.map((w) => w.kind), [WeatherWarningKind.heavyRain]);

        // Non-listed Gyeonggi city must not inherit Suwon's localized warning
        final hwaseongWarnings = await service.getActiveWarnings(
          address: '경기도 화성시 동탄',
        );
        expect(hwaseongWarnings, isEmpty);

        final busanWarnings = await service.getActiveWarnings(
          address: '부산광역시 해운대구',
        );
        expect(busanWarnings.map((w) => w.kind), [WeatherWarningKind.strongWind]);
        expect(busanWarnings.first.severity, WeatherWarningSeverity.advisory);

        expect(httpCalls, 1);
      },
    );

    test('미등록 서비스키(403, returnReasonCode 30)는 오류 없이 빈 특보로 숨긴다', () async {
      final client = MockClient(
        (_) async => _jsonResponse({
          'OpenAPI_ServiceResponse': {
            'cmmMsgHeader': {
              'errMsg': 'SERVICE_KEY_IS_NOT_REGISTERED_ERROR',
              'returnReasonCode': '30',
            },
          },
        }, statusCode: 403),
      );
      final service = KmaWarningService(client: client, apiKey: 'dummy_kma_key');

      // Empty list = the hero shows no warning pill (never a '특보 없음' text).
      expect(await service.getActiveWarnings(address: '서울특별시 중구'), isEmpty);
    });

    test('enters 20m cooldown on 429 and returns empty non-blockingly', () async {
      var httpCalls = 0;
      var now = DateTime(2026, 11, 17, 12, 0);
      final client = MockClient((_) async {
        httpCalls++;
        return http.Response('Too Many Requests', 429);
      });

      final service = KmaWarningService(
        client: client,
        apiKey: 'dummy_kma_key',
        nowProvider: () => now,
      );

      expect(await service.getActiveWarnings(address: '서울특별시 중구'), isEmpty);
      expect(service.isInRateLimitCooldown, isTrue);
      expect(httpCalls, 1);

      now = now.add(const Duration(minutes: 5));
      expect(await service.getActiveWarnings(address: '서울특별시 중구'), isEmpty);
      expect(httpCalls, 1);
    });

    test(
      'matches Seoul 4 zones accurately, excludes marine zones, preserves 1-char districts without false positives, and handles XML code 22',
      () async {
        final now = DateTime(2026, 11, 17, 12, 0);
        var returnXmlRateLimit = false;
        final client = MockClient((_) async {
          if (returnXmlRateLimit) {
            return http.Response(
              '<OpenAPI_ServiceResponse><cmmMsgHeader><returnReasonCode>22</returnReasonCode></cmmMsgHeader></OpenAPI_ServiceResponse>',
              200,
            );
          }
          return _jsonResponse({
            'response': {
              'header': {'resultCode': '00', 'resultMsg': 'NORMAL_SERVICE'},
              'body': {
                'items': {
                  'item': [
                    {
                      'tmFc': '202611171130',
                      't6':
                          'o 한파주의보 : 서울(동남권)\n'
                          'o 풍랑주의보 : 인천경기남부앞바다, 서해중부먼바다, 제주도해상\n'
                          'o 건조주의보 : 대구(동구, 중구)',
                    },
                  ],
                },
              },
            },
          });
        });

        final service = KmaWarningService(
          client: client,
          apiKey: 'dummy_kma_key',
          nowProvider: () => now,
        );

        // Gangnam is in 동남권 -> matches 한파주의보
        final gangnam = await service.getActiveWarnings(
          address: '서울특별시 강남구 역삼동',
        );
        expect(gangnam.map((w) => w.kind), [WeatherWarningKind.coldWave]);

        // Jongno is in 서북권 -> must not match 서울(동남권)
        final jongno = await service.getActiveWarnings(
          address: '서울특별시 종로구 세종로',
        );
        expect(jongno, isEmpty);

        // Marine warnings must not match Incheon or Jeju land addresses
        final incheon = await service.getActiveWarnings(
          address: '인천광역시 연수구 송도동',
        );
        expect(incheon, isEmpty);

        // 1-char district '동구' in Daegu matches 대구(동구, 중구), while '달서구' does not
        final daeguDongGu = await service.getActiveWarnings(
          address: '대구광역시 동구 신천동',
        );
        expect(daeguDongGu.map((w) => w.kind), [WeatherWarningKind.dry]);

        final daeguDalseo = await service.getActiveWarnings(
          address: '대구광역시 달서구 월성동',
        );
        expect(daeguDalseo, isEmpty);

        // XML rate-limit response engages cooldown
        final xmlService = KmaWarningService(
          client: client,
          apiKey: 'dummy_kma_key',
          nowProvider: () => now,
        );
        returnXmlRateLimit = true;
        expect(
          await xmlService.getActiveWarnings(address: '서울특별시 강남구'),
          isEmpty,
        );
        expect(xmlService.isInRateLimitCooldown, isTrue);
      },
    );

    Future<List<String>> titlesFor(String t6, String address) async {
      final client = MockClient(
        (_) async => _jsonResponse({
          'response': {
            'header': {'resultCode': '00'},
            'body': {
              'items': {
                'item': [
                  {'tmFc': '202612011100', 't6': t6},
                ],
              },
            },
          },
        }),
      );
      final service = KmaWarningService(client: client, apiKey: 'k');
      return [for (final w in await service.getActiveWarnings(address: address)) w.title];
    }

    test('전남광주 addresses match legacy 광주 / 전남 warning areas', () async {
      const legacy =
          'o 폭염경보 : 광주\n'
          'o 강풍주의보 : 전라남도(목포, 신안)\n'
          'o 건조주의보 : 전남(순천)';
      expect(await titlesFor(legacy, '전남광주통합특별시 광산구 송정2동'), ['폭염경보']);
      expect(await titlesFor(legacy, '전남광주통합특별시 목포시 용당1동'), ['강풍주의보']);
      expect(await titlesFor(legacy, '전남광주통합특별시 순천시 조례동'), ['건조주의보']);
      expect(await titlesFor(legacy, '전남광주통합특별시 화순군 화순읍'), isEmpty);
      // New merged name in the warning text covers both former areas.
      const merged = 'o 한파주의보 : 전남광주통합특별시(광산구, 나주시)';
      expect(await titlesFor(merged, '전남광주통합특별시 광산구 송정2동'), ['한파주의보']);
      expect(await titlesFor(merged, '전남광주통합특별시 나주시 빛가람동'), ['한파주의보']);
      expect(await titlesFor(merged, '전남광주통합특별시 목포시 용당1동'), isEmpty);
    });

    // Area strings copied from real getWthrWrnMsg t6 snapshots (2026-12-17~23).
    test('real KMA area names match real addresses', () async {
      const jg = 'o 강풍주의보 : 전남광주통합시(흑산도.홍도)';
      expect(await titlesFor(jg, '전남광주통합특별시 신안군 흑산면'), ['강풍주의보']);
      expect(await titlesFor(jg, '전남광주통합특별시 북구 용봉동'), isEmpty);
      expect(await titlesFor(jg, '전남광주통합특별시 목포시 용당1동'), isEmpty);
      const jgAll = 'o 한파주의보 : 전남광주통합시';
      expect(await titlesFor(jgAll, '전남광주통합특별시 북구 용봉동'), ['한파주의보']);
      expect(await titlesFor(jgAll, '전남광주통합특별시 여수시 돌산읍'), ['한파주의보']);
      expect(await titlesFor(jgAll, '경기도 광주시 오포읍'), isEmpty);
      const jgSub = 'o 폭염주의보 : 전남광주통합시(광주, 나주)';
      // (광주) = former 광주광역시 → every 자치구.
      expect(await titlesFor(jgSub, '전남광주통합특별시 서구 치평동'), ['폭염주의보']);
      expect(await titlesFor(jgSub, '전남광주통합특별시 광산구 송정2동'), ['폭염주의보']);
      expect(await titlesFor(jgSub, '전남광주통합특별시 목포시 용당1동'), isEmpty);
      expect(await titlesFor(jgSub, '전남광주통합특별시 나주시 빛가람동'), ['폭염주의보']);
      expect(await titlesFor(jgSub, '경기도 광주시 오포읍'), isEmpty);

      const jeju = 'o 강풍주의보 : 제주도(제주시동부)';
      expect(await titlesFor(jeju, '제주특별자치도 제주시 조천읍'), ['강풍주의보']);
      expect(await titlesFor(jeju, '제주특별자치도 서귀포시 중문동'), isEmpty);

      const west = 'o 강풍주의보 : 서해5도(백령도.대청도)';
      expect(await titlesFor(west, '인천광역시 옹진군 백령면'), ['강풍주의보']);
      expect(await titlesFor(west, '인천광역시 연수구 송도동'), isEmpty);
      expect(await titlesFor(west, '인천광역시 옹진군 연평면'), isEmpty);
      const westBare = 'o 강풍주의보 : 서해5도';
      expect(await titlesFor(westBare, '인천광역시 옹진군 연평면'), ['강풍주의보']);
      expect(await titlesFor(westBare, '인천광역시 옹진군 대청면'), ['강풍주의보']);
      expect(await titlesFor(westBare, '인천광역시 연수구 송도동'), isEmpty);
      expect(await titlesFor(westBare, '인천광역시 옹진군 영흥면'), isEmpty);
      const westMixed = 'o 강풍주의보 : 인천(강화), 서해5도';
      expect(await titlesFor(westMixed, '인천광역시 연수구 송도동'), isEmpty);
      expect(await titlesFor(westMixed, '인천광역시 강화군 강화읍'), ['강풍주의보']);
      expect(await titlesFor(westMixed, '인천광역시 옹진군 백령면'), ['강풍주의보']);

      const ul = 'o 강풍주의보 : 울릉도.독도, 전북자치도(군산어청도)';
      expect(await titlesFor(ul, '경상북도 울릉군 울릉읍'), ['강풍주의보']);
      expect(await titlesFor(ul, '전북특별자치도 군산시 옥도면'), ['강풍주의보']);
      expect(await titlesFor(ul, '전북특별자치도 전주시 완산구'), isEmpty);

      const gw = 'o 강풍주의보 : 강원도(강릉평지, 평창산지)';
      expect(await titlesFor(gw, '강원특별자치도 강릉시 교동'), ['강풍주의보']);
      expect(await titlesFor(gw, '강원특별자치도 평창군 대관령면'), ['강풍주의보']);
      expect(await titlesFor(gw, '강원특별자치도 원주시 단계동'), isEmpty);
    });

    test('bare 시·도 segment does not match a same-named 시·군', () async {
      expect(await titlesFor('o 폭염경보 : 광주', '경기도 광주시 경안동'), isEmpty);
      expect(
        await titlesFor('o 폭염경보 : 경기도(광주)', '경기도 광주시 경안동'),
        ['폭염경보'],
      );
    });
  });

  group('KmaUvIndexService (GAP-03 LivingWthrIdxServiceV5)', () {
    test('queries LivingWthrIdxServiceV5/getUVIdxV5 (never V4) and caches 60m', () async {
      var httpCalls = 0;
      var now = DateTime(2026, 11, 17, 12, 0);
      Uri? capturedUri;

      final client = MockClient((request) async {
        httpCalls++;
        capturedUri = request.url;
        expect(request.url.path, contains('LivingWthrIdxServiceV5/getUVIdxV5'));
        expect(request.url.path, isNot(contains('V4')));
        expect(request.url.path, isNot(contains('getSenTaIdx')));
        return _jsonResponse({
          'response': {
            'header': {'resultCode': '00', 'resultMsg': 'NORMAL_SERVICE'},
            'body': {
              'items': {
                'item': [
                  {
                    'code': 'A07_1',
                    'areaNo': '1100000000',
                    'date': '2026111706',
                    'h0': '2',
                    'h3': '4',
                    'h6': '7',
                    'h9': '3',
                  },
                ],
              },
            },
          },
        });
      });

      final service = KmaUvIndexService(
        client: client,
        apiKey: 'dummy_kma_key',
        nowProvider: () => now,
      );

      // 12:00 is +6h from 06:00 issuance -> selects h6 == 7
      final uv = await service.getUvIndex(
        latitude: 37.5665,
        longitude: 126.9780,
        address: '서울특별시 중구',
      );
      expect(uv, 7);
      expect(capturedUri?.queryParameters['areaNo'], '1100000000');
      expect(capturedUri?.queryParameters['time'], '2026111706');
      expect(httpCalls, 1);

      // 30m later -> cached
      now = now.add(const Duration(minutes: 30));
      final cachedUv = await service.getUvIndex(
        latitude: 37.5665,
        longitude: 126.9780,
        address: '서울특별시 중구',
      );
      expect(cachedUv, 7);
      expect(httpCalls, 1);

      // 65m later -> cache expired
      now = now.add(const Duration(minutes: 35));
      await service.getUvIndex(
        latitude: 37.5665,
        longitude: 126.9780,
        address: '서울특별시 중구',
      );
      expect(httpCalls, 2);
    });

    test('returns null cleanly on NO_DATA (03) or HTTP failure', () async {
      final client = MockClient((_) async {
        return _jsonResponse({
          'response': {
            'header': {'resultCode': '03', 'resultMsg': 'NO_DATA'},
          },
        });
      });

      final service = KmaUvIndexService(
        client: client,
        apiKey: 'dummy_kma_key',
        nowProvider: () => DateTime(2026, 11, 17, 12, 0),
      );

      final uv = await service.getUvIndex(
        latitude: 35.1796,
        longitude: 129.0756,
        address: '부산광역시 해운대구',
      );
      expect(uv, isNull);
    });
  });

  group('RealWeatherService P1 auxiliary integration', () {
    test(
      'uses forecastDerived uvIndex on V5 success and attaches active warnings',
      () async {
        final fixedNow = DateTime(2026, 7, 15, 13, 0);
        final client = MockClient((request) async {
          final path = request.url.path;
          if (path.endsWith('/getVilageFcst')) {
            return _jsonResponse({
              'response': {
                'header': {'resultCode': '00', 'resultMsg': 'NORMAL_SERVICE'},
                'body': {
                  'totalCount': 3,
                  'items': {
                    'item': [
                      _kmaItem('20260715', '1300', 'TMP', '28'),
                      _kmaItem('20260715', '1300', 'SKY', '1'),
                      _kmaItem('20260715', '1300', 'PTY', '0'),
                    ],
                  },
                },
              },
            });
          }
          if (path.endsWith('/getUltraSrtFcst')) {
            return _jsonResponse({
              'response': {
                'header': {'resultCode': '00', 'resultMsg': 'NORMAL_SERVICE'},
                'body': {
                  'items': {
                    'item': [
                      _kmaFcstValueItem('20260715', '1300', 'SKY', '1'),
                      _kmaFcstValueItem('20260715', '1300', 'LGT', '0'),
                    ],
                  },
                },
              },
            });
          }
          if (path.endsWith('/getUltraSrtNcst')) {
            return _jsonResponse({
              'response': {
                'header': {'resultCode': '00', 'resultMsg': 'NORMAL_SERVICE'},
                'body': {
                  'items': {
                    'item': [
                      {'category': 'T1H', 'obsrValue': '29.0'},
                      {'category': 'REH', 'obsrValue': '65'},
                      {'category': 'WSD', 'obsrValue': '4.0'},
                      {'category': 'PTY', 'obsrValue': '0'},
                    ],
                  },
                },
              },
            });
          }
          if (path.contains('getUVIdxV5')) {
            return _jsonResponse({
              'response': {
                'header': {'resultCode': '00', 'resultMsg': 'NORMAL_SERVICE'},
                'body': {
                  'items': {
                    'item': [
                      {
                        'areaNo': '1100000000',
                        'date': '2026071506',
                        'h0': '2',
                        'h6': '9',
                      },
                    ],
                  },
                },
              },
            });
          }
          if (path.contains('getPwnStatus')) {
            return _jsonResponse({
              'response': {
                'header': {'resultCode': '00', 'resultMsg': 'NORMAL_SERVICE'},
                'body': {
                  'items': {
                    'item': [
                      {'tmFc': '202607151200', 't6': 'o 폭염주의보 : 서울'},
                    ],
                  },
                },
              },
            });
          }
          return http.Response('Not Found', 404);
        });

        final service = RealWeatherService(
          locationService: _StubLocationService(),
          httpClient: client,
          kmaApiKey: 'dummy_kma_key',
          nowProvider: () => fixedNow,
          warningService: KmaWarningService(
            client: client,
            apiKey: 'dummy_kma_key',
            nowProvider: () => fixedNow,
          ),
          uvIndexService: KmaUvIndexService(
            client: client,
            apiKey: 'dummy_kma_key',
            nowProvider: () => fixedNow,
          ),
        );

        final weather = await service.getWeatherForCoordinates(
          latitude: 37.5665,
          longitude: 126.9780,
          address: '서울특별시 중구',
        );

        expect(weather, isNotNull);
        expect(weather!.uvIndex, 9);
        expect(weather.uvProvenance, ObservationProvenance.forecastDerived);
        expect(weather.weatherWarnings, hasLength(1));
        expect(weather.weatherWarnings.first.kind, WeatherWarningKind.heatWave);
      },
    );

    test('falls back to heuristicEstimated UV when getUVIdxV5 fails', () async {
      final fixedNow = DateTime(2026, 7, 15, 13, 0);
      final client = MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith('/getVilageFcst')) {
          return _jsonResponse({
            'response': {
              'header': {'resultCode': '00', 'resultMsg': 'NORMAL_SERVICE'},
              'body': {
                'totalCount': 3,
                'items': {
                  'item': [
                    _kmaItem('20260715', '1300', 'TMP', '28'),
                    _kmaItem('20260715', '1300', 'SKY', '1'),
                    _kmaItem('20260715', '1300', 'PTY', '0'),
                  ],
                },
              },
            },
          });
        }
        if (path.endsWith('/getUltraSrtFcst')) {
          return _jsonResponse({
            'response': {
              'header': {'resultCode': '00', 'resultMsg': 'NORMAL_SERVICE'},
              'body': {
                'items': {
                  'item': [_kmaFcstValueItem('20260715', '1300', 'SKY', '1')],
                },
              },
            },
          });
        }
        if (path.endsWith('/getUltraSrtNcst')) {
          return _jsonResponse({
            'response': {
              'header': {'resultCode': '00', 'resultMsg': 'NORMAL_SERVICE'},
              'body': {
                'items': {
                  'item': [
                    {'category': 'T1H', 'obsrValue': '29.0'},
                    {'category': 'PTY', 'obsrValue': '0'},
                  ],
                },
              },
            },
          });
        }
        if (path.contains('getUVIdxV5')) {
          return http.Response('Service Unavailable', 503);
        }
        return _jsonResponse({
          'response': {
            'header': {'resultCode': '03', 'resultMsg': 'NO_DATA'},
          },
        });
      });

      final service = RealWeatherService(
        locationService: _StubLocationService(),
        httpClient: client,
        kmaApiKey: 'dummy_kma_key',
        nowProvider: () => fixedNow,
        warningService: KmaWarningService(
          client: client,
          apiKey: 'dummy_kma_key',
          nowProvider: () => fixedNow,
        ),
        uvIndexService: KmaUvIndexService(
          client: client,
          apiKey: 'dummy_kma_key',
          nowProvider: () => fixedNow,
        ),
      );

      final weather = await service.getWeatherForCoordinates(
        latitude: 37.5665,
        longitude: 126.9780,
        address: '서울특별시 중구',
      );

      final expectedHeuristic = DerivedWeatherMetrics.uvIndex(
        time: fixedNow,
        latitude: 37.5665,
        longitude: 126.9780,
        skyCondition: 'clear',
        precipitationType: 'none',
      );
      expect(weather, isNotNull);
      expect(weather!.uvIndex, expectedHeuristic);
      expect(weather.uvProvenance, ObservationProvenance.heuristicEstimated);
      expect(weather.weatherWarnings, isEmpty);
    });

    test(
      'promotes light rain and moderate snow to rain_heavy / snow_heavy under active warnings',
      () async {
        final fixedNow = DateTime(2026, 11, 17, 13, 0);
        Future<void> verifyWarningPromotion({
          required String ptyCode,
          required String warningLine,
          required String expectedCondition,
          required WeatherConditionType expectedType,
        }) async {
          final client = MockClient((request) async {
            final path = request.url.path;
            if (path.endsWith('/getVilageFcst')) {
              return _jsonResponse({
                'response': {
                  'header': {'resultCode': '00', 'resultMsg': 'NORMAL_SERVICE'},
                  'body': {
                    'totalCount': 3,
                    'items': {
                      'item': [
                        _kmaItem('20261117', '1300', 'TMP', '12'),
                        _kmaItem('20261117', '1300', 'SKY', '4'),
                        _kmaItem('20261117', '1300', 'PTY', ptyCode),
                        if (ptyCode == '3') _kmaItem('20261117', '1300', 'SNO', '1.5cm'),
                      ],
                    },
                  },
                },
              });
            }
            if (path.endsWith('/getUltraSrtFcst')) {
              return _jsonResponse({
                'response': {
                  'header': {'resultCode': '00', 'resultMsg': 'NORMAL_SERVICE'},
                  'body': {
                    'items': {
                      'item': [
                        _kmaFcstValueItem('20261117', '1300', 'SKY', '4'),
                        _kmaFcstValueItem('20261117', '1300', 'PTY', ptyCode),
                      ],
                    },
                  },
                },
              });
            }
            if (path.endsWith('/getUltraSrtNcst')) {
              return _jsonResponse({
                'response': {
                  'header': {'resultCode': '00', 'resultMsg': 'NORMAL_SERVICE'},
                  'body': {
                    'items': {
                      'item': [
                        {'category': 'T1H', 'obsrValue': '12.0'},
                        {'category': 'PTY', 'obsrValue': ptyCode},
                        if (ptyCode == '1') {'category': 'RN1', 'obsrValue': '5.0'},
                      ],
                    },
                  },
                },
              });
            }
            if (path.contains('getPwnStatus')) {
              return _jsonResponse({
                'response': {
                  'header': {'resultCode': '00', 'resultMsg': 'NORMAL_SERVICE'},
                  'body': {
                    'items': {
                      'item': [
                        {'tmFc': '202611171200', 't6': warningLine},
                      ],
                    },
                  },
                },
              });
            }
            return _jsonResponse({
              'response': {
                'header': {'resultCode': '03', 'resultMsg': 'NO_DATA'},
              },
            });
          });

          final service = RealWeatherService(
            locationService: _StubLocationService(),
            httpClient: client,
            kmaApiKey: 'dummy_kma_key',
            nowProvider: () => fixedNow,
            warningService: KmaWarningService(
              client: client,
              apiKey: 'dummy_kma_key',
              nowProvider: () => fixedNow,
            ),
          );

          final weather = await service.getWeatherForCoordinates(
            latitude: 37.5665,
            longitude: 126.9780,
            address: '서울특별시 중구',
          );

          expect(weather, isNotNull);
          expect(weather!.condition, expectedCondition);
          expect(weather.normalizedCondition, expectedType);
        }

        await verifyWarningPromotion(
          ptyCode: '1',
          warningLine: 'o 호우경보 : 서울',
          expectedCondition: 'rain_heavy',
          expectedType: WeatherConditionType.rainHeavy,
        );
        await verifyWarningPromotion(
          ptyCode: '3',
          warningLine: 'o 대설주의보 : 서울',
          expectedCondition: 'snow_heavy',
          expectedType: WeatherConditionType.snowHeavy,
        );
      },
    );
  });
}

Map<String, dynamic> _kmaItem(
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

Map<String, dynamic> _kmaFcstValueItem(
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
