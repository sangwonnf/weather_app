import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../providers/favorites_providers.dart';
import '../widgets/favorite_item_card.dart';
import '../widgets/add_location_dialog.dart';
import '../../domain/entities/favorite_location.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/theme/app_text_styles.dart';

/// 즐겨찾기 페이지 — 토스 디자인 시스템 기반
class FavoritesPageRiverpod extends ConsumerStatefulWidget {
  const FavoritesPageRiverpod({super.key});

  @override
  ConsumerState<FavoritesPageRiverpod> createState() => _FavoritesPageRiverpodState();
}

class _FavoritesPageRiverpodState extends ConsumerState<FavoritesPageRiverpod> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(favoritesListProvider.notifier).refreshFavorites();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _onSearchChanged(String query) {
    ref.read(favoritesSearchProvider.notifier).setSearchQuery(query);
  }

  Future<void> _refreshFavorites() async {
    await ref.read(favoritesListProvider.notifier).refreshFavorites();
  }

  // ───────────────────────── Actions ─────────────────────────

  void _showAddLocationSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AddLocationDialog(
        onAdd: (name, country, latitude, longitude) async {
          final success = await ref.read(favoritesListProvider.notifier).addFavorite(
                name: name,
                country: country,
                latitude: latitude,
                longitude: longitude,
              );
          if (mounted) {
            _showSnackbar(success ? '즐겨찾기에 추가했어요' : '추가하지 못했어요', isError: !success);
          }
        },
      ),
    );
  }

  void _showDeleteConfirmDialog(int id, String locationName) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('삭제할까요?'),
        content: Text("'$locationName'을(를) 즐겨찾기에서 삭제해요."),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              final success =
                  await ref.read(favoritesListProvider.notifier).removeFavorite(id);
              if (mounted) {
                _showSnackbar(success ? '삭제했어요' : '삭제하지 못했어요', isError: !success);
              }
            },
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('삭제'),
          ),
        ],
      ),
    );
  }

  void _showClearAllConfirmDialog() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('전체 삭제할까요?'),
        content: const Text('모든 즐겨찾기가 삭제되며 되돌릴 수 없어요.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              final success =
                  await ref.read(favoritesListProvider.notifier).clearAllFavorites();
              if (mounted) {
                _showSnackbar(success ? '모두 삭제했어요' : '삭제하지 못했어요', isError: !success);
              }
            },
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('전체 삭제'),
          ),
        ],
      ),
    );
  }

  void _showSnackbar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? AppColors.error : AppColors.grey900,
          duration: const Duration(seconds: 2),
          margin: const EdgeInsets.all(AppSizes.screenPaddingH),
        ),
      );
  }

  void _navigateToWeatherPage(FavoriteLocation favorite) {
    _showSnackbar('${favorite.name}의 날씨는 곧 지원돼요');
  }

  // ───────────────────────── Build ─────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => context.canPop() ? context.pop() : context.go('/'),
        ),
        title: const Text('즐겨찾기'),
        actions: [
          Consumer(
            builder: (context, ref, child) {
              final stats = ref.watch(favoritesStatsProvider);
              if (stats.totalCount == 0) return const SizedBox.shrink();
              return TextButton(
                onPressed: _showClearAllConfirmDialog,
                child: Text(
                  '전체삭제',
                  style: AppTextStyles.labelLarge.copyWith(color: AppColors.error),
                ),
              );
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        color: AppColors.primary,
        backgroundColor: AppColors.surface,
        onRefresh: _refreshFavorites,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(child: _buildStatsSection()),
            SliverToBoxAdapter(child: _buildSearchSection()),
            _buildFavoritesList(),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddLocationSheet,
        icon: const Icon(Icons.add_rounded),
        label: const Text('위치 추가'),
      ),
    );
  }

  Widget _buildStatsSection() {
    return Consumer(
      builder: (context, ref, child) {
        final stats = ref.watch(favoritesStatsProvider);
        if (stats.isEmpty) return const SizedBox.shrink();

        return Container(
          margin: const EdgeInsets.fromLTRB(
            AppSizes.screenPaddingH,
            AppSizes.spaceS,
            AppSizes.screenPaddingH,
            AppSizes.spaceS,
          ),
          padding: const EdgeInsets.symmetric(vertical: AppSizes.paddingL),
          decoration: BoxDecoration(
            color: AppColors.surfaceVariant,
            borderRadius: BorderRadius.circular(AppSizes.radiusL),
          ),
          child: Row(
            children: [
              Expanded(
                child: _buildStatItem('등록한 위치', '${stats.totalCount}곳', AppColors.primary),
              ),
              Container(width: 1, height: 36, color: AppColors.border),
              Expanded(
                child: _buildStatItem(
                  '날씨 정보',
                  '${stats.weatherCoveragePercentage}%',
                  stats.weatherCoveragePercentage > 50 ? AppColors.success : AppColors.warning,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildStatItem(String title, String value, Color color) {
    return Column(
      children: [
        Text(title, style: AppTextStyles.labelMedium),
        const SizedBox(height: 4),
        Text(value, style: AppTextStyles.headlineSmall.copyWith(color: color)),
      ],
    );
  }

  Widget _buildSearchSection() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSizes.screenPaddingH,
        AppSizes.spaceS,
        AppSizes.screenPaddingH,
        AppSizes.spaceM,
      ),
      child: TextField(
        controller: _searchController,
        focusNode: _searchFocusNode,
        style: AppTextStyles.bodyLarge,
        decoration: InputDecoration(
          hintText: '도시 또는 국가 검색',
          prefixIcon: const Icon(Icons.search_rounded),
          suffixIcon: Consumer(
            builder: (context, ref, child) {
              final searchQuery = ref.watch(favoritesSearchProvider);
              if (searchQuery.isEmpty) return const SizedBox.shrink();
              return IconButton(
                onPressed: () {
                  _searchController.clear();
                  ref.read(favoritesSearchProvider.notifier).clearSearch();
                  _searchFocusNode.unfocus();
                },
                icon: const Icon(Icons.cancel_rounded, size: 20),
              );
            },
          ),
        ),
        onChanged: _onSearchChanged,
      ),
    );
  }

  Widget _buildFavoritesList() {
    return Consumer(
      builder: (context, ref, child) {
        final favoritesAsync = ref.watch(favoritesListProvider);
        final filteredFavorites = ref.watch(filteredFavoritesProvider);

        return favoritesAsync.when(
          data: (favorites) {
            if (favorites.isEmpty) return _buildEmptyState();
            if (filteredFavorites.isEmpty) return _buildNoSearchResults();

            return SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppSizes.screenPaddingH,
                0,
                AppSizes.screenPaddingH,
                100, // FAB 영역 확보
              ),
              sliver: SliverList.separated(
                itemCount: filteredFavorites.length,
                separatorBuilder: (_, __) => const SizedBox(height: AppSizes.spaceM),
                itemBuilder: (context, index) {
                  final favorite = filteredFavorites[index];
                  return FavoriteItemCard(
                    favorite: favorite,
                    onTap: () => _navigateToWeatherPage(favorite),
                    onRemove: () => _showDeleteConfirmDialog(favorite.id, favorite.displayName),
                  );
                },
              ),
            );
          },
          loading: _buildLoadingState,
          error: (error, _) => _buildErrorState(error.toString()),
        );
      },
    );
  }

  Widget _buildEmptyState() {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSizes.screenPaddingH),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: const BoxDecoration(
                color: AppColors.surfaceVariant,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.star_rounded, size: 34, color: AppColors.grey400),
            ),
            const SizedBox(height: AppSizes.spaceL),
            Text('즐겨찾기가 비어 있어요', style: AppTextStyles.titleMedium),
            const SizedBox(height: AppSizes.spaceS),
            Text(
              '자주 보는 도시를 추가하면\n날씨를 빠르게 확인할 수 있어요',
              textAlign: TextAlign.center,
              style: AppTextStyles.bodyMedium,
            ),
            const SizedBox(height: AppSizes.spaceXL),
            FilledButton(
              onPressed: _showAddLocationSheet,
              child: const Text('위치 추가하기'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNoSearchResults() {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSizes.screenPaddingH),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.search_off_rounded, size: 48, color: AppColors.grey400),
            const SizedBox(height: AppSizes.spaceM),
            Text('검색 결과가 없어요', style: AppTextStyles.titleMedium),
            const SizedBox(height: AppSizes.spaceXS),
            Consumer(
              builder: (context, ref, child) {
                final searchQuery = ref.watch(favoritesSearchProvider);
                return Text(
                  "'$searchQuery'와 일치하는 위치가 없어요",
                  textAlign: TextAlign.center,
                  style: AppTextStyles.bodyMedium,
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoadingState() {
    return const SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: CircularProgressIndicator(color: AppColors.primary, strokeWidth: 2.5),
      ),
    );
  }

  Widget _buildErrorState(String error) {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSizes.screenPaddingH),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline_rounded, size: 48, color: AppColors.error),
            const SizedBox(height: AppSizes.spaceM),
            Text('불러오지 못했어요', style: AppTextStyles.titleMedium),
            const SizedBox(height: AppSizes.spaceXS),
            Text(
              error,
              textAlign: TextAlign.center,
              style: AppTextStyles.bodySmall,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: AppSizes.spaceL),
            FilledButton(onPressed: _refreshFavorites, child: const Text('다시 시도')),
          ],
        ),
      ),
    );
  }
}
