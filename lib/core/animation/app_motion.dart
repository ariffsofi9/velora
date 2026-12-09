import 'package:flutter/material.dart';

/// Shared presentation-only motion policy.
abstract final class AppMotion {
  static const selection = Duration(milliseconds: 150);
  static const progress = Duration(milliseconds: 250);
  static const step = Duration(milliseconds: 260);
  static const page = Duration(milliseconds: 280);

  static const curve = Curves.easeOutCubic;

  static bool reduced(BuildContext context) =>
      MediaQuery.maybeOf(context)?.disableAnimations ?? false;

  static Duration duration(BuildContext context, Duration standard) =>
      reduced(context) ? Duration.zero : standard;
}
