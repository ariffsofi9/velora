import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:velora/core/theme/app_theme.dart';
import 'package:velora/repositories/workspace_activity_repository.dart';
import 'package:velora/screens/home/widgets_home/recent_activity_card.dart';
import 'package:velora/screens/auth/login_page.dart';
import 'package:velora/screens/dashboard/dashboard_page.dart';
import 'package:velora/screens/home/widgets_home/bottom_bar.dart';
import 'package:velora/screens/inventory/inventory_page.dart';
import 'package:velora/screens/inventory/widgets_inventory/inventory_card.dart';
import 'package:velora/screens/settings/appearance_page.dart';
import 'dashboard_test_fakes.dart';

class _ActivityFixture implements WorkspaceActivityDataSource {
  @override
  Future<List<WorkspaceActivityDocument>> fetchPage({
    required String path,
    required int limit,
    required bool descending,
    Object? startAfter,
  }) async => [
    for (final (index, name) in ['Tomatoes', 'Milk', 'Rice'].indexed)
      WorkspaceActivityDocument(
        id: 'activity-$index',
        cursorToken: index,
        data: {
          'schemaVersion': 1,
          'cafeId': dashboardSession.cafeId,
          'itemId': 'item-$index',
          'actorUid': dashboardSession.uid,
          'type': index == 0 ? 'inventory_created' : 'inventory_stock_adjusted',
          'createdAt': DateTime.now().subtract(
            Duration(minutes: index == 0 ? 30 : index * 6),
          ),
          'requestHash': 'fixture-$index',
          'itemName': name,
          'quantity': index + 1,
          'unit': 'pcs',
          if (index > 0) ...{
            'direction': index == 1 ? 'in' : 'out',
            'previousQuantity': 6,
            'resultingQuantity': index == 1 ? 8 : 3,
            'fromVersion': 1,
            'resultVersion': 2,
          },
        },
      ),
  ];
}

Widget _workspaceScreen(int currentIndex, Widget content) => Scaffold(
  body: content,
  bottomNavigationBar: VeloraBottomBar(
    currentIndex: currentIndex,
    onTap: (_) {},
  ),
);

