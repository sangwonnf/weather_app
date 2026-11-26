import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../shared/navigation/app_routes.dart';
import '../../../weather/api/weather_route.dart';
import '../../application/providers/favorites_providers.dart';
import '../../domain/entities/favorite_location.dart';

class FavoritesListPage extends ConsumerWidget {
  const FavoritesListPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favorites = ref.watch(favoritesListProvider);
    final isDarkTheme = Theme.of(context).brightness == Brightness.dark;
    final bg = isDarkTheme ? AppColors.smokedBackground : AppColors.lightGlassBackground;
    final surface = isDarkTheme ? AppColors.smokedSurface : AppColors.lightGlassSurface;
    final textPrimary = isDarkTheme
        ? AppColors.smokedTextPrimary
        : AppColors.lightTextPrimary;
    final accent = isDarkTheme ? AppColors.accentButter : AppColors.lightAccentButter;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        foregroundColor: textPrimary,
        systemOverlayStyle: isDarkTheme
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
        iconTheme: IconThemeData(color: textPrimary),
        titleTextStyle: AppTextStyles.titleLarge.copyWith(color: textPrimary),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(AppRoutePath.home),
        ),
        title: const Text(AppStrings.favoriteLocations),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSizes.screenPaddingH,
              AppSizes.spaceM,
              AppSizes.screenPaddingH,
              AppSizes.spaceXS,
            ),
            child: _CurrentLocationTile(
              onTap: () => context.go(AppRoutePath.home),
            ),
          ),
          Expanded(
            child: favorites.when(
              loading: () => Center(
                child: CircularProgressIndicator(color: accent),
              ),
              error: (_, __) => _EmptyState(
                icon: Icons.error_outline_rounded,
                title: AppStrings.favoritesLoadFailed,
                message: AppStrings.tryAgainLater,
                actionLabel: AppStrings.retry,
                onAction: () =>
                    ref.read(favoritesListProvider.notifier).refreshFavorites(),
              ),
              data: (items) => items.isEmpty
                  ? const _EmptyState(
                      icon: Icons.star_border_rounded,
                      title: AppStrings.noSavedLocations,
                      message: AppStrings.saveLocationHint,
                    )
                  : RefreshIndicator(
                      color: accent,
                      backgroundColor: surface,
                      onRefresh: () =>
                          ref.read(favoritesListProvider.notifier).refreshFavorites(),
                      child: ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(
                          AppSizes.screenPaddingH,
                          AppSizes.spaceS,
                          AppSizes.screenPaddingH,
                          AppSizes.spaceXXL,
                        ),
                        itemCount: items.length,
                        separatorBuilder: (_, __) =>
                            const SizedBox(height: AppSizes.spaceS),
                        itemBuilder: (context, index) => _FavoriteTile(
                          favorite: items[index],
                          onTap: () => context.go(
                            AppRoutePath.home,
                            extra: WeatherRouteArgs(
                              latitude: items[index].latitude,
                              longitude: items[index].longitude,
                              address: items[index].name,
                            ),
                          ),
                          onRemove: () => ref
                              .read(favoritesListProvider.notifier)
                              .removeFavorite(items[index].id),
                        ),
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CurrentLocationTile extends StatelessWidget {
  final VoidCallback onTap;

  const _CurrentLocationTile({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isDarkTheme = Theme.of(context).brightness == Brightness.dark;
    final surface = isDarkTheme ? AppColors.smokedSurface : AppColors.lightGlassSurface;
    final border = isDarkTheme ? AppColors.smokedBorder : AppColors.lightGlassTileBorder;
    final accent = isDarkTheme ? AppColors.accentButter : AppColors.lightAccentButter;
    final textPrimary = isDarkTheme
        ? AppColors.smokedTextPrimary
        : AppColors.lightTextPrimary;
    final textSecondary = isDarkTheme
        ? AppColors.smokedTextSecondary
        : AppColors.lightTextSecondary;
    final textTertiary = isDarkTheme
        ? AppColors.smokedTextTertiary
        : AppColors.lightTextTertiary;

    return Material(
      key: const ValueKey('favorites_current_location_tile'),
      color: surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSizes.radiusL),
        side: BorderSide(color: border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSizes.paddingM,
            AppSizes.paddingM,
            AppSizes.paddingS,
            AppSizes.paddingM,
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: accent.withValues(alpha: 0.35),
                  ),
                ),
                child: Icon(
                  Icons.my_location_rounded,
                  color: accent,
                  size: 20,
                ),
              ),
              const SizedBox(width: AppSizes.spaceM),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${AppStrings.currentLocation} (GPS)',
                      style: AppTextStyles.titleMedium.copyWith(
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      AppStrings.currentLocationSubtitle,
                      style: AppTextStyles.bodySmall.copyWith(
                        color: textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: textTertiary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FavoriteTile extends StatelessWidget {
  final FavoriteLocation favorite;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  const _FavoriteTile({
    required this.favorite,
    required this.onTap,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final isDarkTheme = Theme.of(context).brightness == Brightness.dark;
    final surface = isDarkTheme ? AppColors.smokedSurface : AppColors.lightGlassSurface;
    final border = isDarkTheme ? AppColors.smokedBorder : AppColors.lightGlassTileBorder;
    final accent = isDarkTheme ? AppColors.accentButter : AppColors.lightAccentButter;
    final textPrimary = isDarkTheme
        ? AppColors.smokedTextPrimary
        : AppColors.lightTextPrimary;
    final textSecondary = isDarkTheme
        ? AppColors.smokedTextSecondary
        : AppColors.lightTextSecondary;
    final textTertiary = isDarkTheme
        ? AppColors.smokedTextTertiary
        : AppColors.lightTextTertiary;

    return Material(
      color: surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSizes.radiusL),
        side: BorderSide(color: border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSizes.paddingM,
            AppSizes.paddingM,
            AppSizes.paddingS,
            AppSizes.paddingM,
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: accent.withValues(alpha: 0.35),
                  ),
                ),
                child: Icon(
                  Icons.star_rounded,
                  color: accent,
                  size: 20,
                ),
              ),
              const SizedBox(width: AppSizes.spaceM),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      favorite.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.titleMedium.copyWith(
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      favorite.country,
                      style: AppTextStyles.bodySmall.copyWith(
                        color: textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: AppStrings.deleteFavorite,
                onPressed: onRemove,
                icon: Icon(
                  Icons.close_rounded,
                  color: textTertiary,
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: textTertiary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _EmptyState({
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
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

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSizes.screenPaddingH,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: surface,
                shape: BoxShape.circle,
                border: Border.all(color: border),
              ),
              child: Icon(icon, size: 32, color: accent),
            ),
            const SizedBox(height: AppSizes.spaceL),
            Text(
              title,
              style: AppTextStyles.titleMedium.copyWith(color: textPrimary),
            ),
            const SizedBox(height: AppSizes.spaceS),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppTextStyles.bodyMedium.copyWith(color: textSecondary),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: AppSizes.spaceL),
              FilledButton(
                onPressed: onAction,
                style: FilledButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: onAccent,
                ),
                child: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
