import 'package:flutter/material.dart';

import '../../shared/theme/atmospheric_scene.dart';

/// Color palette for a `(WeatherScene, TimeOfDayBand)` pair.
@immutable
class ScenePalette {
  /// Sky vertical gradient `[top, bottom]`.
  final List<Color> skyGradient;

  /// Tint applied to the landscape SVG silhouette (`BlendMode.srcIn`).
  final Color silhouetteTint;

  /// Sun or moon body color.
  final Color celestialColor;

  /// Sun or moon halo glow color.
  final Color celestialGlow;

  /// `true` for sun (day/sunset), `false` for moon (night).
  final bool showSun;

  /// Top protective scrim alpha for daytime rain/drizzle/sleet (`CR-09`).
  final double topScrimAlpha;

  const ScenePalette({
    required this.skyGradient,
    required this.silhouetteTint,
    required this.celestialColor,
    required this.celestialGlow,
    required this.showSun,
    this.topScrimAlpha = 0.0,
  });
}

/// Bundled landscape SVG silhouette path for a given [WeatherScene].
String silhouetteAssetForScene(WeatherScene scene) {
  switch (scene) {
    case WeatherScene.drizzle:
    case WeatherScene.rain:
    case WeatherScene.rainHeavy:
    case WeatherScene.thunderstorm:
      return 'assets/images/weather/landscape_rain.svg';
    case WeatherScene.sleet:
    case WeatherScene.snowLight:
    case WeatherScene.snow:
    case WeatherScene.snowHeavy:
      return 'assets/images/weather/landscape_snow.svg';
    case WeatherScene.clear:
    case WeatherScene.partlyCloudy:
    case WeatherScene.overcast:
    case WeatherScene.fog:
    case WeatherScene.unknownFallback:
      return 'assets/images/weather/landscape_base.svg';
  }
}

/// Pure lookup for `(WeatherScene, TimeOfDayBand)` -> [ScenePalette].
ScenePalette paletteFor(WeatherScene scene, TimeOfDayBand band) {
  return ScenePalette(
    skyGradient: _skyGradient(scene, band),
    silhouetteTint: _silhouetteTint(scene, band),
    celestialColor: _celestialColor(band),
    celestialGlow: _celestialGlow(band),
    showSun: band != TimeOfDayBand.night,
    topScrimAlpha: _topScrimAlpha(scene, band),
  );
}

double _topScrimAlpha(WeatherScene scene, TimeOfDayBand band) {
  if (band != TimeOfDayBand.day) return 0.0;
  switch (scene) {
    case WeatherScene.drizzle:
    case WeatherScene.rain:
    case WeatherScene.rainHeavy:
    case WeatherScene.sleet:
      return 0.22;
    case WeatherScene.clear:
    case WeatherScene.partlyCloudy:
    case WeatherScene.overcast:
    case WeatherScene.snowLight:
    case WeatherScene.snow:
    case WeatherScene.snowHeavy:
    case WeatherScene.thunderstorm:
    case WeatherScene.fog:
    case WeatherScene.unknownFallback:
      return 0.0;
  }
}

// ───────────────────────── Sky Gradients ─────────────────────────

