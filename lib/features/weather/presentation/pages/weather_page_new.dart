import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/logger_utils.dart';
import '../../../../shared/errors/failures.dart';
import '../../../../shared/navigation/app_routes.dart';
import '../../api/weather_route.dart';
import '../../application/providers/weather_providers.dart';
import '../../domain/entities/weather.dart';
import '../../domain/entities/weather_forecast.dart';
import '../background/scene_foreground.dart';
import '../background/weather_background.dart';
import '../background/weather_scene.dart';
import '../widgets/air_quality_card.dart';
import '../widgets/forecast_card.dart';
import '../widgets/hourly_forecast_card.dart';
import '../widgets/weather_condition_label.dart';
import '../widgets/weather_details_card.dart';
import '../widgets/weather_icon.dart';
import '../widgets/weather_radar_card.dart';
import '../widgets/weather_scene_preview_sheet.dart';

/// 날씨 메인 페이지 — 날씨/시간대별 5레이어 배경 위 토스 스타일 글래스 UI
class WeatherPageNew extends ConsumerStatefulWidget {
  final WeatherRouteArgs? routeArgs;

  const WeatherPageNew({
    super.key,
    this.routeArgs,
  });

  @override
  ConsumerState<WeatherPageNew> createState() => _WeatherPageNewState();
}

