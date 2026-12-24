import 'dart:async';
import 'dart:typed_data';

import 'package:dartz/dartz.dart';
import 'package:http/http.dart' as http;

import '../../../../shared/errors/failures.dart';
import '../../domain/entities/weather_radar_frame.dart';
import '../../domain/ports/weather_radar_port.dart';

typedef RadarImageFetcher = Future<http.Response> Function(Uri uri);

class KoreaRadarService implements WeatherRadarPort {
  static const _defaultApiKey = String.fromEnvironment('KMA_RADAR_API_KEY');
  static const _endpoint = 'https://apihub.kma.go.kr/api/typ03/cgi/rdr/nph-qpf_ana_img';
  static const _generationDelay = Duration(minutes: 15);
  static const _cacheTtl = Duration(minutes: 10);
  static const _forecastMinutes = [0, 10, 20, 30, 40, 50, 60];
  static const int _maxCachedBaseTimes = 2;

  final String _apiKey;
  final RadarImageFetcher _fetch;
  final DateTime Function() _now;

  // Global time-keyed shared cache (`tm` key, nationwide `map=HR`, never location-keyed).
  final Map<String, ({DateTime fetchedAt, List<WeatherRadarFrame> frames})> _tmCache = {};
  final Map<String, Future<Either<Failure, List<WeatherRadarFrame>>>> _inFlight = {};

  KoreaRadarService({
    String? apiKey,
    RadarImageFetcher? fetch,
    DateTime Function()? nowProvider,
  }) : _apiKey = apiKey ?? _defaultApiKey,
       _fetch = fetch ?? ((uri) => http.get(uri)),
       _now = nowProvider ?? DateTime.now;

  @override
  Future<Either<Failure, List<WeatherRadarFrame>>> getForecastFrames({
    DateTime? now,
  }) async {
    if (_apiKey.trim().isEmpty) {
      return const Left(
        ValidationFailure(message: 'KMA radar API key is not configured.'),
      );
    }

    final currentNow = now ?? _now();
    final baseTime = computeBaseTime(currentNow);
    final tmKey = _formatTime(baseTime.add(_kstOffset));

    final cached = _tmCache[tmKey];
    if (cached != null && currentNow.difference(cached.fetchedAt) < _cacheTtl) {
      return Right(cached.frames);
    }

    final existing = _inFlight[tmKey];
    if (existing != null) return existing;

    final future = () async {
      try {
        final frames = (await Future.wait(
          _forecastMinutes.map(
            (minutes) => _fetchFrame(baseTime, tmKey, minutes),
          ),
        )).whereType<WeatherRadarFrame>().toList();

        if (frames.isEmpty) {
          return const Left<Failure, List<WeatherRadarFrame>>(
            NetworkFailure(message: 'KMA radar images are unavailable.'),
          );
        }

        final immutableFrames = List<WeatherRadarFrame>.unmodifiable(frames);
        _putTmCache(
          tmKey,
          (fetchedAt: currentNow, frames: immutableFrames),
          now: currentNow,
        );
        return Right<Failure, List<WeatherRadarFrame>>(immutableFrames);
      } finally {
        _inFlight.remove(tmKey);
      }
    }();

    _inFlight[tmKey] = future;
    return future;
  }

  void _putTmCache(
    String tmKey,
    ({DateTime fetchedAt, List<WeatherRadarFrame> frames}) entry, {
    required DateTime now,
  }) {
    _tmCache.remove(tmKey);
    _tmCache.removeWhere((_, v) => now.difference(v.fetchedAt) >= _cacheTtl);
    while (_tmCache.length >= _maxCachedBaseTimes && _tmCache.isNotEmpty) {
      String? oldestKey;
      DateTime? oldestTime;
      for (final item in _tmCache.entries) {
        if (oldestTime == null || item.value.fetchedAt.isBefore(oldestTime)) {
          oldestTime = item.value.fetchedAt;
          oldestKey = item.key;
        }
      }
      if (oldestKey == null) break;
      _tmCache.remove(oldestKey);
    }
    _tmCache[tmKey] = entry;
  }

  Future<WeatherRadarFrame?> _fetchFrame(
    DateTime baseTime,
    String tmKey,
    int forecastMinutes,
  ) async {
    final uri = Uri.parse(_endpoint).replace(
      queryParameters: {
        'tm': tmKey,
        'qpf': 'M',
        'eva': '1',
        'option': '1',
        'ef': '$forecastMinutes',
        'map': 'HR',
        'grid': '2',
        'legend': '1',
        'size': '900',
        'itv': '10',
        'zoom_level': '0',
        'zoom_x': '0000000',
        'zoom_y': '0000000',
        'authKey': _apiKey,
      },
    );

    try {
      final response = await _fetch(uri).timeout(const Duration(seconds: 10));
      if (response.statusCode != 200 || !_isImage(response)) return null;
      return WeatherRadarFrame(
        time: baseTime.add(Duration(minutes: forecastMinutes)).toLocal(),
        imageBytes: response.bodyBytes,
      );
    } catch (_) {
      return null;
    }
  }

  static const _kstOffset = Duration(hours: 9);

  /// Returns the UTC instant of the radar `tm` to request: now in KST minus a
  /// `-15m` generation delay, floored to 10m. API Hub publishes a `tm` ~10-11m
  /// late and until then silently serves the previous analysis.
  static DateTime computeBaseTime(DateTime now) {
    final kst = now.toUtc().add(_kstOffset).subtract(_generationDelay);
    return DateTime.utc(
      kst.year,
      kst.month,
      kst.day,
      kst.hour,
      kst.minute - kst.minute % 10,
    ).subtract(_kstOffset);
  }

  static String _formatTime(DateTime time) {
    return '${time.year}${time.month.toString().padLeft(2, '0')}'
        '${time.day.toString().padLeft(2, '0')}'
        '${time.hour.toString().padLeft(2, '0')}'
        '${time.minute.toString().padLeft(2, '0')}';
  }

  static bool _isImage(http.Response response) {
    final contentType = response.headers['content-type']?.toLowerCase() ?? '';
    if (contentType.startsWith('image/')) return true;

    final bytes = response.bodyBytes;
    return _startsWith(bytes, const [
          0x89,
          0x50,
          0x4e,
          0x47,
          0x0d,
          0x0a,
          0x1a,
          0x0a,
        ]) ||
        _startsWith(bytes, const [0xff, 0xd8, 0xff]) ||
        _startsWith(bytes, const [0x47, 0x49, 0x46, 0x38]);
  }

  static bool _startsWith(Uint8List value, List<int> prefix) {
    if (value.length < prefix.length) return false;
    for (var index = 0; index < prefix.length; index++) {
      if (value[index] != prefix[index]) return false;
    }
    return true;
  }
}
