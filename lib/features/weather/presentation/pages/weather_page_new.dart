import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../domain/entities/weather.dart';
import '../background/scene_foreground.dart';
import '../background/weather_background.dart';
import '../background/weather_effect_overlay.dart';
import '../background/weather_scene.dart';
import '../providers/weather_providers.dart';
import '../widgets/forecast_card.dart';
import '../widgets/hourly_forecast_card.dart';
import '../widgets/weather_details_card.dart';

/// 날씨 메인 페이지 — 날씨/시간대별 일러스트 배경 위 토스 스타일 글래스 UI
///
/// 하늘·풍경 일러스트 배경을 풀블리드로 깔고, 그 위에 큼직한 온도와
/// 반투명 글래스 카드로 정보를 올립니다. 텍스트 색은 시간대에 맞춰 자동 조정됩니다.
class WeatherPageNew extends ConsumerStatefulWidget {
  final double? initialLatitude;
  final double? initialLongitude;

  const WeatherPageNew({
    super.key,
    this.initialLatitude,
    this.initialLongitude,
  });

  @override
  ConsumerState<WeatherPageNew> createState() => _WeatherPageNewState();
}

class _WeatherPageNewState extends ConsumerState<WeatherPageNew> {
  Weather? _lastWeather;
  bool _isRefreshing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final latitude = widget.initialLatitude;
      final longitude = widget.initialLongitude;
      if (latitude != null && longitude != null) {
        ref
            .read(currentWeatherProvider.notifier)
            .loadWeatherByCoordinates(latitude, longitude);
      } else {
        ref.read(currentWeatherProvider.notifier).loadCurrentLocationWeather();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final weatherState = ref.watch(currentWeatherProvider);
    final weather = weatherState.valueOrNull ?? _lastWeather;

    if (weather == null) {
      if (weatherState.hasError) {
        return Scaffold(
          backgroundColor: AppColors.background,
          body: SafeArea(
            bottom: false,
            child: _buildError(weatherState.error.toString()),
          ),
        );
      }
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(bottom: false, child: _LoadingView()),
      );
    }

