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
/// - Layer 1: SkyLayer (2-stop gradient + positioned sun / detailed lunar phase + top scrim)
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
  final DateTime? sunrise;
  final DateTime? sunset;
  final double? latitude;
  final double? longitude;
  final double? moonAgeOverride;
  final bool powerSave;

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
    this.sunrise,
    this.sunset,
    this.latitude,
    this.longitude,
    this.moonAgeOverride,
    this.powerSave = false,
  });

  factory WeatherSceneStack.fromWeather({
    Key? key,
    required Weather weather,
    required WeatherScene scene,
    required TimeOfDayBand band,
    DateTime? now,
    double? moonAgeOverride,
    bool powerSave = false,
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
      sunrise: weather.sunrise,
      sunset: weather.sunset,
      latitude: weather.latitude,
      longitude: weather.longitude,
      moonAgeOverride: moonAgeOverride,
      powerSave: powerSave,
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
              sunrise: sunrise,
              sunset: sunset,
              latitude: latitude,
              longitude: longitude,
              moonAgeOverride: moonAgeOverride,
            ),
            WeatherEffectOverlay(
              scene: scene,
              band: band,
              precipitationKind: precipitationKind,
              windSpeed: windSpeed,
              airQualityGrade: airQualityGrade,
              visibilityProvenance: visibilityProvenance,
              visibilityKm: visibilityKm,
              powerSave: powerSave,
            ),
          ],
        ),
      ),
    );
  }
}

/// Static background layer: Sky gradient + Celestial (positioned sun / detailed moon)
/// + top protective scrim (`CR-09`) + responsive landscape SVG silhouette.
class WeatherBackground extends StatelessWidget {
  final WeatherScene scene;
  final TimeOfDayBand band;
  final double? visibilityKm;
  final DateTime? now;
  final DateTime? sunrise;
  final DateTime? sunset;
  final double? latitude;
  final double? longitude;
  final double? moonAgeOverride;

  const WeatherBackground({
    super.key,
    required this.scene,
    required this.band,
    this.visibilityKm,
    this.now,
    this.sunrise,
    this.sunset,
    this.latitude,
    this.longitude,
    this.moonAgeOverride,
  });

