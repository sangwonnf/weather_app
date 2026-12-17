import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/favorites/application/ports/location_search_port.dart';
import '../../features/favorites/application/providers/favorites_providers.dart';
import '../../features/favorites/data/database/favorites_database.dart';
import '../../features/favorites/data/datasources/favorites_local_data_source.dart';
import '../../features/favorites/data/repositories/favorites_repository_impl.dart';
import '../../features/weather/application/providers/weather_providers.dart';
import '../../features/weather/application/weather_scene_resolver.dart';
import '../../features/weather/data/repositories/weather_repository_impl.dart';
import '../../features/weather/data/services/air_korea_service.dart';
import '../../features/weather/data/services/kma_uv_index_service.dart';
import '../../features/weather/data/services/kma_warning_service.dart';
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

final airQualityServiceProvider = Provider<AirKoreaService>((ref) {
  final service = AirKoreaService();
  ref.onDispose(service.dispose);
  return service;
});

final kmaWarningServiceProvider = Provider<KmaWarningService>((ref) {
  final service = KmaWarningService();
  ref.onDispose(service.dispose);
  return service;
});

final kmaUvIndexServiceProvider = Provider<KmaUvIndexService>((ref) {
  final service = KmaUvIndexService();
  ref.onDispose(service.dispose);
  return service;
});

final appProviderOverrides = <Override>[
  airQualityPortProvider.overrideWith((ref) {
    return ref.watch(airQualityServiceProvider);
  }),
  weatherRepositoryProvider.overrideWith((ref) {
    final locationService = ref.watch(locationServiceProvider);
    final airQualityPort = ref.watch(airQualityPortProvider);
    final warningService = ref.watch(kmaWarningServiceProvider);
    final uvIndexService = ref.watch(kmaUvIndexServiceProvider);
    return WeatherRepositoryImpl(
      locationService: locationService,
      weatherService: RealWeatherService(
        locationService: locationService,
        airQualityPort: airQualityPort,
        warningService: warningService,
        uvIndexService: uvIndexService,
      ),
    );
  }),
  weatherRadarPortProvider.overrideWith((ref) => KoreaRadarService()),
  openAppSettingsProvider.overrideWith(
    (ref) => ref.watch(locationServiceProvider).openAppSettings,
  ),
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
  favoritesAmbientSceneProvider.overrideWith((ref) {
    final weather = ref.watch(currentWeatherProvider).valueOrNull;
    if (weather == null) return null;
    return resolveAtmosphericScene(weather);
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
