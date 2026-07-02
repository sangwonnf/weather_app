import 'package:flutter/foundation.dart' show kDebugMode;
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
import '../widgets/weather_details_card.dart';
import '../widgets/weather_icon.dart';

/// 날씨 메인 페이지 — 날씨/시간대별 일러스트 배경 위 토스 스타일 글래스 UI
///
/// 하늘·풍경 일러스트 배경을 풀블리드로 깔고, 그 위에 큼직한 온도와
/// 반투명 글래스 카드로 정보를 올립니다. 텍스트 색은 시간대에 맞춰 자동 조정됩니다.
class WeatherPageNew extends ConsumerStatefulWidget {
  const WeatherPageNew({super.key});

  @override
  ConsumerState<WeatherPageNew> createState() => _WeatherPageNewState();
}

class _WeatherPageNewState extends ConsumerState<WeatherPageNew> {
  // 디버그 전용 장면/시간대 오버라이드 (release 빌드에서는 사용 안 함)
  WeatherScene? _debugScene;
  TimeOfDayBand? _debugBand;

  @override
  void initState() {
    super.initState();
    // 첫 프레임 이후 현재 위치 날씨 로드
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(currentWeatherProvider.notifier).loadCurrentLocationWeather();
    });
  }

  @override
  Widget build(BuildContext context) {
    final weatherState = ref.watch(currentWeatherProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: weatherState.when(
        loading: () => const SafeArea(bottom: false, child: _LoadingView()),
        error: (error, _) =>
            SafeArea(bottom: false, child: _buildError(error.toString())),
        data: (weather) {
          if (weather == null) return const SafeArea(bottom: false, child: _LoadingView());

          final scene = _debugScene ?? resolveScene(weather);
          final band = _debugBand ?? resolveTimeOfDay(weather);
          final fg = SceneForeground.of(band);

          return Stack(
            children: [
              Positioned.fill(child: WeatherBackground(scene: scene, band: band)),
              Positioned.fill(child: WeatherEffectOverlay(scene: scene, band: band)),
              SafeArea(bottom: false, child: _buildContent(weather, fg)),
              if (kDebugMode) _buildDebugBar(scene, band),
            ],
          );
        },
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
              child: const Icon(Icons.cloud_off_rounded, size: 30, color: AppColors.textTertiary),
            ),
            const SizedBox(height: AppSizes.spaceL),
            Text('날씨를 불러오지 못했어요', style: AppTextStyles.titleMedium, textAlign: TextAlign.center),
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
                onPressed: () =>
                    ref.read(currentWeatherProvider.notifier).loadCurrentLocationWeather(),
                child: const Text('다시 시도'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ───────────────────────── Content ─────────────────────────

  Widget _buildContent(Weather weather, SceneForeground fg) {
    final forecastState = ref.watch(weatherForecastNotifierProvider);
    final forecast = forecastState.valueOrNull ?? [];
    final isRefreshing = ref.watch(currentWeatherProvider).isLoading;

    return RefreshIndicator(
      color: AppColors.primary,
      backgroundColor: AppColors.surface,
      onRefresh: () async {
        await ref.read(currentWeatherProvider.notifier).refreshWeather();
        await ref.read(weatherForecastNotifierProvider.notifier).refreshForecast();
      },
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(child: _buildTopBar(weather, isRefreshing, fg)),
          SliverToBoxAdapter(child: _buildHero(weather, fg)),
          const SliverToBoxAdapter(child: SizedBox(height: AppSizes.spaceXL)),
          SliverToBoxAdapter(child: WeatherDetailsCard(weather: weather, fg: fg)),
          const SliverToBoxAdapter(child: SizedBox(height: AppSizes.spaceXL)),
          if (forecast.isNotEmpty)
            SliverToBoxAdapter(child: ForecastCard(forecast: forecast, fg: fg)),
          const SliverToBoxAdapter(child: SizedBox(height: AppSizes.spaceXXL)),
        ],
      ),
    );
  }

  /// 상단 바: 위치명 + 새로고침/즐겨찾기
  Widget _buildTopBar(Weather weather, bool isRefreshing, SceneForeground fg) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSizes.screenPaddingH,
        AppSizes.spaceM,
        AppSizes.screenPaddingH - 4,
        AppSizes.spaceS,
      ),
      child: Row(
        children: [
          Icon(Icons.location_on_rounded, size: 20, color: fg.iconColor),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              weather.location,
              style: AppTextStyles.location.copyWith(color: fg.textPrimary),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          _circleIconButton(
            icon: Icons.refresh_rounded,
            loading: isRefreshing,
            fg: fg,
            onTap: () => ref.read(currentWeatherProvider.notifier).refreshWeather(),
          ),
          const SizedBox(width: AppSizes.spaceS),
          _circleIconButton(
            icon: Icons.star_rounded,
            fg: fg,
            onTap: () => context.push('/favorites'),
          ),
        ],
      ),
    );
  }

  Widget _circleIconButton({
    required IconData icon,
    required VoidCallback onTap,
    required SceneForeground fg,
    bool loading = false,
  }) {
    return Material(
      color: fg.circleButtonTint,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: 40,
          height: 40,
          child: loading
              ? Padding(
                  padding: const EdgeInsets.all(11),
                  child: CircularProgressIndicator(strokeWidth: 2, color: fg.textSecondary),
                )
              : Icon(icon, size: 20, color: fg.textPrimary),
        ),
      ),
    );
  }

  /// 히어로: 날씨 아이콘 + 큼직한 온도 + 상태/최고최저
  Widget _buildHero(Weather weather, SceneForeground fg) {
    final hasRange = weather.maxTemperature != null && weather.minTemperature != null;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSizes.screenPaddingH,
        AppSizes.spaceL,
        AppSizes.screenPaddingH,
        0,
      ),
      child: Column(
        children: [
          WeatherIcon(condition: weather.condition, size: AppSizes.weatherIconSize),
          const SizedBox(height: AppSizes.spaceL),
          Text(
            weather.description,
            style: AppTextStyles.weatherCondition
                .copyWith(color: fg.textSecondary, shadows: fg.heroShadows),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSizes.spaceS),
          // 큰 온도 (오른쪽 위 도 단위 정렬)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${weather.temperature.round()}',
                style: AppTextStyles.temperature
                    .copyWith(color: fg.textPrimary, shadows: fg.heroShadows),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  '°',
                  style: AppTextStyles.temperature.copyWith(
                    fontWeight: FontWeight.w400,
                    color: fg.textTertiary,
                    shadows: fg.heroShadows,
                  ),
                ),
              ),
            ],
          ),
          if (hasRange) ...[
            const SizedBox(height: AppSizes.spaceXS),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '최고 ${weather.maxTemperature!.round()}°',
                  style: AppTextStyles.titleSmall
                      .copyWith(color: AppColors.error, shadows: fg.heroShadows),
                ),
                Container(
                  width: 1,
                  height: 12,
                  margin: const EdgeInsets.symmetric(horizontal: AppSizes.spaceS),
                  color: fg.glassBorder,
                ),
                Text(
                  '최저 ${weather.minTemperature!.round()}°',
                  style: AppTextStyles.titleSmall
                      .copyWith(color: fg.isDark ? AppColors.snowy : AppColors.primary,
                          shadows: fg.heroShadows),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  // ───────────────────────── Debug ─────────────────────────

  /// 디버그 전용: 모든 장면×시간대를 실제 날씨/시각 없이 미리보기.
  Widget _buildDebugBar(WeatherScene scene, TimeOfDayBand band) {
    return Positioned(
      left: 12,
      bottom: 12,
      child: SafeArea(
        child: Wrap(
          spacing: 8,
          children: [
            _debugChip('🌦 ${scene.name}', () {
              setState(() {
                final values = WeatherScene.values;
                _debugScene = values[((_debugScene ?? scene).index + 1) % values.length];
              });
            }),
            _debugChip('🕓 ${band.name}', () {
              setState(() {
                final values = TimeOfDayBand.values;
                _debugBand = values[((_debugBand ?? band).index + 1) % values.length];
              });
            }),
            _debugChip('reset', () {
              setState(() {
                _debugScene = null;
                _debugBand = null;
              });
            }),
          ],
        ),
      ),
    );
  }

  Widget _debugChip(String label, VoidCallback onTap) {
    return Material(
      color: Colors.black.withValues(alpha: 0.45),
      borderRadius: BorderRadius.circular(AppSizes.radiusFull),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Text(
            label,
            style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ),
      ),
    );
  }
}

/// 로딩 표시 (배경 없이 흰 화면)
class _LoadingView extends StatelessWidget {
  const _LoadingView();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: CircularProgressIndicator(color: AppColors.primary, strokeWidth: 2.5),
    );
  }
}
