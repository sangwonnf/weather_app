/// Feature-neutral visual archetypes for atmospheric sky scenes (13 core states).
enum WeatherScene {
  clear,
  partlyCloudy,
  overcast,
  drizzle,
  rain,
  rainHeavy,
  sleet,
  snowLight,
  snow,
  snowHeavy,
  thunderstorm,
  fog,
  unknownFallback,
}

/// Time-of-day band derived from sunrise/sunset with half-open boundaries.
enum TimeOfDayBand { day, sunset, night }

/// Feature-neutral immutable snapshot of the active atmospheric sky scene.
///
/// Consumed by secondary features (such as Favorites and Location Search)
/// through a read-only composition token without depending on Weather internals.
class AtmosphericSceneState {
  final WeatherScene scene;
  final TimeOfDayBand band;

  const AtmosphericSceneState({
    required this.scene,
    required this.band,
  });

  /// Natural daytime fallback when live weather has not loaded yet in light mode.
  static const AtmosphericSceneState fallbackDay = AtmosphericSceneState(
    scene: WeatherScene.clear,
    band: TimeOfDayBand.day,
  );

  /// Natural nighttime fallback when live weather has not loaded yet in dark mode.
  static const AtmosphericSceneState fallbackNight = AtmosphericSceneState(
    scene: WeatherScene.clear,
    band: TimeOfDayBand.night,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AtmosphericSceneState &&
          runtimeType == other.runtimeType &&
          scene == other.scene &&
          band == other.band;

  @override
  int get hashCode => Object.hash(scene, band);

  @override
  String toString() => 'AtmosphericSceneState(scene: $scene, band: $band)';
}
