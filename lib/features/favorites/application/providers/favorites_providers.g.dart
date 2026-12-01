// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'favorites_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$favoritesStatsHash() => r'80c1289323a202d3f019448e99c47fdc122d3b79';

/// See also [favoritesStats].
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

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
typedef FavoritesStatsRef = AutoDisposeProviderRef<FavoritesStats>;
String _$filteredFavoritesHash() => r'78364b42facbffe8176789816a9606d0b2c34d0a';

/// See also [filteredFavorites].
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

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
typedef FilteredFavoritesRef = AutoDisposeProviderRef<List<FavoriteLocation>>;
String _$topFavoritesHash() => r'8b1c9c55483614a4d9a7269084910c46b49f2392';

/// See also [topFavorites].
@ProviderFor(topFavorites)
final topFavoritesProvider =
    AutoDisposeProvider<List<FavoriteLocation>>.internal(
      topFavorites,
      name: r'topFavoritesProvider',
      debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
          ? null
          : _$topFavoritesHash,
      dependencies: null,
      allTransitiveDependencies: null,
    );

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
typedef TopFavoritesRef = AutoDisposeProviderRef<List<FavoriteLocation>>;
String _$favoritesWithWeatherHash() =>
    r'f196a38c243210f254d4f8a2bd4393dc101c57ea';

/// See also [favoritesWithWeather].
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

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
typedef FavoritesWithWeatherRef =
    AutoDisposeProviderRef<List<FavoriteLocation>>;
String _$favoritesListHash() => r'545ede5c8709d9998300918a53a50bbea802d942';

/// See also [FavoritesList].
@ProviderFor(FavoritesList)
final favoritesListProvider =
    AutoDisposeAsyncNotifierProvider<
      FavoritesList,
      List<FavoriteLocation>
    >.internal(
      FavoritesList.new,
      name: r'favoritesListProvider',
      debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
          ? null
          : _$favoritesListHash,
      dependencies: null,
      allTransitiveDependencies: null,
    );

typedef _$FavoritesList = AutoDisposeAsyncNotifier<List<FavoriteLocation>>;
String _$favoritesSearchHash() => r'c2fcf3a03de25680e459ef9f042f2b060bb7d512';

/// See also [FavoritesSearch].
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
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member, deprecated_member_use_from_same_package
