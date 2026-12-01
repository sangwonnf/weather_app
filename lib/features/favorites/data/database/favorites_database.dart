import 'package:isar_community/isar.dart';
import 'package:path_provider/path_provider.dart';

import '../models/favorite_location_model.dart';

/// Owns the Isar lifecycle for the favorites feature.
class FavoritesDatabase {
  FavoritesDatabase._();

  static Isar? _isar;
  static Future<Isar>? _opening;
  static Future<void>? _closing;

  static Future<Isar> get instance async {
    final closing = _closing;
    if (closing != null) {
      await closing;
    }

    final existing = _isar;
    if (existing != null) return existing;

    final opening = _opening;
    if (opening != null) return opening;

    final future = _open();
    _opening = future;
    try {
      return await future;
    } finally {
      if (identical(_opening, future)) _opening = null;
    }
  }

  static Future<Isar> _open() async {
    final directory = await getApplicationDocumentsDirectory();
    final database = await Isar.open(
      [FavoriteLocationModelSchema],
      directory: directory.path,
    );
    _isar = database;
    return database;
  }

  static Future<void> close() async {
    final existingClosing = _closing;
    if (existingClosing != null) {
      await existingClosing;
      return;
    }

    final future = _performClose();
    _closing = future;
    try {
      await future;
    } finally {
      if (identical(_closing, future)) _closing = null;
    }
  }

  static Future<void> _performClose() async {
    final opening = _opening;
    if (opening != null) {
      try {
        await opening;
      } catch (_) {
        // The opening future owns its failure; there is no database to close.
      }
    }

    final database = _isar;
    try {
      await database?.close();
    } finally {
      if (identical(_isar, database)) {
        _isar = null;
      }
    }
  }
}
