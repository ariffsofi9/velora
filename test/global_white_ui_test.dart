import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:velora/core/theme/app_theme.dart';
import 'package:velora/core/theme/app_tokens.dart';
import 'package:velora/widgets/auth/auth_layout.dart';

void main() {
  test('Light Mode uses pure white scaffold', () {
    expect(AppTheme.light.scaffoldBackgroundColor, Colors.white);
  });

  test('V1 uses a white surface and a tinted low container', () {
    final colors = AppTheme.light.colorScheme;
    expect(colors.surface, Colors.white);
    expect(colors.surfaceContainerLow, AppColors.secondary);
  });

  test('App bars stay white and cards use Soft Gray', () {
    expect(AppTheme.light.appBarTheme.backgroundColor, Colors.white);
    expect(AppTheme.light.cardTheme.color, const Color(0xFFF6FAFA));
    final shape = AppTheme.light.cardTheme.shape! as RoundedRectangleBorder;
    expect(shape.side, const BorderSide(color: Color(0xFFD6E2E2)));
  });

  test('Navigation uses white surfaces', () {
    expect(AppTheme.light.navigationBarTheme.backgroundColor, Colors.white);
    expect(
      AppTheme.light.bottomNavigationBarTheme.backgroundColor,
      Colors.white,
    );
  });

  test('Dialogs and sheets use white surfaces', () {
    expect(AppTheme.light.dialogTheme.backgroundColor, Colors.white);
    expect(AppTheme.light.bottomSheetTheme.backgroundColor, Colors.white);
  });

  test('Authentication uses white surfaces', () {
    expect(authLightTheme.scaffoldBackgroundColor, Colors.white);
    expect(authLightTheme.colorScheme.surface, Colors.white);
    expect(authLightTheme.appBarTheme.backgroundColor, Colors.white);
  });

  test('Dark Mode retains existing background', () {
    expect(AppTheme.dark.scaffoldBackgroundColor, AppDarkColors.background);
    expect(AppTheme.dark.brightness, Brightness.dark);
    expect(AppTheme.dark.colorScheme.surfaceContainer, AppDarkColors.surface);
  });

  test('Theme preference modes remain available', () {
    expect(AppTheme.modeFor(true), ThemeMode.dark);
    expect(AppTheme.modeFor(false), ThemeMode.light);
    expect(AppTheme.modeFor(null), ThemeMode.system);
  });

  test('Botanical brand colour remains unchanged', () {
    expect(AppTheme.light.colorScheme.primary, AppColors.primary);
    expect(AppColors.primary, const Color(0xFF146B70));
  });

  test('Minimum touch target remains accessible', () {
    expect(AppSpacing.minTouchTarget, greaterThanOrEqualTo(48));
  });
}
