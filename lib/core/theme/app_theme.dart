import 'package:flutter/material.dart';

import 'app_tokens.dart';

abstract final class AppTheme {
  static const _fontFamily = 'Plus Jakarta Sans';

  static final mode = ValueNotifier(ThemeMode.system);

  static ThemeMode modeFor(bool? dark) => switch (dark) {
    true => ThemeMode.dark,
    false => ThemeMode.light,
    null => ThemeMode.system,
  };

  static final light = _build(Brightness.light);
  static final dark = _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final light = brightness == Brightness.light;
    final seeded = ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      brightness: brightness,
    );
    final scheme = light
        ? seeded.copyWith(
            primary: AppColors.primary,
            onPrimary: AppColors.surface,
            primaryContainer: AppColors.nude,
            onPrimaryContainer: AppColors.textPrimary,
            secondary: AppColors.secondary,
            onSecondary: AppColors.textPrimary,
            secondaryContainer: AppColors.secondary,
            onSecondaryContainer: AppColors.textPrimary,
            tertiary: AppColors.accent,
            onTertiary: AppColors.textPrimary,
            tertiaryContainer: AppColors.accent,
            onTertiaryContainer: AppColors.textPrimary,
            surface: AppColors.surface,
            onSurface: AppColors.textPrimary,
            onSurfaceVariant: AppColors.textSecondary,
            outline: AppColors.textSecondary,
            outlineVariant: AppColors.border,
            error: AppColors.danger,
            onError: AppColors.surface,
            surfaceTint: Colors.transparent,
            surfaceContainerLow: AppColors.secondary,
          )
        : seeded.copyWith(
            primary: AppDarkColors.primary,
            onPrimary: AppDarkColors.background,
            primaryContainer: AppDarkColors.selected,
            onPrimaryContainer: AppDarkColors.text,
            secondary: AppDarkColors.secondaryText,
            onSecondary: AppDarkColors.background,
            secondaryContainer: AppDarkColors.selected,
            onSecondaryContainer: AppDarkColors.text,
            tertiary: AppColors.accent,
            onTertiary: AppDarkColors.background,
            surface: AppDarkColors.background,
            surfaceDim: AppDarkColors.background,
            surfaceContainerLowest: AppDarkColors.background,
            surfaceContainerLow: AppDarkColors.surface,
            surfaceContainer: AppDarkColors.surface,
            surfaceContainerHigh: AppDarkColors.elevated,
            surfaceContainerHighest: AppDarkColors.selected,
            onSurface: AppDarkColors.text,
            onSurfaceVariant: AppDarkColors.secondaryText,
            outline: AppDarkColors.controlBorder,
            outlineVariant: AppDarkColors.border,
            error: AppDarkColors.error,
            onError: AppDarkColors.background,
            errorContainer: AppDarkColors.errorSurface,
            onErrorContainer: AppDarkColors.error,
            inverseSurface: AppDarkColors.text,
            onInverseSurface: AppDarkColors.background,
            inversePrimary: AppColors.primary,
            surfaceTint: Colors.transparent,
          );
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: _fontFamily,
    );
    final pageBackground = light ? AppColors.background : scheme.surface;
    final textTheme = base.textTheme
        .apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface)
        .copyWith(
          headlineLarge: const TextStyle(
            fontSize: 32,
            fontWeight: FontWeight.w700,
          ),
          headlineMedium: const TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w700,
          ),
          headlineSmall: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w600,
          ),
          titleLarge: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w600,
          ),
          titleMedium: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
          bodyLarge: const TextStyle(fontSize: 16, height: 1.5),
          bodyMedium: const TextStyle(fontSize: 14, height: 1.5),
          bodySmall: TextStyle(
            fontSize: 12,
            height: 1.5,
            color: scheme.onSurfaceVariant,
          ),
          labelLarge: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        )
        .apply(
          fontFamily: _fontFamily,
          bodyColor: scheme.onSurface,
          displayColor: scheme.onSurface,
        );
    final controlShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.control),
    );
    final buttonStyle = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(
        Size(AppSpacing.minTouchTarget, AppSpacing.minTouchTarget),
      ),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.sm,
        ),
      ),
      shape: WidgetStatePropertyAll(controlShape),
      textStyle: WidgetStatePropertyAll(
        textTheme.labelLarge?.copyWith(fontSize: 13),
      ),
      tapTargetSize: MaterialTapTargetSize.padded,
    );
    final primaryButtonStyle = buttonStyle.copyWith(
      backgroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) return scheme.outlineVariant;
        if (states.contains(WidgetState.pressed)) return scheme.primary;
        return scheme.primary;
      }),
      foregroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) {
          return scheme.onSurfaceVariant;
        }
        if (states.contains(WidgetState.pressed)) return scheme.onPrimary;
        return scheme.onPrimary;
      }),
      elevation: const WidgetStatePropertyAll(0),
    );
    OutlineInputBorder inputBorder(Color color, [double width = 1]) {
      return OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.control),
        borderSide: BorderSide(color: color, width: width),
      );
    }

    final compactTextTheme = textTheme.copyWith(
      displayLarge: textTheme.displayLarge?.copyWith(fontSize: 32),
      displayMedium: textTheme.displayMedium?.copyWith(fontSize: 28),
      displaySmall: textTheme.displaySmall?.copyWith(fontSize: 24),
      headlineLarge: textTheme.headlineLarge?.copyWith(fontSize: 24),
      headlineMedium: textTheme.headlineMedium?.copyWith(fontSize: 22),
      headlineSmall: textTheme.headlineSmall?.copyWith(fontSize: 20),
      titleLarge: textTheme.titleLarge?.copyWith(fontSize: 18),
      titleMedium: textTheme.titleMedium?.copyWith(fontSize: 14),
      titleSmall: textTheme.titleSmall?.copyWith(fontSize: 13),
      bodyLarge: textTheme.bodyLarge?.copyWith(fontSize: 14),
      bodyMedium: textTheme.bodyMedium?.copyWith(fontSize: 13),
      bodySmall: textTheme.bodySmall?.copyWith(fontSize: 12),
      labelLarge: textTheme.labelLarge?.copyWith(fontSize: 13),
      labelMedium: textTheme.labelMedium?.copyWith(fontSize: 12),
      labelSmall: textTheme.labelSmall?.copyWith(fontSize: 11),
    );
    final surface = light ? scheme.surface : scheme.surfaceContainer;
    final overlay = light ? scheme.surface : scheme.surfaceContainerHigh;
    final fieldBorder = light ? scheme.outlineVariant : scheme.outline;
    return base.copyWith(
      canvasColor: light ? base.canvasColor : overlay,
      focusColor: scheme.primary.withValues(alpha: .24),
      dropdownMenuTheme: DropdownMenuThemeData(
        menuStyle: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(overlay),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: overlay,
        surfaceTintColor: Colors.transparent,
      ),
      scaffoldBackgroundColor: pageBackground,
      textTheme: compactTextTheme,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      iconTheme: const IconThemeData(size: 20),
      appBarTheme: AppBarTheme(
        backgroundColor: pageBackground,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: compactTextTheme.titleLarge,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(style: primaryButtonStyle),
      filledButtonTheme: FilledButtonThemeData(style: primaryButtonStyle),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: buttonStyle.copyWith(
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? scheme.onSurfaceVariant
                : scheme.onSurface,
          ),
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? scheme.surface
                : scheme.secondaryContainer,
          ),
          side: WidgetStatePropertyAll(
            BorderSide(color: scheme.outlineVariant),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: buttonStyle.copyWith(
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? scheme.onSurfaceVariant
                : scheme.primary,
          ),
        ),
      ),
      iconButtonTheme: const IconButtonThemeData(
        style: ButtonStyle(
          minimumSize: WidgetStatePropertyAll(
            Size.square(AppSpacing.minTouchTarget),
          ),
          tapTargetSize: MaterialTapTargetSize.padded,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        contentPadding: const EdgeInsets.all(AppSpacing.md),
        constraints: const BoxConstraints(minHeight: AppSpacing.minTouchTarget),
        hintStyle: textTheme.bodyMedium?.copyWith(
          color: light ? scheme.onSurfaceVariant : AppDarkColors.supportingText,
        ),
        labelStyle: textTheme.bodyMedium?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
        border: inputBorder(scheme.outlineVariant),
        enabledBorder: inputBorder(fieldBorder),
        disabledBorder: inputBorder(scheme.outlineVariant),
        focusedBorder: inputBorder(scheme.primary, 2),
        errorBorder: inputBorder(scheme.error),
        focusedErrorBorder: inputBorder(scheme.error, 2),
      ),
      cardTheme: CardThemeData(
        color: light ? AppColors.card : surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: BorderSide(
            color: light ? AppColors.cardBorder : scheme.outlineVariant,
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: overlay,
        surfaceTintColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.xl,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        titleTextStyle: compactTextTheme.titleLarge,
        contentTextStyle: compactTextTheme.bodyMedium,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: overlay,
        modalBackgroundColor: overlay,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadius.card),
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: scheme.inverseSurface,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: scheme.onInverseSurface,
        ),
        shape: controlShape,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: scheme.secondaryContainer,
        selectedColor: scheme.primary,
        labelStyle: WidgetStateTextStyle.resolveWith(
          (states) => textTheme.labelLarge!.copyWith(
            color: states.contains(WidgetState.selected)
                ? scheme.onPrimary
                : scheme.onSecondary,
          ),
        ),
        side: BorderSide.none,
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        indicatorColor: scheme.secondaryContainer,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => textTheme.labelMedium?.copyWith(
            color: states.contains(WidgetState.selected)
                ? scheme.primary
                : scheme.onSurfaceVariant,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? scheme.primary
                : scheme.onSurfaceVariant,
          ),
        ),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: scheme.surface,
        selectedItemColor: scheme.primary,
        unselectedItemColor: scheme.onSurfaceVariant,
        elevation: 0,
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        thickness: 1,
        space: AppSpacing.xl,
      ),
    );
  }
}
