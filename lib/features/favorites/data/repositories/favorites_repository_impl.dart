import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../datasources/favorites_local_data_source.dart';
import '../models/favorite_location_model.dart';
import '../../domain/entities/favorite_location.dart';
import '../../domain/repositories/favorites_repository.dart';

class FavoritesRepositoryImpl implements FavoritesRepository {
  final FavoritesLocalDataSource localDataSource;

  FavoritesRepositoryImpl({required this.localDataSource});

  @override
  Future<Either<Failure, List<FavoriteLocation>>> getFavorites() async {
    try {
      final favoriteModels = await localDataSource.getFavorites();
      final favorites = favoriteModels.map((model) => _modelToEntity(model)).toList();
      return Right(favorites);
    } catch (e) {
      return Left(CacheFailure(message: 'Failed to get favorites: $e'));
    }
  }

  @override
  Future<Either<Failure, FavoriteLocation>> addFavorite({
    required String name,
    required String country,
    required double latitude,
    required double longitude,
  }) async {
    try {
      final model = FavoriteLocationModel.create(
        name: name,
        country: country,
        latitude: latitude,
        longitude: longitude,
      );
      final savedModel = await localDataSource.addFavorite(model);
      return Right(_modelToEntity(savedModel));
    } catch (e) {
      return Left(CacheFailure(message: 'Failed to add favorite: $e'));
    }
  }

  @override
  Future<Either<Failure, void>> removeFavorite(int id) async {
    try {
      await localDataSource.removeFavorite(id);
      return const Right(null);
    } catch (e) {
      return Left(CacheFailure(message: 'Failed to remove favorite: $e'));
    }
  }

  @override
  Future<Either<Failure, FavoriteLocation>> updateFavoriteWeather({
    required int id,
    required double temperature,
    required String condition,
    required String description,
  }) async {
    try {
      final favorites = await localDataSource.getFavorites();
      final model = favorites.firstWhere((f) => f.id == id);
      
      model.updateWeather(
        temperature: temperature,
        condition: condition,
        description: description,
      );
      
      final updatedModel = await localDataSource.updateFavoriteWeather(model);
      return Right(_modelToEntity(updatedModel));
    } catch (e) {
      return Left(CacheFailure(message: 'Failed to update favorite weather: $e'));
    }
  }

  @override
  Future<Either<Failure, bool>> isFavorite(String name) async {
    try {
      final result = await localDataSource.isFavorite(name);
      return Right(result);
    } catch (e) {
      return Left(CacheFailure(message: 'Failed to check if favorite: $e'));
    }
  }

  FavoriteLocation _modelToEntity(FavoriteLocationModel model) {
    return FavoriteLocation(
      id: model.id,
      name: model.name,
      country: model.country,
      latitude: model.latitude,
      longitude: model.longitude,
      createdAt: model.createdAt,
      temperature: model.temperature,
      condition: model.condition,
      description: model.description,
      lastWeatherUpdate: model.lastWeatherUpdate,
    );
  }
}