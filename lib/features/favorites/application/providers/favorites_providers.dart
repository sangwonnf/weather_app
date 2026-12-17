import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../shared/theme/atmospheric_scene.dart';
import '../../domain/entities/favorite_location.dart';
import '../../domain/repositories/favorites_repository.dart';
import '../ports/location_search_port.dart';

part 'favorites_providers.g.dart';

/// Composition token. The app bootstrap supplies the concrete repository.
final favoritesRepositoryProvider = FutureProvider<FavoritesRepository>((ref) {
  throw StateError('FavoritesRepository has not been configured.');
});

/// Composition token for the external location-search capability.
final locationSearchPortProvider = Provider<LocationSearchPort>((ref) {
  throw StateError('LocationSearchPort has not been configured.');
});

/// Read-only atmospheric scene token overridden by app composition from the
/// active weather scene. Returns `null` before weather loads or in isolated
/// tests, allowing the presentation layer to use a natural theme fallback.
final favoritesAmbientSceneProvider = Provider<AtmosphericSceneState?>((ref) {
  return null;
});

/// Session-scoped recent location searches owned by the favorites feature.
class RecentLocationSearchesNotifier extends Notifier<List<String>> {
  static const int maxHistoryCount = 6;

  @override
  List<String> build() => const [];

  void addSearch(String query) {
    final normalized = query.trim();
    if (normalized.length < 2) return;
    final updated = [
      normalized,
      ...state.where((item) => item != normalized),
    ];
    state = updated.length > maxHistoryCount
        ? updated.sublist(0, maxHistoryCount)
        : updated;
  }

  void removeSearch(String query) {
    state = state.where((item) => item != query).toList();
  }

  void clear() {
    state = const [];
  }
}

final recentLocationSearchesProvider =
    NotifierProvider<RecentLocationSearchesNotifier, List<String>>(
      RecentLocationSearchesNotifier.new,
    );

@Riverpod()
class FavoritesList extends _$FavoritesList {
  bool _disposed = false;

  @override
  FutureOr<List<FavoriteLocation>> build() {
    _disposed = false;
    ref.onDispose(() => _disposed = true);
    return _loadFavorites();
  }

  Future<List<FavoriteLocation>> _loadFavorites() async {
    final repository = await ref.read(favoritesRepositoryProvider.future);
    final result = await repository.getFavorites();
    return result.fold((failure) => throw failure, (favorites) => favorites);
  }

  Future<void> refreshFavorites() async {
    if (_disposed) return;
    state = const AsyncValue.loading();
    try {
      final loaded = await _loadFavorites();
      if (_disposed) return;
      state = AsyncValue.data(loaded);
    } catch (error, stackTrace) {
      if (_disposed) return;
      state = AsyncValue.error(error, stackTrace);
    }
  }

  Future<bool> addFavorite({
    required String name,
    required String country,
    required double latitude,
    required double longitude,
  }) async {
    final existingLoaded = state.valueOrNull;
    final normalizedName = name.trim();
    try {
      final currentFavorites = existingLoaded ?? await _loadFavorites();
      final isDuplicate = currentFavorites.any(
        (favorite) =>
            favorite.name.trim() == normalizedName ||
            ((favorite.latitude - latitude).abs() < 0.001 &&
                (favorite.longitude - longitude).abs() < 0.001),
      );
      if (isDuplicate) return false;

      final repository = await ref.read(favoritesRepositoryProvider.future);
      final result = await repository.addFavorite(
        name: normalizedName,
        country: country,
        latitude: latitude,
        longitude: longitude,
      );

      return result.fold(
        (failure) {
          throw failure;
        },
        (newFavorite) {
          if (!_disposed) {
            state = AsyncValue.data([newFavorite, ...currentFavorites]);
          }
          return true;
        },
      );
    } catch (error, stackTrace) {
      if (existingLoaded == null && !_disposed) {
        state = AsyncValue.error(error, stackTrace);
      }
      return false;
    }
  }

