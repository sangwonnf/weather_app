import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/favorites/application/ports/location_search_port.dart';
import '../../features/favorites/application/providers/favorites_providers.dart';
import '../../features/favorites/data/database/favorites_database.dart';
import '../../features/favorites/data/datasources/favorites_local_data_source.dart';
import '../../features/favorites/data/repositories/favorites_repository_impl.dart';
import '../../features/weather/application/providers/weather_providers.dart';
import '../../features/weather/data/repositories/weather_repository_impl.dart';
import '../../features/weather/data/services/korea_radar_service.dart';
import '../../features/weather/data/services/location_service.dart';
import '../../features/weather/data/services/real_weather_service.dart';
import '../../shared/location/location.dart';

/// Concrete dependency wiring owned by the application composition root.
final locationServiceProvider = Provider<LocationService>((ref) {
  final service = LocationService();
  ref.onDispose(service.dispose);
  return service;
});

final appProviderOverrides = <Override>[
  weatherRepositoryProvider.overrideWith((ref) {
    final locationService = ref.watch(locationServiceProvider);
    return WeatherRepositoryImpl(
      locationService: locationService,
      weatherService: RealWeatherService(locationService: locationService),
    );
  }),
  weatherRadarPortProvider.overrideWith((ref) => KoreaRadarService()),
  favoritesRepositoryProvider.overrideWith((ref) async {
    ref.onDispose(() {
      unawaited(FavoritesDatabase.close());
    });
    final database = await FavoritesDatabase.instance;
    return FavoritesRepositoryImpl(
      localDataSource: FavoritesLocalDataSourceImpl(database),
    );
  }),
  locationSearchPortProvider.overrideWith((ref) {
    return _LocationSearchAdapter(ref.watch(locationServiceProvider));
  }),
];

class _LocationSearchAdapter implements LocationSearchPort {
  final LocationService _service;

  const _LocationSearchAdapter(this._service);

  @override
  Future<List<LocationSearchResult>> search(String query) {
    return _service.searchAddresses(query);
  }
}
