// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'favorites_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$favoritesRepositoryHash() =>
    r'b2e52b49cc8821011db0da8f75fbd2097155d64c';

/// 즐겨찾기 데이터 접근을 위한 Repository Provider
///
/// 로컬 데이터베이스(Isar)를 통해 즐겨찾기 데이터를 관리합니다.
/// 앱 전체에서 싱글톤으로 유지됩니다.
///
/// Copied from [favoritesRepository].
@ProviderFor(favoritesRepository)
final favoritesRepositoryProvider =
    FutureProvider<FavoritesRepository>.internal(
  favoritesRepository,
  name: r'favoritesRepositoryProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$favoritesRepositoryHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef FavoritesRepositoryRef = FutureProviderRef<FavoritesRepository>;
String _$favoritesStatsHash() => r'68b2ee4cad6703725079978a01d7b18d1acbfb84';

///  Favorites Statistics Provider
///
///     .
/// ( ,    ,    )
///
/// Copied from [favoritesStats].
@ProviderFor(favoritesStats)
final favoritesStatsProvider = AutoDisposeProvider<FavoritesStats>.internal(
  favoritesStats,
  name: r'favoritesStatsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$favoritesStatsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef FavoritesStatsRef = AutoDisposeProviderRef<FavoritesStats>;
String _$filteredFavoritesHash() => r'f5d143effc06ae4d9adbdb0e030017de97677efa';

///  Filtered Favorites Provider
///
///      .
///     .
///
/// Copied from [filteredFavorites].
@ProviderFor(filteredFavorites)
final filteredFavoritesProvider =
    AutoDisposeProvider<List<FavoriteLocation>>.internal(
  filteredFavorites,
  name: r'filteredFavoritesProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$filteredFavoritesHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef FilteredFavoritesRef = AutoDisposeProviderRef<List<FavoriteLocation>>;
String _$topFavoritesHash() => r'32e351995d75e1cf4c79e910cb60dfdd410959a2';

///  Top Favorites Provider
///
///      .
/// (    ,      )
///
/// Copied from [topFavorites].
@ProviderFor(topFavorites)
final topFavoritesProvider =
    AutoDisposeProvider<List<FavoriteLocation>>.internal(
  topFavorites,
  name: r'topFavoritesProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$topFavoritesHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef TopFavoritesRef = AutoDisposeProviderRef<List<FavoriteLocation>>;
String _$favoritesWithWeatherHash() =>
    r'e3a0f98cd1a5ee828f799bd5c15851b503cde66e';

///  Favorites with Weather Provider
///
///      .
///     .
///
/// Copied from [favoritesWithWeather].
@ProviderFor(favoritesWithWeather)
final favoritesWithWeatherProvider =
    AutoDisposeProvider<List<FavoriteLocation>>.internal(
  favoritesWithWeather,
  name: r'favoritesWithWeatherProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$favoritesWithWeatherHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef FavoritesWithWeatherRef
    = AutoDisposeProviderRef<List<FavoriteLocation>>;
String _$favoritesListHash() => r'940e8c61e19b67bb605faf8f5d8dbf39f49ee5fd';

///  Favorites List State Provider
///
///     .
/// AsyncValue  , ,    .
///
/// ** :**
/// -
/// -     UI
/// -  dispose
///
/// Copied from [FavoritesList].
@ProviderFor(FavoritesList)
final favoritesListProvider = AutoDisposeAsyncNotifierProvider<FavoritesList,
    List<FavoriteLocation>>.internal(
  FavoritesList.new,
  name: r'favoritesListProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$favoritesListHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$FavoritesList = AutoDisposeAsyncNotifier<List<FavoriteLocation>>;
String _$favoritesSearchHash() => r'9b739e2068da97302203692a56bae02529f47fc7';

///  Favorites Search Provider
///
///     .
/// ,    .
///
/// Copied from [FavoritesSearch].
@ProviderFor(FavoritesSearch)
final favoritesSearchProvider =
    AutoDisposeNotifierProvider<FavoritesSearch, String>.internal(
  FavoritesSearch.new,
  name: r'favoritesSearchProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$favoritesSearchHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$FavoritesSearch = AutoDisposeNotifier<String>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