  @override
  Widget build(BuildContext context) {
    final palette = paletteFor(scene, band);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final baseCelestialOpacity = scene.celestialOpacity(visibilityKm: visibilityKm);
    final effectiveNow = now ?? DateTime.now();
    final moonPhase = !palette.showSun && baseCelestialOpacity > 0
        ? (moonAgeOverride != null
              ? moonPhaseForAge(moonAgeOverride!)
              : resolveMoonPhase(effectiveNow))
        : null;
    final celestialPosition = palette.showSun
        ? resolveSunPosition(
            band: band,
            now: effectiveNow,
            sunrise: sunrise,
            sunset: sunset,
            latitude: latitude,
            longitude: longitude,
          )
        : resolveMoonPosition(
            moonPhase: moonPhase ?? resolveMoonPhase(effectiveNow),
            now: effectiveNow,
            sunrise: sunrise,
            sunset: sunset,
            latitude: latitude,
            longitude: longitude,
            useLiveAstronomy: moonAgeOverride == null,
          );
    final celestialOpacity = (baseCelestialOpacity * celestialPosition.opacityMultiplier)
        .clamp(0.0, 1.0);

    return AnimatedSwitcher(
      duration: disableAnimations ? Duration.zero : const Duration(milliseconds: 500),
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      child: LayoutBuilder(
        key: ValueKey('$scene-$band'),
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
                    position: celestialPosition,
                    moonPhase: moonPhase,
                    disableAnimations: disableAnimations,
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
  final CelestialPosition position;
  final MoonPhaseInfo? moonPhase;
  final bool disableAnimations;

  const _Celestial({
    required this.palette,
    required this.size,
    required this.position,
    required this.disableAnimations,
    this.moonPhase,
  });

  @override
  Widget build(BuildContext context) {
    final moveDuration = disableAnimations
        ? Duration.zero
        : const Duration(milliseconds: 520);

    if (!palette.showSun && moonPhase != null) {
      return AnimatedAlign(
        alignment: position.alignment,
        duration: moveDuration,
        curve: Curves.easeOutCubic,
        child: SizedBox(
          key: ValueKey('moon_${moonPhase!.stage.name}'),
          width: size,
          height: size,
          child: CustomPaint(
            painter: _MoonPhasePainter(
              moonPhase: moonPhase!,
              moonColor: palette.celestialColor,
              glowColor: palette.celestialGlow,
              tiltRadians: position.tiltRadians,
            ),
          ),
        ),
      );
    }

    final warmth = (1.0 - position.elevationFactor).clamp(0.0, 1.0);
    final coreColor = Color.lerp(
      const Color(0xFFFFFEF4),
      palette.celestialColor,
      0.32 + warmth * 0.28,
    )!;
    final limbColor = Color.lerp(
      palette.celestialColor,
      const Color(0xFFFF8F42),
      warmth * 0.55,
    )!;
    final glowColor = Color.lerp(
      palette.celestialGlow,
      const Color(0xFFFF9248),
      warmth * 0.45,
    )!;

    return AnimatedAlign(
      alignment: position.alignment,
      duration: moveDuration,
      curve: Curves.easeOutCubic,
      child: Container(
        key: const ValueKey('sun_body'),
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            center: const Alignment(-0.18, -0.22),
            radius: 0.92,
            colors: [coreColor, palette.celestialColor, limbColor],
            stops: const [0.0, 0.58, 1.0],
          ),
          boxShadow: [
            BoxShadow(
              color: glowColor.withValues(alpha: 0.48 + warmth * 0.14),
              blurRadius: 42 + warmth * 14,
              spreadRadius: 8 + warmth * 4,
            ),
            BoxShadow(
              color: limbColor.withValues(alpha: 0.34),
              blurRadius: 16,
              spreadRadius: 2,
            ),
          ],
        ),
      ),
    );
  }
}

class _LunarMare {
  final double dx;
  final double dy;
  final double rx;
  final double ry;
  final double angle;
  final double opacity;

  const _LunarMare(this.dx, this.dy, this.rx, this.ry, this.angle, this.opacity);
}

class _LunarCrater {
  final double dx;
  final double dy;
  final double radius;
  final double contrast;
  final bool hasBrightRays;

  const _LunarCrater(
    this.dx,
    this.dy,
    this.radius,
    this.contrast, {
    this.hasBrightRays = false,
  });
}

class _MoonPhasePainter extends CustomPainter {
  final MoonPhaseInfo moonPhase;
  final Color moonColor;
  final Color glowColor;
  final double tiltRadians;

  const _MoonPhasePainter({
    required this.moonPhase,
    required this.moonColor,
    required this.glowColor,
    required this.tiltRadians,
  });

  // Astronomically inspired lunar maria positions in normalized disc coords [-1, 1].
  static const List<_LunarMare> _maria = [
    _LunarMare(-0.24, -0.26, 0.30, 0.25, -0.25, 0.23), // Mare Imbrium
    _LunarMare(-0.50, -0.02, 0.24, 0.34, 0.16, 0.21), // Oceanus Procellarum
    _LunarMare(0.18, -0.28, 0.22, 0.20, 0.10, 0.21), // Mare Serenitatis
    _LunarMare(0.30, -0.02, 0.25, 0.21, -0.35, 0.23), // Mare Tranquillitatis
    _LunarMare(0.48, 0.18, 0.19, 0.18, 0.20, 0.19), // Mare Fecunditatis
    _LunarMare(0.64, -0.18, 0.13, 0.11, -0.15, 0.25), // Mare Crisium
    _LunarMare(0.28, 0.25, 0.14, 0.13, 0.0, 0.17), // Mare Nectaris
    _LunarMare(-0.22, 0.32, 0.22, 0.17, 0.22, 0.19), // Mare Nubium
    _LunarMare(-0.46, 0.32, 0.14, 0.13, -0.10, 0.18), // Mare Humorum
    _LunarMare(-0.06, -0.58, 0.34, 0.09, -0.08, 0.15), // Mare Frigoris
  ];

