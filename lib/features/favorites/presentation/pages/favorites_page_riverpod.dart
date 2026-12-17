import 'dart:async';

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
import '../../../../core/widgets/atmospheric_backdrop.dart';
import '../../../../core/widgets/glass_card.dart';
import '../../../../core/widgets/no_stretch_scroll_behavior.dart';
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
  final BackdropKey _backdropKey = BackdropKey();
  Timer? _searchDebounce;
  List<LocationSearchResult> _results = const [];
  String? _message;
  bool _isSearching = false;
  bool _hasError = false;
  bool _isFocused = false;
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    _searchFocusNode.addListener(_handleFocusChange);
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchFocusNode.removeListener(_handleFocusChange);
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _handleFocusChange() {
    if (!mounted) return;
    if (_isFocused != _searchFocusNode.hasFocus) {
      setState(() => _isFocused = _searchFocusNode.hasFocus);
    }
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    final query = value.trim();
    final requestId = ++_requestId;

    setState(() {
      _results = const [];
      _hasError = false;
      _message = query.isEmpty
          ? null
          : query.length < 2
          ? AppStrings.searchMinimumLength
          : null;
      _isSearching = false;
    });

    if (query.length < 2) return;

    _searchDebounce = Timer(const Duration(milliseconds: 400), () {
      _executeSearch(query, requestId);
    });
  }

  Future<void> _executeSearch(String query, int requestId) async {
    if (!mounted || requestId != _requestId) return;
    setState(() {
      _isSearching = true;
      _hasError = false;
      _message = null;
    });

    try {
      final results = await ref.read(locationSearchPortProvider).search(query);
      if (!mounted || requestId != _requestId) return;

      setState(() {
        _isSearching = false;
        _hasError = false;
        _results = results;
        _message = results.isEmpty ? AppStrings.noSearchResults : null;
      });
    } catch (_) {
      if (!mounted || requestId != _requestId) return;

      setState(() {
        _isSearching = false;
        _hasError = true;
        _results = const [];
        _message = AppStrings.errorData;
      });
    }
  }

  void _submitSearchNow() {
    _searchFocusNode.unfocus();
    final query = _searchController.text.trim();
    if (query.length < 2) return;
    ref.read(recentLocationSearchesProvider.notifier).addSearch(query);
    if (_searchDebounce?.isActive == true || _hasError) {
      _searchDebounce?.cancel();
      final requestId = ++_requestId;
      _executeSearch(query, requestId);
    }
  }

  void _applyRecentSearch(String term) {
    _searchDebounce?.cancel();
    _searchController.value = TextEditingValue(
      text: term,
      selection: TextSelection.collapsed(offset: term.length),
    );
    final query = term.trim();
    final requestId = ++_requestId;
    if (query.length < 2) {
      setState(() {
        _results = const [];
        _hasError = false;
        _message = AppStrings.searchMinimumLength;
        _isSearching = false;
      });
      return;
    }
    _executeSearch(query, requestId);
  }

  void _clearSearch() {
    _searchDebounce?.cancel();
    _requestId++;
    _searchController.clear();
    _searchFocusNode.requestFocus();
    setState(() {
      _results = const [];
      _message = null;
      _hasError = false;
      _isSearching = false;
    });
  }

  void _showWeather(LocationSearchResult result) {
    final trimmedAddress = result.address.trim();
    final primaryName = splitHeaderAddress(trimmedAddress).primary;
    ref
        .read(recentLocationSearchesProvider.notifier)
        .addSearch(
          primaryName.isNotEmpty ? primaryName : trimmedAddress,
        );
    context.go(
      AppRoutePath.home,
      extra: WeatherRouteArgs(
        latitude: result.latitude,
        longitude: result.longitude,
        address: result.address,
      ),
    );
  }

  Future<void> _toggleFavorite(
    LocationSearchResult result,
    SceneForeground fg,
  ) async {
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
      _showGlassSnackBar(
        context,
        fg,
        removed
            ? '${withObjectParticle(address)}${AppStrings.favoriteRemovedSuffix}'
            : AppStrings.deleteFailed,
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
    _showGlassSnackBar(
      context,
      fg,
      saved
          ? '${withObjectParticle(address)}${AppStrings.favoriteSavedSuffix}'
          : AppStrings.saveFailed,
    );
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchController.text.trim();
    final hasQuery = query.isNotEmpty;
    final favorites =
        ref.watch(favoritesListProvider).valueOrNull ?? const <FavoriteLocation>[];
    final recentSearches = ref.watch(recentLocationSearchesProvider);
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

                    final content = Column(
                      children: [
                        _buildTopBar(
                          context: context,
                          fg: fg,
                          compact: isCompact,
                        ),
                        Padding(
                          padding: EdgeInsets.fromLTRB(
                            AppSizes.screenPaddingH,
                            isCompact ? AppSizes.spaceXS : AppSizes.spaceS,
                            AppSizes.screenPaddingH,
                            isCompact ? AppSizes.spaceS : AppSizes.spaceM,
                          ),
                          child: _buildSearchField(fg, hasQuery: hasQuery),
                        ),
                        Expanded(
                          child: ScrollConfiguration(
                            behavior: const NoStretchScrollBehavior(),
                            child: _buildBody(
                              query: query,
                              hasQuery: hasQuery,
                              favorites: favorites,
                              recentSearches: recentSearches,
                              fg: fg,
                            ),
                          ),
                        ),
                      ],
                    );

                    if (!isTablet) return content;
                    return Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 720),
                        child: content,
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
  }) {
    final buttonSize = compact ? 36.0 : 40.0;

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
            key: const ValueKey('search_back_button'),
            icon: Icons.arrow_back_ios_new_rounded,
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            fg: fg,
            size: buttonSize,
            onTap: () => context.canPop() ? context.pop() : context.go(AppRoutePath.home),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              AppStrings.locationSearch,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.titleLarge.copyWith(
                color: fg.heroPrimary,
                shadows: fg.heroShadows,
              ),
            ),
          ),
          const SizedBox(width: AppSizes.spaceS),
          CircleGlassIconButton(
            key: const ValueKey('search_open_favorites_button'),
            icon: Icons.star_border_rounded,
            tooltip: AppStrings.openFavorites,
            fg: fg,
            size: buttonSize,
            onTap: () => context.push(AppRoutePath.favorites),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchField(
    SceneForeground fg, {
    required bool hasQuery,
  }) {
    return GlassCard(
      key: const ValueKey('search_input_glass_card'),
      tint: fg.glassTint,
      borderColor: _isFocused ? fg.accentButter : fg.glassBorder,
      radius: AppSizes.radiusXL,
      padding: EdgeInsets.zero,
      child: TextField(
        controller: _searchController,
        focusNode: _searchFocusNode,
        autofocus: true,
        textInputAction: TextInputAction.search,
        cursorColor: fg.accentButter,
        style: AppTextStyles.bodyLarge.copyWith(color: fg.textPrimary),
        decoration: InputDecoration(
          filled: false,
          hintText: AppStrings.locationSearchHint,
          hintStyle: AppTextStyles.bodyMedium.copyWith(
            color: fg.textTertiary,
          ),
          prefixIcon: Icon(
            Icons.search_rounded,
            color: _isFocused ? fg.accentButter : fg.textSecondary,
          ),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: AppSizes.paddingM,
            vertical: 15,
          ),
          suffixIcon: _isSearching
              ? Padding(
                  padding: const EdgeInsets.all(14),
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      color: fg.accentButter,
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
                    color: fg.textSecondary,
                  ),
                )
              : null,
        ),
        onChanged: _onSearchChanged,
        onSubmitted: (_) => _submitSearchNow(),
      ),
    );
  }

  Widget _buildBody({
    required String query,
    required bool hasQuery,
    required List<FavoriteLocation> favorites,
    required List<String> recentSearches,
    required SceneForeground fg,
  }) {
    if (!hasQuery) {
      return ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(
          AppSizes.screenPaddingH,
          0,
          AppSizes.screenPaddingH,
          AppSizes.spaceXXL,
        ),
        children: [
          _SearchCurrentLocationCard(
            fg: fg,
            onTap: () => context.go(AppRoutePath.home),
          ),
          const SizedBox(height: AppSizes.spaceM),
          if (recentSearches.isNotEmpty) ...[
            _RecentSearchesCard(
              fg: fg,
              searches: recentSearches,
              onSelect: _applyRecentSearch,
              onRemove: (term) =>
                  ref.read(recentLocationSearchesProvider.notifier).removeSearch(term),
              onClearAll: () => ref.read(recentLocationSearchesProvider.notifier).clear(),
            ),
            const SizedBox(height: AppSizes.spaceM),
          ],
          _SearchStatusGlassCard(
            fg: fg,
            icon: Icons.travel_explore_rounded,
            iconColor: fg.accentButter,
            title: AppStrings.searchPrompt,
            message: AppStrings.searchPromptDetail,
          ),
        ],
      );
    }

    if (_isSearching) {
      return ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(
          AppSizes.screenPaddingH,
          0,
          AppSizes.screenPaddingH,
          AppSizes.spaceXXL,
        ),
        children: [
          GlassCard(
            tint: fg.glassTint,
            borderColor: fg.glassBorder,
            radius: AppSizes.radiusXL,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSizes.paddingL,
              vertical: AppSizes.paddingXL,
            ),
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
        ],
      );
    }

    if (_hasError) {
      return ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(
          AppSizes.screenPaddingH,
          0,
          AppSizes.screenPaddingH,
          AppSizes.spaceXXL,
        ),
        children: [
          _SearchStatusGlassCard(
            fg: fg,
            icon: Icons.wifi_off_rounded,
            iconColor: fg.accentCoral,
            title: _message ?? AppStrings.errorData,
            message: AppStrings.tryAgainLater,
            actionLabel: AppStrings.retry,
            onAction: () {
              final requestId = ++_requestId;
              _executeSearch(query, requestId);
            },
          ),
        ],
      );
    }

    if (_results.isEmpty) {
      final isTooShort = query.length < 2;
      return ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(
          AppSizes.screenPaddingH,
          0,
          AppSizes.screenPaddingH,
          AppSizes.spaceXXL,
        ),
        children: [
          _SearchStatusGlassCard(
            fg: fg,
            icon: isTooShort ? Icons.search_rounded : Icons.search_off_rounded,
            iconColor: fg.accentButter,
            title: _message ?? AppStrings.noSearchResults,
            message: AppStrings.searchAgain,
          ),
        ],
      );
    }

    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(
        AppSizes.screenPaddingH,
        0,
        AppSizes.screenPaddingH,
        AppSizes.spaceXXL,
      ),
      children: [
        GlassCard(
          key: const ValueKey('search_results_glass_card'),
          tint: fg.glassTint,
          borderColor: fg.glassBorder,
          radius: AppSizes.radiusXL,
          padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        AppStrings.searchResultsSection,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.titleSmall.copyWith(
                          color: fg.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: fg.tileFill,
                        borderRadius: BorderRadius.circular(AppSizes.radiusFull),
                        border: Border.all(color: fg.tileBorder),
                      ),
                      child: Text(
                        '${_results.length}${AppStrings.searchResultCountSuffix}',
                        style: AppTextStyles.labelSmall.copyWith(
                          color: fg.textSecondary,
                          fontWeight: FontWeight.w600,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              for (int i = 0; i < _results.length; i++) ...[
                if (i > 0) const SizedBox(height: AppSizes.spaceS),
                _SearchResultTile(
                  result: _results[i],
                  query: query,
                  isFavorite: _isResultFavorite(_results[i], favorites),
                  fg: fg,
                  onTap: () => _showWeather(_results[i]),
                  onToggleFavorite: () => _toggleFavorite(_results[i], fg),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  bool _isResultFavorite(
    LocationSearchResult result,
    List<FavoriteLocation> favorites,
  ) {
    final address = result.address.trim();
    return favorites.any(
      (favorite) =>
          favorite.name.trim() == address ||
          ((favorite.latitude - result.latitude).abs() < 0.001 &&
              (favorite.longitude - result.longitude).abs() < 0.001),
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

class _SearchCurrentLocationCard extends StatelessWidget {
  final SceneForeground fg;
  final VoidCallback onTap;

  const _SearchCurrentLocationCard({
    required this.fg,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      key: const ValueKey('search_current_location_tile'),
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
                  width: 42,
                  height: 42,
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
                    size: 20,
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

class _RecentSearchesCard extends StatelessWidget {
  final SceneForeground fg;
  final List<String> searches;
  final ValueChanged<String> onSelect;
  final ValueChanged<String> onRemove;
  final VoidCallback onClearAll;

  const _RecentSearchesCard({
    required this.fg,
    required this.searches,
    required this.onSelect,
    required this.onRemove,
    required this.onClearAll,
  });

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      key: const ValueKey('search_recent_searches_card'),
      tint: fg.glassTint,
      borderColor: fg.glassBorder,
      radius: AppSizes.radiusXL,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  AppStrings.recentSearches,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.titleSmall.copyWith(
                    color: fg.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton(
                key: const ValueKey('search_clear_recent_button'),
                onPressed: onClearAll,
                style: TextButton.styleFrom(
                  foregroundColor: fg.textSecondary,
                  minimumSize: const Size(48, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  AppStrings.clearAll,
                  style: AppTextStyles.labelSmall.copyWith(
                    color: fg.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: AppSizes.spaceS,
            runSpacing: AppSizes.spaceS,
            children: [
              for (final term in searches)
                Material(
                  color: fg.tileFill,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppSizes.radiusFull),
                    side: BorderSide(color: fg.tileBorder),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: InkWell(
                          onTap: () => onSelect(term),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.history_rounded,
                                  size: 15,
                                  color: fg.textSecondary,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    term,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTextStyles.labelMedium.copyWith(
                                      color: fg.textPrimary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Tooltip(
                        message: AppStrings.removeRecentSearch,
                        child: InkWell(
                          onTap: () => onRemove(term),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(4, 8, 10, 8),
                            child: Icon(
                              Icons.close_rounded,
                              size: 15,
                              color: fg.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SearchResultTile extends StatelessWidget {
  final LocationSearchResult result;
  final String query;
  final bool isFavorite;
  final SceneForeground fg;
  final VoidCallback onTap;
  final VoidCallback onToggleFavorite;

  const _SearchResultTile({
    required this.result,
    required this.query,
    required this.isFavorite,
    required this.fg,
    required this.onTap,
    required this.onToggleFavorite,
  });

  @override
  Widget build(BuildContext context) {
    final address = result.address.trim();
    final split = splitHeaderAddress(address);

    return Material(
      color: fg.tileFill,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSizes.radiusL),
        side: BorderSide(color: fg.tileBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: fg.accentButter.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: fg.accentButter.withValues(alpha: 0.34),
                    ),
                  ),
                  child: Icon(
                    Icons.location_on_rounded,
                    color: fg.accentButter,
                    size: 19,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _HighlightedText(
                        text: split.primary,
                        query: query,
                        baseStyle: AppTextStyles.titleSmall.copyWith(
                          color: fg.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                        highlightColor: fg.accentButter,
                      ),
                      if (split.region != null) ...[
                        const SizedBox(height: 2),
                        _HighlightedText(
                          text: split.region!,
                          query: query,
                          baseStyle: AppTextStyles.bodySmall.copyWith(
                            color: fg.textSecondary,
                          ),
                          highlightColor: fg.accentButter,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: AppSizes.spaceXS),
                Tooltip(
                  message: isFavorite
                      ? AppStrings.deleteFavorite
                      : AppStrings.saveFavorite,
                  child: Material(
                    color: isFavorite
                        ? fg.accentButter.withValues(alpha: 0.18)
                        : Colors.transparent,
                    shape: CircleBorder(
                      side: BorderSide(
                        color: isFavorite
                            ? fg.accentButter.withValues(alpha: 0.48)
                            : fg.tileBorder,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: onToggleFavorite,
                      child: SizedBox(
                        width: 40,
                        height: 40,
                        child: Icon(
                          isFavorite ? Icons.star_rounded : Icons.star_border_rounded,
                          size: 20,
                          color: isFavorite ? fg.accentButter : fg.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 2),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: fg.textTertiary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HighlightedText extends StatelessWidget {
  final String text;
  final String query;
  final TextStyle baseStyle;
  final Color highlightColor;

  const _HighlightedText({
    required this.text,
    required this.query,
    required this.baseStyle,
    required this.highlightColor,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = query
        .trim()
        .split(RegExp(r'\s+'))
        .where((token) => token.isNotEmpty)
        .toList();
    if (tokens.isEmpty) {
      return Text(
        text,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: baseStyle,
      );
    }

    final pattern = RegExp(
      tokens.map(RegExp.escape).join('|'),
      caseSensitive: false,
    );
    final matches = pattern.allMatches(text);
    if (matches.isEmpty) {
      return Text(
        text,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: baseStyle,
      );
    }

    final spans = <TextSpan>[];
    var cursor = 0;
    for (final match in matches) {
      if (match.start > cursor) {
        spans.add(TextSpan(text: text.substring(cursor, match.start)));
      }
      spans.add(
        TextSpan(
          text: text.substring(match.start, match.end),
          style: baseStyle.copyWith(
            color: highlightColor,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
      cursor = match.end;
    }
    if (cursor < text.length) {
      spans.add(TextSpan(text: text.substring(cursor)));
    }

    return Text.rich(
      TextSpan(style: baseStyle, children: spans),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );
  }
}

class _SearchStatusGlassCard extends StatelessWidget {
  final SceneForeground fg;
  final IconData icon;
  final Color iconColor;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _SearchStatusGlassCard({
    required this.fg,
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      tint: fg.glassTint,
      borderColor: fg.glassBorder,
      radius: AppSizes.radiusXL,
      padding: const EdgeInsets.all(AppSizes.paddingL),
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
              child: FilledButton(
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
