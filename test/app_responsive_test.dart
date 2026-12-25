import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:velora/core/layout/app_responsive.dart';
import 'package:velora/core/theme/app_theme.dart';
import 'package:velora/core/theme/app_tokens.dart';
import 'package:velora/widgets/auth/auth_layout.dart';

void main() {
  test('Ultra compact requires narrow and short viewport', () {
    expect(
      AppResponsive.ultraCompact(availableWidth: 320, availableHeight: 568),
      isTrue,
    );

    expect(
      AppResponsive.ultraCompact(availableWidth: 359, availableHeight: 599),
      isTrue,
    );

    for (final width in [360.0, 393.0, 430.0, 768.0, 1440.0]) {
      expect(
        AppResponsive.ultraCompact(availableWidth: width, availableHeight: 568),
        isFalse,
      );
    }

    expect(
      AppResponsive.ultraCompact(availableWidth: 320, availableHeight: 600),
      isFalse,
    );
  });

  test('Responsive breakpoint boundaries', () {
    expect(AppResponsive.classify(320), AppWindowSize.compact);
    expect(AppResponsive.classify(599), AppWindowSize.compact);
    expect(AppResponsive.classify(600), AppWindowSize.medium);
    expect(AppResponsive.classify(839), AppWindowSize.medium);
    expect(AppResponsive.classify(840), AppWindowSize.expanded);
    expect(AppResponsive.classify(1440), AppWindowSize.expanded);
  });

  test('Adaptive horizontal spacing', () {
    for (final width in [320.0, 360.0, 393.0, 430.0]) {
      expect(AppResponsive.horizontalPadding(width), 16);
      expect(AppLayout.pageMargin(width), inInclusiveRange(14.0, 16.0));
    }
    expect(AppResponsive.horizontalPadding(768), 32);
    expect(AppResponsive.horizontalPadding(1440), 40);
  });

  test(
    'White pages, soft gray cards and white overlays use the shared palette',
    () {
      for (final theme in [AppTheme.light, authLightTheme]) {
        expect(theme.scaffoldBackgroundColor, Colors.white);
        expect(
          theme.appBarTheme.backgroundColor,
          theme.scaffoldBackgroundColor,
        );
        expect(theme.colorScheme.surface, Colors.white);
        expect(theme.cardTheme.color, const Color(0xFFF6FAFA));
        final shape = theme.cardTheme.shape! as RoundedRectangleBorder;
        expect(shape.side, const BorderSide(color: Color(0xFFD6E2E2)));
        expect(theme.dialogTheme.backgroundColor, Colors.white);
        expect(theme.bottomSheetTheme.modalBackgroundColor, Colors.white);
        expect(theme.colorScheme.primary, const Color(0xFF146B70));
        expect(theme.colorScheme.onSurface, const Color(0xFF292929));
      }
      expect(AppTheme.light.inputDecorationTheme.fillColor, Colors.white);
      expect(AppTheme.dark.scaffoldBackgroundColor, AppDarkColors.background);
      expect(AppTheme.dark.cardTheme.color, AppDarkColors.surface);
      expect(AppTheme.dark.dialogTheme.backgroundColor, AppDarkColors.elevated);
    },
  );

  test('Content stays within available width', () {
    for (final width in <double>[
      0,
      280,
      320,
      360,
      393,
      430,
      600,
      768,
      840,
      1024,
      1440,
      1920,
    ]) {
      final result = AppResponsive.contentWidth(width);

      expect(result, greaterThanOrEqualTo(0));
      expect(result, lessThanOrEqualTo(width));
      expect(result, lessThanOrEqualTo(1200));
    }
  });

  test('Form content respects maximum width', () {
    expect(AppResponsive.contentWidth(320, maxWidth: 400), 288);
    expect(AppResponsive.contentWidth(1440, maxWidth: 400), 400);
  });

  test('Available height adapts independently', () {
    expect(AppResponsive.compactHeight(568), isTrue);
    expect(AppResponsive.compactHeight(849), isTrue);
    expect(AppResponsive.compactHeight(850), isFalse);
    expect(AppResponsive.compactHeight(932), isFalse);
  });

  testWidgets('Responsive layout reacts to window resizing', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(393, 852);

    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            return Text(AppResponsive.of(context).name);
          },
        ),
      ),
    );

    expect(find.text('compact'), findsOneWidget);

    tester.view.physicalSize = const Size(768, 1024);
    await tester.pumpAndSettle();
    expect(find.text('medium'), findsOneWidget);

    tester.view.physicalSize = const Size(1440, 900);
    await tester.pumpAndSettle();
    expect(find.text('expanded'), findsOneWidget);

    tester.view.physicalSize = const Size(320, 568);
    await tester.pumpAndSettle();
    expect(find.text('compact'), findsOneWidget);

    expect(tester.takeException(), isNull);
  });

  testWidgets('Keyboard visibility responds to view insets', (tester) async {
    addTearDown(tester.view.resetViewInsets);

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            return Text(
              AppResponsive.keyboardVisible(context)
                  ? 'keyboard-open'
                  : 'keyboard-closed',
            );
          },
        ),
      ),
    );

    expect(find.text('keyboard-closed'), findsOneWidget);

    tester.view.viewInsets = const FakeViewPadding(bottom: 280);

    await tester.pumpAndSettle();
    expect(find.text('keyboard-open'), findsOneWidget);

    tester.view.resetViewInsets();
    await tester.pumpAndSettle();

    expect(find.text('keyboard-closed'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
