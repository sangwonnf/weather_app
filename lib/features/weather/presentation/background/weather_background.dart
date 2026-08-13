import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'scene_palette.dart';
import 'weather_scene.dart';

/// 날씨 화면의 정적 배경 레이어.
///
/// 아래에서 위로: 하늘 그라데이션 → 해/달 → 틴트된 풍경 실루엣(SVG).
/// 모션(비/눈/구름)은 별도 [WeatherEffectOverlay]가 이 위에 얹습니다.
/// scene/band가 바뀌면 부드럽게 크로스페이드합니다.
class WeatherBackground extends StatelessWidget {
  final WeatherScene scene;
  final TimeOfDayBand band;

  const WeatherBackground({super.key, required this.scene, required this.band});

  @override
  Widget build(BuildContext context) {
    final palette = paletteFor(scene, band);

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 500),
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      child: Stack(
        key: ValueKey('$scene-$band'),
        fit: StackFit.expand,
        children: [
          // 1) 하늘 그라데이션
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: palette.skyGradient,
              ),
            ),
          ),

          // 2) 해/달
          _Celestial(palette: palette),

          // 3) 풍경 실루엣 (단색 SVG를 런타임 틴트)
          Positioned.fill(
            child: SvgPicture.asset(
              scene.silhouetteAsset,
              fit: BoxFit.cover,
              alignment: Alignment.bottomCenter,
              colorFilter: ColorFilter.mode(
                palette.silhouetteTint,
                BlendMode.srcIn,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Flutter로 그린 해/달 원 + 헤일로.
class _Celestial extends StatelessWidget {
  final ScenePalette palette;

  const _Celestial({required this.palette});

  @override
  Widget build(BuildContext context) {
    const double size = 76;
    // 낮/저녁의 해는 오른쪽 위, 밤의 달은 왼쪽 위.
    final alignment = palette.showSun
        ? const Alignment(0.62, -0.6)
        : const Alignment(-0.6, -0.66);

    return Align(
      alignment: alignment,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: palette.celestialColor,
          boxShadow: [
            BoxShadow(
              color: palette.celestialGlow.withValues(alpha: 0.55),
              blurRadius: 44,
              spreadRadius: 8,
            ),
            BoxShadow(
              color: palette.celestialColor.withValues(alpha: 0.35),
              blurRadius: 16,
              spreadRadius: 2,
            ),
          ],
        ),
      ),
    );
  }
}
