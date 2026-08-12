import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../features/weather/presentation/pages/weather_page_new.dart';
import '../../features/favorites/presentation/pages/favorites_page_riverpod.dart';
import '../../features/favorites/presentation/pages/favorites_list_page.dart';

/// Riverpod 기반 앱 내비게이션 라우터
///
/// **기능:**
/// - GoRouter를 사용한 Riverpod 기반 라우팅
/// - 선언적 내비게이션 구조
/// - 타입 안전한 라우트 관리
/// - Deep linking 지원
/// - 에러 페이지 자동 처리
class AppRouterRiverpod {
  // 라우트 경로 상수 정의
  static const String home = '/'; // 메인 날씨 페이지
  static const String locationSearch = '/search'; // 지역 검색 페이지
  static const String favorites = '/favorites'; // 즐겨찾기 페이지

  /// GoRouter 인스턴스 생성 및 라우트 설정
  static final GoRouter router = GoRouter(
    initialLocation: home,
    routes: [
      // 메인 홈 페이지 (날씨 정보)
      GoRoute(
        path: home,
        name: 'home',
        builder: (context, state) {
          final extra = state.extra;
          if (extra is Map<String, dynamic>) {
            return WeatherPageNew(
              initialLatitude: extra['latitude'] as double?,
              initialLongitude: extra['longitude'] as double?,
            );
          }
          return const WeatherPageNew();
        },
      ),

      // 지역 검색 페이지
      GoRoute(
        path: locationSearch,
        name: 'search',
        builder: (context, state) => const FavoritesPageRiverpod(),
      ),
      GoRoute(
        path: favorites,
        name: 'favorites',
        builder: (context, state) => const FavoritesListPage(),
      ),
    ],

    // 라우팅 에러 발생 시 표시할 페이지
    errorBuilder: (context, state) => Scaffold(
      appBar: AppBar(leading: const BackButton()),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                size: 48,
                color: Color(0xFFF04452),
              ),
              const SizedBox(height: 16),
              Text(
                '페이지를 찾을 수 없어요',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Text(
                '요청한 경로: ${state.uri}',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => context.go(home),
                  child: const Text('홈으로 이동'),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
