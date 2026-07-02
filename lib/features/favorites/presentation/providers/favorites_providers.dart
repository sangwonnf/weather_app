import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/favorite_location.dart';
import '../../domain/repositories/favorites_repository.dart';
import '../../data/repositories/favorites_repository_impl.dart';
import '../../data/datasources/favorites_local_data_source.dart';
import '../../../../core/database/database_service.dart';
import '../../../../core/utils/logger_utils.dart';

part 'favorites_providers.g.dart';

/// 즐겨찾기 데이터 접근을 위한 Repository Provider
/// 
/// 로컬 데이터베이스(Isar)를 통해 즐겨찾기 데이터를 관리합니다.
/// 앱 전체에서 싱글톤으로 유지됩니다.
@Riverpod(keepAlive: true)
Future<FavoritesRepository> favoritesRepository(FavoritesRepositoryRef ref) async {
  final isar = await DatabaseService.instance;
  return FavoritesRepositoryImpl(
    localDataSource: FavoritesLocalDataSourceImpl(isar),
  );
}

///  Favorites List State Provider
/// 
///     .
/// AsyncValue  , ,    .
/// 
/// ** :**
/// -    
/// -     UI 
/// -  dispose    
@Riverpod()
class FavoritesList extends _$FavoritesList {
  ///  :  
  @override
  FutureOr<List<FavoriteLocation>> build() async {
    //        
    return _loadFavorites();
  }

  ///    
  /// 
  ///     .
  ///    .
  Future<List<FavoriteLocation>> _loadFavorites() async {
    final repository = await ref.read(favoritesRepositoryProvider.future);
    final result = await repository.getFavorites();
    
    return result.fold(
      (failure) {
        // 에러 발생 시 원본 Failure 타입을 유지하여 던지기
        LoggerUtils.error('즐겨찾기 목록 로드 실패', error: failure);
        throw failure;
      },
      (favorites) => favorites,
    );
  }

  ///    
  /// 
  ///      .
  /// UI Pull-to-refresh  .
  Future<void> refreshFavorites() async {
    state = const AsyncValue.loading();
    
    try {
      final favorites = await _loadFavorites();
      state = AsyncValue.data(favorites);
    } catch (error, stackTrace) {
      state = AsyncValue.error(error, stackTrace);
    }
  }

  ///   
  /// 
  /// [name]  (: "")
  /// [country]  (: "") 
  /// [latitude] 
  /// [longitude] 
  /// 
  /// ** :**
  /// -   (/ )   
  /// -       
  /// 
  /// ** :**
  /// -            
  Future<bool> addFavorite({
    required String name,
    required String country,
    required double latitude,
    required double longitude,
  }) async {
    try {
      //   
      final currentFavorites = state.valueOrNull ?? [];
      final isDuplicate = currentFavorites.any(
        (favorite) =>
            (favorite.latitude - latitude).abs() < 0.001 &&
            (favorite.longitude - longitude).abs() < 0.001,
      );

      if (isDuplicate) {
        throw Exception('   .');
      }

      //    
      final repository = await ref.read(favoritesRepositoryProvider.future);
      final result = await repository.addFavorite(
        name: name,
        country: country,
        latitude: latitude,
        longitude: longitude,
      );

      return result.fold(
        (failure) {
          throw Exception(failure.message);
        },
        (newFavorite) {
          //       ( )
          final updatedFavorites = [newFavorite, ...currentFavorites];
          state = AsyncValue.data(updatedFavorites);
          
          //    
          ref.invalidate(favoritesStatsProvider);
          
          return true;
        },
      );
    } catch (error, stackTrace) {
      state = AsyncValue.error(error, stackTrace);
      return false;
    }
  }

  ///   
  /// 
  /// [id]    ID
  /// 
  /// ** :**
  /// -        
  /// -       
  Future<bool> removeFavorite(int id) async {
    try {
      final repository = await ref.read(favoritesRepositoryProvider.future);
      final result = await repository.removeFavorite(id);

      return result.fold(
        (failure) {
          throw Exception(failure.message);
        },
        (_) {
          //      
          final currentFavorites = state.valueOrNull ?? [];
          final updatedFavorites = currentFavorites
              .where((favorite) => favorite.id != id)
              .toList();
          
          state = AsyncValue.data(updatedFavorites);
          
          //    
          ref.invalidate(favoritesStatsProvider);
          
          return true;
        },
      );
    } catch (error, stackTrace) {
      state = AsyncValue.error(error, stackTrace);
      return false;
    }
  }

