import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../core/constants/app_sizes.dart';
import '../../domain/entities/air_quality.dart';
import '../../domain/entities/observation_provenance.dart';
import '../../domain/entities/weather.dart';
import '../../domain/entities/weather_warning.dart';
import 'scene_palette.dart';
import 'weather_effect_overlay.dart';
import 'weather_scene.dart';

/// 5-layer weather background stack (`ExcludeSemantics` + single `RepaintBoundary`):
/// - Layer 1: SkyLayer (2-stop gradient + sun/5-stage moon + top scrim)
/// - Layer 2: CloudLayer + `landscape_{base,rain,snow}.svg` silhouette
/// - Layer 3: PrecipitationLayer (non-resetting `Ticker` 120-slot pool)
/// - Layer 4: AtmosphereLayer (P1 dust haze + conditional P2 fog veil)
/// - Layer 5: EffectsLayer (P1 lightning double-flash)
class WeatherSceneStack extends StatelessWidget {
  final WeatherScene scene;
  final TimeOfDayBand band;
  final PrecipitationKind precipitationKind;
  final double? windSpeed;
  final AirQualityGrade airQualityGrade;
  final ObservationProvenance visibilityProvenance;
  final double? visibilityKm;
  final DateTime? now;

  const WeatherSceneStack({
    super.key,
    required this.scene,
    required this.band,
    this.precipitationKind = PrecipitationKind.none,
    this.windSpeed,
    this.airQualityGrade = AirQualityGrade.unavailable,
    this.visibilityProvenance = ObservationProvenance.unavailable,
    this.visibilityKm,
    this.now,
  });

  factory WeatherSceneStack.fromWeather({
    Key? key,
    required Weather weather,
    required WeatherScene scene,
    required TimeOfDayBand band,
    DateTime? now,
  }) {
    final hasStrongWindWarning = weather.weatherWarnings.any(
      (warning) =>
          warning.kind == WeatherWarningKind.strongWind ||
          warning.kind == WeatherWarningKind.typhoon,
    );
    final effectiveWindSpeed = hasStrongWindWarning
        ? math.max(weather.windSpeed ?? 0.0, 10.5)
        : weather.windSpeed;

    return WeatherSceneStack(
      key: key,
      scene: scene,
      band: band,
      precipitationKind: resolvePrecipitationKind(weather, scene),
      windSpeed: effectiveWindSpeed,
      airQualityGrade: weather.airQuality?.overallGrade ?? AirQualityGrade.unavailable,
      visibilityProvenance: weather.visibilityProvenance,
      visibilityKm: weather.visibility,
      now: now,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: Stack(
          fit: StackFit.expand,
          children: [
            WeatherBackground(
              scene: scene,
              band: band,
              visibilityKm: visibilityKm,
              now: now,
            ),
            WeatherEffectOverlay(
              scene: scene,
              band: band,
              precipitationKind: precipitationKind,
              windSpeed: windSpeed,
              airQualityGrade: airQualityGrade,
              visibilityProvenance: visibilityProvenance,
              visibilityKm: visibilityKm,
            ),
          ],
        ),
      ),
    );
  }
}

/// Static background layer: Sky gradient + Celestial (sun / 5-stage lunar phase)
/// + top protective scrim (`CR-09`) + responsive landscape SVG silhouette.
class WeatherBackground extends StatelessWidget {
  final WeatherScene scene;
  final TimeOfDayBand band;
  final double? visibilityKm;
  final DateTime? now;

  const WeatherBackground({
    super.key,
    required this.scene,
    required this.band,
    this.visibilityKm,
    this.now,
  });

  @override
  Widget build(BuildContext context) {
    final palette = paletteFor(scene, band);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final celestialOpacity = scene.celestialOpacity(visibilityKm: visibilityKm);
    final moonPhase = !palette.showSun && celestialOpacity > 0
        ? resolveMoonPhase(now ?? DateTime.now())
        : null;
    final moonBucket = moonPhase?.bucket ?? 'sun';

    return AnimatedSwitcher(
      duration: disableAnimations ? Duration.zero : const Duration(milliseconds: 500),
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      child: LayoutBuilder(
        key: ValueKey('$scene-$band-$moonBucket'),
        builder: (context, constraints) {
          final isLandscapeCompact =
              constraints.maxHeight < 500 &&
              constraints.maxWidth >= AppSizes.mobileBreakpoint;
          final isTablet =
              constraints.maxWidth >= AppSizes.mobileBreakpoint &&
              constraints.maxHeight >= 500;
          final celestialSize = isTablet ? 92.0 : 76.0;

          return Stack(
            fit: StackFit.expand,
            children: [
              // Layer 1a: 2-stop sky gradient
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: palette.skyGradient,
                  ),
                ),
              ),

              // Layer 1b: Protective top scrim for daytime rain* (`CR-09`)
              if (palette.topScrimAlpha > 0)
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.center,
                      colors: [
                        Colors.black.withValues(alpha: palette.topScrimAlpha),
                        Colors.black.withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),

              // Layer 1c: Celestial body (`CR-01`, `CR-03`, `T_MOON_PHASE`)
              if (celestialOpacity > 0)
                Opacity(
                  key: const ValueKey('celestial_opacity'),
                  opacity: celestialOpacity,
                  child: _Celestial(
                    palette: palette,
                    size: celestialSize,
                    moonPhase: moonPhase,
                  ),
                ),

              // Layer 2 (static): Responsive landscape SVG silhouette
              if (isLandscapeCompact)
                Align(
                  alignment: Alignment.bottomRight,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: constraints.maxHeight * 0.48,
                    ),
                    child: SvgPicture.asset(
                      scene.silhouetteAsset,
                      fit: BoxFit.contain,
                      alignment: Alignment.bottomRight,
                      colorFilter: ColorFilter.mode(
                        palette.silhouetteTint,
                        BlendMode.srcIn,
                      ),
                    ),
                  ),
                )
              else if (isTablet)
                Align(
                  alignment: Alignment.bottomCenter,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: 720,
                      maxHeight: constraints.maxHeight * 0.55,
                    ),
                    child: SvgPicture.asset(
                      scene.silhouetteAsset,
                      fit: BoxFit.contain,
                      alignment: Alignment.bottomCenter,
                      colorFilter: ColorFilter.mode(
                        palette.silhouetteTint,
                        BlendMode.srcIn,
                      ),
                    ),
                  ),
                )
              else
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
          );
        },
      ),
    );
  }
}

