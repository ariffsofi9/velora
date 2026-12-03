import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:velora/core/theme/app_theme.dart';
import 'package:velora/core/theme/app_tokens.dart';
import 'package:velora/screens/home/widgets_home/bottom_bar.dart';
import 'package:velora/screens/notifications/notification_alert_item.dart';
import 'package:velora/screens/notifications/widgets_notification/notification_alert_card.dart';
import 'package:velora/screens/notifications/widgets_notification/notification_header_card.dart';
import 'package:velora/screens/settings/widgets_settings/profile_header_card.dart';
import 'package:velora/screens/settings/widgets_settings/logout_card.dart';
import 'package:velora/screens/settings/widgets_settings/preferences_settings_card.dart';

void main() {
  test(
    'Shared typography stays readable on light surfaces and primary buttons',
    () {
      final theme = AppTheme.light;
      expect(theme.colorScheme.primary, const Color(0xFF885B42));
      expect(theme.scaffoldBackgroundColor, Colors.white);
      expect(AppColors.nude, const Color(0xFFF0E5DC));
      expect(theme.textTheme.headlineSmall?.color, AppColors.textPrimary);
      expect(theme.textTheme.titleLarge?.color, AppColors.textPrimary);
      expect(theme.textTheme.bodyMedium?.color, AppColors.textPrimary);
      expect(
        theme.filledButtonTheme.style!.foregroundColor!.resolve({}),
        Colors.white,
      );
      final light = Colors.white.computeLuminance();
      final dark = AppColors.primary.computeLuminance();
      expect((light + .05) / (dark + .05), greaterThanOrEqualTo(4.5));
      final chips = theme.chipTheme.labelStyle! as WidgetStateTextStyle;
      expect(chips.resolve({WidgetState.selected}).color, Colors.white);
      expect(theme.dialogTheme.backgroundColor, AppColors.surface);
      expect(theme.bottomSheetTheme.modalBackgroundColor, AppColors.surface);
    },
  );
  test('Dark workspace text and control boundaries meet contrast targets', () {
    final theme = AppTheme.dark;
    final colors = theme.colorScheme;
    double contrast(Color a, Color b) {
      final x = a.computeLuminance();
      final y = b.computeLuminance();
      return x >= y ? (x + .05) / (y + .05) : (y + .05) / (x + .05);
    }

    for (final (foreground, background) in [
      (colors.onSurface, colors.surface),
      (colors.onSurfaceVariant, colors.surfaceContainer),
      (AppDarkColors.supportingText, colors.surfaceContainerHigh),
      (colors.onSurface, theme.dialogTheme.backgroundColor!),
      (colors.onPrimary, colors.primary),
      (colors.primary, colors.secondaryContainer),
      (colors.onInverseSurface, colors.inverseSurface),
      (AppDarkColors.error, AppDarkColors.errorSurface),
      (AppDarkColors.warning, AppDarkColors.warningSurface),
      (AppDarkColors.success, AppDarkColors.successSurface),
      (AppDarkColors.information, colors.surfaceContainerHigh),
    ]) {
      expect(contrast(foreground, background), greaterThanOrEqualTo(4.5));
    }
    expect(
      contrast(colors.outline, colors.surfaceContainer),
      greaterThanOrEqualTo(3),
    );
    expect(
      contrast(colors.primary, colors.surfaceContainerHigh),
      greaterThanOrEqualTo(3),
    );
  });

  testWidgets('System theme follows platform brightness', (tester) async {
    final dispatcher = tester.platformDispatcher;
    addTearDown(dispatcher.clearPlatformBrightnessTestValue);
    dispatcher.platformBrightnessTestValue = Brightness.light;
    late Color background;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: AppTheme.modeFor(null),
        home: Builder(
          builder: (context) {
            background = Theme.of(context).scaffoldBackgroundColor;
            return const Scaffold();
          },
        ),
      ),
    );
    expect(background, AppColors.background);
    dispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(background, AppDarkColors.background);
    dispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    expect(background, AppColors.background);
  });

  for (final size in [
    const Size(320, 568),
    const Size(360, 800),
    const Size(768, 1024),
    const Size(1024, 768),
    const Size(1280, 800),
    const Size(1920, 1080),
  ]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets(
        'Navigation at $size and ${scale}x text keeps actions usable',
        (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final actions = <int>[];
          var selected = 0;
          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.light,
              home: StatefulBuilder(
                builder: (context, setState) {
                  final bar = VeloraBottomBar(
                    currentIndex: selected,
                    onTap: (index) {
                      actions.add(index);
                      if (index != 2) setState(() => selected = index);
                    },
                  );
                  return MediaQuery(
                    data: MediaQuery.of(
                      context,
                    ).copyWith(textScaler: TextScaler.linear(scale)),
                    child: Scaffold(
                      body: ListView.builder(
                        key: const ValueKey('scrollable-content'),
                        itemCount: 40,
                        itemBuilder: (_, index) =>
                            ListTile(title: Text('Row $index')),
                      ),
                      bottomNavigationBar: bar,
                    ),
                  );
                },
              ),
            ),
          );
          await tester.pumpAndSettle();
          final bar = find.byType(VeloraBottomBar);
          final content = find.byKey(const ValueKey('scrollable-content'));
          final add = find.byTooltip('Add Item');
          final barBounds = tester.getRect(bar);
          expect(barBounds.bottom, size.height);
          expect(barBounds.width, size.width);
          expect(tester.getRect(content).bottom, barBounds.top);
          expect(tester.getCenter(add).dx, size.width / 2);
          expect(tester.getSize(add), const Size(48, 48));
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          expect(actions, [0]);
          actions.clear();
          await tester.scrollUntilVisible(find.text('Row 39'), 500);
          await tester.pumpAndSettle();
          await tester.ensureVisible(find.text('Row 39'));
          await tester.pumpAndSettle();
          expect(find.text('Row 39').hitTestable(), findsOneWidget);
          final scroll = tester.state<ScrollableState>(
            find.descendant(of: content, matching: find.byType(Scrollable)),
          );
          final scrollOffset = scroll.position.pixels;
          for (final label in ['Home', 'Inventory', 'Discover', 'Profile']) {
            final target = find
                .ancestor(of: find.text(label), matching: find.byType(InkWell))
                .first;
            await tester.ensureVisible(target);
            await tester.pumpAndSettle();
            expect(tester.getSize(target).width, greaterThanOrEqualTo(48));
            expect(tester.getSize(target).height, greaterThanOrEqualTo(48));
            await tester.tap(target.hitTestable());
            await tester.pumpAndSettle();
          }
          await tester.ensureVisible(find.byTooltip('Add Item'));
          await tester.pumpAndSettle();
          await tester.tap(find.byTooltip('Add Item').hitTestable());
          expect(actions, [0, 1, 3, 4, 2]);
          final selectedItem = find.ancestor(
            of: find.text('Profile'),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Semantics && widget.properties.selected == true,
            ),
          );
          expect(selectedItem, findsOneWidget);
          tester.view.physicalSize = const Size(1000, 700);
          await tester.pumpAndSettle();
          expect(tester.getRect(bar).bottom, 700);
          expect(selectedItem, findsOneWidget);
          expect(
            scroll.position.pixels,
            scrollOffset.clamp(0, scroll.position.maxScrollExtent),
          );
          if (size == const Size(360, 800) && scale == 1) {
            addTearDown(tester.view.resetPadding);
            addTearDown(tester.view.resetViewInsets);
            tester.view.padding = const FakeViewPadding(bottom: 24);
            await tester.pumpAndSettle();
            expect(tester.getRect(add).bottom, lessThanOrEqualTo(676));
            tester.view.viewInsets = const FakeViewPadding(bottom: 280);
            await tester.pumpAndSettle();
            expect(tester.getRect(content).bottom, lessThanOrEqualTo(420));
          }
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
  for (final width in [320.0, 393.0, 768.0, 1280.0]) {
    testWidgets(
      'Notifications/Profile fit $width at doubled text and retain actions',
      (tester) async {
        tester.view.physicalSize = Size(width, 852);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        var read = 0;
        var readAll = 0;
        var logout = 0;
        final alert = NotificationAlertItem(
          id: 'test-alert',
          title: 'Low Stock',
          message: 'Milk is running low. Only 2 left.',
          type: AlertType.stock,
          priority: AlertPriority.high,
          isRead: false,
          isDismissed: false,
          createdAt: DateTime.now(),
        );
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(2)),
              child: child!,
            ),
            home: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [
                    NotificationHeaderCard(
                      total: 1,
                      unread: 1,
                      onReadAll: () => readAll++,
                    ),
                    NotificationAlertCard(
                      alert: alert,
                      isRead: false,
                      onToggleRead: () => read++,
                      onDismiss: () {},
                    ),
                    ProfileHeaderCard(user: null, onEdit: () {}),
                    PreferencesSettingsCard(
                      darkModePrep: false,
                      onOpenAppearance: () {},
                    ),
                    LogoutCard(onLogout: () => logout++),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        for (final text in ['Read all', 'Mark read', 'Sign Out']) {
          await tester.ensureVisible(find.text(text));
          await tester.tap(find.text(text));
        }
        expect([readAll, read, logout], [1, 1, 1]);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
