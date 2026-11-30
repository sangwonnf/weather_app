// Nationwide live QA harness. NOT part of `flutter test` (lives outside test/).
//
// fvm flutter test tool/nationwide_qa/nationwide_qa_test.dart \
//   --dart-define-from-file=<path to .env> \
//   --dart-define=QA_OUT=<abs output dir> --dart-define=QA_LABEL=before \
//   [--dart-define=QA_REPLAY=true] [--dart-define=QA_LIMIT=10]
//
// Reuses the app's real LocationService / AirKoreaService / RealWeatherService.
// Writes <QA_OUT>/results_<label>.jsonl; credentials are never written.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:weather_app/core/utils/logger_utils.dart';
import 'package:weather_app/features/weather/data/services/air_korea_service.dart';
import 'package:weather_app/features/weather/domain/entities/air_quality.dart';
import 'package:weather_app/features/weather/data/services/korea_weather_service.dart';
import 'package:weather_app/features/weather/data/services/location_service.dart';
import 'package:weather_app/features/weather/data/services/real_weather_service.dart';

import 'recording_client.dart';
import 'regions.dart';

const _out = String.fromEnvironment('QA_OUT');
const _label = String.fromEnvironment('QA_LABEL', defaultValue: 'run');
const _replay = bool.fromEnvironment('QA_REPLAY');
const _limit = int.fromEnvironment('QA_LIMIT');
const _only = String.fromEnvironment('QA_ONLY');
const _vworldKey = String.fromEnvironment('VWORLD_API_KEY');

class _Point {
  final String id, category, label, expSido, expSigungu, source;
  final double lat, lon;
  _Point(
    this.id,
    this.category,
    this.label,
    this.lat,
    this.lon,
    this.expSido,
    this.expSigungu,
    this.source,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'category': category,
    'label': label,
    'lat': lat,
    'lon': lon,
    'expSido': expSido,
    'expSigungu': expSigungu,
    'source': source,
  };

  static _Point fromJson(Map<String, dynamic> j) => _Point(
    j['id'],
    j['category'],
    j['label'],
    (j['lat'] as num).toDouble(),
    (j['lon'] as num).toDouble(),
    j['expSido'],
    j['expSigungu'],
    j['source'],
  );
}

Future<({double lat, double lon})?> _districtPoint(
  RecordingClient client,
  String category,
  String expectedTitle,
  List<String> queries,
) async {
  for (final q in queries) {
    final uri = Uri.https('api.vworld.kr', '/req/search', {
      'service': 'search',
      'request': 'search',
      'version': '2.0',
      'crs': 'EPSG:4326',
      'format': 'json',
      'size': '30',
      'page': '1',
      'type': 'district',
      'category': category,
      'query': q,
      'key': _vworldKey,
    });
    final res = await client.get(uri);
    final decoded = json.decode(utf8.decode(res.bodyBytes));
    final items = decoded['response']?['result']?['items'];
    if (items is! List) continue;
    for (final item in items) {
      final title = '${item['title']}'.replaceAll(RegExp(r'\s+'), ' ').trim();
      if (title == expectedTitle) {
        return (
          lat: double.parse('${item['point']['y']}'),
          lon: double.parse('${item['point']['x']}'),
        );
      }
    }
  }
  return null;
}

Future<List<_Point>> _buildPoints(RecordingClient client, File cache) async {
  if (cache.existsSync()) {
    return (json.decode(cache.readAsStringSync()) as List)
        .map((e) => _Point.fromJson(e as Map<String, dynamic>))
        .toList();
  }
  final points = <_Point>[];
  final missing = <String>[];
  var n = 0;
  for (final entry in sidoSigungu.entries) {
    for (final sgg in entry.value) {
      n++;
      final title = sgg.isEmpty ? entry.key : '${entry.key} $sgg';
      final p = await _districtPoint(
        client,
        sgg.isEmpty ? 'L1' : 'L2',
        title,
        [title, sgg.split(' ').last],
      );
      if (p == null) {
        missing.add(title);
        continue;
      }
      points.add(
        _Point(
          'SGG-${n.toString().padLeft(3, '0')}',
          '시군구',
          title,
          p.lat,
          p.lon,
          entry.key,
          sgg,
          'vworld district 대표점',
        ),
      );
    }
  }
  var e = 0;
  for (final (sido, sgg, emd) in eupmyeondongSamples) {
    e++;
    final title = [sido, sgg, emd].where((s) => s.isNotEmpty).join(' ');
    final p =
        await _districtPoint(client, 'L4', title, [title, emd]) ??
        await _districtPoint(client, 'L3', title, [title, emd]);
    if (p == null) {
      missing.add(title);
      continue;
    }
    points.add(
      _Point(
        'EMD-${e.toString().padLeft(2, '0')}',
        '읍면동',
        title,
        p.lat,
        p.lon,
        sido,
        sgg,
        'vworld district 대표점',
      ),
    );
  }
  for (final (id, cat, label, lat, lon, sido, sgg) in specialPoints) {
    points.add(_Point(id, cat, label, lat, lon, sido, sgg, '수동 지정 좌표'));
  }
  stdout.writeln('points=${points.length} missing=${missing.length} $missing');
  cache.writeAsStringSync(
    const JsonEncoder.withIndent(' ').convert(
      [for (final p in points) p.toJson()],
    ),
  );
  File(
    '${cache.parent.path}/points_missing.json',
  ).writeAsStringSync(json.encode(missing));
  return points;
}

