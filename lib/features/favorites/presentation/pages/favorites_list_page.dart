import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../domain/entities/favorite_location.dart';
import '../providers/favorites_providers.dart';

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
          onPressed: () => context.canPop() ? context.pop() : context.go('/'),
        ),
        title: const Text('즐겨찾기'),
      ),
      body: favorites.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => const _EmptyState(
          icon: Icons.error_outline_rounded,
          title: '즐겨찾기를 불러오지 못했어요',
          message: '잠시 후 다시 시도해 주세요',
        ),
        data: (items) => items.isEmpty
            ? const _EmptyState(
                icon: Icons.star_border_rounded,
                title: '저장한 지역이 없어요',
                message: '검색 결과에서 별표를 눌러\n자주 보는 지역을 저장해 보세요',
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
                  separatorBuilder: (_, __) =>
                      const SizedBox(height: AppSizes.spaceS),
                  itemBuilder: (context, index) => _FavoriteTile(
                    favorite: items[index],
                    onTap: () => context.go(
                      '/',
                      extra: {
                        'latitude': items[index].latitude,
                        'longitude': items[index].longitude,
                      },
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
                tooltip: '즐겨찾기 삭제',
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

  const _EmptyState({
    required this.icon,
    required this.title,
    required this.message,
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
          ],
        ),
      ),
    );
  }
}
