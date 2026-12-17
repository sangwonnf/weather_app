import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:weather_app/core/widgets/atmospheric_backdrop.dart';
import 'package:weather_app/features/favorites/application/providers/favorites_providers.dart';
import 'package:weather_app/features/favorites/domain/entities/favorite_location.dart';
import 'package:weather_app/features/favorites/domain/repositories/favorites_repository.dart';
import 'package:weather_app/shared/errors/failures.dart';
import 'package:weather_app/shared/theme/atmospheric_scene.dart';

void main() {
  test('favorites notifier rejects duplicate coordinates before persistence', () async {
    final repository = _FakeFavoritesRepository();
    final container = ProviderContainer(
      overrides: [
        favoritesRepositoryProvider.overrideWith((ref) async => repository),
      ],
    );
    addTearDown(container.dispose);

    final subscription = container.listen(
      favoritesListProvider,
      (_, __) {},
      fireImmediately: true,
    );
    addTearDown(subscription.close);
    await container.read(favoritesListProvider.future);
    final notifier = container.read(favoritesListProvider.notifier);

    expect(
      await notifier.addFavorite(
        name: '서울특별시',
        country: '대한민국',
        latitude: 37.5,
        longitude: 127.0,
      ),
      isTrue,
    );
    expect(
      await notifier.addFavorite(
        name: '서울 중복',
        country: '대한민국',
        latitude: 37.5005,
        longitude: 127.0005,
      ),
      isFalse,
    );
    expect(repository.addCalls, 1);
  });

  test('recent location searches deduplicate, cap at 6, and support remove/clear', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final notifier = container.read(recentLocationSearchesProvider.notifier);
    notifier.addSearch('강'); // ignored (< 2 chars)
    expect(container.read(recentLocationSearchesProvider), isEmpty);

    for (final term in ['종로구', '강남구', '송파구', '해운대구', '수영구', '애월읍', '연제구']) {
      notifier.addSearch(term);
    }
    expect(container.read(recentLocationSearchesProvider), [
      '연제구',
      '애월읍',
      '수영구',
      '해운대구',
      '송파구',
      '강남구',
    ]);

    notifier.addSearch('해운대구');
    expect(container.read(recentLocationSearchesProvider).first, '해운대구');

    notifier.removeSearch('수영구');
    expect(container.read(recentLocationSearchesProvider), isNot(contains('수영구')));

    notifier.clear();
    expect(container.read(recentLocationSearchesProvider), isEmpty);
  });

  test(
    'resolveAmbientScene uses live scene when present and theme-matched fallback when null',
    () {
      const live = AtmosphericSceneState(
        scene: WeatherScene.rain,
        band: TimeOfDayBand.sunset,
      );
      expect(
        resolveAmbientScene(live, platformBrightness: Brightness.light),
        live,
      );
      expect(
        resolveAmbientScene(null, platformBrightness: Brightness.light),
        AtmosphericSceneState.fallbackDay,
      );
      expect(
        resolveAmbientScene(null, platformBrightness: Brightness.dark),
        AtmosphericSceneState.fallbackNight,
      );
    },
  );
}

class _FakeFavoritesRepository implements FavoritesRepository {
  final List<FavoriteLocation> _items = [];
  int addCalls = 0;
  int _nextId = 1;

  @override
  Future<Either<Failure, FavoriteLocation>> addFavorite({
    required String name,
    required String country,
    required double latitude,
    required double longitude,
  }) async {
    addCalls++;
    final favorite = FavoriteLocation(
      id: _nextId++,
      name: name,
      country: country,
      latitude: latitude,
      longitude: longitude,
      createdAt: DateTime(2026, 8, 13),
    );
    _items.add(favorite);
    return Right(favorite);
  }

  @override
  Future<Either<Failure, List<FavoriteLocation>>> getFavorites() async => Right(_items);

  @override
  Future<Either<Failure, bool>> isFavorite(String name) async =>
      Right(_items.any((item) => item.name == name));

  @override
  Future<Either<Failure, void>> removeFavorite(int id) async {
    _items.removeWhere((item) => item.id == id);
    return const Right(null);
  }

  @override
  Future<Either<Failure, FavoriteLocation>> updateFavoriteWeather({
    required int id,
    required double temperature,
    required String condition,
    required String description,
  }) async {
    final index = _items.indexWhere((item) => item.id == id);
    if (index < 0) return const Left(CacheFailure(message: 'missing'));
    final updated = _items[index].copyWith(
      temperature: temperature,
      condition: condition,
      description: description,
    );
    _items[index] = updated;
    return Right(updated);
  }
}
