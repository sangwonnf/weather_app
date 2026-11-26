import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../domain/entities/air_quality.dart';
import '../../domain/entities/observation_provenance.dart';
import '../../domain/entities/weather.dart';
import '../../domain/entities/weather_condition_type.dart';
import '../../domain/entities/weather_warning.dart';
import '../background/weather_scene.dart';
import 'weather_icon.dart';

/// Preset lunar age for previewing individual moon phases.
class MoonPhasePreset {
  final String id;
  final String label;
  final double ageDays;

  const MoonPhasePreset({
    required this.id,
    required this.label,
    required this.ageDays,
  });
}

/// Temporary UI preview override for inspecting all 13 [WeatherScene] states,
/// 3 [TimeOfDayBand] bands, 8 lunar phases, and [AirQualityGrade] levels.
class WeatherPreviewConfig {
  final WeatherScene? sceneOverride;
  final TimeOfDayBand? bandOverride;
  final AirQualityGrade? airQualityOverride;
  final double? moonAgeOverride;
  final WeatherIconStyle iconStyle;

  const WeatherPreviewConfig({
    this.sceneOverride,
    this.bandOverride,
    this.airQualityOverride,
    this.moonAgeOverride,
    this.iconStyle = WeatherIconStyle.flatVector,
  });

  static const WeatherPreviewConfig none = WeatherPreviewConfig();

  bool get isActive =>
      sceneOverride != null ||
      bandOverride != null ||
      airQualityOverride != null ||
      moonAgeOverride != null;

  WeatherPreviewConfig copyWith({
    WeatherScene? sceneOverride,
    bool clearScene = false,
    TimeOfDayBand? bandOverride,
    bool clearBand = false,
    AirQualityGrade? airQualityOverride,
    bool clearAirQuality = false,
    double? moonAgeOverride,
    bool clearMoonAge = false,
    WeatherIconStyle? iconStyle,
  }) {
    return WeatherPreviewConfig(
      sceneOverride: clearScene ? null : (sceneOverride ?? this.sceneOverride),
      bandOverride: clearBand ? null : (bandOverride ?? this.bandOverride),
      airQualityOverride: clearAirQuality
          ? null
          : (airQualityOverride ?? this.airQualityOverride),
      moonAgeOverride: clearMoonAge ? null : (moonAgeOverride ?? this.moonAgeOverride),
      iconStyle: iconStyle ?? this.iconStyle,
    );
  }

  /// Ordered list of 8 canonical lunar phases for previewing phase rendering & sky placement.
  static const List<MoonPhasePreset> selectableMoonPhases = [
    MoonPhasePreset(id: 'new', label: AppStrings.moonPhaseNew, ageDays: 0.2),
    MoonPhasePreset(
      id: 'waxing_crescent',
      label: AppStrings.moonPhaseWaxingCrescent,
      ageDays: 3.7,
    ),
    MoonPhasePreset(
      id: 'first_quarter',
      label: AppStrings.moonPhaseFirstQuarter,
      ageDays: 7.4,
    ),
    MoonPhasePreset(
      id: 'waxing_gibbous',
      label: AppStrings.moonPhaseWaxingGibbous,
      ageDays: 11.1,
    ),
    MoonPhasePreset(id: 'full', label: AppStrings.moonPhaseFull, ageDays: 14.8),
    MoonPhasePreset(
      id: 'waning_gibbous',
      label: AppStrings.moonPhaseWaningGibbous,
      ageDays: 18.5,
    ),
    MoonPhasePreset(
      id: 'last_quarter',
      label: AppStrings.moonPhaseLastQuarter,
      ageDays: 22.1,
    ),
    MoonPhasePreset(
      id: 'waning_crescent',
      label: AppStrings.moonPhaseWaningCrescent,
      ageDays: 25.8,
    ),
  ];

  /// Ordered list of all 13 weather scenes for UI selection & unit testing.
  static const List<WeatherScene> allScenes = [
    WeatherScene.clear,
    WeatherScene.partlyCloudy,
    WeatherScene.overcast,
    WeatherScene.fog,
    WeatherScene.drizzle,
    WeatherScene.rain,
    WeatherScene.rainHeavy,
    WeatherScene.sleet,
    WeatherScene.snowLight,
    WeatherScene.snow,
    WeatherScene.snowHeavy,
    WeatherScene.thunderstorm,
    WeatherScene.unknownFallback,
  ];

