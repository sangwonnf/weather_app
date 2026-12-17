import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/scene_foreground.dart';
import '../../../../core/utils/address_formatter.dart';
import '../../../../core/utils/korean_particle.dart';
import '../../../../core/utils/weather_condition_formatter.dart';
import '../../../../core/widgets/atmospheric_backdrop.dart';
import '../../../../core/widgets/glass_card.dart';
import '../../../../core/widgets/no_stretch_scroll_behavior.dart';
import '../../../../core/widgets/weather_icon.dart';
import '../../../../shared/navigation/app_routes.dart';
import '../../../weather/api/weather_route.dart';
import '../../application/providers/favorites_providers.dart';
import '../../domain/entities/favorite_location.dart';

class FavoritesListPage extends ConsumerStatefulWidget {
  const FavoritesListPage({super.key});

  @override
  ConsumerState<FavoritesListPage> createState() => _FavoritesListPageState();
}

class _FavoritesListPageState extends ConsumerState<FavoritesListPage> {
  final BackdropKey _backdropKey = BackdropKey();
  bool _isEditMode = false;

  Future<void> _removeFavorite(
    FavoriteLocation favorite,
    SceneForeground fg,
  ) async {
    final removed = await ref
        .read(favoritesListProvider.notifier)
        .removeFavorite(favorite.id);
    if (!mounted) return;
    final remaining = ref.read(favoritesListProvider).valueOrNull ?? const [];
    if (remaining.isEmpty && _isEditMode) {
      setState(() => _isEditMode = false);
    }
    _showGlassSnackBar(
      context,
      fg,
      removed
          ? '${withObjectParticle(favorite.name)}${AppStrings.favoriteRemovedSuffix}'
          : AppStrings.deleteFailed,
    );
  }

