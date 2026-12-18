import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:weather_app/core/constants/app_strings.dart';
import 'package:weather_app/core/theme/app_theme.dart';
import 'package:weather_app/core/widgets/atmospheric_backdrop.dart';
import 'package:weather_app/core/widgets/glass_card.dart';
import 'package:weather_app/core/widgets/weather_icon.dart';
import 'package:weather_app/features/favorites/application/ports/location_search_port.dart';
import 'package:weather_app/features/favorites/application/providers/favorites_providers.dart';
import 'package:weather_app/features/favorites/domain/entities/favorite_location.dart';
import 'package:weather_app/features/favorites/domain/repositories/favorites_repository.dart';
import 'package:weather_app/features/favorites/presentation/pages/favorites_list_page.dart';
import 'package:weather_app/features/favorites/presentation/pages/favorites_page_riverpod.dart';
import 'package:weather_app/features/weather/api/weather_route.dart';
import 'package:weather_app/shared/errors/failures.dart';
import 'package:weather_app/shared/location/location.dart';
import 'package:weather_app/shared/navigation/app_routes.dart';
import 'package:weather_app/shared/theme/atmospheric_scene.dart';

class _InMemoryFavoritesRepository implements FavoritesRepository {
  final List<FavoriteLocation> _items;
  bool shouldFailLoad;
  int getFavoritesCalls = 0;
  int _nextId = 100;

  _InMemoryFavoritesRepository({
    List<FavoriteLocation>? initialItems,
    this.shouldFailLoad = false,
  }) : _items = [...?initialItems];

  @override
  Future<Either<Failure, List<FavoriteLocation>>> getFavorites() async {
    getFavoritesCalls++;
    if (shouldFailLoad) {
      return const Left(CacheFailure(message: 'load failed'));
    }
    return Right([..._items]);
  }

  @override
  Future<Either<Failure, FavoriteLocation>> addFavorite({
    required String name,
    required String country,
    required double latitude,
    required double longitude,
  }) async {
    final created = FavoriteLocation(
      id: _nextId++,
      name: name,
      country: country,
      latitude: latitude,
      longitude: longitude,
      createdAt: DateTime(2026, 8, 13),
    );
    _items.insert(0, created);
    return Right(created);
  }

  @override
  Future<Either<Failure, void>> removeFavorite(int id) async {
    _items.removeWhere((item) => item.id == id);
    return const Right(null);
  }

  @override
  Future<Either<Failure, bool>> isFavorite(String name) async =>
      Right(_items.any((item) => item.name == name));

  @override
  Future<Either<Failure, FavoriteLocation>> updateFavoriteWeather({
    required int id,
    required double temperature,
    required String condition,
    required String description,
  }) async {
    final index = _items.indexWhere((item) => item.id == id);
    if (index < 0) return const Left(CacheFailure(message: 'missing'));
    final updated = _items[index].copyWith(
      temperature: temperature,
      condition: condition,
      description: description,
    );
    _items[index] = updated;
    return Right(updated);
  }
}

class _ConfigurableSearchPort implements LocationSearchPort {
  List<LocationSearchResult> results;
  bool shouldThrow;
  final List<String> queries = [];

  _ConfigurableSearchPort({
    this.results = const [],
    this.shouldThrow = false,
  });

  @override
  Future<List<LocationSearchResult>> search(String query) async {
    queries.add(query);
    if (shouldThrow) {
      throw Exception('search failed');
    }
    return results;
  }
}

class _SeededRecentSearches extends RecentLocationSearchesNotifier {
  final List<String> initial;

  _SeededRecentSearches(this.initial);

  @override
  List<String> build() => initial;
}

final _seededFavorites = [
  FavoriteLocation(
    id: 1,
    name: '서울특별시 종로구 수송동',
    country: '대한민국',
    latitude: 37.573,
    longitude: 126.979,
    createdAt: DateTime(2026, 8, 13),
    temperature: 23,
    condition: 'sunny',
    description: '맑음',
  ),
  FavoriteLocation(
    id: 2,
    name: '제주특별자치도 제주시 애월읍',
    country: '대한민국',
    latitude: 33.462,
    longitude: 126.329,
    createdAt: DateTime(2026, 8, 12),
  ),
];

const _sampleSearchResults = [
  LocationSearchResult(
    address: '서울특별시 종로구 수송동',
    coordinates: LocationCoordinates(latitude: 37.573, longitude: 126.979),
  ),
  LocationSearchResult(
    address: '서울특별시 강남구 역삼1동',
    coordinates: LocationCoordinates(latitude: 37.500, longitude: 127.036),
  ),
];