  /// Ordered list of selectable air quality grades in the preview sheet.
  static const List<AirQualityGrade> selectableAirQualityGrades = [
    AirQualityGrade.good,
    AirQualityGrade.moderate,
    AirQualityGrade.bad,
    AirQualityGrade.veryBad,
  ];

  static String labelForScene(WeatherScene scene) {
    switch (scene) {
      case WeatherScene.clear:
        return AppStrings.sunny;
      case WeatherScene.partlyCloudy:
        return AppStrings.partlyCloudy;
      case WeatherScene.overcast:
        return AppStrings.cloudy;
      case WeatherScene.drizzle:
        return AppStrings.drizzle;
      case WeatherScene.rain:
        return AppStrings.rainy;
      case WeatherScene.rainHeavy:
        return AppStrings.rainHeavy;
      case WeatherScene.sleet:
        return AppStrings.sleet;
      case WeatherScene.snowLight:
        return AppStrings.snowFlurry;
      case WeatherScene.snow:
        return AppStrings.snowy;
      case WeatherScene.snowHeavy:
        return AppStrings.snowHeavy;
      case WeatherScene.thunderstorm:
        return AppStrings.thunderstorm;
      case WeatherScene.fog:
        return AppStrings.foggy;
      case WeatherScene.unknownFallback:
        return AppStrings.unknownWeather;
    }
  }

  static String iconConditionForScene(WeatherScene scene) {
    switch (scene) {
      case WeatherScene.clear:
        return 'sunny';
      case WeatherScene.partlyCloudy:
        return 'partly_cloudy';
      case WeatherScene.overcast:
        return 'cloudy';
      case WeatherScene.drizzle:
        return 'drizzle';
      case WeatherScene.rain:
        return 'rainy';
      case WeatherScene.rainHeavy:
        return 'rain_heavy';
      case WeatherScene.sleet:
        return 'sleet';
      case WeatherScene.snowLight:
        return 'snow_flurry';
      case WeatherScene.snow:
        return 'snowy';
      case WeatherScene.snowHeavy:
        return 'snow_heavy';
      case WeatherScene.thunderstorm:
        return 'thunderstorm';
      case WeatherScene.fog:
        return 'foggy';
      case WeatherScene.unknownFallback:
        return 'unknown';
    }
  }

  static String labelForBand(TimeOfDayBand band) {
    switch (band) {
      case TimeOfDayBand.day:
        return AppStrings.timeBandDay;
      case TimeOfDayBand.sunset:
        return AppStrings.timeBandSunset;
      case TimeOfDayBand.night:
        return AppStrings.timeBandNight;
    }
  }

  static String labelForAirQuality(AirQualityGrade grade) {
    switch (grade) {
      case AirQualityGrade.good:
        return AppStrings.airQualityGood;
      case AirQualityGrade.moderate:
        return AppStrings.airQualityModerate;
      case AirQualityGrade.bad:
        return AppStrings.airQualityBad;
      case AirQualityGrade.veryBad:
        return AppStrings.airQualityVeryBad;
      case AirQualityGrade.unavailable:
        return AppStrings.airQualityUnavailable;
    }
  }

  static AirQuality buildAirQualityPreset(
    AirQualityGrade grade, {
    String? stationName,
  }) {
    final station = (stationName != null && stationName.isNotEmpty) ? stationName : '중구';
    switch (grade) {
      case AirQualityGrade.good:
        return AirQuality.fromMeasurements(
          pm10: 18,
          pm25: 8,
          stationName: station,
          measuredAt: DateTime.now(),
        );
      case AirQualityGrade.moderate:
        return AirQuality.fromMeasurements(
          pm10: 52,
          pm25: 24,
          stationName: station,
          measuredAt: DateTime.now(),
        );
      case AirQualityGrade.bad:
        return AirQuality.fromMeasurements(
          pm10: 110,
          pm25: 55,
          stationName: station,
          measuredAt: DateTime.now(),
        );
      case AirQualityGrade.veryBad:
        return AirQuality.fromMeasurements(
          pm10: 185,
          pm25: 92,
          stationName: station,
          measuredAt: DateTime.now(),
        );
      case AirQualityGrade.unavailable:
        return AirQuality.unavailable(stationName: station);
    }
  }

