import 'package:isar/isar.dart';
import '../models/favorite_location_model.dart';

abstract class FavoritesLocalDataSource {
  Future<List<FavoriteLocationModel>> getFavorites();
  Future<FavoriteLocationModel> addFavorite(FavoriteLocationModel favorite);
  Future<void> removeFavorite(int id);
  Future<FavoriteLocationModel> updateFavoriteWeather(FavoriteLocationModel favorite);
  Future<bool> isFavorite(String name);
}

class FavoritesLocalDataSourceImpl implements FavoritesLocalDataSource {
  final Isar isar;

  FavoritesLocalDataSourceImpl(this.isar);

  @override
  Future<List<FavoriteLocationModel>> getFavorites() async {
    return await isar.favoriteLocationModels
        .where()
        .sortByCreatedAtDesc()
        .findAll();
  }

  @override
  Future<FavoriteLocationModel> addFavorite(FavoriteLocationModel favorite) async {
    await isar.writeTxn(() async {
      await isar.favoriteLocationModels.put(favorite);
    });
    return favorite;
  }

  @override
  Future<void> removeFavorite(int id) async {
    await isar.writeTxn(() async {
      await isar.favoriteLocationModels.delete(id);
    });
  }

  @override
  Future<FavoriteLocationModel> updateFavoriteWeather(FavoriteLocationModel favorite) async {
    await isar.writeTxn(() async {
      await isar.favoriteLocationModels.put(favorite);
    });
    return favorite;
  }

  @override
  Future<bool> isFavorite(String name) async {
    final favorite = await isar.favoriteLocationModels
        .where()
        .nameEqualTo(name)
        .findFirst();
    return favorite != null;
  }
}