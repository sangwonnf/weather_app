import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../shared/navigation/app_routes.dart';
import '../background/scene_foreground.dart';
import '../background/weather_scene.dart';
import '../widgets/weather_radar_card.dart';

class WeatherRadarPage extends StatelessWidget {
  const WeatherRadarPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(AppRoutePath.home),
        ),
        title: const Text(AppStrings.radar),
      ),
      body: WeatherRadarCard(
        fg: SceneForeground.of(WeatherScene.clear, TimeOfDayBand.day),
        isFullScreen: true,
      ),
    );
  }
}
