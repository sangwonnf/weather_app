import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:weather_app/features/weather/data/services/korea_radar_service.dart';
import 'package:weather_app/shared/errors/failures.dart';

void main() {
  test('loads current through 30-minute radar forecast frames', () async {
    final requests = <Uri>[];
    final service = KoreaRadarService(
      apiKey: 'test-key',
      fetch: (uri) async {
        requests.add(uri);
        return http.Response.bytes(_pngBytes, 200);
      },
    );

    final result = await service.getForecastFrames(
      now: DateTime(2026, 9, 1, 12, 7),
    );
    final frames = result.fold((_) => const [], (value) => value);

    expect(frames, hasLength(4));
    expect(frames.first.time, DateTime(2026, 9, 1, 12));
    expect(frames.last.time, DateTime(2026, 9, 1, 12, 30));
    expect(requests.map((uri) => uri.queryParameters['ef']), [
      '0',
      '10',
      '20',
      '30',
    ]);
    expect(requests.first.queryParameters['qpf'], 'M');
    expect(requests.first.queryParameters['itv'], '10');
  });

  test('returns a validation failure when the radar key is missing', () async {
    final service = KoreaRadarService(fetch: (_) async => http.Response('', 200));

    final result = await service.getForecastFrames(
      now: DateTime(2026, 9, 1, 12),
    );

    expect(result.fold((failure) => failure.code, (_) => null), FailureCode.validation);
  });

  test('skips non-image responses and reports network failure when none work', () async {
    final service = KoreaRadarService(
      apiKey: 'test-key',
      fetch: (_) async => http.Response('not an image', 403),
    );

    final result = await service.getForecastFrames(
      now: DateTime(2026, 9, 1, 12),
    );

    expect(result.fold((failure) => failure.code, (_) => null), FailureCode.network);
  });
}

final Uint8List _pngBytes = Uint8List.fromList(const [
  0x89,
  0x50,
  0x4e,
  0x47,
  0x0d,
  0x0a,
  0x1a,
  0x0a,
]);
