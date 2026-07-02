import 'package:equatable/equatable.dart';

class FavoriteLocation extends Equatable {
  final int id;
  final String name;
  final String country;
  final double latitude;
  final double longitude;
  final DateTime createdAt;
  final double? temperature;
  final String? condition;
  final String? description;
  final DateTime? lastWeatherUpdate;

  const FavoriteLocation({
    required this.id,
    required this.name,
    required this.country,
    required this.latitude,
    required this.longitude,
    required this.createdAt,
    this.temperature,
    this.condition,
    this.description,
    this.lastWeatherUpdate,
  });

  bool get hasWeatherData => temperature != null && condition != null;

  bool get isWeatherFresh {
    if (lastWeatherUpdate == null) return false;
    return DateTime.now().difference(lastWeatherUpdate!).inMinutes < 5;
  }

  String get displayName => '$name, $country';

  FavoriteLocation copyWith({
    int? id,
    String? name,
    String? country,
    double? latitude,
    double? longitude,
    DateTime? createdAt,
    double? temperature,
    String? condition,
    String? description,
    DateTime? lastWeatherUpdate,
  }) {
    return FavoriteLocation(
      id: id ?? this.id,
      name: name ?? this.name,
      country: country ?? this.country,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      createdAt: createdAt ?? this.createdAt,
      temperature: temperature ?? this.temperature,
      condition: condition ?? this.condition,
      description: description ?? this.description,
      lastWeatherUpdate: lastWeatherUpdate ?? this.lastWeatherUpdate,
    );
  }

  @override
  List<Object?> get props => [
        id,
        name,
        country,
        latitude,
        longitude,
        createdAt,
        temperature,
        condition,
        description,
        lastWeatherUpdate,
      ];
}