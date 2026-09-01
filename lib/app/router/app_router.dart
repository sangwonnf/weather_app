import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/constants/app_strings.dart';
import '../../features/favorites/presentation/pages/favorites_list_page.dart';
import '../../features/favorites/presentation/pages/favorites_page_riverpod.dart';
import '../../features/weather/api/weather_route.dart';
import '../../features/weather/presentation/pages/weather_radar_page.dart';
import '../../features/weather/presentation/pages/weather_page_new.dart';
import '../../shared/navigation/app_routes.dart';

abstract final class AppRoutes {
  static const home = AppRoutePath.home;
  static const locationSearch = AppRoutePath.locationSearch;
  static const favorites = AppRoutePath.favorites;
  static const radar = AppRoutePath.radar;
}

abstract final class AppRouter {
  static final GoRouter router = GoRouter(
    initialLocation: AppRoutes.home,
    routes: [
      GoRoute(
        path: AppRoutes.home,
        name: 'home',
        builder: (context, state) {
          final args = state.extra;
          return WeatherPageNew(
            routeArgs: args is WeatherRouteArgs ? args : null,
          );
        },
      ),
      GoRoute(
        path: AppRoutes.locationSearch,
        name: 'search',
        builder: (context, state) => const FavoritesPageRiverpod(),
      ),
      GoRoute(
        path: AppRoutes.favorites,
        name: 'favorites',
        builder: (context, state) => const FavoritesListPage(),
      ),
      GoRoute(
        path: AppRoutes.radar,
        name: 'radar',
        builder: (context, state) => const WeatherRadarPage(),
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      appBar: AppBar(leading: const BackButton()),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSizes.screenPaddingH),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                size: 48,
                color: AppColors.error,
              ),
              const SizedBox(height: AppSizes.spaceM),
              Text(
                AppStrings.pageNotFound,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSizes.spaceS),
              Text(
                state.uri.toString(),
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSizes.spaceL),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => context.go(AppRoutes.home),
                  child: Text(AppStrings.goHome),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