List<Map<String, Object?>> _nearbyStations(RecordingClient client) {
  for (var i = 0; i < client.calls.length; i++) {
    if (client.calls[i].endpoint != 'getNearbyMsrstnList') continue;
    try {
      final items = json.decode(client.rawBodies[i])['response']['body']['items'];
      return [
        for (final it in items as List)
          {
            'name': it['stationName'],
            'addr': it['addr'],
            'km': double.tryParse('${it['tm']}'),
          },
      ];
    } catch (_) {
      return const [];
    }
  }
  return const [];
}

void main() {
  test('nationwide live QA', () async {
    expect(_out, isNotEmpty, reason: 'QA_OUT required');
    expect(_vworldKey, isNotEmpty, reason: 'dart-define keys required');
    LoggerUtils.setConsoleLogging(false);
    LoggerUtils.setFileLogging(false);

    final outDir = Directory(_out)..createSync(recursive: true);
    final client = RecordingClient(
      replay: _replay,
      diskCacheFile: File('${outDir.path}/http_cache.json'),
    );
    var points = await _buildPoints(client, File('${outDir.path}/points.json'));
    client.saveDisk();
    if (_only.isNotEmpty) {
      final ids = _only.split(',').toSet();
      points = points.where((p) => ids.contains(p.id)).toList();
    }
    if (_limit > 0) points = points.take(_limit).toList();

    final sink = File('${outDir.path}/results_$_label.jsonl').openWrite();
    var i = 0;
    for (final p in points) {
      i++;
      client.beginContext();
      final location = LocationService(client: client);
      final air = AirKoreaService(client: client);
      final service = RealWeatherService(
        locationService: location,
        airQualityPort: air,
        httpClient: client,
      );
      final grid = KoreaWeatherService.convertToGrid(p.lat, p.lon);
      final row = <String, Object?>{
        ...p.toJson(),
        'nx': grid['nx'],
        'ny': grid['ny'],
        'runAt': DateTime.now().toIso8601String(),
      };
      final sw = Stopwatch()..start();
      try {
        row['rawAddress'] = await location.getAddressFromCoordinates(
          latitude: p.lat,
          longitude: p.lon,
        );
        final w = await service
            .getWeatherForCoordinates(latitude: p.lat, longitude: p.lon)
            .timeout(const Duration(seconds: 60));
        row['totalMs'] = sw.elapsedMilliseconds;
        if (w == null) {
          row['weatherNull'] = true;
        } else {
          final daily = await service
              .getDailyForecastForCoordinates(
                latitude: p.lat,
                longitude: p.lon,
              )
              .catchError((_) => const <Never>[]);
          final aq = w.airQuality ?? const AirQuality.unavailable();
          row.addAll({
            'location': w.location,
            'temperature': w.temperature,
            'sky': w.skyCondition,
            'pty': w.precipitationType,
            'condition': w.condition,
            'humidity': w.humidity,
            'windSpeed': w.windSpeed,
            'maxT': w.maxTemperature,
            'minT': w.minTemperature,
            'pop': w.precipitationProbability,
            'hourlyCount': w.hourlyForecast.length,
            'dailyCount': daily.length,
            'isStale': w.isStale,
            'staleReason': w.staleReason,
            'lastUpdated': w.lastUpdated.toIso8601String(),
            'aqAvailable': aq.isAvailable,
            'pm10': aq.pm10,
            'pm25': aq.pm25,
            'pm10Grade': aq.pm10Grade.name,
            'pm25Grade': aq.pm25Grade.name,
            'aqGrade': aq.overallGrade.name,
            'station': aq.stationName,
            'measuredAt': aq.measuredAt?.toIso8601String(),
            'aqStale': aq.isStale,
          });
        }
      } catch (error) {
        row['exception'] = '${error.runtimeType}: $error';
        row['totalMs'] = sw.elapsedMilliseconds;
      }
      row['nearby'] = _nearbyStations(client);
      row['calls'] = [for (final c in client.calls) c.toJson()];
      sink.writeln(json.encode(row));
      location.dispose();
      air.dispose();
      if (i % 10 == 0) {
        stdout.writeln('[$i/${points.length}] ${p.id} ${p.label} -> ${row['location']}');
        client.saveDisk();
        await sink.flush();
      }
    }
    await sink.close();
    client.saveDisk();
    stdout.writeln('done ${points.length}');
  }, timeout: Timeout.none);
}
