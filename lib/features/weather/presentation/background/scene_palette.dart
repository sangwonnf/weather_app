import 'package:flutter/material.dart';

import 'weather_scene.dart';

/// 한 장면(scene × 시간대)의 모든 색을 담는 값 객체.
///
/// 하늘 그라데이션·실루엣 틴트·해/달 색은 모두 여기서 결정됩니다.
/// 토스 토큰을 오염시키지 않도록 배경 전용 색은 이 파일에 로컬 상수로 둡니다.
@immutable
class ScenePalette {
  /// 하늘 그라데이션 [상단, 하단].
  final List<Color> skyGradient;

  /// 실루엣 SVG에 적용할 틴트 (ColorFilter.mode(_, srcIn)).
  final Color silhouetteTint;

  /// 해/달 본체 색.
  final Color celestialColor;

  /// 해/달 주변 헤일로 색.
  final Color celestialGlow;

  /// true=해(낮/저녁), false=달(밤).
  final bool showSun;

  const ScenePalette({
    required this.skyGradient,
    required this.silhouetteTint,
    required this.celestialColor,
    required this.celestialGlow,
    required this.showSun,
  });
}

/// (장면, 시간대) → 팔레트 조회 (순수 함수).
ScenePalette paletteFor(WeatherScene scene, TimeOfDayBand band) {
  return ScenePalette(
    skyGradient: _skyGradient(scene, band),
    silhouetteTint: _silhouetteTint(scene, band),
    celestialColor: _celestialColor(band),
    celestialGlow: _celestialGlow(band),
    showSun: band != TimeOfDayBand.night,
  );
}

// ───────────────────────── 하늘 그라데이션 ─────────────────────────

List<Color> _skyGradient(WeatherScene scene, TimeOfDayBand band) {
  switch (scene) {
    case WeatherScene.clear:
      switch (band) {
        case TimeOfDayBand.day:
          return const [Color(0xFF6BB6FF), Color(0xFFBBDDFB)];
        case TimeOfDayBand.sunset:
          return const [Color(0xFF7C5CFC), Color(0xFFF6A75B)];
        case TimeOfDayBand.night:
          return const [Color(0xFF1B2A4A), Color(0xFF3A4A78)];
      }
    case WeatherScene.partlyCloudy:
      switch (band) {
        case TimeOfDayBand.day:
          return const [Color(0xFF7BA8E8), Color(0xFFC5DAF2)];
        case TimeOfDayBand.sunset:
          return const [Color(0xFF7C5CFC), Color(0xFFE89A6B)];
        case TimeOfDayBand.night:
          return const [Color(0xFF1E2C49), Color(0xFF3C4A72)];
      }
    case WeatherScene.cloudy:
      switch (band) {
        case TimeOfDayBand.day:
          return const [Color(0xFF9CB0C9), Color(0xFFC9D3DE)];
        case TimeOfDayBand.sunset:
          return const [Color(0xFF6E5FA8), Color(0xFFC99A78)];
        case TimeOfDayBand.night:
          return const [Color(0xFF222A3C), Color(0xFF3B4356)];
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
    case WeatherScene.snow:
      switch (band) {
        case TimeOfDayBand.day:
          return const [Color(0xFFA9C3E0), Color(0xFFD8E4F1)];
        case TimeOfDayBand.sunset:
          return const [Color(0xFF8A7FC0), Color(0xFFD9B59A)];
        case TimeOfDayBand.night:
          return const [Color(0xFF222B45), Color(0xFF404A6B)];
      }
  }
}

// ───────────────────────── 실루엣 틴트 ─────────────────────────

Color _silhouetteTint(WeatherScene scene, TimeOfDayBand band) {
  switch (scene) {
    case WeatherScene.rain:
      switch (band) {
        case TimeOfDayBand.day:
          return const Color(0xFF46505F);
        case TimeOfDayBand.sunset:
          return const Color(0xFF352F4D);
        case TimeOfDayBand.night:
          return const Color(0xFF0E121C);
      }
    case WeatherScene.snow:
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
    case WeatherScene.cloudy:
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

// ───────────────────────── 해/달 ─────────────────────────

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
