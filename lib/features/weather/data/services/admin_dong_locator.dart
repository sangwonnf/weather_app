import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../../../core/utils/logger_utils.dart';

/// Offline 행정동 lookup over the bundled boundary asset
/// (built by tool/admdong/build_admdong_asset.py from admdongkor).
///
/// VWorld getAddress leaves `level4A` (행정동) empty for most parcels, which
/// made the app show 법정동 names for part of a 행정동 and 행정동 names for
/// the rest. A point-in-polygon lookup needs no key, quota or network.
class AdminDongLocator {
  static const assetPath = 'assets/geo/admdong.json';

  AdminDongLocator({Future<String> Function()? loadAsset})
    : _loadAsset = loadAsset ?? (() => rootBundle.loadString(assetPath));

  final Future<String> Function() _loadAsset;
  Future<List<_AdminArea>>? _areas;

  /// Returns the 10-digit 행정동 code and name containing the point, or null
  /// when the point is outside every boundary or the asset cannot be read.
  Future<({String code, String name})?> find({
    required double latitude,
    required double longitude,
  }) async {
    final areas = await (_areas ??= _load());
    if (areas.isEmpty) return null;
    final scale = areas.first.scale;
    final x = (longitude * scale).round();
    final y = (latitude * scale).round();
    for (final area in areas) {
      if (area.contains(x, y)) return (code: area.code, name: area.name);
    }
    return null;
  }

  Future<List<_AdminArea>> _load() async {
    try {
      // ~3MB decode: off the UI isolate so the loading spinner keeps animating.
      return await compute(_parse, await _loadAsset());
    } catch (error, stackTrace) {
      // Asset problems are permanent for this session; callers keep 법정동.
      LoggerUtils.error(
        '행정동 경계 데이터 로드 실패',
        tag: 'LOCATION',
        data: {'errorType': error.runtimeType.toString()},
        stackTrace: stackTrace,
      );
      return const [];
    }
  }
}

List<_AdminArea> _parse(String text) {
  final decoded = json.decode(text) as Map<String, dynamic>;
  final scale = (decoded['s'] as num).toInt();
  return [
    for (final row in decoded['d'] as List) _AdminArea.fromRow(row as List, scale),
  ];
}

class _AdminArea {
  final String code;
  final String name;
  final int scale;
  final List<int> bbox;
  final List<Int32List> rings;

  _AdminArea(this.code, this.name, this.scale, this.bbox, this.rings);

  factory _AdminArea.fromRow(List row, int scale) {
    final rings = <Int32List>[];
    for (final flat in row[3] as List) {
      final ring = Int32List(flat.length);
      // x0,y0 then deltas → absolute coordinates.
      for (var i = 0; i < ring.length; i++) {
        ring[i] = (flat[i] as int) + (i >= 2 ? ring[i - 2] : 0);
      }
      rings.add(ring);
    }
    return _AdminArea(
      row[0] as String,
      row[1] as String,
      scale,
      (row[2] as List).cast<int>(),
      rings,
    );
  }

  /// Even-odd ray casting over every ring, so holes and islands both work.
  bool contains(int x, int y) {
    if (x < bbox[0] || y < bbox[1] || x > bbox[2] || y > bbox[3]) return false;
    var inside = false;
    for (final ring in rings) {
      final n = ring.length ~/ 2;
      for (var i = 0, j = n - 1; i < n; j = i++) {
        final xi = ring[2 * i], yi = ring[2 * i + 1];
        final xj = ring[2 * j], yj = ring[2 * j + 1];
        if ((yi > y) != (yj > y) && x < (xj - xi) * (y - yi) / (yj - yi) + xi) {
          inside = !inside;
        }
      }
    }
    return inside;
  }
}
