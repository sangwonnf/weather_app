import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../core/constants/app_strings.dart';
import '../core/theme/app_theme.dart';
import 'router/app_router.dart';

/// 카드 레이아웃이 오버플로 없이 검증된 최대 글자 배율.
const double maxSupportedTextScale = 1.5;

class WeatherApp extends StatelessWidget {
  const WeatherApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: AppStrings.appName,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system,
      debugShowCheckedModeBanner: false,
      // 한국어 전용 앱: 라이선스 화면·뒤로가기 툴팁 등 Material 기본 문구도 한국어로 고정.
      locale: const Locale('ko', 'KR'),
      supportedLocales: const [Locale('ko', 'KR')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      // shortcut: iOS 접근성 글자(최대 ~3.1배)에서 카드가 잘려 1.5배로 제한, 카드별 반응형 대응 시 상향.
      builder: (context, child) => MediaQuery.withClampedTextScaling(
        maxScaleFactor: maxSupportedTextScale,
        child: child!,
      ),
      routerConfig: AppRouter.router,
    );
  }
}