  /// Applies the configured overrides to [base] so that [resolveScene],
  /// [resolveTimeOfDay], [localizedWeatherConditionFor], and all cards/layers
  /// render a coherent weather state.
  Weather applyTo(Weather base, {DateTime? nowOverride}) {
    if (!isActive) return base;

    final now = nowOverride ?? DateTime.now();
    var sunrise = base.sunrise;
    var sunset = base.sunset;
    if (bandOverride != null) {
      switch (bandOverride!) {
        case TimeOfDayBand.day:
          sunrise = now.subtract(const Duration(hours: 6));
          sunset = now.add(const Duration(hours: 6));
          break;
        case TimeOfDayBand.sunset:
          sunrise = now.subtract(const Duration(hours: 12));
          sunset = now.add(const Duration(minutes: 10));
          break;
        case TimeOfDayBand.night:
          sunrise = now.subtract(const Duration(hours: 14));
          sunset = now.subtract(const Duration(hours: 2));
          break;
      }
    }

    final airQuality = airQualityOverride != null
        ? buildAirQualityPreset(
            airQualityOverride!,
            stationName: base.airQuality?.stationName,
          )
        : base.airQuality;

    final scene = sceneOverride;
    if (scene == null) {
      return base.copyWith(
        sunrise: sunrise,
        sunset: sunset,
        airQuality: airQuality,
      );
    }

    switch (scene) {
      case WeatherScene.clear:
        return _overrideSceneFields(
          base,
          condition: 'sunny',
          normalizedCondition: WeatherConditionType.clear,
          skyCondition: 'clear',
          skyCode: 1,
          precipitationType: 'none',
          precipitationTypeCode: 0,
          precipitation: 0,
          snowDepthCm: null,
          lightningStrength: null,
          visibility: 15.0,
          visibilityProvenance: ObservationProvenance.realtimeObserved,
          weatherWarnings: const [],
          sunrise: sunrise,
          sunset: sunset,
          airQuality: airQuality,
        );
      case WeatherScene.partlyCloudy:
        return _overrideSceneFields(
          base,
          condition: 'partly_cloudy',
          normalizedCondition: WeatherConditionType.partlyCloudy,
          skyCondition: 'partly_cloudy',
          skyCode: 3,
          precipitationType: 'none',
          precipitationTypeCode: 0,
          precipitation: 0,
          snowDepthCm: null,
          lightningStrength: null,
          visibility: 12.0,
          visibilityProvenance: ObservationProvenance.realtimeObserved,
          weatherWarnings: const [],
          sunrise: sunrise,
          sunset: sunset,
          airQuality: airQuality,
        );
      case WeatherScene.overcast:
        return _overrideSceneFields(
          base,
          condition: 'cloudy',
          normalizedCondition: WeatherConditionType.cloudy,
          skyCondition: 'cloudy',
          skyCode: 4,
          precipitationType: 'none',
          precipitationTypeCode: 0,
          precipitation: 0,
          snowDepthCm: null,
          lightningStrength: null,
          visibility: 9.0,
          visibilityProvenance: ObservationProvenance.realtimeObserved,
          weatherWarnings: const [],
          sunrise: sunrise,
          sunset: sunset,
          airQuality: airQuality,
        );
      case WeatherScene.fog:
        return _overrideSceneFields(
          base,
          condition: 'foggy',
          normalizedCondition: WeatherConditionType.fog,
          skyCondition: 'cloudy',
          skyCode: 4,
          precipitationType: 'none',
          precipitationTypeCode: 0,
          precipitation: 0,
          snowDepthCm: null,
          lightningStrength: null,
          visibility: 0.7,
          visibilityProvenance: ObservationProvenance.realtimeObserved,
          weatherWarnings: const [],
          sunrise: sunrise,
          sunset: sunset,
          airQuality: airQuality,
        );
      case WeatherScene.drizzle:
        return _overrideSceneFields(
          base,
          condition: 'drizzle',
          normalizedCondition: WeatherConditionType.drizzle,
          skyCondition: 'cloudy',
          skyCode: 4,
          precipitationType: 'drizzle',
          precipitationTypeCode: 5,
          precipitation: 0.5,
          snowDepthCm: null,
          lightningStrength: null,
          visibility: 6.0,
          visibilityProvenance: ObservationProvenance.heuristicEstimated,
          weatherWarnings: const [],
          sunrise: sunrise,
          sunset: sunset,
          airQuality: airQuality,
        );
      case WeatherScene.rain:
        return _overrideSceneFields(
          base,
          condition: 'rainy',
          normalizedCondition: WeatherConditionType.rain,
          skyCondition: 'cloudy',
          skyCode: 4,
          precipitationType: 'rain',
          precipitationTypeCode: 1,
          precipitation: 6.0,
          snowDepthCm: null,
          lightningStrength: null,
          visibility: 5.0,
          visibilityProvenance: ObservationProvenance.heuristicEstimated,
          weatherWarnings: const [],
          sunrise: sunrise,
          sunset: sunset,
          airQuality: airQuality,
        );
      case WeatherScene.rainHeavy:
        return _overrideSceneFields(
          base,
          condition: 'rain_heavy',
          normalizedCondition: WeatherConditionType.rainHeavy,
          skyCondition: 'cloudy',
          skyCode: 4,
          precipitationType: 'rain',
          precipitationTypeCode: 1,
          precipitation: 24.0,
          snowDepthCm: null,
          lightningStrength: null,
          visibility: 2.5,
          visibilityProvenance: ObservationProvenance.heuristicEstimated,
          weatherWarnings: const [
            WeatherWarning(
              title: '호우주의보',
              kind: WeatherWarningKind.heavyRain,
            ),
          ],
          sunrise: sunrise,
          sunset: sunset,
          airQuality: airQuality,
        );
      case WeatherScene.sleet:
        return _overrideSceneFields(
          base,
          temperature: 1.0,
          feelsLike: -2.0,
          condition: 'sleet',
          normalizedCondition: WeatherConditionType.sleet,
          skyCondition: 'cloudy',
          skyCode: 4,
          precipitationType: 'sleet',
          precipitationTypeCode: 2,
          precipitation: 3.5,
          snowDepthCm: 0.8,
          lightningStrength: null,
          visibility: 4.0,
          visibilityProvenance: ObservationProvenance.heuristicEstimated,
          weatherWarnings: const [],
          sunrise: sunrise,
          sunset: sunset,
          airQuality: airQuality,
        );
      case WeatherScene.snowLight:
        return _overrideSceneFields(
          base,
          temperature: -1.0,
          feelsLike: -4.0,
          condition: 'snow_flurry',
          normalizedCondition: WeatherConditionType.snowLight,
          skyCondition: 'cloudy',
          skyCode: 4,
          precipitationType: 'snow_flurry',
          precipitationTypeCode: 7,
          precipitation: 0.2,
          snowDepthCm: 0.3,
          lightningStrength: null,
          visibility: 5.0,
          visibilityProvenance: ObservationProvenance.heuristicEstimated,
          weatherWarnings: const [],
          sunrise: sunrise,
          sunset: sunset,
          airQuality: airQuality,
        );
      case WeatherScene.snow:
        return _overrideSceneFields(
          base,
          temperature: -3.0,
          feelsLike: -7.0,
          condition: 'snowy',
          normalizedCondition: WeatherConditionType.snow,
          skyCondition: 'cloudy',
          skyCode: 4,
          precipitationType: 'snow',
          precipitationTypeCode: 3,
          precipitation: 2.0,
          snowDepthCm: 2.5,
          lightningStrength: null,
          visibility: 3.0,
          visibilityProvenance: ObservationProvenance.heuristicEstimated,
          weatherWarnings: const [],
          sunrise: sunrise,
          sunset: sunset,
          airQuality: airQuality,
        );
      case WeatherScene.snowHeavy:
        return _overrideSceneFields(
          base,
          temperature: -5.0,
          feelsLike: -10.0,
          condition: 'snow_heavy',
          normalizedCondition: WeatherConditionType.snowHeavy,
          skyCondition: 'cloudy',
          skyCode: 4,
          precipitationType: 'snow',
          precipitationTypeCode: 3,
          precipitation: 8.0,
          snowDepthCm: 7.5,
          lightningStrength: null,
          visibility: 1.2,
          visibilityProvenance: ObservationProvenance.heuristicEstimated,
          weatherWarnings: const [
            WeatherWarning(
              title: '대설주의보',
              kind: WeatherWarningKind.heavySnow,
            ),
          ],
          sunrise: sunrise,
          sunset: sunset,
          airQuality: airQuality,
        );
      case WeatherScene.thunderstorm:
        return _overrideSceneFields(
          base,
          condition: 'thunderstorm',
          normalizedCondition: WeatherConditionType.thunderstorm,
          skyCondition: 'cloudy',
          skyCode: 4,
          precipitationType: 'rain',
          precipitationTypeCode: 1,
          precipitation: 16.0,
          snowDepthCm: null,
          lightningStrength: 2.5,
          visibility: 3.0,
          visibilityProvenance: ObservationProvenance.heuristicEstimated,
          weatherWarnings: const [
            WeatherWarning(
              title: '호우주의보',
              kind: WeatherWarningKind.heavyRain,
            ),
          ],
          sunrise: sunrise,
          sunset: sunset,
          airQuality: airQuality,
        );
      case WeatherScene.unknownFallback:
        return _overrideSceneFields(
          base,
          condition: 'unknown',
          normalizedCondition: WeatherConditionType.unknown,
          skyCondition: 'unknown',
          skyCode: null,
          precipitationType: 'unknown',
          precipitationTypeCode: null,
          precipitation: 0,
          snowDepthCm: null,
          lightningStrength: null,
          visibility: 10.0,
          visibilityProvenance: ObservationProvenance.unavailable,
          weatherWarnings: const [],
          sunrise: sunrise,
          sunset: sunset,
          airQuality: airQuality,
        );
    }
  }

