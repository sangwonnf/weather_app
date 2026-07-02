/// 토스 디자인 시스템 사이즈 토큰
///
/// 토스는 넉넉한 여백, 큰 라운딩, 명확한 터치 영역을 사용합니다.
class AppSizes {
  AppSizes._();

  // Padding & Margin
  static const double paddingXS = 4.0;
  static const double paddingS = 8.0;
  static const double paddingM = 16.0;
  static const double paddingL = 24.0;
  static const double paddingXL = 32.0;
  static const double paddingXXL = 48.0;

  /// 토스 표준 페이지 좌우 여백
  static const double screenPaddingH = 20.0;

  // Border Radius — 토스는 둥근 모서리를 적극적으로 사용
  static const double radiusXS = 6.0;
  static const double radiusS = 10.0;
  static const double radiusM = 12.0;
  static const double radiusL = 16.0;
  static const double radiusXL = 20.0;
  static const double radiusXXL = 28.0;
  static const double radiusFull = 999.0;

  // Icon Sizes
  static const double iconXS = 16.0;
  static const double iconS = 20.0;
  static const double iconM = 24.0;
  static const double iconL = 32.0;
  static const double iconXL = 48.0;
  static const double iconXXL = 64.0;

  // Button Sizes — 토스 CTA는 크고 누르기 쉬움
  static const double buttonHeightS = 40.0;
  static const double buttonHeightM = 52.0;
  static const double buttonHeightL = 56.0;
  static const double buttonMinWidth = 88.0;

  // Card & Container Sizes
  static const double cardElevation = 0.0;
  static const double cardMaxWidth = 400.0;
  static const double containerMaxWidth = 1200.0;

  // Spacing
  static const double spaceXS = 4.0;
  static const double spaceS = 8.0;
  static const double spaceM = 16.0;
  static const double spaceL = 24.0;
  static const double spaceXL = 32.0;
  static const double spaceXXL = 48.0;

  // Divider
  static const double dividerThickness = 1.0;
  static const double dividerIndent = 0.0;

  // AppBar
  static const double appBarElevation = 0.0;
  static const double appBarHeight = 56.0;
  static const double appBarExpandedHeight = 200.0;

  // Bottom Navigation
  static const double bottomNavHeight = 56.0;
  static const double bottomNavElevation = 0.0;

  // List Items
  static const double listItemHeight = 56.0;
  static const double listItemDenseHeight = 48.0;
  static const double listItemLargeHeight = 72.0;

  // Weather Specific
  static const double weatherIconSize = 88.0;
  static const double weatherIconSizeSmall = 40.0;
  static const double temperatureTextSize = 84.0;
  static const double forecastItemWidth = 64.0;
  static const double forecastItemHeight = 120.0;

  // Breakpoints
  static const double mobileBreakpoint = 600.0;
  static const double tabletBreakpoint = 1024.0;
  static const double desktopBreakpoint = 1440.0;

  // Animation Duration (ms)
  static const int animationDurationShort = 200;
  static const int animationDurationMedium = 300;
  static const int animationDurationLong = 500;
}
