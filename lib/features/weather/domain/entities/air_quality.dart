import 'package:equatable/equatable.dart';

/// Ministry of Environment 1-hour air quality grade levels.
enum AirQualityGrade {
  good,
  moderate,
  bad,
  veryBad,
  unavailable;

  int get severity => switch (this) {
    AirQualityGrade.good => 1,
    AirQualityGrade.moderate => 2,
    AirQualityGrade.bad => 3,
    AirQualityGrade.veryBad => 4,
    AirQualityGrade.unavailable => 0,
  };
}

/// Typed air quality observation from AirKorea.
class AirQuality extends Equatable {
  final int? pm10;
  final int? pm25;
  final AirQualityGrade pm10Grade;
  final AirQualityGrade pm25Grade;
  final AirQualityGrade overallGrade;
  final String? stationName;

  /// Distance from the requested point to [stationName], when known.
  final double? stationDistanceKm;
  final DateTime? measuredAt;
  final bool isStale;

  const AirQuality({
    this.pm10,
    this.pm25,
    this.pm10Grade = AirQualityGrade.unavailable,
    this.pm25Grade = AirQualityGrade.unavailable,
    this.overallGrade = AirQualityGrade.unavailable,
    this.stationName,
    this.stationDistanceKm,
    this.measuredAt,
    this.isStale = false,
  });

  const AirQuality.unavailable({
    this.stationName,
    this.stationDistanceKm,
    this.measuredAt,
    this.isStale = false,
  }) : pm10 = null,
       pm25 = null,
       pm10Grade = AirQualityGrade.unavailable,
       pm25Grade = AirQualityGrade.unavailable,
       overallGrade = AirQualityGrade.unavailable;

  factory AirQuality.fromMeasurements({
    int? pm10,
    int? pm25,
    String? pm10Grade1hCode,
    String? pm25Grade1hCode,
    String? stationName,
    double? stationDistanceKm,
    DateTime? measuredAt,
    bool isStale = false,
  }) {
    final validPm10 = pm10 != null && pm10 >= 0 ? pm10 : null;
    final validPm25 = pm25 != null && pm25 >= 0 ? pm25 : null;
    final pm10Grade = validPm10 == null
        ? AirQualityGrade.unavailable
        : (gradeFromCode(pm10Grade1hCode) ?? gradeForPm10(validPm10));
    final pm25Grade = validPm25 == null
        ? AirQualityGrade.unavailable
        : (gradeFromCode(pm25Grade1hCode) ?? gradeForPm25(validPm25));
    final overallGrade = resolveOverallGrade(pm10Grade, pm25Grade);

    return AirQuality(
      pm10: validPm10,
      pm25: validPm25,
      pm10Grade: pm10Grade,
      pm25Grade: pm25Grade,
      overallGrade: overallGrade,
      stationName: stationName,
      stationDistanceKm: stationDistanceKm,
      measuredAt: measuredAt,
      isStale: isStale,
    );
  }

  bool get isAvailable => overallGrade != AirQualityGrade.unavailable;

  static AirQualityGrade? gradeFromCode(String? code) {
    switch (code?.trim()) {
      case '1':
        return AirQualityGrade.good;
      case '2':
        return AirQualityGrade.moderate;
      case '3':
        return AirQualityGrade.bad;
      case '4':
        return AirQualityGrade.veryBad;
      default:
        return null;
    }
  }

  /// Ministry of Environment 1h PM10 thresholds (ug/m^3):
  /// 0~30 good, 31~80 moderate, 81~150 bad, >=151 veryBad.
  static AirQualityGrade gradeForPm10(int? value) {
    if (value == null || value < 0) return AirQualityGrade.unavailable;
    if (value <= 30) return AirQualityGrade.good;
    if (value <= 80) return AirQualityGrade.moderate;
    if (value <= 150) return AirQualityGrade.bad;
    return AirQualityGrade.veryBad;
  }

  /// Ministry of Environment 1h PM2.5 thresholds (ug/m^3):
  /// 0~15 good, 16~35 moderate, 36~75 bad, >=76 veryBad.
  static AirQualityGrade gradeForPm25(int? value) {
    if (value == null || value < 0) return AirQualityGrade.unavailable;
    if (value <= 15) return AirQualityGrade.good;
    if (value <= 35) return AirQualityGrade.moderate;
    if (value <= 75) return AirQualityGrade.bad;
    return AirQualityGrade.veryBad;
  }

  static AirQualityGrade resolveOverallGrade(
    AirQualityGrade pm10Grade,
    AirQualityGrade pm25Grade,
  ) {
    if (pm10Grade == AirQualityGrade.unavailable) return pm25Grade;
    if (pm25Grade == AirQualityGrade.unavailable) return pm10Grade;
    return pm10Grade.severity >= pm25Grade.severity ? pm10Grade : pm25Grade;
  }

  AirQuality copyWith({
    int? pm10,
    int? pm25,
    AirQualityGrade? pm10Grade,
    AirQualityGrade? pm25Grade,
    AirQualityGrade? overallGrade,
    String? stationName,
    double? stationDistanceKm,
    DateTime? measuredAt,
    bool? isStale,
  }) {
    return AirQuality(
      pm10: pm10 ?? this.pm10,
      pm25: pm25 ?? this.pm25,
      pm10Grade: pm10Grade ?? this.pm10Grade,
      pm25Grade: pm25Grade ?? this.pm25Grade,
      overallGrade: overallGrade ?? this.overallGrade,
      stationName: stationName ?? this.stationName,
      stationDistanceKm: stationDistanceKm ?? this.stationDistanceKm,
      measuredAt: measuredAt ?? this.measuredAt,
      isStale: isStale ?? this.isStale,
    );
  }

  @override
  List<Object?> get props => [
    pm10,
    pm25,
    pm10Grade,
    pm25Grade,
    overallGrade,
    stationName,
    stationDistanceKm,
    measuredAt,
    isStale,
  ];
}