  Future<bool> removeFavorite(int id) async {
    final existingLoaded = state.valueOrNull;
    try {
      final currentFavorites = existingLoaded ?? await _loadFavorites();
      final repository = await ref.read(favoritesRepositoryProvider.future);
      final result = await repository.removeFavorite(id);
      return result.fold(
        (failure) {
          throw failure;
        },
        (_) {
          if (!_disposed) {
            state = AsyncValue.data(
              currentFavorites.where((favorite) => favorite.id != id).toList(),
            );
          }
          return true;
        },
      );
    } catch (error, stackTrace) {
      if (existingLoaded == null && !_disposed) {
        state = AsyncValue.error(error, stackTrace);
      }
      return false;
    }
  }

  Future<void> updateWeatherInfo({
    required int id,
    required double temperature,
    required String condition,
    required String description,
  }) async {
    final repository = await ref.read(favoritesRepositoryProvider.future);
    final result = await repository.updateFavoriteWeather(
      id: id,
      temperature: temperature,
      condition: condition,
      description: description,
    );
    result.fold(
      (failure) => throw failure,
      (updatedFavorite) {
        if (_disposed) return;
        final currentFavorites = state.valueOrNull ?? const [];
        state = AsyncValue.data([
          for (final favorite in currentFavorites)
            if (favorite.id == id) updatedFavorite else favorite,
        ]);
      },
    );
  }

  Future<bool> clearAllFavorites() async {
    final currentFavorites = [...(state.valueOrNull ?? const [])];
    for (final favorite in currentFavorites) {
      if (!await removeFavorite(favorite.id)) return false;
    }
    return true;
  }
}

@Riverpod()
FavoritesStats favoritesStats(FavoritesStatsRef ref) {
  final favoritesAsync = ref.watch(favoritesListProvider);
  return favoritesAsync.when(
    data: (favorites) => FavoritesStats(
      totalCount: favorites.length,
      withWeatherCount: favorites.where((favorite) => favorite.hasWeatherData).length,
      recentFavorite: favorites.isNotEmpty ? favorites.first : null,
    ),
    loading: FavoritesStats.new,
    error: (_, __) => FavoritesStats(),
  );
}

@Riverpod()
class FavoritesSearch extends _$FavoritesSearch {
  @override
  String build() => '';

  void setSearchQuery(String query) => state = query;

  void clearSearch() => state = '';
}

@Riverpod()
List<FavoriteLocation> filteredFavorites(FilteredFavoritesRef ref) {
  final favoritesAsync = ref.watch(favoritesListProvider);
  final query = ref.watch(favoritesSearchProvider).trim().toLowerCase();
  return favoritesAsync.when(
    data: (favorites) => query.isEmpty
        ? favorites
        : favorites
              .where(
                (favorite) =>
                    favorite.name.toLowerCase().contains(query) ||
                    favorite.country.toLowerCase().contains(query),
              )
              .toList(),
    loading: () => const [],
    error: (_, __) => const [],
  );
}

@Riverpod()
List<FavoriteLocation> topFavorites(TopFavoritesRef ref) {
  return ref.watch(favoritesListProvider).valueOrNull?.take(5).toList() ?? const [];
}

@Riverpod()
List<FavoriteLocation> favoritesWithWeather(FavoritesWithWeatherRef ref) {
  return ref
          .watch(favoritesListProvider)
          .valueOrNull
          ?.where((favorite) => favorite.hasWeatherData)
          .toList() ??
      const [];
}

class FavoritesStats {
  final int totalCount;
  final int withWeatherCount;
  final FavoriteLocation? recentFavorite;
  final DateTime lastUpdated;

  FavoritesStats({
    this.totalCount = 0,
    this.withWeatherCount = 0,
    this.recentFavorite,
    DateTime? lastUpdated,
  }) : lastUpdated = lastUpdated ?? DateTime.now();

  double get weatherCoverageRatio {
    if (totalCount == 0) return 0;
    return withWeatherCount / totalCount;
  }

  int get weatherCoveragePercentage => (weatherCoverageRatio * 100).round();

  bool get isEmpty => totalCount == 0;

  bool get isAtMaxCapacity => totalCount >= 20;

  @override
  String toString() {
    return 'FavoritesStats(total: $totalCount, withWeather: $withWeatherCount, '
        'coverage: $weatherCoveragePercentage%)';
  }
}
