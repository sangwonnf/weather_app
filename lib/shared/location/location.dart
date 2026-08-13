import 'package:equatable/equatable.dart';

/// App-owned coordinates shared by location-aware capabilities.
class LocationCoordinates extends Equatable {
  final double latitude;
  final double longitude;

  const LocationCoordinates({
    required this.latitude,
    required this.longitude,
  });

  @override
  List<Object> get props => [latitude, longitude];
}

abstract interface class AddressedLocation {
  String get address;
  double get latitude;
  double get longitude;
}

/// A location resolved from the device or a geocoding response.
class ResolvedLocation extends Equatable implements AddressedLocation {
  final LocationCoordinates coordinates;
  @override
  final String address;
  final double? accuracy;
  final DateTime? timestamp;

  const ResolvedLocation({
    required this.coordinates,
    required this.address,
    this.accuracy,
    this.timestamp,
  });

  @override
  double get latitude => coordinates.latitude;

  @override
  double get longitude => coordinates.longitude;

  @override
  List<Object?> get props => [coordinates, address, accuracy, timestamp];
}

/// A typed result presented by the location search workflow.
class LocationSearchResult extends Equatable implements AddressedLocation {
  @override
  final String address;
  final LocationCoordinates coordinates;

  const LocationSearchResult({
    required this.address,
    required this.coordinates,
  });

  @override
  double get latitude => coordinates.latitude;

  @override
  double get longitude => coordinates.longitude;

  @override
  List<Object> get props => [address, coordinates];
}
