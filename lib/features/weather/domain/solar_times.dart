import 'dart:math' as math;

/// Horizontal coordinates of the Sun in radians.
///
/// [azimuthRadians] uses the SunCalc convention: `0` is South, `-pi/2` is East,
/// and `+pi/2` is West.
class SolarPosition {
  final double altitudeRadians;
  final double azimuthRadians;

  const SolarPosition({
    required this.altitudeRadians,
    required this.azimuthRadians,
  });
}

/// Horizontal coordinates and sky orientation of the Moon in radians.
///
/// [azimuthRadians] uses the SunCalc convention: `0` is South, `-pi/2` is East,
/// and `+pi/2` is West. [parallacticAngleRadians] tilts the lunar north pole
/// relative to local zenith so crescent/quarter limbs face the horizon naturally.
class LunarPosition {
  final double altitudeRadians;
  final double azimuthRadians;
  final double parallacticAngleRadians;

  const LunarPosition({
    required this.altitudeRadians,
    required this.azimuthRadians,
    required this.parallacticAngleRadians,
  });
}

/// Sunrise, sunset, and solar/lunar sky positions for a geographic coordinate.
///
/// KMA short-range forecast does not include solar or lunar geometry. These
/// values are derived locally with NOAA/SunCalc/Meeus equations.
abstract final class SolarTimes {
  static const _j1970 = 2440588.0;
  static const _j2000 = 2451545.0;
  static const _j0 = 0.0009;
  static const _rad = math.pi / 180;
  static const _obliquity = 23.4397 * _rad;
  static const _officialZenith = -0.833 * _rad;
  static const _msPerDay = 86400000.0;

  /// Returns local sunrise/sunset, or null in polar day/night.
  static ({DateTime sunrise, DateTime sunset})? forDate({
    required DateTime date,
    required double latitude,
    required double longitude,
  }) {
    final lw = -longitude * _rad;
    final phi = latitude * _rad;
    final noonUtc = DateTime.utc(date.year, date.month, date.day, 12);
    final d = _toDays(noonUtc);
    final n = _julianCycle(d, lw);
    final ds = _approxTransit(0, lw, n);
    final meanAnomaly = _solarMeanAnomaly(ds);
    final ecliptic = _eclipticLongitude(meanAnomaly);
    final declination = _declination(ecliptic);
    final jNoon = _solarTransitJ(ds, meanAnomaly, ecliptic);

    final hourAngle = _hourAngle(_officialZenith, phi, declination);
    if (hourAngle.isNaN) return null;

    final jSet = _solarTransitJ(
      _approxTransit(hourAngle, lw, n),
      meanAnomaly,
      ecliptic,
    );
    final jRise = jNoon - (jSet - jNoon);

    return (
      sunrise: _fromJulian(jRise).toLocal(),
      sunset: _fromJulian(jSet).toLocal(),
    );
  }

  /// Horizontal solar position (altitude & azimuth) in radians.
  static SolarPosition sunPosition({
    required DateTime time,
    required double latitude,
    required double longitude,
  }) {
    final lw = -longitude * _rad;
    final phi = latitude * _rad;
    final d = _toDays(time.toUtc());
    final meanAnomaly = _solarMeanAnomaly(d);
    final ecliptic = _eclipticLongitude(meanAnomaly);
    final declination = _declination(ecliptic);
    final rightAscension = math.atan2(
      math.sin(ecliptic) * math.cos(_obliquity),
      math.cos(ecliptic),
    );
    final hourAngle = _siderealTime(d, lw) - rightAscension;
    return SolarPosition(
      altitudeRadians: _altitude(hourAngle, phi, declination),
      azimuthRadians: _azimuth(hourAngle, phi, declination),
    );
  }

  /// Solar elevation in radians. Night is zero or negative.
  static double elevationRadians({
    required DateTime time,
    required double latitude,
    required double longitude,
  }) {
    return sunPosition(
      time: time,
      latitude: latitude,
      longitude: longitude,
    ).altitudeRadians;
  }