    _lastWeather = weather;
    final scene = resolveScene(weather);
    final band = resolveTimeOfDay(weather);
    final fg = SceneForeground.of(band);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          Positioned.fill(
            child: WeatherBackground(scene: scene, band: band),
          ),
          Positioned.fill(
            child: WeatherEffectOverlay(scene: scene, band: band),
          ),
          SafeArea(bottom: false, child: _buildContent(weather, fg)),
        ],
      ),
    );
  }

  // ───────────────────────── States ─────────────────────────

  Widget _buildError(String message) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSizes.screenPaddingH),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: const BoxDecoration(
                color: AppColors.surfaceVariant,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.cloud_off_rounded,
                size: 30,
                color: AppColors.textTertiary,
              ),
            ),
            const SizedBox(height: AppSizes.spaceL),
            Text(
              '날씨를 불러오지 못했어요',
              style: AppTextStyles.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSizes.spaceS),
            Text(
              message,
              style: AppTextStyles.bodySmall,
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: AppSizes.spaceXL),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => ref
                    .read(currentWeatherProvider.notifier)
                    .loadCurrentLocationWeather(),
                child: const Text('다시 시도'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ───────────────────────── Content ─────────────────────────

  Future<void> _refreshWeather() async {
    if (_isRefreshing) return;

    setState(() => _isRefreshing = true);
    try {
      await ref.read(currentWeatherProvider.notifier).refreshWeather();
      await ref.read(weatherForecastNotifierProvider.notifier).refreshForecast();
    } finally {
      if (mounted) setState(() => _isRefreshing = false);
    }
  }

  Widget _buildContent(Weather weather, SceneForeground fg) {
    final forecastState = ref.watch(weatherForecastNotifierProvider);
    final forecast = forecastState.valueOrNull ?? [];

    return RefreshIndicator(
      color: AppColors.primary,
      backgroundColor: AppColors.surface,
      onRefresh: _refreshWeather,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(child: _buildTopBar(weather, fg)),
          SliverToBoxAdapter(child: _buildHero(weather, fg)),
          const SliverToBoxAdapter(
            child: SizedBox(height: AppSizes.spaceXL + AppSizes.spaceM * 2),
          ),
          if (weather.hourlyForecast.isNotEmpty) ...[
            SliverToBoxAdapter(
              child: HourlyForecastCard(
                forecast: weather.hourlyForecast,
                fg: fg,
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: AppSizes.spaceM)),
          ],
          if (forecast.isNotEmpty)
            SliverToBoxAdapter(
              child: ForecastCard(forecast: forecast, fg: fg),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: AppSizes.spaceM)),
          SliverToBoxAdapter(
            child: WeatherSummaryCard(weather: weather, fg: fg),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: AppSizes.spaceM)),
          SliverToBoxAdapter(
            child: WeatherDetailsCard(weather: weather, fg: fg),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: AppSizes.spaceXXL)),
        ],
      ),
    );
  }

  /// 상단 바: 위치명 + 즐겨찾기/검색
  Widget _buildTopBar(Weather weather, SceneForeground fg) {
    final overlayPrimary = Colors.white.withValues(alpha: 0.96);
    final overlaySecondary = Colors.white.withValues(alpha: 0.78);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSizes.screenPaddingH,
        AppSizes.spaceM,
        AppSizes.screenPaddingH - 4,
        AppSizes.spaceS,
      ),
      child: Row(
        children: [
          Icon(Icons.location_on_rounded, size: 20, color: overlayPrimary),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _displayLocation(weather),
                  style: AppTextStyles.location.copyWith(color: overlayPrimary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  _displayLocationSubtitle(weather),
                  style: AppTextStyles.labelSmall.copyWith(
                    color: overlaySecondary,
                  ),
                ),
              ],
            ),
          ),
          _circleIconButton(
            icon: Icons.star_border_rounded,
            fg: fg,
            onTap: () => context.push('/favorites'),
          ),
          const SizedBox(width: AppSizes.spaceS),
          _circleIconButton(
            icon: Icons.search_rounded,
            fg: fg,
            onTap: () => context.push('/search'),
          ),
        ],
      ),
    );
  }

  Widget _circleIconButton({
    required IconData icon,
    required VoidCallback onTap,
    required SceneForeground fg,
  }) {
    final iconColor = fg.isDark ? fg.textPrimary : Colors.white.withValues(alpha: 0.96);

    return Material(
      color: fg.circleButtonTint,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: 36,
          height: 36,
          child: Icon(icon, size: 18, color: iconColor),
        ),
      ),
    );
  }

  /// 히어로: 날씨 아이콘 + 큼직한 온도 + 상태/최고최저
  Widget _buildHero(Weather weather, SceneForeground fg) {
    final maxTemperature = weather.maxTemperature == null
        ? '-'
        : '${weather.maxTemperature!.round()}°';
    final minTemperature = weather.minTemperature == null
        ? '-'
        : '${weather.minTemperature!.round()}°';
    final feelsLike = weather.feelsLike == null ? '-' : '${weather.feelsLike!.round()}°';
    final overlayPrimary = Colors.white.withValues(alpha: 0.96);
    final overlaySecondary = Colors.white.withValues(alpha: 0.78);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSizes.screenPaddingH,
        AppSizes.spaceXL + AppSizes.spaceM,
        AppSizes.screenPaddingH,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            weather.description,
            style: AppTextStyles.weatherCondition.copyWith(
              color: overlayPrimary,
              shadows: fg.heroShadows,
            ),
          ),
          const SizedBox(height: AppSizes.spaceXS),
          Text(
            '${weather.temperature.round()}°',
            style: AppTextStyles.temperature.copyWith(
              color: overlayPrimary,
              shadows: fg.heroShadows,
            ),
          ),
          const SizedBox(height: AppSizes.spaceXS),
          Text(
            '체감 $feelsLike  ·  오늘 최고 $maxTemperature / 최저 $minTemperature',
            style: AppTextStyles.bodySmall.copyWith(
              color: overlaySecondary,
              shadows: fg.heroShadows,
            ),
          ),
        ],
      ),
    );
  }

  String _displayLocation(Weather weather) {
    if (weather.location == '현재 위치' && _isSeoul(weather)) return '서울';
    return weather.location;
  }

  String _displayLocationSubtitle(Weather weather) {
    return _isSeoul(weather) ? 'Seoul, Korea' : 'Current location';
  }

  bool _isSeoul(Weather weather) {
    return weather.latitude >= 37.3 &&
        weather.latitude <= 37.8 &&
        weather.longitude >= 126.7 &&
        weather.longitude <= 127.2;
  }
}

/// 로딩 표시 (배경 없이 흰 화면)
class _LoadingView extends StatelessWidget {
  const _LoadingView();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: CircularProgressIndicator(
        color: AppColors.primary,
        strokeWidth: 2.5,
      ),
    );
  }
}