// Opt-in offline previews. Fixtures here are never production data.
void main() {
  var activityOpened = 0;
  testWidgets(
    'Capture representative screens in Light and Dark',
    (tester) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.runAsync(() async {
        final fonts = '${Platform.environment['WINDIR']}/Fonts';
        const sdk = String.fromEnvironment('FLUTTER_SDK');
        for (final entry in {
          'Roboto': '$fonts/segoeui.ttf',
          'Georgia': '$fonts/georgia.ttf',
          'MaterialIcons':
              '$sdk/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
        }.entries) {
          final loader = FontLoader(entry.key)
            ..addFont(
              File(
                entry.value,
              ).readAsBytes().then((bytes) => ByteData.sublistView(bytes)),
            );
          await loader.load();
        }
      });
      final screens = <String, Widget Function(ThemeData)>{
        'login': (_) => const LoginPage(),
        'dashboard': (_) => _workspaceScreen(
          0,
          DashboardPage(
            workspaceSession: dashboardSession,
            inventoryRepository: dashboardInventoryRepository(),
            firestore: dashboardFirestore(),
            activityRepository: WorkspaceActivityRepository(
              session: dashboardSession,
              dataSource: _ActivityFixture(),
            ),
            onCheckNotifications: () {},
            onActivityTap: () => activityOpened++,
            onInventoryTap: () {},
            onMenuTap: () {},
          ),
        ),
        'inventory': (_) => _workspaceScreen(
          1,
          InventoryPage(
            showStandaloneAdd: false,
            workspaceSession: dashboardSession,
            repository: dashboardInventoryRepository(),
          ),
        ),
        'dashboard-loading': (_) => _workspaceScreen(
          0,
          DashboardPage(
            workspaceSession: dashboardSession,
            inventoryRepository: dashboardInventoryRepository(
              stream: const Stream.empty(),
            ),
            firestore: dashboardFirestore(),
            onCheckNotifications: () {},
          ),
        ),
        'inventory-loading': (_) => _workspaceScreen(
          1,
          InventoryPage(
            showStandaloneAdd: false,
            workspaceSession: dashboardSession,
            repository: dashboardInventoryRepository(
              stream: const Stream.empty(),
            ),
          ),
        ),
        'appearance': (theme) => AppearancePage(
          initialDarkModePreference: theme.brightness == Brightness.dark,
          onPreferenceChanged: (_) async => true,
        ),
      };
      for (final theme in [AppTheme.light, AppTheme.dark]) {
        for (final size in [
          const Size(360, 800),
          const Size(768, 1024),
          const Size(1024, 768),
          const Size(1280, 800),
          const Size(1920, 1080),
        ]) {
          tester.view.physicalSize = size;
          for (final entry in screens.entries) {
            final boundary = GlobalKey();
            await tester.pumpWidget(
              RepaintBoundary(
                key: boundary,
                child: MaterialApp(
                  debugShowCheckedModeBanner: false,
                  theme: theme.copyWith(
                    textTheme: theme.textTheme.apply(fontFamily: 'Roboto'),
                    primaryTextTheme: theme.primaryTextTheme.apply(
                      fontFamily: 'Roboto',
                    ),
                  ),
                  home: entry.value(theme),
                ),
              ),
            );
            if (entry.key == 'login') {
              await tester.runAsync(() async {
                final context = tester.element(find.byType(Scaffold).first);
                for (final asset in ['symbol', 'wordmark']) {
                  await precacheImage(
                    AssetImage(
                      'assets/images/brand/$asset-${theme.brightness.name}.png',
                    ),
                    context,
                  );
                }
              });
            }
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull, reason: entry.key);
            final bar = find.byType(VeloraBottomBar);
            if (entry.key.startsWith('dashboard') ||
                entry.key.startsWith('inventory')) {
              expect(tester.getRect(bar).bottom, size.height);
              expect(tester.getSize(bar).width, size.width);
            } else {
              expect(bar, findsNothing);
            }
            if (entry.key.startsWith('inventory')) {
              expect(find.byType(FloatingActionButton), findsNothing);
            }
            if (entry.key.endsWith('-loading')) {
              expect(find.byKey(ValueKey(entry.key)), findsOneWidget);
              expect(find.byType(CircularProgressIndicator), findsNothing);
            }
            if (entry.key == 'login') {
              expect(
                tester.getSize(find.byType(TextField).first).width,
                lessThanOrEqualTo(392),
              );
            }
            if (entry.key == 'inventory' && size.width == 1280) {
              expect(
                tester.getSize(find.byType(InventoryCard).first).height,
                lessThanOrEqualTo(160),
              );
            }
            Future<void> capture(String name) async {
              final render =
                  boundary.currentContext!.findRenderObject()!
                      as RenderRepaintBoundary;
              await tester.runAsync(() async {
                final image = await render.toImage();
                final bytes = await image.toByteData(
                  format: ui.ImageByteFormat.png,
                );
                final output = Directory(
                  '.dart_tool/redesign-responsive/dark-contract-screenshots',
                );
                await output.create(recursive: true);
                await File(
                  '${output.path}/$name-${theme.brightness.name}-${size.width.toInt()}x${size.height.toInt()}.png',
                ).writeAsBytes(bytes!.buffer.asUint8List());
                image.dispose();
              });
            }

            await capture(entry.key);
            if (entry.key == 'inventory' && size.width == 360) {
              await tester.tap(find.text('Filters'));
              await tester.pumpAndSettle();
              await tester.tap(
                find.widgetWithText(MenuItemButton, 'Category and sort'),
              );
              await tester.pumpAndSettle();
              expect(find.text('Apply filters'), findsOneWidget);
              final category = find.byKey(
                const ValueKey('inventory-category-filter'),
              );
              final sort = find.byKey(const ValueKey('inventory-sort-order'));
              expect(
                tester.getTopLeft(sort).dy,
                greaterThan(tester.getBottomLeft(category).dy),
              );
              expect(tester.takeException(), isNull);
              await capture('inventory-filters');
              await tester.tap(find.byType(CloseButton));
              await tester.pumpAndSettle();
            }
            if (entry.key == 'dashboard') {
              // Scoped to RecentActivityCard: the generic 'View All' text
              // belongs to the Insights section, and activity uses its own
              // 'open-activity' key and 'View all' label.
              final card = find.byType(RecentActivityCard);
              final open = find.byKey(const ValueKey('open-activity'));
              if (open.evaluate().isEmpty) {
                await tester.scrollUntilVisible(card, 240);
              }
              await tester.pumpAndSettle();
              Finder inRow(String id, Finder what) => find.descendant(
                of: find.byKey(ValueKey('recent-$id')),
                matching: what,
              );
              // Latest-first: Milk (6 min), Rice (12 min), Tomatoes (30 min).
              final rows = [
                for (final id in ['activity-0', 'activity-1', 'activity-2'])
                  tester.getTopLeft(find.byKey(ValueKey('recent-$id'))).dy,
              ];
              expect(rows[1], lessThan(rows[2]));
              expect(rows[2], lessThan(rows[0]));
              expect(
                find.descendant(
                  of: card,
                  matching: find.byWidgetPredicate(
                    (w) =>
                        w.key is ValueKey<String> &&
                        (w.key! as ValueKey<String>).value.startsWith(
                          'recent-activity-',
                        ),
                  ),
                ),
                findsNWidgets(3),
              );
              expect(
                inRow('activity-0', find.textContaining('Tomatoes')),
                findsOneWidget,
              );
              expect(
                inRow('activity-0', find.text('Item Added')),
                findsOneWidget,
              );
              expect(
                inRow('activity-1', find.textContaining('Milk')),
                findsOneWidget,
              );
              expect(
                inRow('activity-1', find.text('Stock In')),
                findsOneWidget,
              );
              expect(
                inRow('activity-2', find.textContaining('Rice')),
                findsOneWidget,
              );
              expect(
                inRow('activity-2', find.text('Stock Out')),
                findsOneWidget,
              );
              expect(open, findsOneWidget);
              activityOpened = 0;
              await tester.ensureVisible(open);
              await tester.tap(open);
              expect(activityOpened, 1);
            }
          }
        }
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
    },
    skip: !const bool.fromEnvironment('REDESIGN_SCREENSHOT'),
  );
}
