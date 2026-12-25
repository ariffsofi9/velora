import 'package:flutter/material.dart';

abstract final class AppBrandColors {
  static const cinnamon = Color(0xFF8B5E43);
  static const sand = Color(0xFFE8D9C9);
  static const cream = Color(0xFFFAF7F2);
}

abstract final class AppColors {
  static const secondary = Color(0xFFDCEFF0);
  static const nude = secondary;
  static const sand = nude;
  static const primary = Color(0xFF146B70);
  static const accent = Color(0xFFBCA47C);
  static const background = Color(0xFFFFFFFF);
  static const card = Color(0xFFF6FAFA);
  static const cardBorder = Color(0xFFD6E2E2);
  static const surface = Color(0xFFFFFFFF);
  static const textPrimary = Color(0xFF292929);
  static const textSecondary = Color(0xFF666666);
  static const border = Color(0xFFE5E7EB);
  static const lavender = secondary;
  static const success = Color(0xFF15803D);
  static const verified = Color(0xFF2563EB);
  static const warning = Color(0xFFB45309);
  static const danger = Color(0xFFB91C1C);
  static const successSurface = Color(0xFFDCFCE7);
  static const warningSurface = Color(0xFFFFF3E0);
  static const dangerSurface = Color(0xFFFFE4E6);
}

abstract final class AppDarkColors {
  static const background = Color(0xFF101C1D);
  static const surface = Color(0xFF19292B);
  static const elevated = Color(0xFF223537);
  static const selected = Color(0xFF28494B);
  static const primary = Color(0xFF88D1D1);
  static const text = Color(0xFFEAF4F4);
  static const secondaryText = Color(0xFFBBCDCF);
  static const supportingText = Color(0xFFA6BABC);
  static const border = Color(0xFF40585A);
  static const controlBorder = Color(0xFF71898B);
  static const success = Color(0xFF9AD4A7);
  static const successSurface = Color(0xFF263D2D);
  static const warning = Color(0xFFE9BF83);
  static const warningSurface = Color(0xFF493722);
  static const error = Color(0xFFF0ADA4);
  static const errorSurface = Color(0xFF51302C);
  static const information = Color(0xFFADC8EC);
}

abstract final class AppSpacing {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;
  static const xxxl = 40.0;
  static const minTouchTarget = 48.0;
}

abstract final class AppIconSize {
  static const compact = 20.0;
  static const standard = 24.0;
}

abstract final class AppRadius {
  static const control = 8.0;
  static const card = 8.0;
}

abstract final class AppLayout {
  static const formMaxWidth = 360.0;
  static const settingsMaxWidth = 480.0;
  static const inventoryMaxWidth = 840.0;
  static const dashboardMaxWidth = 1120.0;
  static const dashboardSplitWidth = 860.0;

  static double pageMargin(double availableWidth) => switch (availableWidth) {
    < 375 => 14,
    < 600 => AppSpacing.lg,
    < 1200 => AppSpacing.xl,
    < 1600 => AppSpacing.xxl,
    _ => AppSpacing.xxxl,
  };
}
