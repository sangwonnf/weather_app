import '../entities/air_quality.dart';

/// Domain port for fetching local air quality observations.
abstract class AirQualityPort {
  Future<AirQuality> getAirQuality({
    required double latitude,
    required double longitude,
    String? address,
  });
}
