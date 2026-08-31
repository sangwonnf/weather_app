import 'package:equatable/equatable.dart';

class HourlyWeather extends Equatable {
  final DateTime time;
  final double temperature;
  final String condition;
  final int? precipitationProbability;
  final String? precipitationAmount;

  const HourlyWeather({
    required this.time,
    required this.temperature,
    required this.condition,
    required this.precipitationProbability,
    this.precipitationAmount,
  });

  @override
  List<Object?> get props => [
    time,
    temperature,
    condition,
    precipitationProbability,
    precipitationAmount,
  ];
}
