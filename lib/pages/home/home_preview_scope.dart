import 'package:flutter/widgets.dart';

class HomePreviewScope extends InheritedWidget {
  const HomePreviewScope({
    super.key,
    required this.enabled,
    this.headerHeight = 0,
    required super.child,
  });

  final bool enabled;
  final double headerHeight;

  static double headerOf(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<HomePreviewScope>()
          ?.headerHeight ??
      0;

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<HomePreviewScope>()?.enabled ??
      false;

  @override
  bool updateShouldNotify(HomePreviewScope oldWidget) =>
      enabled != oldWidget.enabled || headerHeight != oldWidget.headerHeight;
}
