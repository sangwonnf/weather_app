import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:weather_app/features/weather/data/services/korea_radar_service.dart';
import 'package:weather_app/shared/errors/failures.dart';

void main() {
  test('applies -15m delay offset and loads 7 forecast frames (ef=0..60)', () async {
    final requests = <Uri>[];
    final service = KoreaRadarService(
      apiKey: 'test-key',
      fetch: (uri) async {
        requests.add(uri);
        return http.Response.bytes(_pngBytes, 200);
      },
    );

    // 12:12 minus 15m = 11:57 -> floored to 10m = 11:50 (12:00 not yet published)
    final result = await service.getForecastFrames(
      now: DateTime.utc(2026, 9, 1, 3, 12), // 12:12 KST
    );
    final frames = result.fold((_) => const [], (value) => value);

    expect(frames, hasLength(7));
    expect(frames.first.time.toUtc(), DateTime.utc(2026, 9, 1, 2, 50));
    expect(frames.last.time.toUtc(), DateTime.utc(2026, 9, 1, 3, 50));
    expect(frames.first.time.isUtc, isFalse);
    expect(requests.map((uri) => uri.queryParameters['tm']).toSet(), {'202609011150'});
    expect(requests.map((uri) => uri.queryParameters['ef']), [
      '0',
      '10',
      '20',
      '30',
      '40',
      '50',
      '60',
    ]);
    expect(requests.first.queryParameters['map'], 'HR');
    expect(requests.first.queryParameters['qpf'], 'M');
    expect(requests.first.queryParameters['itv'], '10');
  });

  test(
    'reuses global tm-keyed shared cache within 10m TTL and refreshes after 10m',
    () async {
      var networkRequests = 0;
      var currentNow = DateTime.utc(
        2026,
        9,
        1,
        5,
        17,
      ); // 14:17 KST, -15m -> 14:02 -> tm 14:00
      final service = KoreaRadarService(
        apiKey: 'test-key',
        nowProvider: () => currentNow,
        fetch: (uri) async {
          networkRequests++;
          return http.Response.bytes(_pngBytes, 200);
        },
      );

      final first = await service.getForecastFrames();
      expect(first.isRight(), isTrue);
      expect(networkRequests, 7);

      // 5 minutes later (still same tm=14:00 and <10m TTL) -> cache hit (0 new calls)
      currentNow = DateTime.utc(
        2026,
        9,
        1,
        5,
        22,
      ); // 14:22 KST, -15m -> 14:07 -> tm 14:00
      final second = await service.getForecastFrames();
      expect(second.isRight(), isTrue);
      expect(networkRequests, 7);

      // 11 minutes later -> new tm bucket (14:10) -> fetches fresh frames
      currentNow = DateTime.utc(
        2026,
        9,
        1,
        5,
        28,
      ); // 14:28 KST, -15m -> 14:13 -> tm 14:10
      final third = await service.getForecastFrames();
      expect(third.isRight(), isTrue);
      expect(networkRequests, 14);
    },
  );

  test('returns valid frames when partial ef requests fail', () async {
    final service = KoreaRadarService(
      apiKey: 'test-key',
      fetch: (uri) async {
        final ef = uri.queryParameters['ef'];
        if (ef == '50' || ef == '60') {
          return http.Response('Not Found', 404);
        }
        return http.Response.bytes(_pngBytes, 200);
      },
    );

    final result = await service.getForecastFrames(
      now: DateTime.utc(2026, 9, 1, 3, 28), // 12:28 KST
    );
    final frames = result.fold((_) => const [], (value) => value);

    expect(frames, hasLength(5));
    expect(frames.first.time.toUtc(), DateTime.utc(2026, 9, 1, 3, 10));
    expect(frames.last.time.toUtc(), DateTime.utc(2026, 9, 1, 3, 50));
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
