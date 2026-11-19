import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../shared/navigation/app_routes.dart';
import '../background/scene_foreground.dart';
import '../background/weather_scene.dart';
import '../widgets/weather_radar_card.dart';

class WeatherRadarPage extends StatelessWidget {
  const WeatherRadarPage({super.key});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDarkTheme = brightness == Brightness.dark;
    final bg = isDarkTheme ? AppColors.smokedBackground : AppColors.lightGlassBackground;
    final textPrimary = isDarkTheme
        ? AppColors.smokedTextPrimary
        : AppColors.lightTextPrimary;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        foregroundColor: textPrimary,
        systemOverlayStyle: isDarkTheme
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
        iconTheme: IconThemeData(color: textPrimary),
        titleTextStyle: AppTextStyles.titleLarge.copyWith(color: textPrimary),
        leading: IconButton(
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(AppRoutePath.home),
        ),
        title: const Text(AppStrings.radar),
      ),
      body: WeatherRadarCard(
        fg: SceneForeground.of(
          WeatherScene.clear,
          TimeOfDayBand.day,
          platformBrightness: brightness,
        ),
        isFullScreen: true,
      ),
    );
  }
}
