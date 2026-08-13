import 'package:equatable/equatable.dart';

class HourlyWeather extends Equatable {
  final DateTime time;
  final double temperature;
  final String condition;
  final int? precipitationProbability;

  const HourlyWeather({
    required this.time,
    required this.temperature,
    required this.condition,
    required this.precipitationProbability,
  });

  @override
  List<Object?> get props => [
    time,
    temperature,
    condition,
    precipitationProbability,
  ];
}
