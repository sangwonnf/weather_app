import 'package:isar_community/isar.dart';

part 'favorite_location_model.g.dart';

@collection
class FavoriteLocationModel {
  Id id = Isar.autoIncrement;

  @Index(unique: true)
  late String name;

  late String country;
  late double latitude;
  late double longitude;
  late DateTime createdAt;

  //    ()
  double? temperature;
  String? condition;
  String? description;
  DateTime? lastWeatherUpdate;

  FavoriteLocationModel();

  FavoriteLocationModel.create({
    required this.name,
    required this.country,
    required this.latitude,
    required this.longitude,
    this.temperature,
    this.condition,
    this.description,
  }) : createdAt = DateTime.now(),
       lastWeatherUpdate = temperature != null ? DateTime.now() : null;

  //
  void updateWeather({
    required double temperature,
    required String condition,
    required String description,
  }) {
    this.temperature = temperature;
    this.condition = condition;
    this.description = description;
    lastWeatherUpdate = DateTime.now();
  }

  //     (5 )
  bool get isWeatherFresh {
    if (lastWeatherUpdate == null) return false;
    return DateTime.now().difference(lastWeatherUpdate!).inMinutes < 5;
  }
}
