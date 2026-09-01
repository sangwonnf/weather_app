import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/logger_utils.dart';
import '../../../../shared/navigation/app_routes.dart';
import '../../api/weather_route.dart';
import '../../domain/entities/weather.dart';
import '../../domain/entities/weather_forecast.dart';
import '../background/scene_foreground.dart';
import '../background/weather_background.dart';
import '../background/weather_effect_overlay.dart';
import '../background/weather_scene.dart';
import '../../application/providers/weather_providers.dart';
import '../widgets/forecast_card.dart';
import '../widgets/hourly_forecast_card.dart';
import '../widgets/weather_details_card.dart';
import '../widgets/weather_radar_card.dart';
import '../widgets/weather_condition_label.dart';
import '../widgets/weather_icon.dart';

/// 날씨 메인 페이지 — 날씨/시간대별 일러스트 배경 위 토스 스타일 글래스 UI
///
/// 하늘·풍경 일러스트 배경을 풀블리드로 깔고, 그 위에 큼직한 온도와
/// 반투명 글래스 카드로 정보를 올립니다. 텍스트 색은 시간대에 맞춰 자동 조정됩니다.
class WeatherPageNew extends ConsumerStatefulWidget {
  final WeatherRouteArgs? routeArgs;

  const WeatherPageNew({
    super.key,
    this.routeArgs,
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
    LoggerUtils.info(
      '날씨 화면 initState: 현재 날씨 조회 예약',
      tag: 'WEATHER_PAGE',
      data: {'hasRouteArgs': widget.routeArgs != null},
    );
    _scheduleWeatherLoad();
  }

  @override
  void didUpdateWidget(covariant WeatherPageNew oldWidget) {
    super.didUpdateWidget(oldWidget);
    final previous = oldWidget.routeArgs;
    final next = widget.routeArgs;
    if (previous?.latitude != next?.latitude ||
        previous?.longitude != next?.longitude ||
        previous?.address != next?.address) {
      LoggerUtils.info(
        '날씨 화면 routeArgs 변경: 날씨 조회 예약',
        tag: 'WEATHER_PAGE',
        data: {
          'hadPreviousRouteArgs': previous != null,
          'hasNextRouteArgs': next != null,
        },
      );
      _scheduleWeatherLoad();
    }
  }

  void _scheduleWeatherLoad() {
    LoggerUtils.info('날씨 조회 post-frame 콜백 예약', tag: 'WEATHER_PAGE');
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        LoggerUtils.warning(
          '날씨 조회 post-frame 콜백 취소: 화면이 dispose되었습니다',
          tag: 'WEATHER_PAGE',
        );
        return;
      }
      _loadWeatherForRoute();
    });
  }

  void _loadWeatherForRoute() {
    final args = widget.routeArgs;
    LoggerUtils.info(
      '날씨 조회 트리거 실행',
      tag: 'WEATHER_PAGE',
      data: {'source': args == null ? 'current_location' : 'route_coordinates'},
    );
    if (args != null) {
      ref
          .read(currentWeatherProvider.notifier)
          .loadWeatherByCoordinates(
            args.latitude,
            args.longitude,
            address: args.address,
          );
      return;
    }
    ref.read(currentWeatherProvider.notifier).loadCurrentLocationWeather();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(currentWeatherProvider, (_, next) {
      final latestWeather = next.valueOrNull;
      if (latestWeather != null) _lastWeather = latestWeather;
    });
    final weatherState = ref.watch(currentWeatherProvider);
    final forecastState = ref.watch(weatherForecastNotifierProvider);
    final forecast = forecastState.valueOrNull ?? const <WeatherForecast>[];
    final weather = weatherState.valueOrNull ?? _lastWeather;

    if (weather == null) {
      if (weatherState.hasError) {
        return Scaffold(
          backgroundColor: AppColors.background,
          body: SafeArea(
            bottom: false,
            child: _buildError(AppStrings.errorData),
          ),
        );
      }
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(bottom: false, child: _LoadingView()),
      );
    }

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
          SafeArea(
            bottom: false,
            child: _buildContent(weather, fg, forecast),
          ),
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
              AppStrings.weatherLoadFailed,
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
                child: const Text(AppStrings.retry),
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
      ref.invalidate(weatherRadarFramesProvider);
    } finally {
      if (mounted) setState(() => _isRefreshing = false);
    }
  }

  Widget _buildContent(
    Weather weather,
    SceneForeground fg,
    List<WeatherForecast> forecast,
  ) {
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
          const SliverToBoxAdapter(child: SizedBox(height: AppSizes.spaceM)),
          SliverToBoxAdapter(
            child: WeatherRadarCard(
              fg: fg,
              isThumbnail: true,
              onOpenDetails: () => context.push(AppRoutePath.radar),
            ),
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
            tooltip: AppStrings.openFavorites,
            fg: fg,
            onTap: () => context.push(AppRoutePath.favorites),
          ),
          const SizedBox(width: AppSizes.spaceS),
          if (kDebugMode) ...[
            _circleIconButton(
              icon: Icons.visibility_outlined,
              tooltip: AppStrings.weatherIconPreview,
              fg: fg,
              onTap: _showWeatherIconPreview,
            ),
            const SizedBox(width: AppSizes.spaceS),
          ],
          _circleIconButton(
            icon: Icons.search_rounded,
            tooltip: AppStrings.openLocationSearch,
            fg: fg,
            onTap: () => context.push(AppRoutePath.locationSearch),
          ),
        ],
      ),
    );
  }

  Widget _circleIconButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
    required SceneForeground fg,
  }) {
    final iconColor = fg.isDark ? fg.textPrimary : Colors.white.withValues(alpha: 0.96);

    return Tooltip(
      message: tooltip,
      child: Material(
        color: fg.circleButtonTint,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(icon, size: 18, color: iconColor),
          ),
        ),
      ),
    );
  }

  // 임시 디버그 기능: 상단 눈 아이콘을 누르면 전체 날씨 아이콘을 확인합니다.
  void _showWeatherIconPreview() {
    showDialog<void>(
      context: context,
      builder: (_) => const _WeatherIconPreviewDialog(),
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
            localizedWeatherCondition(weather.condition),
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
            '${AppStrings.todayHigh} $maxTemperature / ${AppStrings.todayLow} $minTemperature',
            style: AppTextStyles.bodySmall.copyWith(
              color: overlaySecondary,
              shadows: fg.heroShadows,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '${AppStrings.feelsLike} $feelsLike',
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
    final location = weather.location.trim();
    if (location.isEmpty) {
      return _isSeoul(weather) ? AppStrings.seoul : AppStrings.currentLocation;
    }
    if (location == AppStrings.currentLocation && _isSeoul(weather)) {
      return AppStrings.seoul;
    }
    return location;
  }

  String _displayLocationSubtitle(Weather weather) {
    return _isSeoul(weather) ? AppStrings.seoulKorea : AppStrings.currentLocationSubtitle;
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

class _WeatherIconPreviewDialog extends StatelessWidget {
  const _WeatherIconPreviewDialog();

  static const _conditions = [
    'sunny',
    'partly_cloudy',
    'cloudy',
    'rainy',
    'thunderstorm',
    'snowy',
    'foggy',
    'windy',
    'unknown',
  ];

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text(AppStrings.weatherIconPreview),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final condition in _conditions)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: WeatherIcon(condition: condition, size: 30),
                title: Text(localizedWeatherCondition(condition)),
                subtitle: Text(condition),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(AppStrings.ok),
        ),
      ],
    );
  }
}
