import 'package:flutter/material.dart';

enum AppWindowSize { compact, medium, expanded }

abstract final class AppResponsive {
  static const double mediumBreakpoint = 600;
  static const double expandedBreakpoint = 840;

  static AppWindowSize classify(double width) {
    if (width < mediumBreakpoint) {
      return AppWindowSize.compact;
    }
    if (width < expandedBreakpoint) {
      return AppWindowSize.medium;
    }
    return AppWindowSize.expanded;
  }

  static AppWindowSize of(BuildContext context) {
    return classify(MediaQuery.sizeOf(context).width);
  }

  static double horizontalPadding(double width) {
    return switch (classify(width)) {
      AppWindowSize.compact => 16,
      AppWindowSize.medium => 32,
      AppWindowSize.expanded => 40,
    };
  }

  static double contentWidth(double availableWidth, {double maxWidth = 1200}) {
    final usableWidth = availableWidth - horizontalPadding(availableWidth) * 2;

    return usableWidth.clamp(0.0, maxWidth).toDouble();
  }

  static bool isLandscape(BuildContext context) =>
      MediaQuery.maybeOrientationOf(context) == Orientation.landscape;

  static bool compactHeight(double availableHeight) {
    return availableHeight < 850;
  }

  static bool ultraCompact({
    required double availableWidth,
    required double availableHeight,
  }) {
    return availableWidth < 360 && availableHeight < 600;
  }

  static bool keyboardVisible(BuildContext context) {
    return MediaQuery.viewInsetsOf(context).bottom > 0;
  }
}

/// Keeps the original portrait width and follows bounded landscape parents.
class AdaptivePageWidth extends StatelessWidget {
  const AdaptivePageWidth({
    super.key,
    required this.portraitMaxWidth,
    required this.child,
  });

  final double portraitMaxWidth;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final landscape = AppResponsive.isLandscape(context);
    return LayoutBuilder(
      builder: (context, constraints) => ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: landscape && constraints.hasBoundedWidth
              ? constraints.maxWidth
              : portraitMaxWidth,
        ),
        child: child,
      ),
    );
  }
}
