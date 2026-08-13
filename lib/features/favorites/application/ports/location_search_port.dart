import '../../../../shared/location/location.dart';

/// Feature-owned capability used by the favorite-location search screen.
abstract interface class LocationSearchPort {
  Future<List<LocationSearchResult>> search(String query);
}
