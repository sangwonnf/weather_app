import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'app/bootstrap/app_provider_overrides.dart';
import 'app/bootstrap/data_licenses.dart';
import 'app/weather_app.dart';
import 'core/utils/logger_utils.dart';
import 'core/utils/storage_utils.dart';

export 'app/weather_app.dart' show WeatherApp;

/// 메인 앱 진입점
/// Flutter 위젯 바인딩 초기화 후 필요한 서비스들을 순차적으로 초기화합니다.
void main() async {
  // Flutter 엔진과 위젯 바인딩 초기화
  WidgetsFlutterBinding.ensureInitialized();

  // SharedPreferences 및 로컬 저장소 초기화
  await StorageUtils.init();

  // 로깅 시스템 초기화 (파일 로깅 포함)
  await LoggerUtils.init();

  // 번들 데이터 출처표시 (라이선스 화면)
  registerDataLicenses();

  // 앱 시작 로그 기록
  LoggerUtils.info('Weather App started successfully');

  // Riverpod ProviderScope로 앱 실행
  runApp(
    ProviderScope(
      overrides: appProviderOverrides,
      child: const WeatherApp(),
    ),
  );
}
