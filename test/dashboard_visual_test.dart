import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:velora/core/theme/app_theme.dart';
import 'package:velora/repositories/workspace_activity_repository.dart';
import 'package:velora/repositories/workspace_inventory_repository.dart';
import 'package:velora/screens/dashboard/dashboard_page.dart';
import 'package:velora/screens/home/widgets_home/bottom_bar.dart';
import 'package:velora/screens/inventory/inventory_page.dart';

import 'dashboard_test_fakes.dart';

class _ActivityFixture implements WorkspaceActivityDataSource {
  @override
  Future<List<WorkspaceActivityDocument>> fetchPage({
    required String path,
    required int limit,
    required bool descending,
    Object? startAfter,
  }) async => [
    for (final (index, name) in ['Milk', 'Flour', 'Tea', 'Coffee'].indexed)
      WorkspaceActivityDocument(
        id: name,
        cursorToken: name,
        data: {
          'schemaVersion': 1,
          'cafeId': dashboardSession.cafeId,
          'itemId': 'item-a',
          'actorUid': dashboardSession.uid,
          'type': 'inventory_created',
          'createdAt': DateTime.utc(2026, 12, 25, 9, index),
          'requestHash': 'fixture-$name',
          'itemName': name,
          'quantity': 2,
          'unit': 'kg',
          'direction': 'in',
          'previousQuantity': 0,
          'resultingQuantity': 2,
          'fromVersion': 1,
          'resultVersion': 2,
        },
      ),
  ];
}