  // Subtle craters & bright highland ejecta points for telescopic surface texture.
  static const List<_LunarCrater> _craters = [
    _LunarCrater(-0.08, 0.62, 0.075, 0.20, hasBrightRays: true), // Tycho
    _LunarCrater(-0.24, -0.02, 0.068, 0.19, hasBrightRays: true), // Copernicus
    _LunarCrater(-0.48, -0.08, 0.048, 0.16), // Kepler
    _LunarCrater(-0.10, -0.50, 0.056, 0.18), // Plato
    _LunarCrater(0.56, 0.14, 0.052, 0.16), // Langrenus
    _LunarCrater(0.18, 0.42, 0.060, 0.15), // Clavius / southern highlands
    _LunarCrater(0.36, -0.38, 0.046, 0.15), // Posidonius
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final r = math.min(size.width, size.height) / 2;
    final phase = moonPhase.phaseFraction;
    final illum = moonPhase.illumination;
    final waxing = phase <= 0.5;
    final litDir = waxing ? 1.0 : -1.0;
    final isNewMoon = illum < 0.018;

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(tiltRadians);

    // 1. Illumination-scaled atmospheric halo, subtly biased toward the sunlit limb.
    final haloShift = Offset(litDir * r * 0.14 * (1.0 - illum * 0.65), 0);
    final outerHaloRadius = r * (isNewMoon ? 1.55 : 1.75 + 0.72 * illum);
    final outerHaloPaint = Paint()
      ..shader = RadialGradient(
        colors: isNewMoon
            ? [
                glowColor.withValues(alpha: 0.10),
                glowColor.withValues(alpha: 0.0),
              ]
            : [
                glowColor.withValues(alpha: 0.13 + 0.30 * illum),
                glowColor.withValues(alpha: 0.04 + 0.11 * illum),
                glowColor.withValues(alpha: 0.0),
              ],
        stops: isNewMoon ? const [0.0, 1.0] : const [0.0, 0.52, 1.0],
      ).createShader(Rect.fromCircle(center: haloShift, radius: outerHaloRadius));
    canvas.drawCircle(haloShift, outerHaloRadius, outerHaloPaint);

    if (!isNewMoon) {
      final innerBloomRadius = r * (1.14 + 0.14 * illum);
      final innerBloomPaint = Paint()
        ..shader =
            RadialGradient(
              colors: [
                moonColor.withValues(alpha: 0.10 + 0.16 * illum),
                moonColor.withValues(alpha: 0.0),
              ],
            ).createShader(
              Rect.fromCircle(center: haloShift * 0.5, radius: innerBloomRadius),
            );
      canvas.drawCircle(haloShift * 0.5, innerBloomRadius, innerBloomPaint);
    }

    // 2. Dark unlit sphere with cool earthshine (지구조) & delicate night rim.
    final discRect = Rect.fromCircle(center: Offset.zero, radius: r);
    final earthshinePaint = Paint()
      ..shader = RadialGradient(
        center: Alignment(-litDir * 0.26, -0.18),
        radius: 1.08,
        colors: [
          const Color(0xFF33476E).withValues(alpha: isNewMoon ? 0.38 : 0.46),
          const Color(0xFF21304F).withValues(alpha: isNewMoon ? 0.32 : 0.38),
          const Color(0xFF162139).withValues(alpha: isNewMoon ? 0.22 : 0.28),
        ],
        stops: const [0.0, 0.62, 1.0],
      ).createShader(discRect);
    canvas.drawCircle(Offset.zero, r, earthshinePaint);

    // Faint maria texture on the earthshine side so the unlit disc feels solid.
    canvas.save();
    canvas.clipPath(Path()..addOval(discRect));
    _paintMaria(canvas, r, baseColor: const Color(0xFF0E172B), intensityScale: 0.36);
    canvas.restore();

    // Subtle dark-side rim highlight.
    canvas.drawCircle(
      Offset.zero,
      r - 0.4,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = const Color(0xFFA9BFE6).withValues(alpha: isNewMoon ? 0.22 : 0.14),
    );

    if (isNewMoon) {
      // Faint backlit crescent hairline for 삭 (new moon).
      canvas.drawArc(
        Rect.fromCircle(center: Offset.zero, radius: r - 0.5),
        waxing ? -math.pi * 0.38 : math.pi * 0.62,
        math.pi * 0.76,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1
          ..strokeCap = StrokeCap.round
          ..color = moonColor.withValues(alpha: 0.22),
      );
      canvas.restore();
      return;
    }

    // 3. Clipped spherical lit surface (exact terminator curve, no Path.combine seams).
    final litPath = _buildSphericalLitPath(r, phase, illum);
    canvas.save();
    canvas.clipPath(litPath);

    // Base 3D luminous regolith sphere with gentle limb darkening.
    final highlightColor = Color.lerp(const Color(0xFFFFFDF8), moonColor, 0.22)!;
    final midColor = Color.lerp(moonColor, const Color(0xFFE3E9F4), 0.35)!;
    final limbShadowColor = Color.lerp(moonColor, const Color(0xFFAEC0DA), 0.55)!;
    final spherePaint = Paint()
      ..shader = RadialGradient(
        center: Alignment(litDir * 0.28, -0.18),
        radius: 1.08,
        colors: [highlightColor, midColor, limbShadowColor],
        stops: const [0.0, 0.56, 1.0],
      ).createShader(discRect);
    canvas.drawCircle(Offset.zero, r, spherePaint);

    // Realistic lunar maria (달의 바다).
    _paintMaria(canvas, r, baseColor: const Color(0xFF7D8DA8), intensityScale: 1.0);

    // Subtle telescopic craters & highland ejecta highlights.
    _paintCraters(canvas, r, litDir);

    // 4. Stepped spherical terminator penumbra (grazing-angle solar falloff).
    if (illum < 0.96) {
      final terminatorPath = _buildTerminatorPath(r, phase);
      const penumbraColor = Color(0xFF2E3F60);
      final penumbraScale = (illum * 1.9).clamp(0.26, 1.0);
      final penumbraPasses = <(double, double)>[
        (r * 0.22 * penumbraScale, 0.08),
        (r * 0.12 * penumbraScale, 0.14),
        (r * 0.05 * penumbraScale, 0.23),
      ];
      for (final (strokeWidth, alpha) in penumbraPasses) {
        canvas.drawPath(
          terminatorPath,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = strokeWidth
            ..strokeCap = StrokeCap.round
            ..color = penumbraColor.withValues(alpha: alpha),
        );
      }
    }

    // 5. Crisp sunlit limb rim highlight.
    final limbArcRect = Rect.fromCircle(center: Offset.zero, radius: r - 0.6);
    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.05
      ..strokeCap = StrokeCap.round
      ..color = Colors.white.withValues(alpha: 0.44);
    if (illum >= 0.992) {
      canvas.drawCircle(Offset.zero, r - 0.6, rimPaint);
    } else {
      canvas.drawArc(
        limbArcRect,
        -math.pi / 2,
        waxing ? math.pi : -math.pi,
        false,
        rimPaint,
      );
    }

    canvas.restore(); // clipPath
    canvas.restore(); // translate + rotate
  }