class _Celestial extends StatelessWidget {
  final ScenePalette palette;
  final double size;
  final MoonPhaseInfo? moonPhase;

  const _Celestial({
    required this.palette,
    required this.size,
    this.moonPhase,
  });

  @override
  Widget build(BuildContext context) {
    final alignment = palette.showSun
        ? const Alignment(0.62, -0.6)
        : const Alignment(-0.6, -0.66);

    if (!palette.showSun && moonPhase != null) {
      return Align(
        alignment: alignment,
        child: SizedBox(
          key: ValueKey('moon_${moonPhase!.stage.name}'),
          width: size,
          height: size,
          child: CustomPaint(
            painter: _MoonPhasePainter(
              moonPhase: moonPhase!,
              moonColor: palette.celestialColor,
              glowColor: palette.celestialGlow,
            ),
          ),
        ),
      );
    }

    return Align(
      alignment: alignment,
      child: Container(
        key: const ValueKey('sun_body'),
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

class _MoonPhasePainter extends CustomPainter {
  final MoonPhaseInfo moonPhase;
  final Color moonColor;
  final Color glowColor;

  const _MoonPhasePainter({
    required this.moonPhase,
    required this.moonColor,
    required this.glowColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2;

    if (moonPhase.stage == MoonPhaseStage.newMoon) {
      final silhouettePaint = Paint()..color = moonColor.withValues(alpha: 0.12);
      canvas.drawCircle(center, radius, silhouettePaint);
      return;
    }

    // Subtle soft lunar halo (via RadialGradient, no MaskFilter.blur)
    final haloPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          glowColor.withValues(alpha: 0.40),
          glowColor.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: radius * 1.9));
    canvas.drawCircle(center, radius * 1.9, haloPaint);

    // Faint dark disc behind unlit portion
    canvas.drawCircle(
      center,
      radius,
      Paint()..color = moonColor.withValues(alpha: 0.10),
    );

    final path = _buildPhasePath(center, radius, moonPhase);
    canvas.drawPath(path, Paint()..color = moonColor);
  }

  Path _buildPhasePath(Offset center, double r, MoonPhaseInfo info) {
    final rect = Rect.fromCircle(center: center, radius: r);
    final waxing = info.isWaxing;

    if (info.stage == MoonPhaseStage.fullMoon) {
      return Path()..addOval(rect);
    }

    if (info.stage == MoonPhaseStage.quarter) {
      final startAngle = waxing ? -math.pi / 2 : math.pi / 2;
      return Path()
        ..addArc(rect, startAngle, math.pi)
        ..close();
    }

    // Crescent / Gibbous via path combination with elliptical terminator
    final circlePath = Path()..addOval(rect);
    if (info.stage == MoonPhaseStage.crescent) {
      final offset = waxing ? -r * 0.45 : r * 0.45;
      final cutout = Path()
        ..addOval(
          Rect.fromCircle(center: center.translate(offset, 0), radius: r * 0.94),
        );
      return Path.combine(PathOperation.difference, circlePath, cutout);
    }

    // Gibbous: half-lit side + convex elliptical bulge on opposite side
    final startAngle = waxing ? -math.pi / 2 : math.pi / 2;
    final half = Path()
      ..addArc(rect, startAngle, math.pi)
      ..close();
    final bulge = Path()
      ..addOval(
        Rect.fromCenter(center: center, width: r * 1.05, height: r * 2.0),
      );
    return Path.combine(PathOperation.union, half, bulge);
  }

  @override
  bool shouldRepaint(covariant _MoonPhasePainter old) =>
      old.moonPhase.stage != moonPhase.stage ||
      old.moonPhase.isWaxing != moonPhase.isWaxing ||
      old.moonColor != moonColor ||
      old.glowColor != glowColor;
}