  Weather _overrideSceneFields(
    Weather base, {
    double? temperature,
    double? feelsLike,
    required String condition,
    required WeatherConditionType normalizedCondition,
    required String skyCondition,
    required int? skyCode,
    required String precipitationType,
    required int? precipitationTypeCode,
    required double? precipitation,
    required double? snowDepthCm,
    required double? lightningStrength,
    required double? visibility,
    required ObservationProvenance visibilityProvenance,
    required List<WeatherWarning> weatherWarnings,
    required DateTime? sunrise,
    required DateTime? sunset,
    required AirQuality? airQuality,
  }) {
    return Weather(
      location: base.location,
      latitude: base.latitude,
      longitude: base.longitude,
      temperature: temperature ?? base.temperature,
      condition: condition,
      description: labelForScene(sceneOverride ?? WeatherScene.clear),
      maxTemperature: base.maxTemperature,
      minTemperature: base.minTemperature,
      feelsLike: feelsLike ?? base.feelsLike,
      humidity: base.humidity,
      windSpeed: base.windSpeed,
      windDirection: base.windDirection,
      pressure: base.pressure,
      visibility: visibility,
      uvIndex: base.uvIndex,
      precipitation: precipitation,
      precipitationProbability: base.precipitationProbability,
      precipitationType: precipitationType,
      skyCondition: skyCondition,
      sunrise: sunrise,
      sunset: sunset,
      icon: condition,
      lastUpdated: base.lastUpdated,
      dataSource: base.dataSource,
      hourlyForecast: base.hourlyForecast,
      skyCode: skyCode,
      precipitationTypeCode: precipitationTypeCode,
      snowDepthCm: snowDepthCm,
      lightningStrength: lightningStrength,
      normalizedCondition: normalizedCondition,
      visibilityProvenance: visibilityProvenance,
      uvProvenance: base.uvProvenance,
      pressureProvenance: base.pressureProvenance,
      airQuality: airQuality,
      weatherWarnings: weatherWarnings,
      isStale: base.isStale,
    );
  }
}

