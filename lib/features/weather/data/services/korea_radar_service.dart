import 'dart:typed_data';

import 'package:dartz/dartz.dart';
import 'package:http/http.dart' as http;

import '../../../../shared/errors/failures.dart';
import '../../application/ports/weather_radar_port.dart';
import '../../domain/entities/weather_radar_frame.dart';

typedef RadarImageFetcher = Future<http.Response> Function(Uri uri);

class KoreaRadarService implements WeatherRadarPort {
  static const _defaultApiKey = String.fromEnvironment('KMA_RADAR_API_KEY');
  static const _endpoint = 'https://apihub.kma.go.kr/api/typ03/cgi/rdr/nph-qpf_ana_img';
  static const _forecastMinutes = [0, 10, 20, 30];

  final String _apiKey;
  final RadarImageFetcher _fetch;

  KoreaRadarService({String? apiKey, RadarImageFetcher? fetch})
    : _apiKey = apiKey ?? _defaultApiKey,
      _fetch = fetch ?? ((uri) => http.get(uri));

  @override
  Future<Either<Failure, List<WeatherRadarFrame>>> getForecastFrames({
    DateTime? now,
  }) async {
    if (_apiKey.trim().isEmpty) {
      return const Left(
        ValidationFailure(message: 'KMA radar API key is not configured.'),
      );
    }

    final baseTime = _baseTime(now ?? DateTime.now());
    final frames = (await Future.wait(
      _forecastMinutes.map(
        (minutes) => _fetchFrame(baseTime, minutes),
      ),
    )).whereType<WeatherRadarFrame>().toList();

    if (frames.isEmpty) {
      return const Left(NetworkFailure(message: 'KMA radar images are unavailable.'));
    }
    return Right(frames);
  }

  Future<WeatherRadarFrame?> _fetchFrame(
    DateTime baseTime,
    int forecastMinutes,
  ) async {
    final uri = Uri.parse(_endpoint).replace(
      queryParameters: {
        'tm': _formatTime(baseTime),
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
        time: baseTime.add(Duration(minutes: forecastMinutes)),
        imageBytes: response.bodyBytes,
      );
    } catch (_) {
      return null;
    }
  }

  static DateTime _baseTime(DateTime now) {
    return DateTime(
      now.year,
      now.month,
      now.day,
      now.hour,
      now.minute - now.minute % 10,
    );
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