  void _paintMaria(
    Canvas canvas,
    double r, {
    required Color baseColor,
    required double intensityScale,
  }) {
    for (final mare in _maria) {
      canvas.save();
      canvas.translate(mare.dx * r, mare.dy * r);
      canvas.rotate(mare.angle);
      final rx = mare.rx * r;
      final ry = mare.ry * r;
      canvas.scale(1.0, ry / rx);
      final alpha = (mare.opacity * intensityScale).clamp(0.0, 0.5);
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [
            baseColor.withValues(alpha: alpha),
            baseColor.withValues(alpha: alpha * 0.52),
            baseColor.withValues(alpha: 0.0),
          ],
          stops: const [0.0, 0.58, 1.0],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: rx));
      canvas.drawCircle(Offset.zero, rx, paint);
      canvas.restore();
    }
  }

  void _paintCraters(Canvas canvas, double r, double litDir) {
    for (final crater in _craters) {
      final c = Offset(crater.dx * r, crater.dy * r);
      final cr = crater.radius * r;

      if (crater.hasBrightRays) {
        final rayPaint = Paint()
          ..shader = RadialGradient(
            colors: [
              Colors.white.withValues(alpha: 0.22),
              Colors.white.withValues(alpha: 0.0),
            ],
          ).createShader(Rect.fromCircle(center: c, radius: cr * 2.5));
        canvas.drawCircle(c, cr * 2.5, rayPaint);
      }

      // Soft crater floor shadow slightly offset toward the unlit side.
      final shadowCenter = c.translate(-litDir * cr * 0.18, 0.0);
      final shadowPaint = Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFF6A7996).withValues(alpha: crater.contrast),
            const Color(0xFF6A7996).withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromCircle(center: shadowCenter, radius: cr));
      canvas.drawCircle(shadowCenter, cr, shadowPaint);

      // Sunlit crater rim arc on the side facing the sunlight.
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: cr * 0.85),
        litDir > 0 ? -math.pi * 0.42 : math.pi * 0.58,
        math.pi * 0.84,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.7
          ..color = Colors.white.withValues(alpha: crater.contrast * 1.4),
      );
    }
  }

  Path _buildSphericalLitPath(double r, double phase, double illum) {
    final rect = Rect.fromCircle(center: Offset.zero, radius: r);
    if (illum >= 0.992) {
      return Path()..addOval(rect);
    }

    final waxing = phase <= 0.5;
    final cosPhi = math.cos(2 * math.pi * phase);
    final rx = r * cosPhi.abs();

    final path = Path()..arcTo(rect, -math.pi / 2, waxing ? math.pi : -math.pi, false);

    if (rx < 0.35) {
      path.lineTo(0, -r);
    } else {
      final terminatorClockwise = waxing ? cosPhi < 0 : cosPhi > 0;
      path.arcToPoint(
        Offset(0, -r),
        radius: Radius.elliptical(rx, r),
        clockwise: terminatorClockwise,
      );
    }
    return path..close();
  }

  Path _buildTerminatorPath(double r, double phase) {
    final waxing = phase <= 0.5;
    final cosPhi = math.cos(2 * math.pi * phase);
    final rx = r * cosPhi.abs();

    final path = Path()..moveTo(0, r);
    if (rx < 0.35) {
      path.lineTo(0, -r);
    } else {
      final terminatorClockwise = waxing ? cosPhi < 0 : cosPhi > 0;
      path.arcToPoint(
        Offset(0, -r),
        radius: Radius.elliptical(rx, r),
        clockwise: terminatorClockwise,
      );
    }
    return path;
  }

  @override
  bool shouldRepaint(covariant _MoonPhasePainter old) =>
      (old.moonPhase.ageDays - moonPhase.ageDays).abs() > 0.02 ||
      old.moonPhase.stage != moonPhase.stage ||
      old.moonPhase.isWaxing != moonPhase.isWaxing ||
      old.moonColor != moonColor ||
      old.glowColor != glowColor ||
      (old.tiltRadians - tiltRadians).abs() > 0.005;
}
