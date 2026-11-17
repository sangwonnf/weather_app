import 'package:equatable/equatable.dart';

enum WeatherWarningSeverity { advisory, warning, unknown }

enum WeatherWarningKind {
  heavyRain,
  heavySnow,
  strongWind,
  heatWave,
  coldWave,
  yellowDust,
  typhoon,
  stormSurge,
  dry,
  other,
}

/// Lightweight typed weather alert model for Phase 3 warning banner readiness.
class WeatherWarning extends Equatable {
  final String title;
  final WeatherWarningKind kind;
  final WeatherWarningSeverity severity;
  final DateTime? issuedAt;
  final String? areaName;

  const WeatherWarning({
    required this.title,
    this.kind = WeatherWarningKind.other,
    this.severity = WeatherWarningSeverity.unknown,
    this.issuedAt,
    this.areaName,
  });

  @override
  List<Object?> get props => [title, kind, severity, issuedAt, areaName];
}
