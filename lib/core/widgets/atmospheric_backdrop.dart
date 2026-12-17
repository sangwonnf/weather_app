import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../shared/theme/atmospheric_scene.dart';
import '../constants/app_sizes.dart';
import '../theme/scene_foreground.dart';
import '../theme/scene_palette.dart';

/// Status bar icon brightness matched to the top sky luminance of `(scene, band)`.
SystemUiOverlayStyle systemOverlayStyleForScene(
  WeatherScene scene,
  TimeOfDayBand band,
) {
  final palette = paletteFor(scene, band);
  final isBrightTopSky = palette.skyGradient.first.computeLuminance() > 0.30;
  return isBrightTopSky ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light;
}

/// Resolves an effective [AtmosphericSceneState] from an optional live weather
/// scene snapshot, falling back to a calm theme-matched sky when weather has
/// not loaded yet.
AtmosphericSceneState resolveAmbientScene(
  AtmosphericSceneState? liveScene, {
  required Brightness platformBrightness,
}) {
  if (liveScene != null) return liveScene;
  return platformBrightness == Brightness.dark
      ? AtmosphericSceneState.fallbackNight
      : AtmosphericSceneState.fallbackDay;
}

/// Calm atmospheric sky background for secondary screens (Favorites, Location Search).
///
/// Shares the exact `(WeatherScene, TimeOfDayBand)` gradient, protective top
/// scrim (`CR-09`), soft celestial glow, and landscape silhouette palette with
/// the main weather screen while omitting continuous particle tickers so text
/// input and list scrolling remain calm and responsive.
class AtmosphericBackdrop extends StatelessWidget {
  final WeatherScene scene;
  final TimeOfDayBand band;

  const AtmosphericBackdrop({
    super.key,
    required this.scene,
    required this.band,
  });

  @override
  Widget build(BuildContext context) {
    final palette = paletteFor(scene, band);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    return ExcludeSemantics(
      child: RepaintBoundary(
        child: AnimatedSwitcher(
          duration: disableAnimations ? Duration.zero : const Duration(milliseconds: 400),
          switchInCurve: Curves.easeOut,
          switchOutCurve: Curves.easeIn,
          child: LayoutBuilder(
            key: ValueKey('atmospheric_backdrop_${scene.name}_${band.name}'),
            builder: (context, constraints) {
              final isLandscapeCompact =
                  constraints.maxHeight < 500 &&
                  constraints.maxWidth >= AppSizes.mobileBreakpoint;
              final isTablet =
                  constraints.maxWidth >= AppSizes.mobileBreakpoint &&
                  constraints.maxHeight >= 500;
              final glowOpacity = band == TimeOfDayBand.night
                  ? 0.16
                  : band == TimeOfDayBand.sunset
                  ? 0.24
                  : 0.22;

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

                  // Layer 1b: Subtle ambient sky glow for depth behind glass cards
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: const Alignment(0.72, -0.78),
                        radius: 1.05,
                        colors: [
                          palette.celestialColor.withValues(alpha: glowOpacity),
                          palette.celestialGlow.withValues(
                            alpha: glowOpacity * 0.45,
                          ),
                          Colors.transparent,
                        ],
                        stops: const [0.0, 0.42, 1.0],
                      ),
                    ),
                  ),

                  // Layer 1c: Protective top scrim for daytime rain/drizzle/sleet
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

                  // Layer 2: Softly tinted bottom landscape silhouette for glass depth
                  Opacity(
                    opacity: 0.56,
                    child: _buildSilhouette(
                      palette: palette,
                      constraints: constraints,
                      isLandscapeCompact: isLandscapeCompact,
                      isTablet: isTablet,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildSilhouette({
    required ScenePalette palette,
    required BoxConstraints constraints,
    required bool isLandscapeCompact,
    required bool isTablet,
  }) {
    final asset = silhouetteAssetForScene(scene);
    final filter = ColorFilter.mode(palette.silhouetteTint, BlendMode.srcIn);

    if (isLandscapeCompact) {
      return Align(
        alignment: Alignment.bottomRight,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: constraints.maxHeight * 0.48,
          ),
          child: SvgPicture.asset(
            asset,
            fit: BoxFit.contain,
            alignment: Alignment.bottomRight,
            colorFilter: filter,
          ),
        ),
      );
    }

    if (isTablet) {
      return Align(
        alignment: Alignment.bottomCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 720,
            maxHeight: constraints.maxHeight * 0.52,
          ),
          child: SvgPicture.asset(
            asset,
            fit: BoxFit.contain,
            alignment: Alignment.bottomCenter,
            colorFilter: filter,
          ),
        ),
      );
    }

    return SvgPicture.asset(
      asset,
      fit: BoxFit.cover,
      alignment: Alignment.bottomCenter,
      colorFilter: filter,
    );
  }
}

/// Translucent circular icon button matching the main weather screen header.
class CircleGlassIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final SceneForeground fg;
  final double size;
  final double iconSize;
  final Color? iconColor;
  final Color? fillColor;

  const CircleGlassIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    required this.fg,
    this.size = 40.0,
    this.iconSize = 18.0,
    this.iconColor,
    this.fillColor,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: fillColor ?? fg.circleButtonTint,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(
              icon,
              size: iconSize,
              color: iconColor ?? fg.heroPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
