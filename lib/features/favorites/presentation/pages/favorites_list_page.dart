import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../shared/navigation/app_routes.dart';
import '../../../weather/api/weather_route.dart';
import '../../domain/entities/favorite_location.dart';
import '../../application/providers/favorites_providers.dart';

class FavoritesListPage extends ConsumerWidget {
  const FavoritesListPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favorites = ref.watch(favoritesListProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(AppRoutePath.home),
        ),
        title: const Text(AppStrings.favoriteLocations),
      ),
      body: favorites.when(
        loading: () => const Center(child: CircularProgressIndicator()),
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
                onRefresh: () =>
                    ref.read(favoritesListProvider.notifier).refreshFavorites(),
                child: ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(
                    AppSizes.screenPaddingH,
                    AppSizes.spaceM,
                    AppSizes.screenPaddingH,
                    AppSizes.spaceXXL,
                  ),
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: AppSizes.spaceS),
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
    return Material(
      color: AppColors.surfaceVariant,
      borderRadius: BorderRadius.circular(AppSizes.radiusL),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSizes.paddingL,
            AppSizes.paddingM,
            AppSizes.paddingS,
            AppSizes.paddingM,
          ),
          child: Row(
            children: [
              const Icon(Icons.star_rounded, color: AppColors.secondary),
              const SizedBox(width: AppSizes.spaceM),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      favorite.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(favorite.country, style: AppTextStyles.bodySmall),
                  ],
                ),
              ),
              IconButton(
                tooltip: AppStrings.deleteFavorite,
                onPressed: onRemove,
                icon: const Icon(
                  Icons.close_rounded,
                  color: AppColors.textTertiary,
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.textTertiary,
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
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSizes.screenPaddingH,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 56, color: AppColors.grey400),
            const SizedBox(height: AppSizes.spaceL),
            Text(title, style: AppTextStyles.titleMedium),
            const SizedBox(height: AppSizes.spaceS),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppTextStyles.bodyMedium,
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: AppSizes.spaceL),
              FilledButton(
                onPressed: onAction,
                child: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
