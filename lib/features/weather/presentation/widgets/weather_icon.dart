import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';

/// 날씨 상태 아이콘 — 토스 톤의 둥근 아이콘 + 시맨틱 색상
class WeatherIcon extends StatelessWidget {
  final String condition;
  final double size;
  final Color? color;

  const WeatherIcon({
    super.key,
    required this.condition,
    this.size = AppSizes.weatherIconSize,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Icon(
      _getIconData(condition),
      size: size,
      color: color ?? _getIconColor(condition),
    );
  }

  IconData _getIconData(String condition) {
    switch (condition.toLowerCase()) {
      case 'sunny':
      case 'clear':
        return CupertinoIcons.sun_max_fill;
      case 'partly_cloudy':
      case 'partly_cloudy_day':
        return CupertinoIcons.cloud_sun_fill;
      case 'cloudy':
      case 'overcast':
        return CupertinoIcons.cloud_fill;
      case 'drizzle':
        return CupertinoIcons.cloud_drizzle_fill;
      case 'rainy':
      case 'rain':
      case 'showers':
        return CupertinoIcons.cloud_rain_fill;
      case 'rain_heavy':
        return CupertinoIcons.cloud_heavyrain_fill;
      case 'sleet':
      case 'rain_snow':
      case 'drizzle_snow':
        return CupertinoIcons.cloud_sleet_fill;
      case 'thunderstorm':
      case 'storm':
        return Icons.thunderstorm_rounded;
      case 'snow_flurry':
      case 'snow_light':
      case 'snowy':
      case 'snow':
      case 'snow_heavy':
      case 'heavy_snow':
        return CupertinoIcons.cloud_snow_fill;
      case 'foggy':
      case 'fog':
      case 'mist':
        return Icons.foggy;
      case 'windy':
        return Icons.air_rounded;
      case 'unknown':
      default:
        return CupertinoIcons.minus;
    }
  }

  Color _getIconColor(String condition) {
    switch (condition.toLowerCase()) {
      case 'sunny':
      case 'clear':
        return AppColors.sunny;
      case 'partly_cloudy':
      case 'partly_cloudy_day':
      case 'cloudy':
      case 'overcast':
        return AppColors.cloudy;
      case 'drizzle':
      case 'rainy':
      case 'rain':
      case 'showers':
        return AppColors.rainy;
      case 'rain_heavy':
        return AppColors.primaryDark;
      case 'sleet':
      case 'rain_snow':
      case 'drizzle_snow':
        return AppColors.rainy;
      case 'thunderstorm':
      case 'storm':
        return AppColors.grey700;
      case 'snow_flurry':
      case 'snow_light':
      case 'snowy':
      case 'snow':
      case 'snow_heavy':
      case 'heavy_snow':
        return AppColors.snowy;
      case 'foggy':
      case 'fog':
      case 'mist':
        return AppColors.grey500;
      case 'windy':
        return AppColors.grey600;
      case 'unknown':
      default:
        return AppColors.grey500;
    }
  }
}
