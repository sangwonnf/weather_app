import 'package:flutter/cupertino.dart';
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
      // 맑음/쾌청한 날씨: 해 아이콘
      case 'sunny':
      case 'clear':
        return CupertinoIcons.sun_max_fill;
      // 구름이 조금 낀 날씨: 해+구름 아이콘
      case 'partly_cloudy':
      case 'partly_cloudy_day':
        return CupertinoIcons.cloud_sun_fill;
      // 흐린 날씨: 구름 아이콘
      case 'cloudy':
      case 'overcast':
        return CupertinoIcons.cloud_fill;
      // 비가 오는 날씨: 비구름 아이콘
      case 'rainy':
      case 'rain':
      case 'showers':
        return CupertinoIcons.cloud_rain_fill;
      // 천둥·번개를 동반한 날씨: 천둥 아이콘
      case 'thunderstorm':
      case 'storm':
        return Icons.thunderstorm_rounded;
      // 눈이 오는 날씨: 눈구름 아이콘
      case 'snowy':
      case 'snow':
        return CupertinoIcons.cloud_snow_fill;
      // 안개 낀 날씨: 안개 아이콘
      case 'foggy':
      case 'fog':
      case 'mist':
        return Icons.foggy;
      // 바람이 강한 날씨: 바람 아이콘
      case 'windy':
        return Icons.air_rounded;
      // 알 수 없는 상태: 날씨 의미 없는 짝대기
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
      case 'rainy':
      case 'rain':
      case 'showers':
        return AppColors.snowy;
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
      case 'unknown':
      default:
        return AppColors.grey500;
    }
  }
}