List<Color> _skyGradient(WeatherScene scene, TimeOfDayBand band) {
  switch (scene) {
    case WeatherScene.clear:
      switch (band) {
        case TimeOfDayBand.day:
          return const [Color(0xFF6BB6FF), Color(0xFFBBDDFB)];
        case TimeOfDayBand.sunset:
          return const [Color(0xFF6B4CE6), Color(0xFFF6A75B)];
        case TimeOfDayBand.night:
          return const [Color(0xFF1B2A4A), Color(0xFF3A4A78)];
      }
    case WeatherScene.partlyCloudy:
      switch (band) {
        case TimeOfDayBand.day:
          return const [Color(0xFF7BA8E8), Color(0xFFC5DAF2)];
        case TimeOfDayBand.sunset:
          return const [Color(0xFF6B4CE6), Color(0xFFE89A6B)];
        case TimeOfDayBand.night:
          return const [Color(0xFF1E2C49), Color(0xFF3C4A72)];
      }
    case WeatherScene.overcast:
    case WeatherScene.unknownFallback:
      switch (band) {
        case TimeOfDayBand.day:
          return const [Color(0xFF9CB0C9), Color(0xFFC9D3DE)];
        case TimeOfDayBand.sunset:
          return const [Color(0xFF6E5FA8), Color(0xFFC99A78)];
        case TimeOfDayBand.night:
          return const [Color(0xFF222A3C), Color(0xFF3B4356)];
      }
    case WeatherScene.drizzle:
      switch (band) {
        case TimeOfDayBand.day:
          return const [Color(0xFF8391A6), Color(0xFFB2BDCB)];
        case TimeOfDayBand.sunset:
          return const [Color(0xFF655C8C), Color(0xFFA9939B)];
        case TimeOfDayBand.night:
          return const [Color(0xFF1A2030), Color(0xFF333A4C)];
      }
    case WeatherScene.rain:
      switch (band) {
        case TimeOfDayBand.day:
          return const [Color(0xFF7E8CA3), Color(0xFFAEB9C9)];
        case TimeOfDayBand.sunset:
          return const [Color(0xFF5E5680), Color(0xFF9A8AA0)];
        case TimeOfDayBand.night:
          return const [Color(0xFF1A2030), Color(0xFF333A4C)];
      }
    case WeatherScene.rainHeavy:
      // CR-06: Sunset uses desaturated purple-gray palette (40%+ lower orange saturation)
      switch (band) {
        case TimeOfDayBand.day:
          return const [Color(0xFF5D6B82), Color(0xFF8D99AD)];
        case TimeOfDayBand.sunset:
          return const [Color(0xFF47425B), Color(0xFF6D6878)];
        case TimeOfDayBand.night:
          return const [Color(0xFF121724), Color(0xFF282F40)];
      }
    case WeatherScene.sleet:
      switch (band) {
        case TimeOfDayBand.day:
          return const [Color(0xFF7A89A0), Color(0xFFADB9CA)];
        case TimeOfDayBand.sunset:
          return const [Color(0xFF605982), Color(0xFFA394A3)];
        case TimeOfDayBand.night:
          return const [Color(0xFF1C2336), Color(0xFF363E54)];
      }
    case WeatherScene.snowLight:
    case WeatherScene.snow:
      switch (band) {
        case TimeOfDayBand.day:
          return const [Color(0xFFA9C3E0), Color(0xFFD8E4F1)];
        case TimeOfDayBand.sunset:
          return const [Color(0xFF6A5FA3), Color(0xFFD9B59A)];
        case TimeOfDayBand.night:
          return const [Color(0xFF222B45), Color(0xFF404A6B)];
      }
    case WeatherScene.snowHeavy:
      // CR-06: Sunset uses desaturated purple-gray palette (40%+ lower orange saturation)
      switch (band) {
        case TimeOfDayBand.day:
          return const [Color(0xFF9FB8D6), Color(0xFFCFDCEB)];
        case TimeOfDayBand.sunset:
          return const [Color(0xFF6E688F), Color(0xFFABA19C)];
        case TimeOfDayBand.night:
          return const [Color(0xFF1D253B), Color(0xFF38415E)];
      }
    case WeatherScene.thunderstorm:
      // CR-06: Sunset uses desaturated purple-gray palette
      switch (band) {
        case TimeOfDayBand.day:
          return const [Color(0xFF4B5568), Color(0xFF7B8599)];
        case TimeOfDayBand.sunset:
          return const [Color(0xFF3E355C), Color(0xFF6B5D7A)];
        case TimeOfDayBand.night:
          return const [Color(0xFF101522), Color(0xFF22293D)];
      }
    case WeatherScene.fog:
      switch (band) {
        case TimeOfDayBand.day:
          return const [Color(0xFFB4C0CE), Color(0xFFDCE3EB)];
        case TimeOfDayBand.sunset:
          return const [Color(0xFF685C7A), Color(0xFFD4B59E)];
        case TimeOfDayBand.night:
          return const [Color(0xFF283044), Color(0xFF444E66)];
      }
  }
}

// ───────────────────────── Silhouette Tint ─────────────────────────

Color _silhouetteTint(WeatherScene scene, TimeOfDayBand band) {
  switch (scene) {
    case WeatherScene.drizzle:
    case WeatherScene.rain:
    case WeatherScene.rainHeavy:
    case WeatherScene.thunderstorm:
      switch (band) {
        case TimeOfDayBand.day:
          return const Color(0xFF46505F);
        case TimeOfDayBand.sunset:
          return const Color(0xFF352F4D);
        case TimeOfDayBand.night:
          return const Color(0xFF0E121C);
      }
    case WeatherScene.sleet:
    case WeatherScene.snowLight:
    case WeatherScene.snow:
    case WeatherScene.snowHeavy:
      switch (band) {
        case TimeOfDayBand.day:
          return const Color(0xFF5A6B86);
        case TimeOfDayBand.sunset:
          return const Color(0xFF4A4368);
        case TimeOfDayBand.night:
          return const Color(0xFF171C2E);
      }
    case WeatherScene.clear:
    case WeatherScene.partlyCloudy:
    case WeatherScene.overcast:
    case WeatherScene.fog:
    case WeatherScene.unknownFallback:
      switch (band) {
        case TimeOfDayBand.day:
          return const Color(0xFF4E5968);
        case TimeOfDayBand.sunset:
          return const Color(0xFF3D3560);
        case TimeOfDayBand.night:
          return const Color(0xFF10141F);
      }
  }
}

// ───────────────────────── Celestial ─────────────────────────

Color _celestialColor(TimeOfDayBand band) {
  switch (band) {
    case TimeOfDayBand.day:
      return const Color(0xFFFFE9A8);
    case TimeOfDayBand.sunset:
      return const Color(0xFFFFD089);
    case TimeOfDayBand.night:
      return const Color(0xFFE8ECF4);
  }
}

Color _celestialGlow(TimeOfDayBand band) {
  switch (band) {
    case TimeOfDayBand.day:
      return const Color(0xFFFFB020);
    case TimeOfDayBand.sunset:
      return const Color(0xFF7C5CFC);
    case TimeOfDayBand.night:
      return const Color(0xFF8EA0C8);
  }
}
