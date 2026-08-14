import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:weather_app/features/weather/data/services/location_service.dart';

void main() {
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

  test('검색 결과를 최대 20개까지 반환한다', () async {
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
                      'address': {'road': '부산광역시 연제구 검색로 $index'},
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

      final longitude = request.url.queryParameters['point']!.split(',').first;
      final index = longitude.split('.').last;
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
                    'level4A': '연산제${int.parse(index) + 1}동',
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

    expect(results, hasLength(20));
  });
}
