import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../domain/entities/favorite_location.dart';
import '../providers/favorites_providers.dart';
import '../../../weather/data/services/location_service.dart';

/// 한국 주소를 검색해 해당 위치의 날씨를 확인하는 화면.
class FavoritesPageRiverpod extends ConsumerStatefulWidget {
  const FavoritesPageRiverpod({super.key});

  @override
  ConsumerState<FavoritesPageRiverpod> createState() =>
      _FavoritesPageRiverpodState();
}

class _FavoritesPageRiverpodState extends ConsumerState<FavoritesPageRiverpod> {
  final _searchController = TextEditingController();
  final _searchFocusNode = FocusNode();
  Timer? _searchDebounce;
  List<Map<String, dynamic>> _results = const [];
  String? _message;
  bool _isSearching = false;
  int _requestId = 0;

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    final query = value.trim();
    final requestId = ++_requestId;

    setState(() {
      _results = const [];
      _message = query.isEmpty
          ? null
          : query.length < 2
          ? '두 글자 이상 입력해 주세요'
          : null;
      _isSearching = false;
    });

    if (query.length < 2) return;

    _searchDebounce = Timer(const Duration(milliseconds: 400), () async {
      if (!mounted) return;
      setState(() => _isSearching = true);

      final results = await LocationService.searchAddresses(query);
      if (!mounted || requestId != _requestId) return;

      setState(() {
        _isSearching = false;
        _results = results;
        _message = results.isEmpty ? '검색 결과가 없어요' : null;
      });
    });
  }

  void _clearSearch() {
    _searchDebounce?.cancel();
    _requestId++;
    _searchController.clear();
    _searchFocusNode.requestFocus();
    setState(() {
      _results = const [];
      _message = null;
      _isSearching = false;
    });
  }

  void _showWeather(Map<String, dynamic> result) {
    context.go(
      '/',
      extra: {'latitude': result['latitude'], 'longitude': result['longitude']},
    );
  }

  Future<void> _saveFavorite(Map<String, dynamic> result) async {
    final address = result['address'] as String;
    final latitude = result['latitude'] as double;
    final longitude = result['longitude'] as double;
    final favorites = ref.read(favoritesListProvider).valueOrNull ?? const [];
    final alreadySaved = favorites.any(
      (favorite) =>
          (favorite.latitude - latitude).abs() < 0.001 &&
          (favorite.longitude - longitude).abs() < 0.001,
    );
    if (alreadySaved) return;

    final saved = await ref
        .read(favoritesListProvider.notifier)
        .addFavorite(
          name: address,
          country: '대한민국',
          latitude: latitude,
          longitude: longitude,
        );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(saved ? '$address을(를) 즐겨찾기에 저장했어요' : '저장하지 못했어요'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasQuery = _searchController.text.trim().isNotEmpty;
    final favorites =
        ref.watch(favoritesListProvider).valueOrNull ??
        const <FavoriteLocation>[];

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => context.canPop() ? context.pop() : context.go('/'),
        ),
        title: const Text('지역 검색'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSizes.screenPaddingH,
                AppSizes.spaceS,
                AppSizes.screenPaddingH,
                AppSizes.spaceM,
              ),
              child: TextField(
                controller: _searchController,
                focusNode: _searchFocusNode,
                autofocus: true,
                textInputAction: TextInputAction.search,
                style: AppTextStyles.bodyLarge,
                decoration: InputDecoration(
                  hintText: '읍·면·동 또는 지역명 검색',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _isSearching
                      ? const Padding(
                          padding: EdgeInsets.all(14),
                          child: SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : hasQuery
                      ? IconButton(
                          onPressed: _clearSearch,
                          icon: const Icon(Icons.cancel_rounded, size: 20),
                        )
                      : null,
                ),
                onChanged: _onSearchChanged,
                onSubmitted: (_) => _searchFocusNode.unfocus(),
              ),
            ),
            Expanded(child: _buildBody(hasQuery, favorites)),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(bool hasQuery, List<FavoriteLocation> favorites) {
    if (!hasQuery) {
      return _emptyState(
        icon: Icons.location_searching_rounded,
        title: '어디의 날씨가 궁금하세요?',
        message: '주소나 지역명을 입력하면\n연관된 읍·면·동을 찾아드려요',
      );
    }

    if (_isSearching) {
      return const Center(
        child: CircularProgressIndicator(
          color: AppColors.primary,
          strokeWidth: 2.5,
        ),
      );
    }

    if (_results.isEmpty) {
      return _emptyState(
        icon: Icons.search_off_rounded,
        title: _message ?? '검색 결과가 없어요',
        message: '지역명이나 읍·면·동으로 다시 검색해 보세요',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(
        AppSizes.screenPaddingH,
        0,
        AppSizes.screenPaddingH,
        AppSizes.spaceXXL,
      ),
      itemCount: _results.length,
      separatorBuilder: (_, __) => const SizedBox(height: AppSizes.spaceXS),
      itemBuilder: (context, index) => _resultTile(_results[index], favorites),
    );
  }

  Widget _resultTile(
    Map<String, dynamic> result,
    List<FavoriteLocation> favorites,
  ) {
    final address = result['address'] as String;
    final latitude = result['latitude'] as double;
    final longitude = result['longitude'] as double;
    final isFavorite = favorites.any(
      (favorite) =>
          (favorite.latitude - latitude).abs() < 0.001 &&
          (favorite.longitude - longitude).abs() < 0.001,
    );

    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppSizes.radiusL),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSizes.radiusL),
        onTap: () => _showWeather(result),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSizes.paddingM,
            vertical: AppSizes.paddingS,
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: const BoxDecoration(
                  color: AppColors.primaryLight,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.location_on_outlined,
                  color: AppColors.primary,
                  size: 21,
                ),
              ),
              const SizedBox(width: AppSizes.spaceS),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      address,
                      style: AppTextStyles.titleSmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: isFavorite ? '즐겨찾기 저장됨' : '즐겨찾기 저장',
                onPressed: isFavorite ? null : () => _saveFavorite(result),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints.tightFor(
                  width: 40,
                  height: 40,
                ),
                icon: Icon(
                  isFavorite ? Icons.star_rounded : Icons.star_border_rounded,
                  color: isFavorite
                      ? AppColors.secondary
                      : AppColors.textTertiary,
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

  Widget _emptyState({
    required IconData icon,
    required String title,
    required String message,
  }) {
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
              decoration: const BoxDecoration(
                color: AppColors.surfaceVariant,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 34, color: AppColors.grey500),
            ),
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