  Future<void> _confirmClearAll(SceneForeground fg) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: fg.dialogSurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSizes.radiusXL),
          side: BorderSide(color: fg.glassBorder),
        ),
        title: Text(
          AppStrings.clearAllFavoritesTitle,
          style: AppTextStyles.titleMedium.copyWith(color: fg.textPrimary),
        ),
        content: Text(
          AppStrings.clearAllFavoritesMessage,
          style: AppTextStyles.bodyMedium.copyWith(color: fg.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            style: TextButton.styleFrom(foregroundColor: fg.textSecondary),
            child: const Text(AppStrings.cancel),
          ),
          FilledButton(
            key: const ValueKey('favorites_clear_all_confirm_button'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: fg.accentCoral,
              foregroundColor: AppColors.white,
              minimumSize: const Size(76, 44),
            ),
            child: const Text(AppStrings.delete),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    final cleared = await ref.read(favoritesListProvider.notifier).clearAllFavorites();
    if (!mounted) return;
    setState(() => _isEditMode = false);
    _showGlassSnackBar(
      context,
      fg,
      cleared ? AppStrings.favoritesCleared : AppStrings.deleteFailed,
    );
  }

  @override
  Widget build(BuildContext context) {
    final favorites = ref.watch(favoritesListProvider);
    final brightness = Theme.of(context).brightness;
    final ambient = resolveAmbientScene(
      ref.watch(favoritesAmbientSceneProvider),
      platformBrightness: brightness,
    );
    final fg = SceneForeground.of(
      ambient.scene,
      ambient.band,
      platformBrightness: brightness,
    );
    final scaffoldBg = brightness == Brightness.dark
        ? AppColors.smokedBackground
        : AppColors.lightGlassBackground;

    final loadedItems = favorites.valueOrNull;
    final hasItems = loadedItems != null && loadedItems.isNotEmpty;
    final effectiveEditMode = _isEditMode && hasItems;

    return AnnotatedRegion(
      value: systemOverlayStyleForScene(ambient.scene, ambient.band),
      child: Scaffold(
        backgroundColor: scaffoldBg,
        body: Stack(
          children: [
            Positioned.fill(
              child: AtmosphericBackdrop(
                scene: ambient.scene,
                band: ambient.band,
              ),
            ),
            SafeArea(
              bottom: false,
              child: BackdropGroup(
                backdropKey: _backdropKey,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final isCompact =
                        constraints.maxHeight < 500 &&
                        constraints.maxWidth >= AppSizes.mobileBreakpoint;
                    final isTablet = constraints.maxWidth >= AppSizes.mobileBreakpoint;

                    final body = Column(
                      children: [
                        _buildTopBar(
                          context: context,
                          fg: fg,
                          compact: isCompact,
                          itemCount: loadedItems?.length,
                          hasItems: hasItems,
                          isEditMode: effectiveEditMode,
                        ),
                        Expanded(
                          child: RefreshIndicator(
                            color: fg.accentButter,
                            backgroundColor: fg.dialogSurface,
                            onRefresh: () => ref
                                .read(favoritesListProvider.notifier)
                                .refreshFavorites(),
                            child: ScrollConfiguration(
                              behavior: const NoStretchScrollBehavior(),
                              child: CustomScrollView(
                                physics: const AlwaysScrollableScrollPhysics(),
                                slivers: [
                                  SliverPadding(
                                    padding: EdgeInsets.fromLTRB(
                                      AppSizes.screenPaddingH,
                                      isCompact ? AppSizes.spaceS : AppSizes.spaceM,
                                      AppSizes.screenPaddingH,
                                      0,
                                    ),
                                    sliver: SliverToBoxAdapter(
                                      child: _CurrentLocationGlassCard(
                                        fg: fg,
                                        onTap: () => context.go(AppRoutePath.home),
                                      ),
                                    ),
                                  ),
                                  ..._buildStateSlivers(
                                    context: context,
                                    favorites: favorites,
                                    fg: fg,
                                    isEditMode: effectiveEditMode,
                                  ),
                                  const SliverToBoxAdapter(
                                    child: SizedBox(height: AppSizes.spaceXXL),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    );

                    if (!isTablet) return body;
                    return Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 720),
                        child: body,
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar({
    required BuildContext context,
    required SceneForeground fg,
    required bool compact,
    required int? itemCount,
    required bool hasItems,
    required bool isEditMode,
  }) {
    final buttonSize = compact ? 36.0 : 40.0;
    final subtitle = itemCount != null && itemCount > 0
        ? '$itemCount${AppStrings.savedLocationCountSuffix}'
        : null;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSizes.screenPaddingH,
        compact ? AppSizes.spaceS : AppSizes.spaceM,
        AppSizes.screenPaddingH,
        compact ? AppSizes.spaceXS : AppSizes.spaceS,
      ),
      child: Row(
        children: [
          CircleGlassIconButton(
            key: const ValueKey('favorites_back_button'),
            icon: Icons.arrow_back_ios_new_rounded,
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            fg: fg,
            size: buttonSize,
            onTap: () => context.canPop() ? context.pop() : context.go(AppRoutePath.home),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  AppStrings.favoriteLocations,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.titleLarge.copyWith(
                    color: fg.heroPrimary,
                    shadows: fg.heroShadows,
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.labelSmall.copyWith(
                      color: fg.heroSecondary,
                      shadows: fg.heroShadows,
                    ),
                  ),
              ],
            ),
          ),
          if (hasItems) ...[
            const SizedBox(width: AppSizes.spaceS),
            CircleGlassIconButton(
              key: const ValueKey('favorites_edit_toggle_button'),
              icon: isEditMode ? Icons.check_rounded : Icons.edit_outlined,
              tooltip: isEditMode ? AppStrings.done : AppStrings.edit,
              fg: fg,
              size: buttonSize,
              fillColor: isEditMode ? fg.accentButter : null,
              iconColor: isEditMode ? fg.onAccentButter : null,
              onTap: () => setState(() => _isEditMode = !_isEditMode),
            ),
          ],
          const SizedBox(width: AppSizes.spaceS),
          CircleGlassIconButton(
            key: const ValueKey('favorites_open_search_button'),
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

  List<Widget> _buildStateSlivers({
    required BuildContext context,
    required AsyncValue<List<FavoriteLocation>> favorites,
    required SceneForeground fg,
    required bool isEditMode,
  }) {
    return favorites.when(
      loading: () => [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            AppSizes.screenPaddingH,
            AppSizes.spaceM,
            AppSizes.screenPaddingH,
            0,
          ),
          sliver: SliverToBoxAdapter(
            child: _GlassStatusCard(
              fg: fg,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSizes.spaceL),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(
                      color: fg.accentButter,
                      strokeWidth: 2.5,
                    ),
                    const SizedBox(height: AppSizes.spaceM),
                    Text(
                      AppStrings.loading,
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: fg.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
      error: (_, __) => [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            AppSizes.screenPaddingH,
            AppSizes.spaceM,
            AppSizes.screenPaddingH,
            0,
          ),
          sliver: SliverToBoxAdapter(
            child: _GlassEmptyState(
              fg: fg,
              icon: Icons.error_outline_rounded,
              iconColor: fg.accentCoral,
              title: AppStrings.favoritesLoadFailed,
              message: AppStrings.tryAgainLater,
              actionLabel: AppStrings.retry,
              onAction: () => ref.read(favoritesListProvider.notifier).refreshFavorites(),
            ),
          ),
        ),
      ],
      data: (items) {
        if (items.isEmpty) {
          return [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppSizes.screenPaddingH,
                AppSizes.spaceM,
                AppSizes.screenPaddingH,
                0,
              ),
              sliver: SliverToBoxAdapter(
                child: _GlassEmptyState(
                  fg: fg,
                  icon: Icons.star_border_rounded,
                  iconColor: fg.accentButter,
                  title: AppStrings.noSavedLocations,
                  message: AppStrings.saveLocationHint,
                  actionLabel: AppStrings.searchLocationAction,
                  actionIcon: Icons.search_rounded,
                  onAction: () => context.push(AppRoutePath.locationSearch),
                ),
              ),
            ),
          ];
        }

        return [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              AppSizes.screenPaddingH,
              AppSizes.spaceL - 4,
              AppSizes.screenPaddingH,
              AppSizes.spaceS,
            ),
            sliver: SliverToBoxAdapter(
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      AppStrings.savedLocationsSection,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.labelLarge.copyWith(
                        color: fg.heroPrimary,
                        shadows: fg.heroShadows,
                      ),
                    ),
                  ),
                  if (isEditMode) ...[
                    const SizedBox(width: AppSizes.spaceS),
                    Material(
                      key: const ValueKey('favorites_clear_all_button'),
                      color: fg.circleButtonTint,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppSizes.radiusFull),
                        side: BorderSide(
                          color: fg.accentCoral.withValues(alpha: 0.45),
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => _confirmClearAll(fg),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          child: Text(
                            AppStrings.clearAll,
                            style: AppTextStyles.labelSmall.copyWith(
                              color: fg.heroPrimary,
                              fontWeight: FontWeight.w700,
                              shadows: fg.heroShadows,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSizes.screenPaddingH,
            ),
            sliver: SliverList.separated(
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: AppSizes.spaceS + 2),
              itemBuilder: (context, index) {
                final favorite = items[index];
                return _FavoriteGlassCard(
                  favorite: favorite,
                  fg: fg,
                  isEditMode: isEditMode,
                  onTap: () => context.go(
                    AppRoutePath.home,
                    extra: WeatherRouteArgs(
                      latitude: favorite.latitude,
                      longitude: favorite.longitude,
                      address: favorite.name,
                    ),
                  ),
                  onRemove: () => _removeFavorite(favorite, fg),
                );
              },
            ),
          ),
        ];
      },
    );
  }
}

void _showGlassSnackBar(
  BuildContext context,
  SceneForeground fg,
  String message,
) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      backgroundColor: fg.snackBarBackground,
      behavior: SnackBarBehavior.floating,
      elevation: 0,
      margin: const EdgeInsets.fromLTRB(
        AppSizes.screenPaddingH,
        0,
        AppSizes.screenPaddingH,
        AppSizes.spaceM,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSizes.radiusL),
        side: BorderSide(color: fg.glassBorder),
      ),
      content: Text(
        message,
        style: AppTextStyles.bodyMedium.copyWith(
          color: AppColors.smokedTextPrimary,
        ),
      ),
    ),
  );
}

class _CurrentLocationGlassCard extends StatelessWidget {
  final SceneForeground fg;
  final VoidCallback onTap;

  const _CurrentLocationGlassCard({
    required this.fg,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      key: const ValueKey('favorites_current_location_tile'),
      tint: fg.glassTint,
      borderColor: fg.glassBorder,
      radius: AppSizes.radiusXL,
      padding: EdgeInsets.zero,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: fg.accentButter.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: fg.accentButter.withValues(alpha: 0.36),
                    ),
                  ),
                  child: Icon(
                    Icons.my_location_rounded,
                    color: fg.accentButter,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          Text(
                            AppStrings.currentLocation,
                            style: AppTextStyles.titleMedium.copyWith(
                              color: fg.textPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: fg.tileFill,
                              borderRadius: BorderRadius.circular(
                                AppSizes.radiusFull,
                              ),
                              border: Border.all(color: fg.tileBorder),
                            ),
                            child: Text(
                              AppStrings.currentLocationGpsBadge,
                              style: AppTextStyles.overline.copyWith(
                                color: fg.accentButter,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        AppStrings.currentLocationWeatherHint,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodySmall.copyWith(
                          color: fg.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSizes.spaceXS),
                Icon(
                  Icons.chevron_right_rounded,
                  color: fg.textTertiary,
                  size: 22,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FavoriteGlassCard extends StatelessWidget {
  final FavoriteLocation favorite;
  final SceneForeground fg;
  final bool isEditMode;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  const _FavoriteGlassCard({
    required this.favorite,
    required this.fg,
    required this.isEditMode,
    required this.onTap,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final split = splitHeaderAddress(favorite.name);
    final region = split.region ?? favorite.country;
    final hasWeather = favorite.hasWeatherData;
    final conditionLabel = hasWeather
        ? localizedWeatherCondition(favorite.condition!)
        : null;
    final subtitle = conditionLabel == null ? region : '$region · $conditionLabel';
    final isLargeText = MediaQuery.textScalerOf(context).scale(1.0) > 1.25;
    final badgeSize = isLargeText ? 38.0 : 44.0;
    final deleteSize = isLargeText ? 36.0 : 40.0;

    return GlassCard(
      tint: fg.glassTint,
      borderColor: isEditMode ? fg.accentCoral.withValues(alpha: 0.40) : fg.glassBorder,
      radius: AppSizes.radiusXL,
      padding: EdgeInsets.zero,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              isLargeText ? 12 : 16,
              14,
              isLargeText ? 8 : 10,
              14,
            ),
            child: Row(
              children: [
                if (hasWeather)
                  Container(
                    width: badgeSize,
                    height: badgeSize,
                    decoration: BoxDecoration(
                      color: fg.tileFill,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: fg.tileBorder),
                    ),
                    child: Center(
                      child: WeatherIcon(
                        condition: favorite.condition!,
                        size: isLargeText ? 24 : 28,
                        styleOverride: WeatherIconStyle.flatVector,
                      ),
                    ),
                  )
                else
                  Container(
                    width: badgeSize,
                    height: badgeSize,
                    decoration: BoxDecoration(
                      color: fg.accentButter.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: fg.accentButter.withValues(alpha: 0.32),
                      ),
                    ),
                    child: Icon(
                      Icons.star_rounded,
                      color: fg.accentButter,
                      size: isLargeText ? 19 : 21,
                    ),
                  ),
                SizedBox(width: isLargeText ? 10 : 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        split.primary,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.titleMedium.copyWith(
                          color: fg.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodySmall.copyWith(
                          color: fg.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (hasWeather) ...[
                  SizedBox(width: isLargeText ? 6 : AppSizes.spaceS),
                  Text(
                    '${favorite.temperature!.round()}°',
                    style:
                        (isLargeText
                                ? AppTextStyles.titleLarge
                                : AppTextStyles.headlineMedium)
                            .copyWith(
                              color: fg.textPrimary,
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                  ),
                ],
                SizedBox(width: isLargeText ? 4 : AppSizes.spaceXS),
                Tooltip(
                  message: AppStrings.deleteFavorite,
                  child: Material(
                    color: isEditMode
                        ? fg.accentCoral.withValues(alpha: 0.16)
                        : fg.tileFill,
                    shape: CircleBorder(
                      side: BorderSide(
                        color: isEditMode
                            ? fg.accentCoral.withValues(alpha: 0.45)
                            : fg.tileBorder,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: onRemove,
                      child: SizedBox(
                        width: deleteSize,
                        height: deleteSize,
                        child: Icon(
                          isEditMode ? Icons.delete_outline_rounded : Icons.close_rounded,
                          size: 18,
                          color: isEditMode ? fg.accentCoral : fg.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GlassStatusCard extends StatelessWidget {
  final SceneForeground fg;
  final Widget child;

  const _GlassStatusCard({
    required this.fg,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      tint: fg.glassTint,
      borderColor: fg.glassBorder,
      radius: AppSizes.radiusXL,
      padding: const EdgeInsets.all(AppSizes.paddingL),
      child: Center(child: child),
    );
  }
}

class _GlassEmptyState extends StatelessWidget {
  final SceneForeground fg;
  final IconData icon;
  final Color iconColor;
  final String title;
  final String message;
  final String? actionLabel;
  final IconData? actionIcon;
  final VoidCallback? onAction;

  const _GlassEmptyState({
    required this.fg,
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.message,
    this.actionLabel,
    this.actionIcon,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return _GlassStatusCard(
      fg: fg,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: fg.tileFill,
              shape: BoxShape.circle,
              border: Border.all(color: fg.tileBorder),
            ),
            child: Icon(icon, size: 30, color: iconColor),
          ),
          const SizedBox(height: AppSizes.spaceM),
          Text(
            title,
            textAlign: TextAlign.center,
            style: AppTextStyles.titleMedium.copyWith(
              color: fg.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSizes.spaceS),
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppTextStyles.bodyMedium.copyWith(color: fg.textSecondary),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: AppSizes.spaceL),
            SizedBox(
              width: double.infinity,
              child: actionIcon != null
                  ? FilledButton.icon(
                      onPressed: onAction,
                      style: FilledButton.styleFrom(
                        backgroundColor: fg.accentButter,
                        foregroundColor: fg.onAccentButter,
                        minimumSize: const Size(
                          AppSizes.buttonMinWidth,
                          AppSizes.buttonHeightM,
                        ),
                      ),
                      icon: Icon(actionIcon, size: 19),
                      label: Text(actionLabel!),
                    )
                  : FilledButton(
                      onPressed: onAction,
                      style: FilledButton.styleFrom(
                        backgroundColor: fg.accentButter,
                        foregroundColor: fg.onAccentButter,
                        minimumSize: const Size(
                          AppSizes.buttonMinWidth,
                          AppSizes.buttonHeightM,
                        ),
                      ),
                      child: Text(actionLabel!),
                    ),
            ),
          ],
        ],
      ),
    );
  }
}
