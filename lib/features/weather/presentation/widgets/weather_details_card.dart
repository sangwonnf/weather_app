import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../domain/entities/weather.dart';
import '../background/scene_foreground.dart';
import 'glass_card.dart';

/// 날씨 상세 정보 카드 — 글래스 스타일
///
/// 글래스 타일 그리드(습도/풍속/기압/가시거리/자외선/체감온도)와
/// 일출·일몰 카드를 배경 위에 올립니다. 색은 시간대(fg)에 맞춰 조정됩니다.
class WeatherDetailsCard extends StatelessWidget {
  final Weather weather;
  final SceneForeground fg;

  const WeatherDetailsCard({
    super.key,
    required this.weather,
    required this.fg,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSizes.screenPaddingH),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '상세 정보',
            style: AppTextStyles.headlineSmall.copyWith(color: fg.textPrimary),
          ),
          const SizedBox(height: AppSizes.spaceM),
          _tileRow(
            _DetailTile(
              icon: Icons.water_drop_rounded,
              iconColor: AppColors.rainy,
              label: AppStrings.humidity,
              value: '${weather.humidity}%',
              fg: fg,
            ),
            _DetailTile(
              icon: Icons.air_rounded,
              iconColor: AppColors.cloudy,
              label: AppStrings.windSpeed,
              value: '${weather.windSpeed.toStringAsFixed(1)} m/s',
              fg: fg,
            ),
          ),
          const SizedBox(height: AppSizes.spaceM),
          _tileRow(
            _DetailTile(
              icon: Icons.compress_rounded,
              iconColor: AppColors.grey600,
              label: AppStrings.pressure,
              value: '${weather.pressure.toStringAsFixed(0)} hPa',
              fg: fg,
            ),
            _DetailTile(
              icon: Icons.visibility_rounded,
              iconColor: AppColors.grey600,
              label: AppStrings.visibility,
              value: '${weather.visibility.toStringAsFixed(1)} km',
              fg: fg,
            ),
          ),
          const SizedBox(height: AppSizes.spaceM),
          _tileRow(
            _DetailTile(
              icon: Icons.wb_sunny_rounded,
              iconColor: AppColors.sunny,
              label: AppStrings.uvIndex,
              value: '${weather.uvIndex}',
              fg: fg,
            ),
            _DetailTile(
              icon: Icons.thermostat_rounded,
              iconColor: AppColors.secondary,
              label: AppStrings.feelsLike,
              value: '${(weather.temperature + 2).round()}°',
              fg: fg,
            ),
          ),
          const SizedBox(height: AppSizes.spaceM),
          _buildSunCard(),
        ],
      ),
    );
  }

  Widget _tileRow(Widget left, Widget right) {
    return Row(
      children: [
        Expanded(child: left),
        const SizedBox(width: AppSizes.spaceM),
        Expanded(child: right),
      ],
    );
  }

  Widget _buildSunCard() {
    return GlassCard(
      tint: fg.glassTint,
      borderColor: fg.glassBorder,
      padding: const EdgeInsets.symmetric(
        vertical: AppSizes.paddingL,
        horizontal: AppSizes.paddingM,
      ),
      child: Row(
        children: [
          Expanded(
            child: _sunColumn(
              Icons.wb_twilight_rounded,
              AppColors.sunrise,
              AppStrings.sunrise,
              _formatTime(weather.sunrise),
            ),
          ),
          Container(width: 1, height: 48, color: fg.glassBorder),
          Expanded(
            child: _sunColumn(
              Icons.nightlight_round,
              AppColors.sunset,
              AppStrings.sunset,
              _formatTime(weather.sunset),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sunColumn(IconData icon, Color color, String label, String time) {
    return Column(
      children: [
        Icon(icon, color: color, size: 28),
        const SizedBox(height: AppSizes.spaceS),
        Text(
          label,
          style: AppTextStyles.labelMedium.copyWith(color: fg.textSecondary),
        ),
        const SizedBox(height: 2),
        Text(
          time,
          style: AppTextStyles.titleMedium.copyWith(color: fg.textPrimary),
        ),
      ],
    );
  }

  String _formatTime(DateTime dateTime) {
    final hour = dateTime.hour.toString().padLeft(2, '0');
    final minute = dateTime.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
}

/// 단일 상세 정보 타일(글래스 박스)
class _DetailTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;
  final SceneForeground fg;

  const _DetailTile({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.fg,
  });

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      tint: fg.glassTint,
      borderColor: fg.glassBorder,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: iconColor),
              const SizedBox(width: 6),
              Text(
                label,
                style: AppTextStyles.labelMedium.copyWith(
                  color: fg.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSizes.spaceM),
          Text(
            value,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            softWrap: false,
            style: AppTextStyles.headlineSmall.copyWith(
              letterSpacing: -0.5,
              color: fg.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
