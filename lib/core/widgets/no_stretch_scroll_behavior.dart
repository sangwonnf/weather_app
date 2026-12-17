import 'package:flutter/material.dart';

/// Android Material 3의 [StretchingOverscrollIndicator]를 비활성화하는
/// 글래스 UI 전용 [ScrollBehavior].
///
/// Flutter Impeller에서 스트레치 셰이더가 오프스크린 `ImageFiltered(saveLayer)`를
/// 생성해 하위 [GlassCard]의 [BackdropFilter] 배경 샘플링이 차단되는 문제를 방지한다.
class NoStretchScrollBehavior extends MaterialScrollBehavior {
  const NoStretchScrollBehavior();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return child;
  }
}
