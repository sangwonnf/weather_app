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
  });

  factory WeatherSceneStack.fromWeather({
    Key? key,
    required Weather weather,
    required WeatherScene scene,
    required TimeOfDayBand band,
    DateTime? now,
    double? moonAgeOverride,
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

  // Organically connected lunar maria silhouettes in normalized disc coords [-1, 1]:
  // Western complex (Oceanus Procellarum + Mare Imbrium + Nubium + Humorum + Frigoris).
  static const List<Offset> _westMareComplex = [
    Offset(-0.36, -0.66),
    Offset(0.08, -0.62),
    Offset(0.03, -0.46),
    Offset(-0.02, -0.26),
    Offset(-0.16, -0.07),
    Offset(-0.03, 0.12),
    Offset(-0.10, 0.38),
    Offset(-0.34, 0.48),
    Offset(-0.56, 0.36),
    Offset(-0.66, 0.14),
    Offset(-0.75, -0.14),
    Offset(-0.64, -0.44),
  ];

  // Eastern complex (Mare Serenitatis + Tranquillitatis + Fecunditatis + Nectaris).
  static const List<Offset> _eastMareComplex = [
    Offset(0.12, -0.48),
    Offset(0.40, -0.42),
    Offset(0.36, -0.19),
    Offset(0.56, -0.05),
    Offset(0.66, 0.16),
    Offset(0.52, 0.36),
    Offset(0.36, 0.25),
    Offset(0.30, 0.40),
    Offset(0.14, 0.32),
    Offset(0.16, 0.08),
    Offset(0.06, -0.15),
    Offset(0.03, -0.34),
  ];

  // Mare Crisium near the eastern limb.
  static const List<Offset> _crisiumMare = [
    Offset(0.55, -0.29),
    Offset(0.71, -0.25),
    Offset(0.74, -0.11),
    Offset(0.60, -0.07),
    Offset(0.50, -0.17),
  ];

  // Deeper basaltic sub-basins layered inside the broad maria complexes for natural depth.
  static const List<List<Offset>> _deepBasinCores = [
    // Mare Imbrium & Sinus Iridum basin
    [
      Offset(-0.40, -0.44),
      Offset(-0.12, -0.42),
      Offset(-0.07, -0.21),
      Offset(-0.24, -0.10),
      Offset(-0.46, -0.22),
    ],
    // Central Oceanus Procellarum basin
    [
      Offset(-0.62, -0.22),
      Offset(-0.42, -0.14),
      Offset(-0.38, 0.10),
      Offset(-0.56, 0.18),
      Offset(-0.68, -0.02),
    ],
    // Mare Serenitatis core
    [
      Offset(0.14, -0.38),
      Offset(0.34, -0.34),
      Offset(0.32, -0.16),
      Offset(0.12, -0.18),
    ],
    // Mare Tranquillitatis & Fecunditatis ridge
    [
      Offset(0.20, -0.12),
      Offset(0.46, -0.04),
      Offset(0.54, 0.16),
      Offset(0.36, 0.20),
      Offset(0.18, 0.04),
    ],
    // Mare Nubium & Humorum south-west basin
    [
      Offset(-0.34, 0.16),
      Offset(-0.12, 0.20),
      Offset(-0.18, 0.39),
      Offset(-0.46, 0.36),
    ],
  ];

  // Restrained low-contrast craters & highland ray centers (no sharp bright rings).
  static const List<_LunarCrater> _craters = [
    _LunarCrater(-0.08, 0.60, 0.065, 0.08, hasBrightRays: true), // Tycho
    _LunarCrater(-0.24, -0.02, 0.056, 0.08, hasBrightRays: true), // Copernicus
    _LunarCrater(-0.10, -0.50, 0.045, 0.07), // Plato
    _LunarCrater(0.18, 0.42, 0.052, 0.06), // Clavius / southern highlands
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
    final discRect = Rect.fromCircle(center: Offset.zero, radius: r);

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(tiltRadians);

    final litPath = isNewMoon ? null : _buildSphericalLitPath(r, phase, illum);
    final unlitPath = isNewMoon
        ? (Path()..addOval(discRect))
        : (illum < 0.992 ? _buildUnlitPath(r, phase, illum) : null);

    // 1. Illumination-scaled atmospheric halo radiated from the sunlit hemisphere,
    // masked softly out of the unlit disc so glow never bleeds through the dark center.
    if (litPath != null) {
      final illumCurve = math.pow(illum, 0.72).toDouble();
      final haloBounds = Rect.fromCircle(center: Offset.zero, radius: r * 3.8);
      canvas.saveLayer(haloBounds, Paint());

      // Wide ambient sky scattering biased cleanly toward the sunlit side.
      final haloShift = Offset(litDir * r * 0.48 * (1.0 - illum), 0);
      final ambientRadius = r * (1.60 + 1.25 * illum);
      canvas.drawCircle(
        haloShift,
        ambientRadius,
        Paint()
          ..shader = RadialGradient(
            colors: [
              glowColor.withValues(alpha: 0.03 + 0.16 * illumCurve),
              glowColor.withValues(alpha: 0.01 + 0.06 * illumCurve),
              glowColor.withValues(alpha: 0.0),
            ],
            stops: const [0.0, 0.55, 1.0],
          ).createShader(Rect.fromCircle(center: haloShift, radius: ambientRadius)),
      );

      // Soft directional atmospheric glow originating directly from the lit shape,
      // gently offset toward the sunlit limb so gibbous dark slivers stay clean.
      canvas.save();
      canvas.translate(litDir * r * 0.10 * (1.0 - illum), 0);
      canvas.drawPath(
        litPath,
        Paint()
          ..color = glowColor.withValues(alpha: 0.07 + 0.28 * illumCurve)
          ..maskFilter = MaskFilter.blur(
            BlurStyle.normal,
            r * (0.34 + 0.36 * illum),
          ),
      );
      canvas.restore();

      // Tighter luminous bloom hugging only the sunlit limb.
      canvas.drawPath(
        litPath,
        Paint()
          ..color = moonColor.withValues(alpha: 0.05 + 0.15 * illumCurve)
          ..maskFilter = MaskFilter.blur(
            BlurStyle.normal,
            r * (0.10 + 0.09 * illum),
          ),
      );

      // Erase inward halo bleed over the unlit hemisphere with a smooth feather.
      if (unlitPath != null) {
        canvas.drawPath(
          unlitPath,
          Paint()
            ..blendMode = BlendMode.dstOut
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.055)
            ..color = Colors.black,
        );
      }

      canvas.restore();
    }

    // 2. Ultra-low-contrast dark lunar sphere (earthshine / 지구조) centered on the
    // disc so its outer edge feathers smoothly into the night sky with zero stroke ring.
    final earthshineWeight = math.pow((1.0 - illum).clamp(0.0, 1.0), 1.25).toDouble();
    final darkSpherePaint = Paint()
      ..shader = RadialGradient(
        center: Alignment.center,
        radius: 1.0,
        colors: isNewMoon
            ? [
                const Color(0xFF0F182D).withValues(alpha: 0.17),
                const Color(0xFF14203A).withValues(alpha: 0.11),
                const Color(0xFF1A2847).withValues(alpha: 0.03),
                const Color(0xFF1A2847).withValues(alpha: 0.0),
              ]
            : [
                const Color(0xFF111D36).withValues(alpha: 0.05 + 0.12 * earthshineWeight),
                const Color(0xFF172645).withValues(alpha: 0.04 + 0.09 * earthshineWeight),
                const Color(0xFF1D2E50).withValues(alpha: 0.01 + 0.04 * earthshineWeight),
                const Color(0xFF1D2E50).withValues(alpha: 0.0),
              ],
        stops: const [0.0, 0.62, 0.90, 1.0],
      ).createShader(discRect);
    canvas.drawCircle(Offset.zero, r, darkSpherePaint);

    // Whisper-soft earthshine maria texture on the unlit sphere (strongest on crescents).
    if (isNewMoon || earthshineWeight > 0.12) {
      canvas.save();
      canvas.clipPath(Path()..addOval(discRect));
      _paintMaria(
        canvas,
        r,
        baseColor: const Color(0xFF0A1121),
        intensityScale: isNewMoon ? 0.14 : 0.16 * earthshineWeight,
      );
      canvas.restore();
    }

    if (litPath == null) {
      canvas.restore();
      return;
    }

    // 3. Clipped spherical lit surface (exact terminator curve, no Path.combine seams).
    canvas.save();
    canvas.clipPath(litPath);

    // Base 3D luminous regolith sphere with phase-aware spherical shading.
    final highlightColor = Color.lerp(const Color(0xFFFFFEF8), moonColor, 0.18)!;
    final midColor = Color.lerp(moonColor, const Color(0xFFE1E8F3), 0.34)!;
    final limbShadowColor = Color.lerp(moonColor, const Color(0xFFAABBD6), 0.50)!;
    final lightCenterX = litDir * (0.08 + 0.62 * (1.0 - illum));
    final spherePaint = Paint()
      ..shader = RadialGradient(
        center: Alignment(lightCenterX, -0.14),
        radius: 1.12,
        colors: [highlightColor, midColor, limbShadowColor],
        stops: const [0.0, 0.58, 1.0],
      ).createShader(discRect);
    canvas.drawCircle(Offset.zero, r, spherePaint);

    // Organic connected lunar maria (달의 바다).
    _paintMaria(canvas, r, baseColor: const Color(0xFF6B7D9A), intensityScale: 1.0);

    // Restrained blurred craters & gentle highland ray glow.
    _paintCraters(canvas, r);

    // 4. Continuous blurred terminator penumbra with pole fade-out so cusps stay crisp.
    if (illum < 0.96) {
      final terminatorPath = _buildTerminatorPath(r, phase);
      final litWidthFactor = (illum * 2.2).clamp(0.0, 1.0);
      final terminatorRect = Rect.fromLTRB(-r, -r, r, r);

      // Broad grazing-angle roll-off.
      if (litWidthFactor > 0.08) {
        canvas.drawPath(
          terminatorPath,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = r * (0.04 + 0.18 * litWidthFactor)
            ..strokeCap = StrokeCap.butt
            ..maskFilter = MaskFilter.blur(
              BlurStyle.normal,
              r * (0.04 + 0.12 * litWidthFactor),
            )
            ..shader = _terminatorCuspFadeShader(
              terminatorRect,
              const Color(0xFF283959),
              0.38 * litWidthFactor,
            ),
        );
      }

      // Core soft terminator darkening right along the night boundary.
      canvas.drawPath(
        terminatorPath,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * (0.018 + 0.072 * litWidthFactor)
          ..strokeCap = StrokeCap.butt
          ..maskFilter = MaskFilter.blur(
            BlurStyle.normal,
            r * (0.018 + 0.056 * litWidthFactor),
          )
          ..shader = _terminatorCuspFadeShader(
            terminatorRect,
            const Color(0xFF1A2843),
            0.46 * (0.24 + 0.76 * litWidthFactor),
          ),
      );
    }

    // 5. Delicate sunlit limb rim highlight fading smoothly to alpha=0 at both poles.
    final limbArcRect = Rect.fromCircle(center: Offset.zero, radius: r - 0.55);
    if (illum >= 0.992) {
      canvas.drawCircle(
        Offset.zero,
        r - 0.55,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.9
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.5)
          ..color = Colors.white.withValues(alpha: 0.22),
      );
    } else {
      final peakRimAlpha = 0.22 + 0.10 * illum;
      final rimPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.95
        ..strokeCap = StrokeCap.butt
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.45)
        ..shader = SweepGradient(
          startAngle: 0.0,
          endAngle: math.pi,
          tileMode: TileMode.clamp,
          transform: GradientRotation(waxing ? -math.pi / 2 : math.pi / 2),
          colors: [
            Colors.white.withValues(alpha: 0.0),
            Colors.white.withValues(alpha: peakRimAlpha * 0.52),
            Colors.white.withValues(alpha: peakRimAlpha),
            Colors.white.withValues(alpha: peakRimAlpha * 0.52),
            Colors.white.withValues(alpha: 0.0),
          ],
          stops: const [0.0, 0.20, 0.50, 0.80, 1.0],
        ).createShader(limbArcRect);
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

  Shader _terminatorCuspFadeShader(Rect bounds, Color color, double peakAlpha) {
    final clampedPeak = peakAlpha.clamp(0.0, 1.0);
    return LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        color.withValues(alpha: 0.0),
        color.withValues(alpha: clampedPeak * 0.72),
        color.withValues(alpha: clampedPeak),
        color.withValues(alpha: clampedPeak * 0.72),
        color.withValues(alpha: 0.0),
      ],
      stops: const [0.0, 0.16, 0.50, 0.84, 1.0],
    ).createShader(bounds);
  }

  static Path _smoothClosedPath(double r, List<Offset> points) {
    final path = Path();
    final count = points.length;
    if (count < 3) return path;
    final last = points[count - 1];
    final first = points[0];
    path.moveTo((last.dx + first.dx) * 0.5 * r, (last.dy + first.dy) * 0.5 * r);
    for (var i = 0; i < count; i++) {
      final curr = points[i];
      final next = points[(i + 1) % count];
      path.quadraticBezierTo(
        curr.dx * r,
        curr.dy * r,
        (curr.dx + next.dx) * 0.5 * r,
        (curr.dy + next.dy) * 0.5 * r,
      );
    }
    return path..close();
  }

  void _paintMaria(
    Canvas canvas,
    double r, {
    required Color baseColor,
    required double intensityScale,
  }) {
    final broadAlpha = (0.145 * intensityScale).clamp(0.0, 0.45);
    final broadPaint = Paint()
      ..color = baseColor.withValues(alpha: broadAlpha)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.062);

    canvas.drawPath(_smoothClosedPath(r, _westMareComplex), broadPaint);
    canvas.drawPath(_smoothClosedPath(r, _eastMareComplex), broadPaint);
    canvas.drawPath(
      _smoothClosedPath(r, _crisiumMare),
      Paint()
        ..color = baseColor.withValues(alpha: (0.17 * intensityScale).clamp(0.0, 0.45))
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.042),
    );

    final deepAlpha = (0.105 * intensityScale).clamp(0.0, 0.35);
    final deepPaint = Paint()
      ..color = baseColor.withValues(alpha: deepAlpha)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.040);
    for (final core in _deepBasinCores) {
      canvas.drawPath(_smoothClosedPath(r, core), deepPaint);
    }
  }

  void _paintCraters(Canvas canvas, double r) {
    for (final crater in _craters) {
      final c = Offset(crater.dx * r, crater.dy * r);
      final cr = crater.radius * r;

      if (crater.hasBrightRays) {
        final rayPaint = Paint()
          ..shader = RadialGradient(
            colors: [
              Colors.white.withValues(alpha: 0.11),
              Colors.white.withValues(alpha: 0.03),
              Colors.white.withValues(alpha: 0.0),
            ],
            stops: const [0.0, 0.45, 1.0],
          ).createShader(Rect.fromCircle(center: c, radius: cr * 2.8));
        canvas.drawCircle(c, cr * 2.8, rayPaint);
      }

      // Soft low-contrast crater floor tone without sharp ring arcs.
      canvas.drawCircle(
        c,
        cr * 0.9,
        Paint()
          ..color = const Color(0xFF667794).withValues(alpha: crater.contrast)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, cr * 0.65),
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

  Path _buildUnlitPath(double r, double phase, double illum) {
    final rect = Rect.fromCircle(center: Offset.zero, radius: r);
    if (illum >= 0.992) {
      return Path();
    }

    final waxing = phase <= 0.5;
    final cosPhi = math.cos(2 * math.pi * phase);
    final rx = r * cosPhi.abs();

    final path = Path()..arcTo(rect, -math.pi / 2, waxing ? -math.pi : math.pi, false);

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