class _WeatherPageNewState extends ConsumerState<WeatherPageNew>
    with WidgetsBindingObserver {
  final Map<String, Weather> _lastWeatherByKey = {};
  final Map<String, List<WeatherForecast>> _lastForecastByKey = {};
  final BackdropKey _backdropKey = BackdropKey();

  bool _isRefreshing = false;
  bool _awaitingLocationSwitch = false;
  String? _loadedWeatherKey;

  WeatherScene? _effectiveScene;
  bool _effectiveWeatherIsStale = false;
  WeatherPreviewConfig _previewConfig = WeatherPreviewConfig.none;
  Timer? _sceneDebounceTimer;
  Timer? _boundaryTimer;
  Timer? _minuteTickTimer;

  String get _activeLocationKey => _locationKeyFor(widget.routeArgs);

  static String _locationKeyFor(WeatherRouteArgs? args) {
    if (args == null) return 'current_location';
    return '${args.latitude.toStringAsFixed(3)}_${args.longitude.toStringAsFixed(3)}';
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startMinuteTickTimer();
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
      _sceneDebounceTimer?.cancel();
      _sceneDebounceTimer = null;
      _boundaryTimer?.cancel();
      _boundaryTimer = null;
      _effectiveScene = null;
      _effectiveWeatherIsStale = false;
      _previewConfig = WeatherPreviewConfig.none;
      _awaitingLocationSwitch = true;
      _scheduleWeatherLoad();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      _minuteTickTimer?.cancel();
      _minuteTickTimer = null;
      return;
    }
    if (!mounted) return;
    _startMinuteTickTimer();
    final activeWeather = _lastWeatherByKey[_activeLocationKey];
    if (activeWeather != null) {
      setState(() {});
      _scheduleNextBoundaryTimer(activeWeather);
      final age = DateTime.now().difference(activeWeather.lastUpdated);
      if (age >= const Duration(minutes: 15)) {
        _refreshWeather();
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sceneDebounceTimer?.cancel();
    _boundaryTimer?.cancel();
    _minuteTickTimer?.cancel();
    super.dispose();
  }

  void _startMinuteTickTimer() {
    _minuteTickTimer?.cancel();
    _minuteTickTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (!mounted) return;
      if (_lastWeatherByKey[_activeLocationKey] != null) {
        setState(() {});
      }
    });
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
    if (_awaitingLocationSwitch) {
      ref.read(weatherForecastNotifierProvider.notifier).clearForecast();
    }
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

  bool _weatherMatchesActiveRoute(Weather weather) {
    final args = widget.routeArgs;
    if (args == null) {
      return _loadedWeatherKey == 'current_location';
    }
    final latMatch = (weather.latitude - args.latitude).abs() < 0.01;
    final lonMatch = (weather.longitude - args.longitude).abs() < 0.01;
    return latMatch && lonMatch;
  }

  void _handleWeatherArrival(Weather latestWeather) {
    final key = _activeLocationKey;
    final isInitialOrSwitch =
        _effectiveScene == null || _awaitingLocationSwitch || _loadedWeatherKey != key;

    _lastWeatherByKey[key] = latestWeather;
    _loadedWeatherKey = key;
    _awaitingLocationSwitch = false;

    final rawScene = resolveScene(latestWeather);
    final isFallbackOrRecovery =
        rawScene == WeatherScene.unknownFallback ||
        _effectiveScene == WeatherScene.unknownFallback ||
        latestWeather.isStale ||
        _effectiveWeatherIsStale;

    if (isInitialOrSwitch || !isFallbackOrRecovery) {
      _sceneDebounceTimer?.cancel();
      _sceneDebounceTimer = null;
      _effectiveScene = rawScene;
      _effectiveWeatherIsStale = latestWeather.isStale;
    } else if (rawScene != _effectiveScene) {
      _sceneDebounceTimer?.cancel();
      _sceneDebounceTimer = Timer(const Duration(milliseconds: 300), () {
        if (!mounted || _activeLocationKey != key) return;
        setState(() {
          _effectiveScene = rawScene;
          _effectiveWeatherIsStale = latestWeather.isStale;
        });
      });
    } else {
      _effectiveWeatherIsStale = latestWeather.isStale;
    }

    _scheduleNextBoundaryTimer(latestWeather);
  }

  void _scheduleNextBoundaryTimer(Weather weather) {
    final nextBoundary = nextTimeOfDayBoundary(weather);
    _boundaryTimer?.cancel();
    _boundaryTimer = null;
    if (nextBoundary == null) return;

    final delay = nextBoundary.difference(DateTime.now()) + const Duration(seconds: 1);
    if (delay <= Duration.zero) return;

    _boundaryTimer = Timer(delay, () {
      if (!mounted) return;
      setState(() {});
      final current = _lastWeatherByKey[_activeLocationKey];
      if (current != null) {
        _scheduleNextBoundaryTimer(current);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final activeKey = _activeLocationKey;

    ref.listen<AsyncValue<Weather?>>(currentWeatherProvider, (_, next) {
      if (next.isLoading && !next.hasValue) return;
      if (next.hasError && !next.hasValue) {
        _awaitingLocationSwitch = false;
        return;
      }
      final latestWeather = next.valueOrNull;
      if (latestWeather == null) return;
      if (next.isLoading && !_weatherMatchesActiveRoute(latestWeather)) return;
      _handleWeatherArrival(latestWeather);
    });

    ref.listen<AsyncValue<List<WeatherForecast>>>(
      weatherForecastNotifierProvider,
      (_, next) {
        final items = next.valueOrNull;
        if (items == null || items.isEmpty) return;
        if (!_awaitingLocationSwitch) {
          _lastForecastByKey[activeKey] = items;
        }
      },
    );

    final weatherState = ref.watch(currentWeatherProvider);
    final forecastState = ref.watch(weatherForecastNotifierProvider);

    final liveWeather = weatherState.valueOrNull;
    final canUseLiveWeather =
        !_awaitingLocationSwitch &&
        liveWeather != null &&
        _weatherMatchesActiveRoute(liveWeather);
    final weather =
        (canUseLiveWeather ? liveWeather : null) ?? _lastWeatherByKey[activeKey];

    final liveForecast = forecastState.valueOrNull;
    final forecast =
        !_awaitingLocationSwitch && liveForecast != null && liveForecast.isNotEmpty
        ? liveForecast
        : (_lastForecastByKey[activeKey] ?? const <WeatherForecast>[]);

    final isDarkTheme = Theme.of(context).brightness == Brightness.dark;
    final scaffoldBg = isDarkTheme
        ? AppColors.smokedBackground
        : AppColors.lightGlassBackground;

    if (weather == null) {
      if (weatherState.hasError) {
        return Scaffold(
          backgroundColor: scaffoldBg,
          body: SafeArea(
            bottom: false,
            child: _buildError(weatherState.error),
          ),
        );
      }
      return Scaffold(
        backgroundColor: scaffoldBg,
        body: const SafeArea(bottom: false, child: _LoadingView()),
      );
    }

    final displayWeather = _previewConfig.applyTo(weather);
    final scene =
        _previewConfig.sceneOverride ?? _effectiveScene ?? resolveScene(displayWeather);
    final band = _previewConfig.bandOverride ?? resolveTimeOfDay(displayWeather);
    final precipitationKind = resolvePrecipitationKind(displayWeather, scene);
    final fg = SceneForeground.of(
      scene,
      band,
      platformBrightness: Theme.of(context).brightness,
    );

    return Scaffold(
      backgroundColor: scaffoldBg,
      body: Stack(
        children: [
          Positioned.fill(
            child: WeatherSceneStack.fromWeather(
              weather: displayWeather,
              scene: scene,
              band: band,
              moonAgeOverride: _previewConfig.moonAgeOverride,
            ),
          ),
          WeatherIconStyleScope(
            style: _previewConfig.iconStyle,
            child: SafeArea(
              bottom: false,
              child: BackdropGroup(
                backdropKey: _backdropKey,
                child: _buildResponsiveContent(
                  displayWeather,
                  fg,
                  forecast,
                  precipitationKind: precipitationKind,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResponsiveContent(
    Weather weather,
    SceneForeground fg,
    List<WeatherForecast> forecast, {
    required PrecipitationKind precipitationKind,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isLandscapeCompact =
            constraints.maxHeight < 500 &&
            constraints.maxWidth >= AppSizes.mobileBreakpoint;
        final isTablet =
            constraints.maxWidth >= AppSizes.mobileBreakpoint &&
            constraints.maxHeight >= 500;

        if (isLandscapeCompact) {
          return _buildLandscapeCompactLayout(
            weather,
            fg,
            forecast,
            precipitationKind: precipitationKind,
          );
        }

        final content = _buildContent(
          weather,
          fg,
          forecast,
          precipitationKind: precipitationKind,
        );
        if (!isTablet) return content;

        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: content,
          ),
        );
      },
    );
  }

  Widget _buildLandscapeCompactLayout(
    Weather weather,
    SceneForeground fg,
    List<WeatherForecast> forecast, {
    required PrecipitationKind precipitationKind,
  }) {
    final topSpacing = precipitationKind != PrecipitationKind.none
        ? 28.0
        : AppSizes.spaceM;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 42,
          child: ScrollConfiguration(
            behavior: const _NoStretchScrollBehavior(),
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: AppSizes.spaceL),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildTopBar(weather, fg, compact: true),
                  _buildHero(weather, fg, compact: true),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          flex: 58,
          child: RefreshIndicator(
            color: fg.accentButter,
            backgroundColor: fg.isDark
                ? AppColors.smokedSurface
                : AppColors.lightGlassSurface,
            onRefresh: _refreshWeather,
            child: ScrollConfiguration(
              behavior: const _NoStretchScrollBehavior(),
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: SizedBox(height: topSpacing),
                  ),
                  ..._buildCardSlivers(
                    weather,
                    fg,
                    forecast,
                    precipitationKind: precipitationKind,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ───────────────────────── States ─────────────────────────

  Widget _buildError(Object? error) {
    final code = error is Failure ? error.code : null;
    final isLocationIssue =
        code == FailureCode.permission || code == FailureCode.location;
    final title = switch (code) {
      FailureCode.permission => AppStrings.errorPermission,
      FailureCode.location => AppStrings.errorLocation,
      _ => AppStrings.weatherLoadFailed,
    };
    final message = switch (code) {
      FailureCode.permission => AppStrings.errorPermissionDetail,
      FailureCode.location => AppStrings.errorLocationDetail,
      _ => AppStrings.errorWeatherServiceDetail,
    };
    final isDarkTheme = Theme.of(context).brightness == Brightness.dark;
    final surface = isDarkTheme ? AppColors.smokedSurface : AppColors.lightGlassSurface;
    final border = isDarkTheme ? AppColors.smokedBorder : AppColors.lightGlassTileBorder;
    final accent = isDarkTheme ? AppColors.accentButter : AppColors.lightAccentButter;
    final onAccent = isDarkTheme ? AppColors.smokedBackground : AppColors.white;
    final textPrimary = isDarkTheme
        ? AppColors.smokedTextPrimary
        : AppColors.lightTextPrimary;
    final textSecondary = isDarkTheme
        ? AppColors.smokedTextSecondary
        : AppColors.lightTextSecondary;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSizes.screenPaddingH),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: surface,
                shape: BoxShape.circle,
                border: Border.all(color: border),
              ),
              child: Icon(
                Icons.cloud_off_rounded,
                size: 30,
                color: accent,
              ),
            ),
            const SizedBox(height: AppSizes.spaceL),
            Text(
              title,
              style: AppTextStyles.titleMedium.copyWith(color: textPrimary),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSizes.spaceS),
            Text(
              message,
              style: AppTextStyles.bodySmall.copyWith(color: textSecondary),
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: AppSizes.spaceXL),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _loadWeatherForRoute,
                style: FilledButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: onAccent,
                ),
                child: const Text(AppStrings.retry),
              ),
            ),
            if (code == FailureCode.permission) ...[
              const SizedBox(height: AppSizes.spaceS),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  key: const ValueKey('weather_error_settings_button'),
                  onPressed: () => ref.read(openAppSettingsProvider)(),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: textPrimary,
                    side: BorderSide(color: border),
                  ),
                  child: const Text(AppStrings.openSettings),
                ),
              ),
            ],
            if (isLocationIssue) ...[
              const SizedBox(height: AppSizes.spaceS),
              TextButton(
                key: const ValueKey('weather_error_search_button'),
                onPressed: () => context.push(AppRoutePath.locationSearch),
                style: TextButton.styleFrom(foregroundColor: textPrimary),
                child: const Text(AppStrings.searchLocation),
              ),
            ],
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
    List<WeatherForecast> forecast, {
    required PrecipitationKind precipitationKind,
  }) {
    return RefreshIndicator(
      color: fg.accentButter,
      backgroundColor: fg.isDark ? AppColors.smokedSurface : AppColors.lightGlassSurface,
      onRefresh: _refreshWeather,
      child: ScrollConfiguration(
        behavior: const _NoStretchScrollBehavior(),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(child: _buildTopBar(weather, fg)),
            SliverToBoxAdapter(child: _buildHero(weather, fg)),
            const SliverToBoxAdapter(
              child: SizedBox(height: AppSizes.spaceXL + AppSizes.spaceM * 2),
            ),
            ..._buildCardSlivers(
              weather,
              fg,
              forecast,
              precipitationKind: precipitationKind,
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildCardSlivers(
    Weather weather,
    SceneForeground fg,
    List<WeatherForecast> forecast, {
    required PrecipitationKind precipitationKind,
  }) {
    return [
      if (weather.hourlyForecast.isNotEmpty) ...[
        SliverToBoxAdapter(
          child: HourlyForecastCard(
            forecast: weather.hourlyForecast,
            fg: fg,
            precipitationKind: precipitationKind,
            windSpeed: weather.windSpeed,
            sunrise: weather.sunrise,
            sunset: weather.sunset,
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: AppSizes.spaceM)),
      ],
      if (forecast.isNotEmpty) ...[
        SliverToBoxAdapter(
          child: ForecastCard(forecast: forecast, fg: fg),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: AppSizes.spaceM)),
      ],
      SliverToBoxAdapter(
        child: WeatherSummaryCard(weather: weather, fg: fg),
      ),
      const SliverToBoxAdapter(child: SizedBox(height: AppSizes.spaceM)),
      SliverToBoxAdapter(
        child: AirQualityCard(airQuality: weather.airQuality, fg: fg),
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
      const SliverToBoxAdapter(child: SizedBox(height: AppSizes.spaceM)),
      SliverToBoxAdapter(
        child: Center(
          child: TextButton(
            key: const ValueKey('data_licenses_button'),
            onPressed: () => showLicensePage(
              context: context,
              applicationName: AppStrings.appName,
              applicationVersion: AppStrings.appVersion,
            ),
            style: TextButton.styleFrom(foregroundColor: fg.heroSecondary),
            child: Text(
              AppStrings.dataSourcesAndLicenses,
              style: AppTextStyles.labelSmall.copyWith(color: fg.heroSecondary),
            ),
          ),
        ),
      ),
      const SliverToBoxAdapter(child: SizedBox(height: AppSizes.spaceXXL)),
    ];
  }

  /// 상단 바: 위치명 + 즐겨찾기/검색
  Widget _buildTopBar(
    Weather weather,
    SceneForeground fg, {
    bool compact = false,
  }) {
    final buttonGap = compact ? AppSizes.spaceXS : AppSizes.spaceS;
    final buttonSize = compact ? 36.0 : 40.0;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSizes.screenPaddingH,
        compact ? AppSizes.spaceS : AppSizes.spaceM,
        AppSizes.screenPaddingH - 4,
        compact ? AppSizes.spaceXS : AppSizes.spaceS,
      ),
      child: Row(
        children: [
          Icon(
            Icons.location_on_rounded,
            size: compact ? 18 : 20,
            color: fg.heroPrimary,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _displayLocation(weather),
                  style: AppTextStyles.location.copyWith(
                    color: fg.heroPrimary,
                    shadows: fg.heroShadows,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  _displayLocationSubtitle(weather),
                  style: AppTextStyles.labelSmall.copyWith(
                    color: fg.heroSecondary,
                    shadows: fg.heroShadows,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          if (widget.routeArgs != null) ...[
            _circleIconButton(
              key: const ValueKey('current_location_button'),
              icon: Icons.my_location_rounded,
              tooltip: AppStrings.currentLocation,
              fg: fg,
              size: buttonSize,
              onTap: () => context.go(AppRoutePath.home),
            ),
            SizedBox(width: buttonGap),
          ],
          _circleIconButton(
            icon: Icons.star_border_rounded,
            tooltip: AppStrings.openFavorites,
            fg: fg,
            size: buttonSize,
            onTap: () => context.push(AppRoutePath.favorites),
          ),
          SizedBox(width: buttonGap),
          if (kDebugMode && !compact) ...[
            _circleIconButton(
              key: const ValueKey('weather_scene_preview_button'),
              icon: _previewConfig.isActive
                  ? Icons.tune_rounded
                  : Icons.visibility_outlined,
              tooltip: AppStrings.weatherIconPreview,
              fg: fg,
              size: buttonSize,
              onTap: _showWeatherIconPreview,
            ),
            SizedBox(width: buttonGap),
          ],
          _circleIconButton(
            icon: Icons.search_rounded,
            tooltip: AppStrings.openLocationSearch,
            fg: fg,
            size: buttonSize,
            onTap: () => context.push(AppRoutePath.locationSearch),
          ),
        ],
      ),
    );
  }

  Widget _circleIconButton({
    Key? key,
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
    required SceneForeground fg,
    double size = 40.0,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        key: key,
        color: fg.circleButtonTint,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(icon, size: 18, color: fg.heroPrimary),
          ),
        ),
      ),
    );
  }

  void _showWeatherIconPreview() {
    final isDarkTheme = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: isDarkTheme
          ? AppColors.smokedSurface
          : AppColors.lightGlassSurface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSizes.radiusXL),
        ),
      ),
      builder: (_) => StatefulBuilder(
        builder: (context, setModalState) {
          return WeatherScenePreviewSheet(
            currentConfig: _previewConfig,
            onConfigChanged: (next) {
              setState(() => _previewConfig = next);
              setModalState(() {});
            },
          );
        },
      ),
    );
  }

  /// 히어로: 상태 레이블 + 온도 + 최고/최저 + 체감 + 대기질/특보/지연 배지
  Widget _buildHero(
    Weather weather,
    SceneForeground fg, {
    bool compact = false,
  }) {
    final maxTemperature = weather.maxTemperature == null
        ? '-'
        : '${weather.maxTemperature!.round()}°';
    final minTemperature = weather.minTemperature == null
        ? '-'
        : '${weather.minTemperature!.round()}°';
    final feelsLike = weather.feelsLike == null ? '-' : '${weather.feelsLike!.round()}°';
    final tempStyle = compact
        ? AppTextStyles.displayLarge.copyWith(
            fontSize: 48,
            color: fg.heroPrimary,
            shadows: fg.heroShadows,
          )
        : AppTextStyles.temperature.copyWith(
            color: fg.heroPrimary,
            shadows: fg.heroShadows,
          );
    final secondaryMetricStyle = AppTextStyles.bodyMedium.copyWith(
      fontWeight: FontWeight.w500,
      height: 1.4,
      color: fg.heroSecondary,
      shadows: fg.heroShadows,
    );

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSizes.screenPaddingH,
        compact ? AppSizes.spaceM : AppSizes.spaceXL + AppSizes.spaceM,
        AppSizes.screenPaddingH,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_previewConfig.isActive) ...[
            _PreviewActivePill(
              fg: fg,
              onReset: () => setState(() => _previewConfig = WeatherPreviewConfig.none),
            ),
            const SizedBox(height: AppSizes.spaceS),
          ],
          Text(
            localizedWeatherConditionFor(weather),
            style: AppTextStyles.weatherCondition.copyWith(
              color: fg.heroPrimary,
              shadows: fg.heroShadows,
            ),
          ),
          const SizedBox(height: AppSizes.spaceXS),
          Text(
            '${weather.temperature.round()}°',
            style: tempStyle,
          ),
          const SizedBox(height: AppSizes.spaceXS),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${AppStrings.todayHigh} $maxTemperature / ${AppStrings.todayLow} $minTemperature',
                  style: secondaryMetricStyle,
                ),
                const SizedBox(height: 2),
                Text(
                  '${AppStrings.feelsLike} $feelsLike',
                  style: secondaryMetricStyle,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSizes.spaceS),
          AirQualityBadge(airQuality: weather.airQuality, fg: fg),
          if (weather.weatherWarnings.isNotEmpty) ...[
            const SizedBox(height: AppSizes.spaceS),
            _WarningPill(
              title: weather.weatherWarnings.length == 1
                  ? weather.weatherWarnings.first.title
                  : '${weather.weatherWarnings.first.title} 외 ${weather.weatherWarnings.length - 1}건',
              fg: fg,
            ),
          ],
          if (weather.isStale) ...[
            const SizedBox(height: AppSizes.spaceS),
            _StaleStatusBanner(lastUpdated: weather.lastUpdated, fg: fg),
          ],
        ],
      ),
    );
  }

  String _rawLocation(Weather weather) {
    final location = weather.location.trim();
    if (location.isNotEmpty) return location;
    return widget.routeArgs?.address.trim() ?? '';
  }

  String _displayLocation(Weather weather) {
    final location = _rawLocation(weather);
    if (location.isEmpty) return AppStrings.currentLocation;
    return splitHeaderAddress(location).primary;
  }

  String _displayLocationSubtitle(Weather weather) {
    if (widget.routeArgs != null) {
      final routeAddr = widget.routeArgs!.address.trim();
      if (routeAddr.isNotEmpty && routeAddr != weather.location.trim()) {
        return routeAddr;
      }
    }
    final label = widget.routeArgs != null
        ? AppStrings.selectedLocationSubtitle
        : AppStrings.currentLocationSubtitle;
    final raw = _rawLocation(weather);
    if (raw.isEmpty) {
      // Open sea / outside Korea: no address, so show where the reading is for.
      return '${weather.latitude.toStringAsFixed(2)}, '
          '${weather.longitude.toStringAsFixed(2)} · $label';
    }
    final region = splitHeaderAddress(raw).region;
    return region == null ? label : '$region · $label';
  }
}

