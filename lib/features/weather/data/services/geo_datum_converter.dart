import 'dart:math' as math;

/// Bessel 1841 Central Origin TM (`EPSG:2097`) coordinates in meters.
class TmCoordinates {
  final double tmX;
  final double tmY;

  const TmCoordinates({required this.tmX, required this.tmY});
}

/// Converts WGS84 geographic coordinates (`EPSG:4326`) to Korean Bessel 1841
/// Central Origin TM (`EPSG:2097`, scale factor 1.0) required by AirKorea's
/// `getNearbyMsrstnList`.
///
/// Applies 7-parameter Bursa-Wolf datum transformation (`WGS84 -> Bessel 1841`,
/// inverse of PROJ `+towgs84=-115.80,474.99,674.11,1.16,-2.31,-1.63,6.43`)
/// before TM projection so error remains well under 100 m across Korea.
abstract final class GeoDatumConverter {
  // WGS84 ellipsoid
  static const double _aWgs = 6378137.0;
  static const double _fWgs = 1.0 / 298.257223563;
  static const double _e2Wgs = 2 * _fWgs - _fWgs * _fWgs;

  // Bessel 1841 ellipsoid
  static const double _aBes = 6377397.155;
  static const double _fBes = 1.0 / 299.1528128;
  static const double _e2Bes = 2 * _fBes - _fBes * _fBes;
  static const double _ep2Bes = _e2Bes / (1.0 - _e2Bes);

  // EPSG:1150 (Korean 1985 -> WGS84) 7-parameter Bursa-Wolf parameters
  static const double _dx = -115.80;
  static const double _dy = 474.99;
  static const double _dz = 674.11;
  static const double _arcsec = math.pi / (180.0 * 3600.0);
  static const double _rx = 1.16 * _arcsec;
  static const double _ry = -2.31 * _arcsec;
  static const double _rz = -1.63 * _arcsec;
  static const double _scale = 1.0 + 6.43e-6;

  // EPSG:2097 Central Origin TM (without scale correction factor)
  static const double _originLatRad = 38.0 * math.pi / 180.0;
  static const double _originLonRad = 127.0 * math.pi / 180.0;
  static const double _falseEasting = 200000.0;
  static const double _falseNorthing = 500000.0;
  static const double _scaleFactor = 1.0;

  /// Converts WGS84 `(latitude, longitude)` in degrees to Bessel 1841
  /// `(latitude, longitude)` in degrees.
  static ({double latitude, double longitude}) wgs84ToBessel(
    double latitude,
    double longitude,
  ) {
    final latRad = latitude * math.pi / 180.0;
    final lonRad = longitude * math.pi / 180.0;
    final sinLat = math.sin(latRad);
    final cosLat = math.cos(latRad);
    final nu = _aWgs / math.sqrt(1.0 - _e2Wgs * sinLat * sinLat);

    final xWgs = nu * cosLat * math.cos(lonRad);
    final yWgs = nu * cosLat * math.sin(lonRad);
    final zWgs = nu * (1.0 - _e2Wgs) * sinLat;

    final ux = (xWgs - _dx) / _scale;
    final uy = (yWgs - _dy) / _scale;
    final uz = (zWgs - _dz) / _scale;

    final xBes = ux + _rz * uy - _ry * uz;
    final yBes = -_rz * ux + uy + _rx * uz;
    final zBes = _ry * ux - _rx * uy + uz;

    final lonBes = math.atan2(yBes, xBes);
    final p = math.sqrt(xBes * xBes + yBes * yBes);
    var latBes = math.atan2(zBes, p * (1.0 - _e2Bes));
    for (var i = 0; i < 10; i++) {
      final s = math.sin(latBes);
      final nuBes = _aBes / math.sqrt(1.0 - _e2Bes * s * s);
      latBes = math.atan2(zBes + _e2Bes * nuBes * s, p);
    }

    return (
      latitude: latBes * 180.0 / math.pi,
      longitude: lonBes * 180.0 / math.pi,
    );
  }

  /// Converts WGS84 `(latitude, longitude)` in degrees directly to EPSG:2097
  /// `(tmX, tmY)` in meters.
  static TmCoordinates wgs84ToTm2097(double latitude, double longitude) {
    final bessel = wgs84ToBessel(latitude, longitude);
    return besselToTm2097(bessel.latitude, bessel.longitude);
  }

  /// Projects Bessel 1841 geographic coordinates to EPSG:2097 TM meters.
  static TmCoordinates besselToTm2097(double latitude, double longitude) {
    final phi = latitude * math.pi / 180.0;
    final lam = longitude * math.pi / 180.0;

    final m = _meridionalArc(phi);
    final m0 = _meridionalArc(_originLatRad);

    final sinPhi = math.sin(phi);
    final cosPhi = math.cos(phi);
    final tanPhi = math.tan(phi);

    final n = _aBes / math.sqrt(1.0 - _e2Bes * sinPhi * sinPhi);
    final t = tanPhi * tanPhi;
    final c = _ep2Bes * cosPhi * cosPhi;
    final a = cosPhi * (lam - _originLonRad);

    final a2 = a * a;
    final a3 = a2 * a;
    final a4 = a3 * a;
    final a5 = a4 * a;
    final a6 = a5 * a;

    final tmX =
        _falseEasting +
        _scaleFactor *
            n *
            (a +
                (1.0 - t + c) * a3 / 6.0 +
                (5.0 - 18.0 * t + t * t + 72.0 * c - 58.0 * _ep2Bes) * a5 / 120.0);

    final tmY =
        _falseNorthing +
        _scaleFactor *
            (m -
                m0 +
                n *
                    tanPhi *
                    (a2 / 2.0 +
                        (5.0 - t + 9.0 * c + 4.0 * c * c) * a4 / 24.0 +
                        (61.0 - 58.0 * t + t * t + 600.0 * c - 330.0 * _ep2Bes) *
                            a6 /
                            720.0));

    return TmCoordinates(tmX: tmX, tmY: tmY);
  }

  static double _meridionalArc(double phi) {
    const e4 = _e2Bes * _e2Bes;
    const e6 = e4 * _e2Bes;
    const m0 = 1.0 - _e2Bes / 4.0 - 3.0 * e4 / 64.0 - 5.0 * e6 / 256.0;
    const m2 = 3.0 * _e2Bes / 8.0 + 3.0 * e4 / 32.0 + 45.0 * e6 / 1024.0;
    const m4 = 15.0 * e4 / 256.0 + 45.0 * e6 / 1024.0;
    const m6 = 35.0 * e6 / 3072.0;

    return _aBes *
        (m0 * phi -
            m2 * math.sin(2.0 * phi) +
            m4 * math.sin(4.0 * phi) -
            m6 * math.sin(6.0 * phi));
  }
}
