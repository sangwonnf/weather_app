import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/korean_particle.dart';
import '../../../../shared/location/location.dart';
import '../../../../shared/navigation/app_routes.dart';
import '../../../weather/api/weather_route.dart';
import '../../application/providers/favorites_providers.dart';
import '../../domain/entities/favorite_location.dart';

/// 한국 주소를 검색해 해당 위치의 날씨를 확인하는 화면.
class FavoritesPageRiverpod extends ConsumerStatefulWidget {
  const FavoritesPageRiverpod({super.key});

  @override
  ConsumerState<FavoritesPageRiverpod> createState() => _FavoritesPageRiverpodState();
}

class _FavoritesPageRiverpodState extends ConsumerState<FavoritesPageRiverpod> {
  final _searchController = TextEditingController();
  final _searchFocusNode = FocusNode();
  Timer? _searchDebounce;
  List<LocationSearchResult> _results = const [];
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
          ? AppStrings.searchMinimumLength
          : null;
      _isSearching = false;
    });

    if (query.length < 2) return;

    _searchDebounce = Timer(const Duration(milliseconds: 400), () async {
      if (!mounted) return;
      setState(() => _isSearching = true);

      try {
        final results = await ref.read(locationSearchPortProvider).search(query);
        if (!mounted || requestId != _requestId) return;

        setState(() {
          _isSearching = false;
          _results = results;
          _message = results.isEmpty ? AppStrings.noSearchResults : null;
        });
      } catch (_) {
        if (!mounted || requestId != _requestId) return;

        setState(() {
          _isSearching = false;
          _results = const [];
          _message = AppStrings.errorData;
        });
      }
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

  void _showWeather(LocationSearchResult result) {
    context.go(
      AppRoutePath.home,
      extra: WeatherRouteArgs(
        latitude: result.latitude,
        longitude: result.longitude,
        address: result.address,
      ),
    );
  }

  Future<void> _toggleFavorite(LocationSearchResult result) async {
    final address = result.address.trim();
    final latitude = result.latitude;
    final longitude = result.longitude;
    final favorites = ref.read(favoritesListProvider).valueOrNull ?? const [];
    final existing = favorites
        .where(
          (favorite) =>
              favorite.name.trim() == address ||
              ((favorite.latitude - latitude).abs() < 0.001 &&
                  (favorite.longitude - longitude).abs() < 0.001),
        )
        .firstOrNull;

    if (existing != null) {
      final removed = await ref
          .read(favoritesListProvider.notifier)
          .removeFavorite(existing.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            removed
                ? '${withObjectParticle(address)}${AppStrings.favoriteRemovedSuffix}'
                : AppStrings.deleteFailed,
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final saved = await ref
        .read(favoritesListProvider.notifier)
        .addFavorite(
          name: address,
          country: AppStrings.countryKorea,
          latitude: latitude,
          longitude: longitude,
        );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          saved ? '${withObjectParticle(address)}${AppStrings.favoriteSavedSuffix}' : AppStrings.saveFailed,
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasQuery = _searchController.text.trim().isNotEmpty;
    final favorites =
        ref.watch(favoritesListProvider).valueOrNull ?? const <FavoriteLocation>[];
    final isDarkTheme = Theme.of(context).brightness == Brightness.dark;
    final bg = isDarkTheme ? AppColors.smokedBackground : AppColors.lightGlassBackground;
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
        title: const Text(AppStrings.locationSearch),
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
                cursorColor: accent,
                style: AppTextStyles.bodyLarge.copyWith(color: textPrimary),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: surface,
                  hintText: AppStrings.locationSearchHint,
                  hintStyle: AppTextStyles.bodyMedium.copyWith(
                    color: textTertiary,
                  ),
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    color: textSecondary,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppSizes.radiusFull),
                    borderSide: BorderSide(color: border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppSizes.radiusFull),
                    borderSide: BorderSide(color: border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppSizes.radiusFull),
                    borderSide: BorderSide(color: accent, width: 1.4),
                  ),
                  suffixIcon: _isSearching
                      ? Padding(
                          padding: const EdgeInsets.all(14),
                          child: SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              color: accent,
                              strokeWidth: 2,
                            ),
                          ),
                        )
                      : hasQuery
                      ? IconButton(
                          onPressed: _clearSearch,
                          tooltip: AppStrings.clearSearch,
                          icon: Icon(
                            Icons.cancel_rounded,
                            size: 20,
                            color: textTertiary,
                          ),
                        )
                      : null,
                ),
                onChanged: _onSearchChanged,
                onSubmitted: (_) => _searchFocusNode.unfocus(),
              ),
            ),
            Expanded(child: _buildBody(hasQuery, favorites, isDarkTheme)),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(
    bool hasQuery,
    List<FavoriteLocation> favorites,
    bool isDarkTheme,
  ) {
    final accent = isDarkTheme ? AppColors.accentButter : AppColors.lightAccentButter;

    if (!hasQuery) {
      return _emptyState(
        isDarkTheme: isDarkTheme,
        icon: Icons.location_searching_rounded,
        title: AppStrings.searchPrompt,
        message: AppStrings.searchPromptDetail,
      );
    }

    if (_isSearching) {
      return Center(
        child: CircularProgressIndicator(
          color: accent,
          strokeWidth: 2.5,
        ),
      );
    }

    if (_results.isEmpty) {
      return _emptyState(
        isDarkTheme: isDarkTheme,
        icon: Icons.search_off_rounded,
        title: _message ?? AppStrings.noSearchResults,
        message: AppStrings.searchAgain,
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
      separatorBuilder: (_, __) => const SizedBox(height: AppSizes.spaceS),
      itemBuilder: (context, index) =>
          _resultTile(_results[index], favorites, isDarkTheme),
    );
  }

  Widget _resultTile(
    LocationSearchResult result,
    List<FavoriteLocation> favorites,
    bool isDarkTheme,
  ) {
    final address = result.address.trim();
    final latitude = result.latitude;
    final longitude = result.longitude;
    final isFavorite = favorites.any(
      (favorite) =>
          favorite.name.trim() == address ||
          ((favorite.latitude - latitude).abs() < 0.001 &&
              (favorite.longitude - longitude).abs() < 0.001),
    );
    final surface = isDarkTheme ? AppColors.smokedSurface : AppColors.lightGlassSurface;
    final border = isDarkTheme ? AppColors.smokedBorder : AppColors.lightGlassTileBorder;
    final accent = isDarkTheme ? AppColors.accentButter : AppColors.lightAccentButter;
    final textPrimary = isDarkTheme
        ? AppColors.smokedTextPrimary
        : AppColors.lightTextPrimary;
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
        onTap: () => _showWeather(result),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSizes.paddingM,
            vertical: AppSizes.paddingS + 2,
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
                  Icons.location_on_rounded,
                  color: accent,
                  size: 19,
                ),
              ),
              const SizedBox(width: AppSizes.spaceS),
              Expanded(
                child: Text(
                  address,
                  style: AppTextStyles.titleSmall.copyWith(color: textPrimary),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                tooltip: isFavorite ? AppStrings.deleteFavorite : AppStrings.saveFavorite,
                onPressed: () => _toggleFavorite(result),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints.tightFor(
                  width: 40,
                  height: 40,
                ),
                icon: Icon(
                  isFavorite ? Icons.star_rounded : Icons.star_border_rounded,
                  color: isFavorite ? accent : textTertiary,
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

  Widget _emptyState({
    required bool isDarkTheme,
    required IconData icon,
    required String title,
    required String message,
  }) {
    final surface = isDarkTheme ? AppColors.smokedSurface : AppColors.lightGlassSurface;
    final border = isDarkTheme ? AppColors.smokedBorder : AppColors.lightGlassTileBorder;
    final accent = isDarkTheme ? AppColors.accentButter : AppColors.lightAccentButter;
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
          ],
        ),
      ),
    );
  }
}
