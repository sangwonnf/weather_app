import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

/// One HTTP call observed by the harness. Never stores credentials.
class RecordedCall {
  final String endpoint;
  final int status;
  final int ms;
  final bool fromCache;
  final String? resultCode;
  final String sanitizedUrl;

  RecordedCall(
    this.endpoint,
    this.status,
    this.ms,
    this.fromCache,
    this.resultCode,
    this.sanitizedUrl,
  );

  Map<String, Object?> toJson() => {
    'endpoint': endpoint,
    'status': status,
    'ms': ms,
    'fromCache': fromCache,
    'resultCode': resultCode,
  };
}

/// Wraps the real client used by the app services: records every call,
/// dedupes identical GETs within the run, and (in replay mode) serves
/// VWorld / AirKorea bodies from disk so a re-run spends no daily quota.
class RecordingClient extends http.BaseClient {
  final http.Client _inner = http.Client();
  final bool replay;
  final File diskCacheFile;
  final Map<String, ({int status, List<int> body, DateTime at})> _runCache = {};
  final Map<String, String> _disk = {};
  final Duration minGap;

  /// Answers a request locally (e.g. nearby stations computed from the full
  /// station list) so a quota-limited operation is not called per point.
  final String? Function(Uri uri)? synthesize;

  /// Set when an API reports its daily quota is spent (HTTP 429 / code 22).
  bool quotaHit = false;
  DateTime _lastLive = DateTime.fromMillisecondsSinceEpoch(0);

  List<RecordedCall> calls = [];
  final List<String> rawBodies = [];

  RecordingClient({
    required this.replay,
    required this.diskCacheFile,
    this.minGap = const Duration(milliseconds: 120),
    this.synthesize,
  }) {
    if (diskCacheFile.existsSync()) {
      final decoded = json.decode(diskCacheFile.readAsStringSync());
      if (decoded is Map) {
        decoded.forEach((k, v) => _disk['$k'] = '$v');
      }
    }
  }

  void beginContext() {
    calls = [];
    rawBodies.clear();
  }

  void saveDisk() {
    diskCacheFile.parent.createSync(recursive: true);
    diskCacheFile.writeAsStringSync(json.encode(_disk));
  }

  static String sanitize(Uri uri) {
    final params = Map.of(uri.queryParameters)
      ..remove('serviceKey')
      ..remove('key')
      ..remove('authKey');
    final keys = params.keys.toList()..sort();
    return '${uri.host}${uri.path}?${keys.map((k) => '$k=${params[k]}').join('&')}';
  }

  static bool _diskEligible(Uri uri) =>
      uri.host == 'api.vworld.kr' || uri.path.contains('/B552584/');

  static String? _resultCode(String body) {
    final m =
        RegExp(r'"resultCode"\s*:\s*"?(\w+)"?').firstMatch(body) ??
        RegExp(r'<(?:resultCode|returnReasonCode)>(\w+)<').firstMatch(body);
    if (m != null) return m.group(1);
    final s = RegExp(r'"status"\s*:\s*"(\w+)"').firstMatch(body);
    return s?.group(1);
  }

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final uri = request.url;
    final key = sanitize(uri);
    final endpoint = uri.pathSegments.isEmpty ? uri.host : uri.pathSegments.last;
    final sw = Stopwatch()..start();

    final synthetic = synthesize?.call(uri);
    if (synthetic != null) {
      calls.add(RecordedCall(endpoint, 200, 0, true, 'SYN', key));
      rawBodies.add(synthetic);
      return http.StreamedResponse(Stream.value(utf8.encode(synthetic)), 200);
    }
    var mem = _runCache[key];
    // AirKorea readings change hourly; a long sweep must not reuse them forever.
    if (mem != null &&
        uri.path.contains('/B552584/') &&
        !replay &&
        DateTime.now().difference(mem.at) > const Duration(minutes: 30)) {
      _runCache.remove(key);
      mem = null;
    }
    if (mem != null) {
      final body = utf8.decode(mem.body, allowMalformed: true);
      calls.add(RecordedCall(endpoint, mem.status, 0, true, _resultCode(body), key));
      rawBodies.add(body);
      return http.StreamedResponse(Stream.value(mem.body), mem.status);
    }
    if (replay && _diskEligible(uri) && _disk.containsKey(key)) {
      final body = _disk[key]!;
      final bytes = utf8.encode(body);
      _runCache[key] = (status: 200, body: bytes, at: DateTime.now());
      calls.add(RecordedCall(endpoint, 200, 0, true, _resultCode(body), key));
      rawBodies.add(body);
      return http.StreamedResponse(Stream.value(bytes), 200);
    }

    final wait = minGap - DateTime.now().difference(_lastLive);
    if (!wait.isNegative) await Future<void>.delayed(wait);
    _lastLive = DateTime.now();

    final streamed = await _inner.send(request);
    final bytes = await streamed.stream.toBytes();
    final body = utf8.decode(bytes, allowMalformed: true);
    final code = _resultCode(body);
    calls.add(
      RecordedCall(
        endpoint,
        streamed.statusCode,
        sw.elapsedMilliseconds,
        false,
        code,
        key,
      ),
    );
    rawBodies.add(body);

    if (streamed.statusCode == 429 || code == '22') quotaHit = true;
    final ok = streamed.statusCode == 200 && code != '22' && code != '99';
    if (ok) {
      _runCache[key] = (status: 200, body: bytes, at: DateTime.now());
      if (_diskEligible(uri)) _disk[key] = body;
    }
    return http.StreamedResponse(
      Stream.value(bytes),
      streamed.statusCode,
      headers: streamed.headers,
      request: request,
    );
  }

  @override
  void close() => _inner.close();
}
