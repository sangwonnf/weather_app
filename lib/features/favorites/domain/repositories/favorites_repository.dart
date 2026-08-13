import 'package:dartz/dartz.dart';
import '../../../../shared/errors/failures.dart';
import '../entities/favorite_location.dart';

abstract class FavoritesRepository {
  Future<Either<Failure, List<FavoriteLocation>>> getFavorites();
  Future<Either<Failure, FavoriteLocation>> addFavorite({
    required String name,
    required String country,
    required double latitude,
    required double longitude,
  });
  Future<Either<Failure, void>> removeFavorite(int id);
  Future<Either<Failure, FavoriteLocation>> updateFavoriteWeather({
    required int id,
    required double temperature,
    required String condition,
    required String description,
  });
  Future<Either<Failure, bool>> isFavorite(String name);
}
