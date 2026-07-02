import 'package:isar/isar.dart';
import 'package:path_provider/path_provider.dart';
import '../../features/favorites/data/models/favorite_location_model.dart';

class DatabaseService {
  static Isar? _isar;

  static Future<Isar> get instance async {
    if (_isar != null) return _isar!;
    
    final dir = await getApplicationDocumentsDirectory();
    _isar = await Isar.open(
      [FavoriteLocationModelSchema],
      directory: dir.path,
    );
    
    return _isar!;
  }

  static Future<void> close() async {
    if (_isar != null) {
      await _isar!.close();
      _isar = null;
    }
  }
}