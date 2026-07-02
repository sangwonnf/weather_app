import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';

/// 날씨 상태 아이콘 — 토스 톤의 둥근 아이콘 + 부드러운 색상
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
        return Icons.wb_sunny_rounded;
      case 'partly_cloudy':
      case 'partly_cloudy_day':
        return Icons.wb_cloudy_rounded;
      case 'cloudy':
      case 'overcast':
        return Icons.cloud_rounded;
      case 'rainy':
      case 'rain':
      case 'showers':
        return Icons.water_drop_rounded;
      case 'thunderstorm':
      case 'storm':
        return Icons.thunderstorm_rounded;
      case 'snowy':
      case 'snow':
        return Icons.ac_unit_rounded;
      case 'foggy':
      case 'fog':
      case 'mist':
        return Icons.foggy;
      case 'windy':
        return Icons.air_rounded;
      default:
        return Icons.wb_sunny_rounded;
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
      case 'rainy':
      case 'rain':
      case 'showers':
        return AppColors.rainy;
      case 'thunderstorm':
      case 'storm':
        return AppColors.grey700;
      case 'snowy':
      case 'snow':
        return AppColors.snowy;
      case 'foggy':
      case 'fog':
      case 'mist':
        return AppColors.grey500;
      case 'windy':
        return AppColors.grey600;
      default:
        return AppColors.sunny;
    }
  }
}