({GoRouter router, List<({String path, Object? extra})> navLog}) _buildRouter(
  String initialLocation,
) {
  final navLog = <({String path, Object? extra})>[];
  final router = GoRouter(
    initialLocation: initialLocation,
    routes: [
      GoRoute(
        path: AppRoutePath.home,
        builder: (context, state) {
          navLog.add((path: AppRoutePath.home, extra: state.extra));
          return const Scaffold(body: Text('HOME_SENTINEL'));
        },
      ),
      GoRoute(
        path: AppRoutePath.favorites,
        builder: (context, state) => const FavoritesListPage(),
      ),
      GoRoute(
        path: AppRoutePath.locationSearch,
        builder: (context, state) => const FavoritesPageRiverpod(),
      ),
    ],
  );
  return (router: router, navLog: navLog);
}

Widget _wrapApp({
  Key? scopeKey,
  required Widget child,
  required List<Override> overrides,
  ThemeMode themeMode = ThemeMode.light,
  TargetPlatform platform = TargetPlatform.android,
  MediaQueryData? mediaQueryOverride,
}) {
  return ProviderScope(
    key: scopeKey,
    overrides: overrides,
    child: MaterialApp(
      theme: AppTheme.lightTheme.copyWith(platform: platform),
      darkTheme: AppTheme.darkTheme.copyWith(platform: platform),
      themeMode: themeMode,
      locale: const Locale('ko', 'KR'),
      supportedLocales: const [Locale('ko', 'KR')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: mediaQueryOverride == null
          ? null
          : (context, inner) => MediaQuery(
              data: mediaQueryOverride,
              child: inner!,
            ),
      home: child,
    ),
  );
}

Widget _wrapRouterApp({
  required GoRouter router,
  required List<Override> overrides,
  ThemeMode themeMode = ThemeMode.light,
}) {
  return ProviderScope(
    overrides: overrides,
    child: MaterialApp.router(
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      locale: const Locale('ko', 'KR'),
      supportedLocales: const [Locale('ko', 'KR')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: router,
    ),
  );
}

void main() {
  group('FavoritesListPage redesigned glass UI', () {
    testWidgets(
      'renders atmospheric backdrop, GlassCards, split address hierarchy, cached weather, and shared BackdropGroup in light and dark modes',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        for (final mode in [ThemeMode.light, ThemeMode.dark]) {
          final repo = _InMemoryFavoritesRepository(
            initialItems: _seededFavorites,
          );
          await tester.pumpWidget(
            _wrapApp(
              themeMode: mode,
              overrides: [
                favoritesRepositoryProvider.overrideWith((ref) async => repo),
                favoritesAmbientSceneProvider.overrideWithValue(
                  mode == ThemeMode.dark
                      ? AtmosphericSceneState.fallbackNight
                      : const AtmosphericSceneState(
                          scene: WeatherScene.partlyCloudy,
                          band: TimeOfDayBand.day,
                        ),
                ),
              ],
              child: FavoritesListPage(key: ValueKey('favorites_${mode.name}')),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 50));

          expect(find.byType(AtmosphericBackdrop), findsOneWidget);
          expect(find.byType(GlassCard), findsAtLeastNWidgets(3));
          expect(
            find.descendant(
              of: find.byKey(const ValueKey('favorites_current_location_tile')),
              matching: find.text(AppStrings.currentLocationGpsBadge),
            ),
            findsOneWidget,
          );
          expect(find.text('종로구 수송동'), findsOneWidget);
          expect(find.text('서울특별시 · 맑음'), findsOneWidget);
          expect(find.text('23°'), findsOneWidget);
          expect(find.byType(WeatherIcon), findsOneWidget);
          expect(find.text('제주시 애월읍'), findsOneWidget);
          expect(find.text('제주특별자치도'), findsOneWidget);

          // Android M3 overscroll stretch disabled, RefreshIndicator outside ScrollConfiguration.
          expect(find.byType(StretchingOverscrollIndicator), findsNothing);
          expect(find.byType(GlowingOverscrollIndicator), findsNothing);
          final scrollConfigUnderRefresh = find.descendant(
            of: find.byType(RefreshIndicator),
            matching: find.byType(ScrollConfiguration),
          );
          expect(scrollConfigUnderRefresh, findsOneWidget);

          // All GlassCard BackdropFilters share a single BackdropGroup key.
          final groupFinder = find.byType(BackdropGroup);
          expect(groupFinder, findsOneWidget);
          final groupKey = tester.widget<BackdropGroup>(groupFinder).backdropKey;
          final filterFinder = find.descendant(
            of: find.byType(GlassCard),
            matching: find.byType(BackdropFilter),
          );
          expect(filterFinder, findsAtLeastNWidgets(3));
          for (final element in filterFinder.evaluate()) {
            final renderFilter = element.renderObject! as RenderBackdropFilter;
            expect(renderFilter.backdropKey, same(groupKey));
          }
          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets(
      'supports selecting a favorite, current location navigation, single delete, and edit-mode clear-all confirmation dialog',
      (tester) async {
        final repo = _InMemoryFavoritesRepository(initialItems: _seededFavorites);
        final (:router, :navLog) = _buildRouter(AppRoutePath.favorites);
        addTearDown(router.dispose);

        await tester.pumpWidget(
          _wrapRouterApp(
            router: router,
            overrides: [
              favoritesRepositoryProvider.overrideWith((ref) async => repo),
            ],
          ),
        );
        await tester.pumpAndSettle();

        // Single delete removes item and shows theme-matched SnackBar.
        await tester.tap(find.byTooltip(AppStrings.deleteFavorite).first);
        await tester.pumpAndSettle();
        expect(find.text('종로구 수송동'), findsNothing);
        expect(find.text('제주시 애월읍'), findsOneWidget);
        expect(find.byType(SnackBar), findsOneWidget);

        // Edit mode -> clear all confirmation dialog.
        await tester.tap(find.byKey(const ValueKey('favorites_edit_toggle_button')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('favorites_clear_all_button')), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('favorites_clear_all_button')));
        await tester.pumpAndSettle();
        expect(find.text(AppStrings.clearAllFavoritesTitle), findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey('favorites_clear_all_confirm_button')),
        );
        await tester.pumpAndSettle();
        expect(find.text(AppStrings.noSavedLocations), findsOneWidget);

        // Tapping current location navigates home with null extra.
        await tester.tap(
          find.byKey(const ValueKey('favorites_current_location_tile')),
        );
        await tester.pumpAndSettle();
        expect(navLog.last.path, AppRoutePath.home);
        expect(navLog.last.extra, isNull);
      },
    );

    testWidgets('tapping a favorite item passes typed WeatherRouteArgs to home', (
      tester,
    ) async {
      final repo = _InMemoryFavoritesRepository(initialItems: _seededFavorites);
      final (:router, :navLog) = _buildRouter(AppRoutePath.favorites);
      addTearDown(router.dispose);

      await tester.pumpWidget(
        _wrapRouterApp(
          router: router,
          overrides: [
            favoritesRepositoryProvider.overrideWith((ref) async => repo),
          ],
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('종로구 수송동'));
      await tester.pumpAndSettle();

      expect(navLog.last.path, AppRoutePath.home);
      final args = navLog.last.extra! as WeatherRouteArgs;
      expect(args.address, '서울특별시 종로구 수송동');
      expect(args.latitude, 37.573);
      expect(args.longitude, 126.979);
    });

    testWidgets('renders glass empty state and recovers from error state on retry', (
      tester,
    ) async {
      final repo = _InMemoryFavoritesRepository(shouldFailLoad: true);

      await tester.pumpWidget(
        _wrapApp(
          overrides: [
            favoritesRepositoryProvider.overrideWith((ref) async => repo),
          ],
          child: const FavoritesListPage(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text(AppStrings.favoritesLoadFailed), findsOneWidget);
      expect(find.text(AppStrings.retry), findsOneWidget);

      repo.shouldFailLoad = false;
      await tester.tap(find.text(AppStrings.retry));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text(AppStrings.noSavedLocations), findsOneWidget);
      expect(find.text(AppStrings.searchLocationAction), findsOneWidget);
    });

    testWidgets(
      'respects disableAnimations and stays overflow-free at 360dp 1.3x~1.5x and compact landscape',
      (tester) async {
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final repo = _InMemoryFavoritesRepository(
          initialItems: [
            FavoriteLocation(
              id: 10,
              name: '서울특별시 영등포구 당산제1동',
              country: '대한민국',
              latitude: 37.526,
              longitude: 126.901,
              createdAt: DateTime(2026, 8, 13),
              temperature: -12,
              condition: 'snow',
              description: '눈',
            ),
            FavoriteLocation(
              id: 11,
              name: '강원특별자치도 춘천시 남산면',
              country: '대한민국',
              latitude: 37.807,
              longitude: 127.643,
              createdAt: DateTime(2026, 8, 12),
              temperature: 14,
              condition: 'rain',
              description: '비',
            ),
            FavoriteLocation(
              id: 12,
              name: '제주특별자치도 제주시 애월읍',
              country: '대한민국',
              latitude: 33.462,
              longitude: 126.329,
              createdAt: DateTime(2026, 8, 11),
            ),
          ],
        );
        final scenarios = <({Size size, double scale})>[
          (size: const Size(360, 800), scale: 1.0),
          (size: const Size(360, 800), scale: 1.3),
          (size: const Size(360, 800), scale: 1.5),
          (size: const Size(800, 360), scale: 1.3),
          (size: const Size(800, 360), scale: 1.5),
          (size: const Size(1024, 768), scale: 1.0),
        ];

        for (final scenario in scenarios) {
          tester.view.physicalSize = scenario.size;
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(
            _wrapApp(
              scopeKey: ValueKey('favorites_scope_${scenario.size}_${scenario.scale}'),
              overrides: [
                favoritesRepositoryProvider.overrideWith((ref) async => repo),
              ],
              mediaQueryOverride: MediaQueryData(
                size: scenario.size,
                textScaler: TextScaler.linear(scenario.scale),
                disableAnimations: true,
              ),
              child: FavoritesListPage(
                key: ValueKey('favorites_${scenario.size}_${scenario.scale}'),
              ),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 50));

          expect(
            tester.takeException(),
            isNull,
            reason: 'normal mode ${scenario.size} @ ${scenario.scale}x',
          );
          expect(find.byType(BackdropFilter), findsNothing);

          // Verify long address + negative two-digit temperature layout geometry.
          final firstCardFinder = find.byKey(
            const ValueKey('favorite_location_card_10'),
          );
          expect(firstCardFinder, findsOneWidget);
          final cardRect = tester.getRect(firstCardFinder);
          expect(cardRect.left, greaterThanOrEqualTo(0));
          expect(cardRect.right, lessThanOrEqualTo(scenario.size.width + 0.1));

          final titleRect = tester.getRect(find.text('영등포구 당산제1동'));
          final subtitleRect = tester.getRect(find.text('서울특별시 · 눈'));
          final tempRect = tester.getRect(find.text('-12°'));
          final deleteFinder = find.byKey(
            const ValueKey('favorite_delete_button_10'),
          );
          final deleteRect = tester.getRect(deleteFinder);

          expect(subtitleRect.top, greaterThanOrEqualTo(titleRect.bottom - 0.1));
          expect(tempRect.left, greaterThanOrEqualTo(titleRect.right - 0.1));
          expect(tempRect.right, lessThanOrEqualTo(deleteRect.left + 0.1));
          expect(deleteRect.width, greaterThanOrEqualTo(44.0));
          expect(deleteRect.height, greaterThanOrEqualTo(44.0));

          // Switch to edit mode and ensure zero overflow / stable button hit target.
          await tester.tap(
            find.byKey(const ValueKey('favorites_edit_toggle_button')),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 50));

          expect(
            tester.takeException(),
            isNull,
            reason: 'edit mode ${scenario.size} @ ${scenario.scale}x',
          );
          expect(
            find.byKey(const ValueKey('favorites_clear_all_button')),
            findsOneWidget,
          );
          final editDeleteRect = tester.getRect(deleteFinder);
          expect(editDeleteRect.width, greaterThanOrEqualTo(44.0));
          expect(editDeleteRect.height, greaterThanOrEqualTo(44.0));
        }
      },
    );

    testWidgets(
      'renders slim ~60dp favorite cards with proportional WeatherIcon, no-weather height parity, 44dp delete target, and zero height jump in edit mode',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final repo = _InMemoryFavoritesRepository(
          initialItems: [
            FavoriteLocation(
              id: 1,
              name: '서울특별시 종로구 수송동',
              country: '대한민국',
              latitude: 37.573,
              longitude: 126.979,
              createdAt: DateTime(2026, 8, 13),
              temperature: 23,
              condition: 'sunny',
              description: '맑음',
            ),
            FavoriteLocation(
              id: 2,
              name: '제주특별자치도 제주시 애월읍',
              country: '대한민국',
              latitude: 33.462,
              longitude: 126.329,
              createdAt: DateTime(2026, 8, 12),
            ),
          ],
        );

        await tester.pumpWidget(
          _wrapApp(
            overrides: [
              favoritesRepositoryProvider.overrideWith((ref) async => repo),
            ],
            child: const FavoritesListPage(),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        final weatherCardFinder = find.byKey(
          const ValueKey('favorite_location_card_1'),
        );
        final noWeatherCardFinder = find.byKey(
          const ValueKey('favorite_location_card_2'),
        );
        final currentLocationFinder = find.byKey(
          const ValueKey('favorites_current_location_tile'),
        );

        final weatherCardRect = tester.getRect(weatherCardFinder);
        final noWeatherCardRect = tester.getRect(noWeatherCardFinder);
        final currentLocationRect = tester.getRect(currentLocationFinder);

        // Slimmed ~20% down from 76dp baseline to 60dp while preserving >=58dp inner minHeight.
        expect(weatherCardRect.height, inInclusiveRange(58.0, 64.0));
        expect(noWeatherCardRect.height, inInclusiveRange(58.0, 64.0));
        expect(noWeatherCardRect.height, closeTo(weatherCardRect.height, 0.5));
        expect(currentLocationRect.height, inInclusiveRange(62.0, 70.0));

        // Consistent 8dp list separator between saved cards.
        expect(noWeatherCardRect.top - weatherCardRect.bottom, closeTo(8.0, 0.5));

        // Scaled WeatherIcon (24dp at 1.0x) and preserved 44x44 delete touch targets.
        final weatherIcon = tester.widget<WeatherIcon>(
          find.descendant(
            of: weatherCardFinder,
            matching: find.byType(WeatherIcon),
          ),
        );
        expect(weatherIcon.size, 24.0);

        for (final id in const [1, 2]) {
          final deleteSize = tester.getSize(
            find.byKey(ValueKey('favorite_delete_button_$id')),
          );
          expect(deleteSize.width, greaterThanOrEqualTo(44.0));
          expect(deleteSize.height, greaterThanOrEqualTo(44.0));
        }

        // Toggle edit mode: icon swaps cleanly with zero card height change.
        expect(find.byIcon(Icons.close_rounded), findsNWidgets(2));
        await tester.tap(
          find.byKey(const ValueKey('favorites_edit_toggle_button')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.byIcon(Icons.delete_outline_rounded), findsNWidgets(2));
        expect(
          tester.getRect(weatherCardFinder).height,
          closeTo(weatherCardRect.height, 0.1),
        );
        expect(
          tester.getRect(noWeatherCardFinder).height,
          closeTo(noWeatherCardRect.height, 0.1),
        );
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('FavoritesPageRiverpod (Location Search) redesigned glass UI', () {
    testWidgets(
      'renders atmospheric backdrop, glass search bar, results with match highlight, favorite toggle, and BackdropGroup in light and dark modes',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        for (final mode in [ThemeMode.light, ThemeMode.dark]) {
          final repo = _InMemoryFavoritesRepository(
            initialItems: _seededFavorites,
          );
          final searchPort = _ConfigurableSearchPort(
            results: _sampleSearchResults,
          );

          await tester.pumpWidget(
            _wrapApp(
              scopeKey: ValueKey('search_scope_${mode.name}'),
              themeMode: mode,
              overrides: [
                favoritesRepositoryProvider.overrideWith((ref) async => repo),
                locationSearchPortProvider.overrideWithValue(searchPort),
                favoritesAmbientSceneProvider.overrideWithValue(
                  mode == ThemeMode.dark
                      ? AtmosphericSceneState.fallbackNight
                      : const AtmosphericSceneState(
                          scene: WeatherScene.clear,
                          band: TimeOfDayBand.day,
                        ),
                ),
              ],
              child: FavoritesPageRiverpod(key: ValueKey('search_${mode.name}')),
            ),
          );
          await tester.pump();

          expect(find.byType(AtmosphericBackdrop), findsOneWidget);
          expect(find.byKey(const ValueKey('search_input_glass_card')), findsOneWidget);
          final currentLocationTile = find.byKey(
            const ValueKey('search_current_location_tile'),
          );
          expect(currentLocationTile, findsOneWidget);
          expect(
            find.descendant(
              of: currentLocationTile,
              matching: find.text(AppStrings.currentLocation),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: currentLocationTile,
              matching: find.text(AppStrings.currentLocationWeatherHint),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: currentLocationTile,
              matching: find.byIcon(Icons.my_location_rounded),
            ),
            findsOneWidget,
          );
          expect(find.text(AppStrings.currentLocationGpsBadge), findsNothing);
          expect(find.text(AppStrings.searchPrompt), findsNothing);
          expect(find.text(AppStrings.searchPromptDetail), findsNothing);
          expect(find.byIcon(Icons.travel_explore_rounded), findsNothing);
          // Only search input card + current location card when no recent searches exist.
          expect(find.byType(GlassCard), findsNWidgets(2));

          // Enter query and wait for 400ms debounce.
          await tester.enterText(find.byType(TextField), '서울');
          await tester.pump(const Duration(milliseconds: 450));
          await tester.pump();

          expect(searchPort.queries, ['서울']);
          final resultsCardFinder = find.byKey(
            const ValueKey('search_results_glass_card'),
          );
          expect(resultsCardFinder, findsOneWidget);
          expect(find.text('종로구 수송동', findRichText: true), findsOneWidget);
          expect(find.text('강남구 역삼1동', findRichText: true), findsOneWidget);

          // Simplified flat list inside single outer GlassCard:
          // - Plain header count text without capsule pill
          // - 1px dividers between rows, no nested boxed tiles or chevrons
          // - Standalone pin icon and borderless 44dp star IconButton
          expect(
            find.descendant(
              of: resultsCardFinder,
              matching: find.text(AppStrings.searchResultsSection),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: resultsCardFinder,
              matching: find.text('${_sampleSearchResults.length}'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: resultsCardFinder,
              matching: find.byType(Divider),
            ),
            findsNWidgets(_sampleSearchResults.length - 1),
          );
          expect(
            find.descendant(
              of: resultsCardFinder,
              matching: find.byIcon(Icons.chevron_right_rounded),
            ),
            findsNothing,
          );
          expect(
            find.descendant(
              of: resultsCardFinder,
              matching: find.byIcon(Icons.location_on_rounded),
            ),
            findsNWidgets(_sampleSearchResults.length),
          );
          // Inside the results Column, no Container or Material draws a nested
          // pill, tile box, or icon box (only the 1px Divider hairline exists).
          final resultsColumnFinder = find.descendant(
            of: resultsCardFinder,
            matching: find.byType(Column),
          );
          final nestedBoxContainers = find.descendant(
            of: resultsColumnFinder,
            matching: find.byWidgetPredicate((widget) {
              if (widget is! Container) return false;
              final decoration = widget.decoration;
              if (decoration is! BoxDecoration) return false;
              return decoration.color != null ||
                  decoration.borderRadius != null ||
                  decoration.shape != BoxShape.rectangle;
            }),
          );
          expect(nestedBoxContainers, findsNothing);
          final nestedBoxMaterials = find.descendant(
            of: resultsColumnFinder,
            matching: find.byWidgetPredicate((widget) {
              if (widget is! Material) return false;
              final color = widget.color;
              final hasFill = color != null && color != Colors.transparent;
              final shape = widget.shape;
              final hasBorder = shape is OutlinedBorder && shape.side != BorderSide.none;
              return hasFill || hasBorder;
            }),
          );
          expect(nestedBoxMaterials, findsNothing);
          final starButtons = find.descendant(
            of: resultsCardFinder,
            matching: find.byType(IconButton),
          );
          expect(starButtons, findsNWidgets(_sampleSearchResults.length));
          expect(
            find.descendant(
              of: resultsCardFinder,
              matching: find.byIcon(Icons.star_rounded),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: resultsCardFinder,
              matching: find.byIcon(Icons.star_outline_rounded),
            ),
            findsOneWidget,
          );
          for (var i = 0; i < _sampleSearchResults.length; i++) {
            final buttonSize = tester.getSize(starButtons.at(i));
            expect(buttonSize.width, greaterThanOrEqualTo(40));
            expect(buttonSize.height, greaterThanOrEqualTo(40));
          }

          // Keyboard dismiss behavior and Android stretch suppression.
          final listView = tester.widget<ListView>(find.byType(ListView));
          expect(
            listView.keyboardDismissBehavior,
            ScrollViewKeyboardDismissBehavior.onDrag,
          );
          expect(find.byType(StretchingOverscrollIndicator), findsNothing);

          // All GlassCard BackdropFilters share a single BackdropGroup key.
          final groupFinder = find.byType(BackdropGroup);
          expect(groupFinder, findsOneWidget);
          final groupKey = tester.widget<BackdropGroup>(groupFinder).backdropKey;
          final filterFinder = find.descendant(
            of: find.byType(GlassCard),
            matching: find.byType(BackdropFilter),
          );
          expect(filterFinder, findsAtLeastNWidgets(2));
          for (final element in filterFinder.evaluate()) {
            final renderFilter = element.renderObject! as RenderBackdropFilter;
            expect(renderFilter.backdropKey, same(groupKey));
          }

          // Toggle favorite on 강남구 역삼1동 (currently unsaved -> save -> SnackBar).
          await tester.tap(find.byTooltip(AppStrings.saveFavorite).first);
          await tester.pump();
          expect(find.byType(SnackBar), findsOneWidget);
          expect(
            find.descendant(
              of: resultsCardFinder,
              matching: find.byIcon(Icons.star_rounded),
            ),
            findsNWidgets(2),
          );
          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets(
      'supports recent searches selection/removal, result navigation, empty results, and error retry',
      (tester) async {
        final repo = _InMemoryFavoritesRepository();
        final searchPort = _ConfigurableSearchPort(shouldThrow: true);
        final (:router, :navLog) = _buildRouter(AppRoutePath.locationSearch);
        addTearDown(router.dispose);

        await tester.pumpWidget(
          _wrapRouterApp(
            router: router,
            overrides: [
              favoritesRepositoryProvider.overrideWith((ref) async => repo),
              locationSearchPortProvider.overrideWithValue(searchPort),
              recentLocationSearchesProvider.overrideWith(
                () => _SeededRecentSearches(const ['종로구 수송동', '해운대구 우동']),
              ),
            ],
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('search_recent_searches_card')),
          findsOneWidget,
        );
        expect(find.text(AppStrings.currentLocationGpsBadge), findsNothing);
        expect(find.text(AppStrings.searchPrompt), findsNothing);
        expect(find.text(AppStrings.searchPromptDetail), findsNothing);
        expect(find.text('종로구 수송동'), findsOneWidget);
        expect(find.text('해운대구 우동'), findsOneWidget);

        // Remove one recent search chip.
        await tester.tap(find.byTooltip(AppStrings.removeRecentSearch).last);
        await tester.pump();
        expect(find.text('해운대구 우동'), findsNothing);

        // Tapping remaining recent chip triggers search immediately -> error state.
        await tester.tap(find.text('종로구 수송동'));
        await tester.pump();
        expect(find.text(AppStrings.errorData), findsOneWidget);
        expect(find.text(AppStrings.retry), findsOneWidget);

        // Retry after fixing searchPort -> empty state first.
        searchPort
          ..shouldThrow = false
          ..results = const [];
        await tester.tap(find.text(AppStrings.retry));
        await tester.pump();
        expect(find.text(AppStrings.noSearchResults), findsOneWidget);

        // Clear search returns to initial view without GPS chip or prompt box; enter new query for results.
        await tester.tap(find.byTooltip(AppStrings.clearSearch));
        await tester.pump();
        expect(
          find.byKey(const ValueKey('search_current_location_tile')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('search_recent_searches_card')),
          findsOneWidget,
        );
        expect(find.text(AppStrings.currentLocationGpsBadge), findsNothing);
        expect(find.text(AppStrings.searchPrompt), findsNothing);
        expect(find.text(AppStrings.searchPromptDetail), findsNothing);

        searchPort.results = _sampleSearchResults;
        await tester.enterText(find.byType(TextField), '강남');
        await tester.pump(const Duration(milliseconds: 450));
        await tester.pump();

        // Tap search result -> navigates home with typed WeatherRouteArgs.
        await tester.tap(find.text('강남구 역삼1동', findRichText: true));
        await tester.pumpAndSettle();

        expect(navLog.last.path, AppRoutePath.home);
        final args = navLog.last.extra! as WeatherRouteArgs;
        expect(args.address, '서울특별시 강남구 역삼1동');
        expect(args.latitude, 37.500);
        expect(args.longitude, 127.036);
      },
    );

    testWidgets(
      'tapping current location card in search view navigates home without GPS badge or prompt box',
      (tester) async {
        final repo = _InMemoryFavoritesRepository();
        final searchPort = _ConfigurableSearchPort();
        final (:router, :navLog) = _buildRouter(AppRoutePath.locationSearch);
        addTearDown(router.dispose);

        await tester.pumpWidget(
          _wrapRouterApp(
            router: router,
            overrides: [
              favoritesRepositoryProvider.overrideWith((ref) async => repo),
              locationSearchPortProvider.overrideWithValue(searchPort),
            ],
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('search_current_location_tile')),
          findsOneWidget,
        );
        expect(find.text(AppStrings.currentLocation), findsOneWidget);
        expect(find.text(AppStrings.currentLocationWeatherHint), findsOneWidget);
        expect(find.text(AppStrings.currentLocationGpsBadge), findsNothing);
        expect(find.text(AppStrings.searchPrompt), findsNothing);
        expect(find.text(AppStrings.searchPromptDetail), findsNothing);

        await tester.tap(
          find.byKey(const ValueKey('search_current_location_tile')),
        );
        await tester.pumpAndSettle();

        expect(navLog.last.path, AppRoutePath.home);
        expect(navLog.last.extra, isNull);
      },
    );

    testWidgets(
      'respects disableAnimations and stays overflow-free at 360dp 1.3x~1.5x with open keyboard and compact landscape',
      (tester) async {
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final repo = _InMemoryFavoritesRepository(initialItems: _seededFavorites);
        final searchPort = _ConfigurableSearchPort(
          results: _sampleSearchResults,
        );

        final scenarios = <({Size size, double scale, double keyboardHeight})>[
          (size: const Size(360, 800), scale: 1.3, keyboardHeight: 280),
          (size: const Size(360, 800), scale: 1.5, keyboardHeight: 300),
          (size: const Size(800, 360), scale: 1.5, keyboardHeight: 0),
        ];

        for (final scenario in scenarios) {
          tester.view.physicalSize = scenario.size;
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(
            _wrapApp(
              overrides: [
                favoritesRepositoryProvider.overrideWith((ref) async => repo),
                locationSearchPortProvider.overrideWithValue(searchPort),
                recentLocationSearchesProvider.overrideWith(
                  () => _SeededRecentSearches(const ['종로구 수송동', '해운대구 우동']),
                ),
              ],
              mediaQueryOverride: MediaQueryData(
                size: scenario.size,
                viewInsets: EdgeInsets.only(bottom: scenario.keyboardHeight),
                textScaler: TextScaler.linear(scenario.scale),
                disableAnimations: true,
              ),
              child: FavoritesPageRiverpod(
                key: ValueKey('search_${scenario.size}_${scenario.scale}'),
              ),
            ),
          );
          await tester.pump();

          expect(
            tester.takeException(),
            isNull,
            reason: 'initial ${scenario.size} @ ${scenario.scale}x',
          );
          expect(find.byType(BackdropFilter), findsNothing);

          await tester.enterText(find.byType(TextField), '서울');
          await tester.pump(const Duration(milliseconds: 450));
          await tester.pump();

          expect(
            tester.takeException(),
            isNull,
            reason: 'results ${scenario.size} @ ${scenario.scale}x',
          );
        }
      },
    );

    testWidgets('ignores stale search response when a newer query supersedes it', (
      tester,
    ) async {
      final firstCompleter = Completer<List<LocationSearchResult>>();
      final secondCompleter = Completer<List<LocationSearchResult>>();
      var callCount = 0;

      final port = _CallbackSearchPort((query) {
        callCount++;
        return callCount == 1 ? firstCompleter.future : secondCompleter.future;
      });
      final repo = _InMemoryFavoritesRepository();

      await tester.pumpWidget(
        _wrapApp(
          overrides: [
            favoritesRepositoryProvider.overrideWith((ref) async => repo),
            locationSearchPortProvider.overrideWithValue(port),
          ],
          child: const FavoritesPageRiverpod(),
        ),
      );
      await tester.pump();

      await tester.enterText(find.byType(TextField), '서울');
      await tester.pump(const Duration(milliseconds: 450));

      await tester.enterText(find.byType(TextField), '부산');
      await tester.pump(const Duration(milliseconds: 450));

      // Complete second query first, then stale first query.
      secondCompleter.complete(const [
        LocationSearchResult(
          address: '부산광역시 해운대구 우동',
          coordinates: LocationCoordinates(latitude: 35.163, longitude: 129.163),
        ),
      ]);
      await tester.pump();
      expect(find.text('해운대구 우동', findRichText: true), findsOneWidget);

      firstCompleter.complete(_sampleSearchResults);
      await tester.pump();
      expect(find.text('해운대구 우동', findRichText: true), findsOneWidget);
      expect(find.text('종로구 수송동', findRichText: true), findsNothing);
    });

    testWidgets(
      'keeps only the clear button inside the search field without a progress indicator while typing and loading',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        for (final mode in [ThemeMode.light, ThemeMode.dark]) {
          final completer = Completer<List<LocationSearchResult>>();
          final port = _CallbackSearchPort((_) => completer.future);
          final repo = _InMemoryFavoritesRepository();

          await tester.pumpWidget(
            _wrapApp(
              scopeKey: ValueKey('search_loading_scope_${mode.name}'),
              themeMode: mode,
              overrides: [
                favoritesRepositoryProvider.overrideWith((ref) async => repo),
                locationSearchPortProvider.overrideWithValue(port),
                favoritesAmbientSceneProvider.overrideWithValue(
                  mode == ThemeMode.dark
                      ? AtmosphericSceneState.fallbackNight
                      : const AtmosphericSceneState(
                          scene: WeatherScene.clear,
                          band: TimeOfDayBand.day,
                        ),
                ),
              ],
              child: FavoritesPageRiverpod(
                key: ValueKey('search_loading_${mode.name}'),
              ),
            ),
          );
          await tester.pump();

          final searchCard = find.byKey(
            const ValueKey('search_input_glass_card'),
          );
          final searchField = find.descendant(
            of: searchCard,
            matching: find.byType(TextField),
          );
          final fieldSpinner = find.descendant(
            of: searchCard,
            matching: find.byType(CircularProgressIndicator),
          );
          final fieldClearButton = find.descendant(
            of: searchCard,
            matching: find.byTooltip(AppStrings.clearSearch),
          );
          final fieldClearIcon = find.descendant(
            of: searchCard,
            matching: find.byIcon(Icons.cancel_rounded),
          );

          // Empty query: neither spinner nor clear button in search field.
          expect(searchField, findsOneWidget);
          expect(fieldSpinner, findsNothing);
          expect(fieldClearButton, findsNothing);

          // While query is entered (before debounce completes): X button only, no spinner.
          await tester.enterText(searchField, '서울');
          await tester.pump();
          expect(fieldSpinner, findsNothing);
          expect(fieldClearButton, findsOneWidget);
          expect(fieldClearIcon, findsOneWidget);

          // Advance past 400ms debounce so search enters loading state.
          await tester.pump(const Duration(milliseconds: 450));
          await tester.pump();

          // Body loading card shows its own progress indicator, while the text field shows only X.
          expect(find.text(AppStrings.loading), findsOneWidget);
          expect(find.byType(CircularProgressIndicator), findsOneWidget);
          expect(fieldSpinner, findsNothing);
          expect(fieldClearButton, findsOneWidget);
          expect(fieldClearIcon, findsOneWidget);

          final clearButtonSize = tester.getSize(fieldClearButton);
          expect(clearButtonSize.width, greaterThanOrEqualTo(48));
          expect(clearButtonSize.height, greaterThanOrEqualTo(48));

          // Tapping X during loading cancels active search and restores initial state.
          await tester.tap(fieldClearButton);
          await tester.pump();

          expect(
            tester.widget<TextField>(searchField).controller?.text,
            isEmpty,
          );
          expect(fieldSpinner, findsNothing);
          expect(fieldClearButton, findsNothing);
          expect(find.text(AppStrings.loading), findsNothing);
          expect(
            find.byKey(const ValueKey('search_current_location_tile')),
            findsOneWidget,
          );

          // Completing the cancelled request afterwards must not show stale results.
          completer.complete(_sampleSearchResults);
          await tester.pump();
          expect(find.byKey(const ValueKey('search_results_glass_card')), findsNothing);
          expect(tester.takeException(), isNull);
        }
      },
    );
  });
}

class _CallbackSearchPort implements LocationSearchPort {
  final Future<List<LocationSearchResult>> Function(String query) _handler;

  _CallbackSearchPort(this._handler);

  @override
  Future<List<LocationSearchResult>> search(String query) => _handler(query);
}