/// Interactive bottom sheet / modal allowing the user to temporarily preview
/// any of the 13 [WeatherScene] states, [TimeOfDayBand] bands, and
/// [AirQualityGrade] levels directly on [WeatherPageNew].
class WeatherScenePreviewSheet extends StatelessWidget {
  final WeatherPreviewConfig currentConfig;
  final ValueChanged<WeatherPreviewConfig> onConfigChanged;

  const WeatherScenePreviewSheet({
    super.key,
    required this.currentConfig,
    required this.onConfigChanged,
  });

  @override
  Widget build(BuildContext context) {
    final isDarkTheme = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDarkTheme
        ? AppColors.smokedTextPrimary
        : AppColors.lightTextPrimary;
    final textSecondary = isDarkTheme
        ? AppColors.smokedTextSecondary
        : AppColors.lightTextSecondary;
    final accent = isDarkTheme ? AppColors.accentButter : AppColors.lightAccentButter;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSizes.screenPaddingH,
          AppSizes.spaceM,
          AppSizes.screenPaddingH,
          AppSizes.spaceXL,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppStrings.weatherIconPreview,
                        style: AppTextStyles.titleMedium.copyWith(
                          color: textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        AppStrings.weatherPreviewSubtitle,
                        style: AppTextStyles.bodySmall.copyWith(
                          color: textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (currentConfig.isActive)
                  TextButton.icon(
                    key: const ValueKey('weather_preview_reset_button'),
                    onPressed: () => onConfigChanged(
                      WeatherPreviewConfig(iconStyle: currentConfig.iconStyle),
                    ),
                    style: TextButton.styleFrom(foregroundColor: accent),
                    icon: const Icon(Icons.restart_alt_rounded, size: 18),
                    label: const Text(AppStrings.weatherPreviewReset),
                  ),
              ],
            ),
            const SizedBox(height: AppSizes.spaceM),
            Text(
              AppStrings.weatherPreviewSectionIconStyle,
              style: AppTextStyles.labelLarge.copyWith(color: textPrimary),
            ),
            const SizedBox(height: AppSizes.spaceS),
            Wrap(
              spacing: AppSizes.spaceS,
              runSpacing: AppSizes.spaceS,
              children: [
                for (final style in WeatherIconStyle.values)
                  _PreviewChip(
                    chipKey: ValueKey('preview_icon_style_${style.name}'),
                    label: style.label,
                    leading: WeatherIcon(
                      condition: 'partly_cloudy',
                      size: 20,
                      styleOverride: style,
                    ),
                    selected: currentConfig.iconStyle == style,
                    onTap: () => onConfigChanged(
                      currentConfig.copyWith(iconStyle: style),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSizes.spaceM),
            Text(
              AppStrings.weatherPreviewSectionScene,
              style: AppTextStyles.labelLarge.copyWith(color: textPrimary),
            ),
            const SizedBox(height: AppSizes.spaceS),
            Wrap(
              spacing: AppSizes.spaceS,
              runSpacing: AppSizes.spaceS,
              children: [
                _PreviewChip(
                  chipKey: const ValueKey('preview_scene_live'),
                  label: AppStrings.weatherPreviewLiveDefault,
                  selected: currentConfig.sceneOverride == null,
                  onTap: () => onConfigChanged(
                    currentConfig.copyWith(clearScene: true),
                  ),
                ),
                for (final scene in WeatherPreviewConfig.allScenes)
                  _PreviewChip(
                    chipKey: ValueKey('preview_scene_${scene.name}'),
                    label: WeatherPreviewConfig.labelForScene(scene),
                    leading: WeatherIcon(
                      condition: WeatherPreviewConfig.iconConditionForScene(scene),
                      size: 18,
                      styleOverride: currentConfig.iconStyle,
                    ),
                    selected: currentConfig.sceneOverride == scene,
                    onTap: () => onConfigChanged(
                      currentConfig.copyWith(sceneOverride: scene),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSizes.spaceM),
            Text(
              AppStrings.weatherPreviewSectionTimeBand,
              style: AppTextStyles.labelLarge.copyWith(color: textPrimary),
            ),
            const SizedBox(height: AppSizes.spaceS),
            Wrap(
              spacing: AppSizes.spaceS,
              runSpacing: AppSizes.spaceS,
              children: [
                _PreviewChip(
                  chipKey: const ValueKey('preview_band_live'),
                  label: AppStrings.weatherPreviewLiveDefault,
                  selected: currentConfig.bandOverride == null,
                  onTap: () => onConfigChanged(
                    currentConfig.copyWith(clearBand: true),
                  ),
                ),
                for (final band in TimeOfDayBand.values)
                  _PreviewChip(
                    chipKey: ValueKey('preview_band_${band.name}'),
                    label: WeatherPreviewConfig.labelForBand(band),
                    selected: currentConfig.bandOverride == band,
                    onTap: () => onConfigChanged(
                      currentConfig.copyWith(bandOverride: band),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSizes.spaceM),
            Text(
              AppStrings.weatherPreviewSectionMoonPhase,
              style: AppTextStyles.labelLarge.copyWith(color: textPrimary),
            ),
            const SizedBox(height: AppSizes.spaceS),
            Wrap(
              spacing: AppSizes.spaceS,
              runSpacing: AppSizes.spaceS,
              children: [
                _PreviewChip(
                  chipKey: const ValueKey('preview_moon_live'),
                  label: AppStrings.weatherPreviewLiveDefault,
                  selected: currentConfig.moonAgeOverride == null,
                  onTap: () => onConfigChanged(
                    currentConfig.copyWith(clearMoonAge: true),
                  ),
                ),
                for (final preset in WeatherPreviewConfig.selectableMoonPhases)
                  _PreviewChip(
                    chipKey: ValueKey('preview_moon_${preset.id}'),
                    label: preset.label,
                    selected: currentConfig.moonAgeOverride == preset.ageDays,
                    onTap: () {
                      final keepsCelestialScene =
                          currentConfig.sceneOverride != null &&
                          currentConfig.sceneOverride!.celestialOpacity() > 0;
                      onConfigChanged(
                        currentConfig.copyWith(
                          moonAgeOverride: preset.ageDays,
                          bandOverride: TimeOfDayBand.night,
                          sceneOverride: keepsCelestialScene
                              ? currentConfig.sceneOverride
                              : WeatherScene.clear,
                        ),
                      );
                    },
                  ),
              ],
            ),
            const SizedBox(height: AppSizes.spaceM),
            Text(
              AppStrings.weatherPreviewSectionAirQuality,
              style: AppTextStyles.labelLarge.copyWith(color: textPrimary),
            ),
            const SizedBox(height: AppSizes.spaceS),
            Wrap(
              spacing: AppSizes.spaceS,
              runSpacing: AppSizes.spaceS,
              children: [
                _PreviewChip(
                  chipKey: const ValueKey('preview_aq_live'),
                  label: AppStrings.weatherPreviewLiveDefault,
                  selected: currentConfig.airQualityOverride == null,
                  onTap: () => onConfigChanged(
                    currentConfig.copyWith(clearAirQuality: true),
                  ),
                ),
                for (final grade in WeatherPreviewConfig.selectableAirQualityGrades)
                  _PreviewChip(
                    chipKey: ValueKey('preview_aq_${grade.name}'),
                    label: WeatherPreviewConfig.labelForAirQuality(grade),
                    selected: currentConfig.airQualityOverride == grade,
                    onTap: () => onConfigChanged(
                      currentConfig.copyWith(airQualityOverride: grade),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PreviewChip extends StatelessWidget {
  final Key? chipKey;
  final String label;
  final Widget? leading;
  final bool selected;
  final VoidCallback onTap;

  const _PreviewChip({
    this.chipKey,
    required this.label,
    this.leading,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDarkTheme = Theme.of(context).brightness == Brightness.dark;
    final accent = isDarkTheme ? AppColors.accentButter : AppColors.lightAccentButter;
    final bgColor = selected
        ? accent.withValues(alpha: 0.14)
        : (isDarkTheme
              ? AppColors.smokedSurfaceElevated
              : AppColors.lightGlassSurfaceElevated);
    final borderColor = selected
        ? accent
        : (isDarkTheme ? AppColors.smokedBorder : AppColors.lightGlassTileBorder);
    final textColor = selected
        ? accent
        : (isDarkTheme ? AppColors.smokedTextPrimary : AppColors.lightTextPrimary);

    return Material(
      key: chipKey,
      color: bgColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSizes.radiusFull),
        side: BorderSide(color: borderColor, width: selected ? 1.4 : 1.0),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (leading != null) ...[
                leading!,
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: AppTextStyles.labelMedium.copyWith(
                  color: textColor,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
