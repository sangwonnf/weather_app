import 'package:flutter/material.dart';

import '../../shared/theme/atmospheric_scene.dart';
import '../constants/app_colors.dart';
import 'scene_palette.dart';

/// Foreground color tokens calibrated per `(WeatherScene, TimeOfDayBand)` and
/// light/dark appearance for WCAG 2.1 readability (`CR-08`, `CR-09`, `UI-02`).
@immutable
class SceneForeground {
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color iconColor;
  final Color glassTint;
  final Color glassBorder;
  final Color circleButtonTint;

  /// Top hero/location text primary color (`CR-09` sky-luminance gated).
  final Color heroPrimary;

  /// Top hero/location text secondary color (`CR-09` sky-luminance gated).
  final Color heroSecondary;

  /// Shadows applied to hero text only on dark top backgrounds (`<= 0.30`).
  final List<Shadow> heroShadows;

  /// Sub-tile background fill inside glass cards (`CR-08`).
  final Color tileFill;

  /// Sub-tile hairline border inside glass cards (`CR-08`).
  final Color tileBorder;

  /// Dark glass surface mode (night, thunderstorm, or dark theme).
  final bool isDark;

  const SceneForeground({
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.iconColor,
    required this.glassTint,
    required this.glassBorder,
    required this.circleButtonTint,
    required this.heroPrimary,
    required this.heroSecondary,
    required this.heroShadows,
    required this.tileFill,
    required this.tileBorder,
    required this.isDark,
  });

  Color get trackColor => isDark ? AppColors.smokedTrack : AppColors.lightTrack;
  Color get dividerColor => isDark ? glassBorder : AppColors.lightTrack;
  Color get accentButter => isDark ? AppColors.accentButter : AppColors.lightAccentButter;
  Color get onAccentButter => isDark ? AppColors.smokedBackground : AppColors.white;
  Color get accentButterDeep =>
      isDark ? AppColors.accentButterDeep : AppColors.lightAccentButterDeep;
  Color get accentSage => isDark ? AppColors.accentSage : AppColors.lightAccentSage;
  Color get accentCoral => isDark ? AppColors.accentCoral : AppColors.lightAccentCoral;
  Color get capsuleMuted => isDark ? AppColors.accentIvory : AppColors.lightCapsuleMuted;
  Color get capsuleMutedBottom => isDark
      ? AppColors.accentIvory.withValues(alpha: 0.72)
      : AppColors.lightCapsuleMutedBottom;
  Color get dialogSurface =>
      isDark ? AppColors.smokedSurface : AppColors.lightGlassSurface;
  Color get snackBarBackground =>
      isDark ? AppColors.smokedSurfaceElevated : AppColors.grey900;

  static SceneForeground of(
    WeatherScene scene,
    TimeOfDayBand band, {
    Brightness? platformBrightness,
  }) {
    final palette = paletteFor(scene, band);
    final skyTopLuminance = palette.skyGradient.first.computeLuminance();
    final isBrightTopSky = skyTopLuminance > 0.30;
    final isDarkCardSurface =
        band == TimeOfDayBand.night || scene == WeatherScene.thunderstorm;
    final useDarkCards = isDarkCardSurface || platformBrightness == Brightness.dark;

    final Color heroPrimary;
    final Color heroSecondary;
    final List<Shadow> heroShadows;

    if (isBrightTopSky) {
      // CR-09: Bright daytime sky -> dark charcoal hero (>= 7.3:1 contrast, no shadows)
      heroPrimary = const Color(0xFF191F28);
      heroSecondary = const Color(0xFF333D4B);
      heroShadows = const [];
    } else {
      // Dark top backgrounds (night, sunset, thunderstorm, rain* day + 0.22 top scrim)
      heroPrimary = Colors.white;
      heroSecondary = const Color(0xFFE5E8EB);
      heroShadows = [
        Shadow(
          color: Colors.black.withValues(alpha: isDarkCardSurface ? 0.35 : 0.22),
          blurRadius: 10,
          offset: const Offset(0, 1),
        ),
      ];
    }

    final circleButtonTint = isDarkCardSurface
        ? Colors.white.withValues(alpha: 0.18)
        : (isBrightTopSky
              ? Colors.white.withValues(alpha: 0.42)
              : Colors.white.withValues(alpha: 0.24));

    if (useDarkCards) {
      return SceneForeground(
        textPrimary: AppColors.smokedTextPrimary,
        textSecondary: AppColors.smokedTextSecondary,
        textTertiary: AppColors.smokedTextTertiary,
        iconColor: AppColors.smokedTextPrimary,
        glassTint: AppColors.smokedGlass,
        glassBorder: AppColors.smokedBorder,
        circleButtonTint: circleButtonTint,
        heroPrimary: heroPrimary,
        heroSecondary: heroSecondary,
        heroShadows: heroShadows,
        tileFill: Colors.white.withValues(alpha: 0.08),
        tileBorder: Colors.white.withValues(alpha: 0.10),
        isDark: true,
      );
    }

    return SceneForeground(
      textPrimary: AppColors.lightTextPrimary,
      textSecondary: AppColors.lightTextSecondary,
      textTertiary: AppColors.lightTextTertiary,
      iconColor: AppColors.lightTextPrimary,
      glassTint: AppColors.lightGlassTint,
      glassBorder: AppColors.lightGlassBorder,
      circleButtonTint: circleButtonTint,
      heroPrimary: heroPrimary,
      heroSecondary: heroSecondary,
      heroShadows: heroShadows,
      tileFill: AppColors.lightGlassTileFill,
      tileBorder: AppColors.lightGlassTileBorder,
      isDark: false,
    );
  }
}
