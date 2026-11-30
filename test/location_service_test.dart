import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:weather_app/features/weather/data/services/location_service.dart';

void main() {
  test('해안·섬 좌표가 NOT_FOUND면 인근 지점으로 주소를 보완하고 바다는 null을 반환한다', () async {
    var calls = 0;
    http.Response vworld(Map<String, dynamic> body) => http.Response.bytes(
      utf8.encode(jsonEncode({'response': body})),
      200,
    );
    final client = MockClient((request) async {
      calls++;
      final point = request.url.queryParameters['point']!;
      // Only the ~300m north probe of the beach lands on a parcel.
      if (point == '129.1604,35.1617') {
        return vworld({
          'status': 'OK',
          'result': [
            {
              'structure': {
                'level1': '부산광역시',
                'level2': '해운대구',
                'level4A': '우제2동',
              },
            },
          ],
        });
      }
      return vworld({'status': 'NOT_FOUND'});
    });
    final service = LocationService(client: client, apiKey: 'test-key');

    expect(
      await service.getAddressFromCoordinates(latitude: 35.1587, longitude: 129.1604),
      '부산광역시 해운대구 우제2동',
    );
    expect(calls, 2);

    calls = 0;
    expect(
      await service.getAddressFromCoordinates(latitude: 36.5, longitude: 125.3),
      isNull,
    );
    expect(calls, 9);
  });

  test('VWorld 행정동의 \'.\' 구분자를 공식 표기 \'·\'로 바꾼다', () async {
    final client = MockClient(
      (_) async => http.Response.bytes(
        utf8.encode(
          jsonEncode({
            'response': {
              'status': 'OK',
              'result': [
                {
                  'structure': {
                    'level1': '서울특별시',
                    'level2': '종로구',
                    'level4L': '묘동',
                    'level4A': '종로1.2.3.4가동',
                  },
                },
              ],
            },
          }),
        ),
        200,
      ),
    );
    final service = LocationService(client: client, apiKey: 'test-key');
    expect(
      await service.getAddressFromCoordinates(latitude: 37.57, longitude: 126.99),
      '서울특별시 종로구 종로1·2·3·4가동',
    );
  });

  test('읍면동 검색 결과에서 법정동 코드를 제거하고 중복을 합친다', () async {
    final client = MockClient((request) async {
      if (request.url.path == '/req/search') {
        return http.Response.bytes(
          utf8.encode(
            jsonEncode({
              'response': {
                'status': 'OK',
                'result': {
                  'items': [
                    {
                      'address': {'road': '부산광역시 연제구 거제천로154번길 58'},
                      'point': {'x': '129.07977566057377', 'y': '35.18597196479257'},
                    },
                  ],
                },
              },
            }),
          ),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }

      return http.Response.bytes(
        utf8.encode(
          jsonEncode({
            'response': {
              'status': 'OK',
              'result': [
                {
                  'structure': {
                    'level1': '부산광역시',
                    'level2': '연제구',
                    'level3': '',
                    'level4A': '연산제5동',
                    'level4L': '연산동',
                    'level4LC': '2647010200',
                  },
                },
              ],
            },
          }),
        ),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });
    final service = LocationService(client: client, apiKey: 'test-key');

    final results = await service.searchAddresses('연산동');

    expect(results, hasLength(1));
    expect(results.single.address, '부산광역시 연제구 연산제5동');
    expect(results.single.address, isNot(contains('2647010200')));
  });

  test('검색 결과를 최대 20개까지 반환하고 직접 추출 가능한 후보에 대해 역지오코딩 N+1을 생략한다', () async {
    var reverseGeocodeCalls = 0;
    final client = MockClient((request) async {
      if (request.url.path == '/req/search') {
        expect(request.url.queryParameters['size'], '20');
        return http.Response.bytes(
          utf8.encode(
            jsonEncode({
              'response': {
                'status': 'OK',
                'result': {
                  'items': List.generate(
                    22,
                    (index) => {
                      'address': {
                        'road': '부산광역시 연제구 검색로 $index',
                        'parcel': '부산광역시 연제구 연산제${index + 1}동 100-$index',
                      },
                      'point': {'x': '129.$index', 'y': '35.$index'},
                    },
                  ),
                },
              },
            }),
          ),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }

      reverseGeocodeCalls++;
      return http.Response.bytes(
        utf8.encode(
          jsonEncode({
            'response': {'status': 'NOT_FOUND'},
          }),
        ),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });
    final service = LocationService(client: client, apiKey: 'test-key');

    final results = await service.searchAddresses('연산동');

    expect(results, hasLength(20));
    expect(results.first.address, '부산광역시 연제구 연산제1동');
    expect(reverseGeocodeCalls, 0);
  });

  test('을지로1가·리 등 가/리 행정 주소를 보존하고 역지오코딩 폴백을 최대 5회로 제한한다', () async {
    var reverseGeocodeCalls = 0;
    final client = MockClient((request) async {
      if (request.url.path == '/req/search') {
        return http.Response.bytes(
          utf8.encode(
            jsonEncode({
              'response': {
                'status': 'OK',
                'result': {
                  'items': List.generate(
                    10,
                    (index) => {
                      'address': {'road': '서울특별시 중구 을지로 ${index + 10}'},
                      'point': {'x': '126.98$index', 'y': '37.56$index'},
                    },
                  ),
                },
              },
            }),
          ),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }

      reverseGeocodeCalls++;
      return http.Response.bytes(
        utf8.encode(
          jsonEncode({
            'response': {
              'status': 'OK',
              'result': [
                {
                  'structure': {
                    'level1': '서울특별시',
                    'level2': '중구',
                    'level3': '',
                    'level4A': '',
                    'level4L': '을지로1가',
                  },
                },
              ],
            },
          }),
        ),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });
    final service = LocationService(client: client, apiKey: 'test-key');

    final results = await service.searchAddresses('을지로');

    expect(results, hasLength(1));
    expect(results.single.address, '서울특별시 중구 을지로1가');
    expect(reverseGeocodeCalls, 5);
  });
}
