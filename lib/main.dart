import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/constants/app_strings.dart';
import 'core/theme/app_theme.dart';
import 'core/router/app_router_riverpod.dart';
import 'core/database/database_service.dart';
import 'core/utils/logger_utils.dart';
import 'core/utils/storage_utils.dart';

/// 메인 앱 진입점
/// Flutter 위젯 바인딩 초기화 후 필요한 서비스들을 순차적으로 초기화합니다.
void main() async {
  // Flutter 엔진과 위젯 바인딩 초기화
  WidgetsFlutterBinding.ensureInitialized();
  
  // SharedPreferences 및 로컬 저장소 초기화
  await StorageUtils.init();
  
  // 로깅 시스템 초기화 (파일 로깅 포함)
  await LoggerUtils.init();
  
  // Isar 데이터베이스 초기화 및 연결
  await DatabaseService.instance;
  
  // 앱 시작 로그 기록
  LoggerUtils.info('Weather App started successfully');
  
  // Riverpod ProviderScope로 앱 실행
  runApp(const ProviderScope(child: WeatherApp()));
}

/// 메인 날씨 앱 위젯
/// Riverpod 기반 상태 관리와 GoRouter를 사용한 라우팅을 제공합니다.
class WeatherApp extends StatelessWidget {
  const WeatherApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      // 앱 이름 설정
      title: AppStrings.appName,
      
      // 라이트 테마 적용
      theme: AppTheme.lightTheme,
      
      // 다크 테마 적용
      darkTheme: AppTheme.darkTheme,
      
      // 시스템 테마 모드 따라가기
      themeMode: ThemeMode.system,
      
      // 디버그 배너 숨기기
      debugShowCheckedModeBanner: false,
      
      // Riverpod 기반 GoRouter 라우터 설정
      routerConfig: AppRouterRiverpod.router,
    );
  }
}