void main() {
  testWidgets(
    'Capture V43E-B offline Dashboard and navigation',
    (tester) async {
      const evidence = String.fromEnvironment('V43_RASTER_DIR');
      final output = evidence.isEmpty ? Directory.systemTemp.path : evidence;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.runAsync(() async {
        const sdk = String.fromEnvironment('FLUTTER_SDK');
        final fonts = Platform.environment['WINDIR'];
        for (final entry in {
          'Plus Jakarta Sans':
              'assets/fonts/plus_jakarta_sans/PlusJakartaSans-Regular.ttf',
          'Ahem': '$fonts/Fonts/segoeui.ttf',
          'MaterialIcons':
              '$sdk/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
        }.entries) {
          final loader = FontLoader(entry.key)
            ..addFont(
              File(entry.value).readAsBytes().then(ByteData.sublistView),
            );
          await loader.load();
        }
      });

      final repository = WorkspaceActivityRepository(
        session: dashboardSession,
        dataSource: _ActivityFixture(),
      );
      Widget dashboard(WorkspaceInventoryRepository inventory) => DashboardPage(
        workspaceSession: dashboardSession,
        inventoryRepository: inventory,
        activityRepository: repository,
        firestore: dashboardFirestore(),
        onActivityTap: () {},
        onCheckNotifications: () {},
      );
      final boundary = GlobalKey();
      Future<void> mount(
        Widget body, {
        Locale locale = const Locale('en'),
        ThemeData? theme,
        double scale = 1,
        int index = 0,
      }) async {
        // Reset scroll state between evidence scenarios.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(
          RepaintBoundary(
            key: boundary,
            child: MaterialApp(
              theme: theme ?? AppTheme.light,
              locale: locale,
              supportedLocales: const [Locale('en'), Locale('ms')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              debugShowCheckedModeBanner: false,
              home: Scaffold(
                body: body,
                bottomNavigationBar: VeloraBottomBar(
                  currentIndex: index,
                  onTap: (_) {},
                ),
              ),
            ),
          ),
        );
      }

      Future<void> capture(String label) async {
        expect(tester.takeException(), isNull);
        final render =
            boundary.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final image = await render.toImage();
          try {
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            await File(
              '$output/$label.png',
            ).writeAsBytes(bytes!.buffer.asUint8List());
          } finally {
            image.dispose();
          }
        });
      }

      for (final (label, size, locale, theme, scale) in [
        (
          'phone-en-light',
          const Size(393, 852),
          const Locale('en'),
          AppTheme.light,
          1.0,
        ),
        (
          'phone-ms-dark',
          const Size(393, 852),
          const Locale('ms'),
          AppTheme.dark,
          1.0,
        ),
        (
          'tablet-en-light',
          const Size(820, 1000),
          const Locale('en'),
          AppTheme.light,
          1.0,
        ),
        (
          'tablet-ms-dark',
          const Size(820, 1000),
          const Locale('ms'),
          AppTheme.dark,
          1.0,
        ),
        (
          'narrow-large-text',
          const Size(320, 700),
          const Locale('en'),
          AppTheme.light,
          2.0,
        ),
      ]) {
        tester.view.physicalSize = size;
        await mount(
          dashboard(dashboardInventoryRepository()),
          locale: locale,
          theme: theme,
          scale: scale,
        );
        await tester.pumpAndSettle();
        final greeting = tester.widget<Text>(
          find.byKey(const ValueKey('dashboard-greeting')),
        );
        expect(greeting.style?.fontSize, 13);
        expect(greeting.style?.fontWeight, FontWeight.w400);
        final overview = find.byKey(
          const ValueKey('dashboard-business-overview'),
        );
        final briefing = find.text(
          locale.languageCode == 'ms' ? 'Permintaan Esok' : "Tomorrow's Demand",
        );
        expect(overview, findsOneWidget);

        final sections = find.byKey(const ValueKey('dashboard-sections'));
        final scrollable = find
            .descendant(of: sections, matching: find.byType(Scrollable))
            .first;

        final position = tester.state<ScrollableState>(scrollable).position;

        final overviewOffset = tester.getTopLeft(overview).dy + position.pixels;

        final total = find.byKey(const ValueKey('total-count'));
        await tester.scrollUntilVisible(total, 100, scrollable: scrollable);
        expect(total, findsOneWidget);
        if (overview.evaluate().isNotEmpty) {
          expect(tester.getTopLeft(total).dy + position.pixels, greaterThan(overviewOffset));
        }
        expect(find.descendant(of: overview, matching: total), findsNothing);
        position.jumpTo(0);
        await tester.pumpAndSettle();

        expect(
          find.descendant(of: overview, matching: find.byType(Card)),
          findsNothing,
        );

        if (theme.brightness == Brightness.light) {
          expect(tester.widget<Card>(overview).color, theme.colorScheme.surface);
        }

        await capture('dashboard-$label');

        await tester.scrollUntilVisible(
          briefing,
          180,
          scrollable: scrollable,
          maxScrolls: 40,
        );
        await tester.pumpAndSettle();

        expect(briefing, findsOneWidget);

        final briefingOffset = tester.getTopLeft(briefing).dy + position.pixels;

        expect(briefingOffset, greaterThan(overviewOffset));

        expect(find.ancestor(of: briefing, matching: find.byType(Card)), findsNothing);

        await capture('dashboard-briefing-$label');

        final recommendations = find.byKey(
          const ValueKey('dashboard-recommendations'),
        );

        await tester.scrollUntilVisible(
          recommendations,
          180,
          scrollable: scrollable,
          maxScrolls: 40,
        );
        await tester.pumpAndSettle();

        expect(recommendations, findsOneWidget);
        expect(
          find.descendant(of: recommendations, matching: find.byType(Card)),
          findsNWidgets(4),
        );

        await capture('dashboard-recommendations-$label');

        position.jumpTo(0);
        await tester.pumpAndSettle();

        if (label == 'phone-en-light') {
          final recent = find.byKey(const ValueKey('recent-Flour'));
          await tester.scrollUntilVisible(recent, 250);
          await tester.pumpAndSettle();
          expect(recent, findsOneWidget);
          expect(
            tester.getRect(recent).bottom,
            lessThan(tester.getTopLeft(find.byType(VeloraBottomBar)).dy),
          );
          expect(find.byKey(const ValueKey('recent-Milk')), findsNothing);
          expect(
            find.ancestor(of: recent, matching: find.byType(Card)),
            findsNothing,
          );
          expect(find.text('Recent Activity'), findsOneWidget);
          await capture('dashboard-recent-activity');
        }
      }

      tester.view.physicalSize = const Size(393, 852);
      final updates = StreamController<List<WorkspaceInventoryDocument>>();
      addTearDown(updates.close);
      await mount(
        dashboard(dashboardInventoryRepository(stream: updates.stream)),
      );
      await tester.pump(const Duration(milliseconds: 120));
      expect(find.byKey(const ValueKey('dashboard-loading')), findsOneWidget);
      await capture('dashboard-loading');
      updates.add(const []);
      await tester.pumpAndSettle();
      await capture('dashboard-empty');
      updates.addError(StateError('fixture unavailable'));
      await tester.pumpAndSettle();
      await capture('dashboard-error');

      final inventory = InventoryPage(
        workspaceSession: dashboardSession,
        repository: dashboardInventoryRepository(),
      );
      await mount(inventory, index: 1);
      await tester.pumpAndSettle();
      await capture('floating-navigation-inventory');
      final search = find.byType(TextField);
      await tester.tap(search);
      await tester.enterText(search, 'Item');
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      await capture('floating-navigation-keyboard-inset');
      tester.view.resetViewInsets();
      for (final (index, label) in [(2, 'insights'), (3, 'account')]) {
        await mount(const SizedBox.expand(), index: index);
        await tester.pumpAndSettle();
        await capture('floating-navigation-$label-selection');
      }
      await tester.pumpWidget(const SizedBox.shrink());
    },
    skip: !const bool.fromEnvironment('DASHBOARD_SCREENSHOT'),
  );
}