final _sidoTokenPattern = RegExp(r'(특별시|광역시|특별자치시|특별자치도|도)$');

/// Splits `서울특별시 종로구 수송동` into primary `종로구 수송동` and region
/// `서울특별시`, so the one-line header keeps the 시군구·읍면동 visible
/// instead of ellipsizing it behind a long 시도 name.
@visibleForTesting
({String primary, String? region}) splitHeaderAddress(String address) {
  final tokens = address.trim().split(RegExp(r'\s+'));
  if (tokens.length < 2 || !_sidoTokenPattern.hasMatch(tokens.first)) {
    return (primary: address.trim(), region: null);
  }
  return (primary: tokens.skip(1).join(' '), region: tokens.first);
}

class _PreviewActivePill extends StatelessWidget {
  final SceneForeground fg;
  final VoidCallback onReset;

  const _PreviewActivePill({required this.fg, required this.onReset});

  @override
  Widget build(BuildContext context) {
    return Material(
      key: const ValueKey('weather_preview_active_banner'),
      color: fg.glassTint,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSizes.radiusFull),
        side: BorderSide(color: fg.accentButter.withValues(alpha: 0.45)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onReset,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.visibility_rounded,
                size: 14,
                color: fg.accentButter,
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  AppStrings.weatherPreviewActiveBanner,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.labelSmall.copyWith(
                    color: fg.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WarningPill extends StatelessWidget {
  final String title;
  final SceneForeground fg;

  const _WarningPill({required this.title, required this.fg});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: fg.glassTint,
        borderRadius: BorderRadius.circular(AppSizes.radiusFull),
        border: Border.all(color: fg.accentCoral.withValues(alpha: 0.60)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.warning_amber_rounded,
            size: 14,
            color: fg.accentCoral,
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.labelSmall.copyWith(
                color: fg.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StaleStatusBanner extends StatelessWidget {
  final DateTime lastUpdated;
  final SceneForeground fg;

  const _StaleStatusBanner({required this.lastUpdated, required this.fg});

  @override
  Widget build(BuildContext context) {
    final hh = lastUpdated.hour.toString().padLeft(2, '0');
    final mm = lastUpdated.minute.toString().padLeft(2, '0');
    final text =
        '${AppStrings.staleLastUpdatedPrefix}$hh:$mm${AppStrings.staleOfflineSuffix}';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: fg.glassTint,
        borderRadius: BorderRadius.circular(AppSizes.radiusFull),
        border: Border.all(color: fg.glassBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.schedule_rounded,
            size: 13,
            color: fg.textSecondary,
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.labelSmall.copyWith(color: fg.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}

/// 로딩 표시
class _LoadingView extends StatelessWidget {
  const _LoadingView();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Center(
      child: CircularProgressIndicator(
        color: isDark ? AppColors.accentButter : AppColors.lightAccentButter,
        strokeWidth: 2.5,
      ),
    );
  }
}

/// Android Material 3의 [StretchingOverscrollIndicator]를 비활성화하는
/// 날씨 메인 화면 전용 [ScrollBehavior].
///
/// Flutter Impeller에서 스트레치 셰이더가 오프스크린 `ImageFiltered(saveLayer)`를
/// 생성해 하위 [GlassCard]의 [BackdropFilter] 배경 샘플링이 차단되는 문제를 방지한다.
class _NoStretchScrollBehavior extends MaterialScrollBehavior {
  const _NoStretchScrollBehavior();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return child;
  }
}