  /// Horizontal lunar position (altitude, azimuth, parallactic angle) in radians.
  ///
  /// Uses Meeus/SunCalc geocentric ecliptic equations (~0.3 deg accuracy).
  static LunarPosition moonPosition({
    required DateTime time,
    required double latitude,
    required double longitude,
  }) {
    final lw = -longitude * _rad;
    final phi = latitude * _rad;
    final d = _toDays(time.toUtc());

    final l = (218.316 + 13.176396 * d) * _rad;
    final m = (134.963 + 13.064993 * d) * _rad;
    final f = (93.272 + 13.229350 * d) * _rad;

    final eclipticLon = l + 6.289 * _rad * math.sin(m);
    final eclipticLat = 5.128 * _rad * math.sin(f);

    final rightAscension = math.atan2(
      math.sin(eclipticLon) * math.cos(_obliquity) -
          math.tan(eclipticLat) * math.sin(_obliquity),
      math.cos(eclipticLon),
    );
    final declination = math.asin(
      math.sin(eclipticLat) * math.cos(_obliquity) +
          math.cos(eclipticLat) * math.sin(_obliquity) * math.sin(eclipticLon),
    );

    final hourAngle = _siderealTime(d, lw) - rightAscension;
    final altitude = _altitude(hourAngle, phi, declination);
    final azimuth = _azimuth(hourAngle, phi, declination);
    final parallacticAngle = math.atan2(
      math.sin(hourAngle),
      math.tan(phi) * math.cos(declination) - math.sin(declination) * math.cos(hourAngle),
    );

    return LunarPosition(
      altitudeRadians: altitude,
      azimuthRadians: azimuth,
      parallacticAngleRadians: parallacticAngle,
    );
  }

  static double _siderealTime(double d, double lw) {
    return (280.16 + 360.9856235 * d) * _rad - lw;
  }

  static double _altitude(double hourAngle, double phi, double declination) {
    final sinAlt =
        (math.sin(phi) * math.sin(declination) +
                math.cos(phi) * math.cos(declination) * math.cos(hourAngle))
            .clamp(-1.0, 1.0);
    return math.asin(sinAlt);
  }

  static double _azimuth(double hourAngle, double phi, double declination) {
    return math.atan2(
      math.sin(hourAngle),
      math.cos(hourAngle) * math.sin(phi) - math.tan(declination) * math.cos(phi),
    );
  }

  static double _toJulian(DateTime date) {
    return date.toUtc().millisecondsSinceEpoch / _msPerDay - 0.5 + _j1970;
  }

  static DateTime _fromJulian(double julian) {
    final millis = ((julian + 0.5 - _j1970) * _msPerDay).round();
    return DateTime.fromMillisecondsSinceEpoch(millis, isUtc: true);
  }

  static double _toDays(DateTime date) => _toJulian(date) - _j2000;

  static double _julianCycle(double d, double lw) {
    return (d - _j0 - lw / (2 * math.pi)).roundToDouble();
  }

  static double _approxTransit(double hourAngle, double lw, double n) {
    return _j0 + (hourAngle + lw) / (2 * math.pi) + n;
  }

  static double _solarMeanAnomaly(double d) {
    return (357.5291 + 0.98560028 * d) * math.pi / 180;
  }

  static double _eclipticLongitude(double meanAnomaly) {
    final center =
        (1.9148 * math.sin(meanAnomaly) +
            0.02 * math.sin(2 * meanAnomaly) +
            0.0003 * math.sin(3 * meanAnomaly)) *
        math.pi /
        180;
    const perihelion = 102.9372 * math.pi / 180;
    return meanAnomaly + center + perihelion + math.pi;
  }

  static double _declination(double eclipticLongitude) {
    return math.asin(math.sin(eclipticLongitude) * math.sin(_obliquity));
  }

  static double _solarTransitJ(double ds, double meanAnomaly, double ecliptic) {
    return _j2000 + ds + 0.0053 * math.sin(meanAnomaly) - 0.0069 * math.sin(2 * ecliptic);
  }

  static double _hourAngle(double angle, double phi, double declination) {
    final cosHa =
        (math.sin(angle) - math.sin(phi) * math.sin(declination)) /
        (math.cos(phi) * math.cos(declination));
    if (cosHa < -1 || cosHa > 1) return double.nan;
    return math.acos(cosHa);
  }
}