  ///      
  /// 
  /// [id]    ID
  /// [temperature] 
  /// [condition]  
  /// [description]  
  /// 
  /// ** :**
  /// -     
  /// -     
  Future<void> updateWeatherInfo({
    required int id,
    required double temperature,
    required String condition,
    required String description,
  }) async {
    final currentFavorites = state.valueOrNull ?? [];
    final updatedFavorites = currentFavorites.map((favorite) {
      if (favorite.id == id) {
        return favorite.copyWith(
          temperature: temperature,
          condition: condition,
          description: description,
          lastWeatherUpdate: DateTime.now(),
        );
      }
      return favorite;
    }).toList();

    state = AsyncValue.data(updatedFavorites);
  }

  ///    
  /// 
  ///       .
  Future<bool> clearAllFavorites() async {
    try {
      final currentFavorites = state.valueOrNull ?? [];
      
      //    
      for (final favorite in currentFavorites) {
        await removeFavorite(favorite.id);
      }
      
      return true;
    } catch (error) {
      return false;
    }
  }
}

///  Favorites Statistics Provider
/// 
///     .
/// ( ,    ,    )
@Riverpod()
FavoritesStats favoritesStats(FavoritesStatsRef ref) {
  final favoritesAsync = ref.watch(favoritesListProvider);
  
  return favoritesAsync.when(
    data: (favorites) {
      final totalCount = favorites.length;
      final withWeatherCount = favorites.where((f) => f.hasWeatherData).length;
      final recentFavorite = favorites.isNotEmpty ? favorites.first : null;
      
      return FavoritesStats(
        totalCount: totalCount,
        withWeatherCount: withWeatherCount,
        recentFavorite: recentFavorite,
        lastUpdated: DateTime.now(),
      );
    },
    loading: () => FavoritesStats(),
    error: (_, __) => FavoritesStats(),
  );
}

///  Favorites Search Provider
/// 
///     .
/// ,    .
@Riverpod()
class FavoritesSearch extends _$FavoritesSearch {
  @override
  String build() {
    return '';
  }

  ///   
  void setSearchQuery(String query) {
    state = query;
  }

  ///   
  void clearSearch() {
    state = '';
  }
}

///  Filtered Favorites Provider
/// 
///      .
///     .
@Riverpod()
List<FavoriteLocation> filteredFavorites(FilteredFavoritesRef ref) {
  final favoritesAsync = ref.watch(favoritesListProvider);
  final searchQuery = ref.watch(favoritesSearchProvider);
  
  return favoritesAsync.when(
    data: (favorites) {
      if (searchQuery.isEmpty) {
        return favorites;
      }
      
      final lowercaseQuery = searchQuery.toLowerCase();
      return favorites.where((favorite) {
        return favorite.name.toLowerCase().contains(lowercaseQuery) ||
               favorite.country.toLowerCase().contains(lowercaseQuery);
      }).toList();
    },
    loading: () => [],
    error: (_, __) => [],
  );
}

///  Top Favorites Provider
/// 
///      .
/// (    ,      )
@Riverpod()
List<FavoriteLocation> topFavorites(TopFavoritesRef ref) {
  final favoritesAsync = ref.watch(favoritesListProvider);
  
  return favoritesAsync.when(
    data: (favorites) {
      //  5   
      return favorites.take(5).toList();
    },
    loading: () => [],
    error: (_, __) => [],
  );
}

///  Favorites with Weather Provider
/// 
///      .
///     .
@Riverpod()
List<FavoriteLocation> favoritesWithWeather(FavoritesWithWeatherRef ref) {
  final favoritesAsync = ref.watch(favoritesListProvider);
  
  return favoritesAsync.when(
    data: (favorites) {
      return favorites.where((favorite) => favorite.hasWeatherData).toList();
    },
    loading: () => [],
    error: (_, __) => [],
  );
}

///    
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
  }) : lastUpdated = lastUpdated ?? DateTime(2024);

  ///     (0.0 ~ 1.0)
  double get weatherCoverageRatio {
    if (totalCount == 0) return 0.0;
    return withWeatherCount / totalCount;
  }

  ///     (0 ~ 100)
  int get weatherCoveragePercentage {
    return (weatherCoverageRatio * 100).round();
  }

  ///   
  bool get isEmpty => totalCount == 0;

  ///      (: 20 )
  bool get isAtMaxCapacity => totalCount >= 20;

  @override
  String toString() {
    return 'FavoritesStats(total: $totalCount, withWeather: $withWeatherCount, coverage: $weatherCoveragePercentage%)';
  }
}