import 'package:flutter/material.dart';

import 'app_motion.dart';

/// Opt-in presentation route. Does not perform access admission.
abstract final class AppPageTransition {
  static Route<T> build<T>({
    required BuildContext context,
    required WidgetBuilder builder,
    RouteSettings? settings,
  }) {
    final duration = AppMotion.duration(context, AppMotion.page);

    return PageRouteBuilder<T>(
      settings: settings,
      transitionDuration: duration,
      reverseTransitionDuration: duration,
      pageBuilder: (context, animation, secondaryAnimation) => builder(context),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        if (AppMotion.reduced(context)) return child;

        final progress = animation.drive(CurveTween(curve: AppMotion.curve));

        return FadeTransition(
          opacity: progress,
          child: SlideTransition(
            position: progress.drive(
              Tween(begin: const Offset(0.025, 0), end: Offset.zero),
            ),
            textDirection: Directionality.of(context),
            child: child,
          ),
        );
      },
    );
  }
}
