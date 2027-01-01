import 'package:velora/logic/inventory_quantity_codec.dart';
import 'package:velora/services/secure_ai_service.dart';
import 'package:velora/logic/dataset_workbook.dart';
import 'package:velora/services/business_insights_service.dart' as menu_journal;
import 'package:http/testing.dart' as menu_mock;
import 'package:velora/services/business_insights_service.dart'
    as menu_business;
import 'home_saved_recipes_injection_test.dart' as menu_home;
import 'package:velora/services/android_pilot_policy.dart';
import 'package:velora/screens/auth/workspace_gate.dart';
import 'dart:async';
import 'item_history_test_reader.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;
import 'package:velora/core/theme/app_theme.dart';
import 'package:velora/models/cafe_workspace.dart';
import 'package:velora/models/inventory_item.dart';
import 'package:velora/repositories/workspace_inventory_repository.dart';
import 'package:velora/screens/inventory/edit_item_page.dart';
import 'package:velora/screens/inventory/add_item/add_item_page.dart';
import 'package:velora/screens/inventory/inventory_page.dart';
import 'package:velora/screens/home/widgets_home/bottom_bar.dart';
import 'package:velora/services/workspace_inventory_https_transport.dart';
import 'package:velora/services/workspace_inventory_create_service.dart';
import 'package:velora/services/workspace_inventory_update_service.dart';
import 'package:velora/services/workspace_inventory_stock_service.dart';
import 'package:velora/services/workspace_session.dart';
import 'package:velora/screens/inventory/add_item/widgets_add/add_item_text_field.dart';

import 'platform_journal_store_test.dart' as journal;
import 'workspace_inventory_https_transport_test.dart' as transport;

final _session = WorkspaceSession.fromVerified(
  const CafeWorkspace(
    cafeId: 'verified-cafe',
    uid: 'staff-a',
    ownerUid: 'owner-a',
    role: CafeRole.staff,
  ),
);

InventoryItem _item({
  String id = 'item-a',
  String name = 'Milk',
  int version = 1,
}) => InventoryItem(
  id: id,
  name: name,
  category: 'Dairy',
  quantity: 4,
  unit: 'L',
  expiryDate: DateTime(2030, 1, 2),
  imageUrl: 'https://example.test/milk.png',
  createdAt: DateTime(2026),
  version: version,
);

class _SmartMenuFixture implements SecureAiTransport, SmartMenuTransport {
  final names = <String>[];
  bool allMissing = false;
  bool failMatch = false;
  Completer<void>? release;
  @override
  bool get available => true;
  @override
  bool get isDemo => false;
  @override
  bool get supportsSmartMenu => true;
  @override
  String? pendingMenuName(WorkspaceSession workspace) => null;
  @override
  Future<Object?> call(Map<String, Object> data) =>
      throw StateError('Recipe generation was not requested');
  @override
  Future<SmartMenuSuggestion> matchMenu(
    WorkspaceSession workspace,
    String name, {
    String? locale,
  }) async {
    expect(workspace.isOwner, isTrue);
    names.add(name);
    await release?.future;
    if (failMatch) throw StateError('Simulated Find Match failure');

    if (allMissing) {
      return (
        ingredients: const <SecureAiIngredient>[],
        missingIngredients: const [
          (name: 'Flour', quantity: 60, unit: 'g'),
          (name: 'Cream', quantity: 30, unit: 'ml'),
        ],
      );
    }

    return (
      ingredients: const [SecureAiIngredient('item-a', 1, 'L')],
      missingIngredients: const <({String name, num quantity, String unit})>[],
    );
  }
}

class _UnsubmittedIngredientCreator implements WorkspaceInventoryCreator {
  @override
  Future<WorkspaceInventoryCreateResult> createItem(
    WorkspaceInventoryCreateRequest request,
  ) async => throw StateError('Opening registration must not create inventory');
}

class _UnsubmittedStockAdjuster implements WorkspaceInventoryStockAdjuster {
  @override
  Future<WorkspaceInventoryStockResult> adjustStock(
    WorkspaceInventoryStockRequest request,
  ) async => throw StateError('Evidence must not send a stock mutation.');
}

class _Updater implements WorkspaceInventoryUpdater {
  final List<Object> outcomes;
  final requests = <WorkspaceInventoryUpdateRequest>[];

  _Updater(this.outcomes);

  @override
  Future<WorkspaceInventoryUpdateResult> updateItem(
    WorkspaceInventoryUpdateRequest request,
  ) async {
    requests.add(request);
    final outcome = outcomes.removeAt(0);
    if (outcome is Future<WorkspaceInventoryUpdateResult>) return outcome;
    if (outcome is WorkspaceInventoryUpdateResult) return outcome;
    throw outcome;
  }
}

class _Source implements WorkspaceInventoryDataSource {
  List<WorkspaceInventoryDocument> documents;
  int subscriptions = 0;
  final Stream<List<WorkspaceInventoryDocument>>? updates;
  _Source(this.documents, {this.updates});

  @override
  Future<List<WorkspaceInventoryDocument>> readCollection(String path) async =>
      documents;

  @override
  Stream<List<WorkspaceInventoryDocument>> watchCollection(String path) {
    subscriptions++;
    return updates ?? Stream.value(documents);
  }
}

class _PurchaseCostRepository extends WorkspaceInventoryRepository {
  _PurchaseCostRepository({required super.session, required super.dataSource});

  IngredientPurchaseCost? rate;
  final costReads = <List<String>>[];

  @override
  Future<Map<String, IngredientPurchaseCost>> readPurchaseCosts(
    Iterable<String> itemIds,
  ) async {
    costReads.add(itemIds.toList());
    return {'item-a': ?rate};
  }
}

WorkspaceInventoryRepository _repository(InventoryItem item) =>
    WorkspaceInventoryRepository(
      session: _session,
      dataSource: _Source([
        WorkspaceInventoryDocument(
          id: item.id,
          data: {
            'name': item.name,
            'category': item.category,
            'quantity': item.quantity,
            'unit': item.unit,
            'expiryDate': item.expiryDate,
            'imageUrl': item.imageUrl,
            'createdAt': item.createdAt,
            'version': item.version,
          },
        ),
      ]),
    );

Widget _app({
  required InventoryItem item,
  WorkspaceInventoryUpdater? updater,
  WorkspaceInventoryRepository? repository,
  bool verified = true,
  String Function()? keyFactory,
}) => MaterialApp(
  theme: AppTheme.light,
  home: Builder(
    builder: (context) => Scaffold(
      body: TextButton(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => EditItemPage(
              item: item,
              workspaceSession: verified ? _session : null,
              updater: updater,
              repository: repository,
              idempotencyKeyFactory: keyFactory,
            ),
          ),
        ),
        child: const Text('Open Edit'),
      ),
    ),
  ),
);

Future<void> _open(WidgetTester tester) async {
  await tester.tap(find.text('Open Edit'));
  await tester.pumpAndSettle();
}

Future<void> _save(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Save Changes'));
  await tester.tap(find.text('Save Changes'));
}

Future<void> _settleMutation(WidgetTester tester) async {
  // Flush stream cleanup before the next advance of the fake clock.
  for (var turn = 0; turn < 3; turn++) {
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  }
  await tester.pumpAndSettle();
}

AndroidPilotPolicy _pilotPolicy(bool invalid) => AndroidPilotPolicy.parse(
  invalid
      ? {'VELORA_ANDROID_READ_ONLY_PILOT': 'false'}
      : {
          'VELORA_ANDROID_READ_ONLY_PILOT': 'true',
          'VELORA_FIREBASE_PROJECT': AndroidPilotPolicy.approvedProject,
          'VELORA_ANDROID_PILOT_BINDINGS': '[["owner","cafe"]]',
        },
  isWeb: false,
  platform: TargetPlatform.android,
);
final _normalPolicy = AndroidPilotPolicy.parse(
  const {},
  isWeb: false,
  platform: TargetPlatform.android,
);

// Preload the real catalog outside the widget test fake clock.
// Larger JSON assets can otherwise decode through a background isolate.
late String _preloadedInventoryCatalog;

class _CatalogTestAssetBundle extends PlatformAssetBundle {
  @override
  Future<String> loadString(String key, {bool cache = true}) async {
    if (key == InventoryCatalog.asset) {
      return _preloadedInventoryCatalog;
    }
    return super.loadString(key, cache: cache);
  }
}

const _v43Evidence = String.fromEnvironment('V43_RASTER_DIR');
bool _evidenceFontsLoaded = false;

Future<void> _loadEvidenceFonts(WidgetTester tester) async {
  if (_v43Evidence.isEmpty || _evidenceFontsLoaded) return;
  await tester.runAsync(() async {
    const sdk = String.fromEnvironment('FLUTTER_SDK');
    for (final entry in {
      'Plus Jakarta Sans':
          'assets/fonts/plus_jakarta_sans/PlusJakartaSans-Regular.ttf',
      'MaterialIcons':
          '$sdk/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    }.entries) {
      final loader = FontLoader(entry.key)
        ..addFont(File(entry.value).readAsBytes().then(ByteData.sublistView));
      await loader.load();
    }
  });
  _evidenceFontsLoaded = true;
}

Future<void> _evidence(WidgetTester tester, String name) async {
  if (_v43Evidence.isEmpty) return;
  for (var pass = 0; pass < 3; pass++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 90)),
    );
    await tester.pump();
  }
  final view = tester.binding.renderViews.single;
  await tester.runAsync(() async {
    final layer = view.debugLayer! as OffsetLayer;
    final image = await layer.toImage(Offset.zero & view.size);
    try {
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('$_v43Evidence/$name.png').writeAsBytes(
        bytes!.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
      );
    } finally {
      image.dispose();
    }
  });
}

void main() {
  testWidgets(
    'Menu initial loading completes, retries, searches and isolates workspaces',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(393, 640);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final first = menu_home.e8Session();
      final second = WorkspaceSession.fromVerified(
        const CafeWorkspace(
          cafeId: 'other-cafe',
          uid: 'other-owner',
          ownerUid: 'other-owner',
          role: CafeRole.owner,
        ),
      );
      addTearDown(first.dispose);
      addTearDown(second.dispose);
      final requests = <int>[];
      Completer<bool>? holdNext;
      final client = menu_mock.MockClient((request) async {
        expect(request.url.path, '/workspace-menu/list');
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        final cafe = body['expectedCafeId'];
        final cursor = body['cursor'] as Map<String, dynamic>?;
        final start = cursor == null
            ? 0
            : int.parse((cursor['menuId'] as String).split('-').last);
        final other = cafe == second.cafeId;
        final total = other ? 1 : 35;
        expect(body['limit'], 10);
        if (!other) {
          requests.add(start);
          final gate = holdNext;
          if (start > 0 && gate != null) {
            holdNext = null;
            if (!await gate.future) return http.Response('{}', 503);
          }
        }
        final end = (start + 10).clamp(0, total);
        return http.Response(
          jsonEncode({
            'schemaVersion': 1,
            'cafeId': cafe,
            'menus': [
              for (var number = start + 1; number <= end; number++)
                {
                  'menuId': 'entry-$number',
                  'cafeId': cafe,
                  'configuration': 'registered',
                  'state': 'active',
                  'menuName': other
                      ? 'Other workspace menu'
                      : 'Cafe menu $number',
                  'sellingPriceSen': 500,
                  'servingYield': 1,
                  'version': 1,
                  'categoryId': number <= 10 || number >= 32
                      ? 'beverage'
                      : 'food',
                  'classificationId': switch (number) {
                    <= 10 => 'coffee_series',
                    11 => 'breakfast',
                    12 => 'sandwiches_burgers',
                    30 => 'soups',
                    31 => 'bakery_pastries',
                    32 => 'tea_series',
                    33 => 'matcha_series',
                    34 => 'chocolate_series',
                    35 => 'other_beverages',
                    _ => 'pasta_noodles',
                  },
                  'ingredientRequirements': [
                    {'itemId': 'milk', 'unit': 'g', 'quantity': '1'},
                  ],
                },
            ],
            'nextCursor': end == total
                ? null
                : {'cafeId': cafe, 'mode': 'active', 'menuId': 'entry-$end'},
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      addTearDown(client.close);

      Future<void> openCatalog(
        WorkspaceSession workspace, {
        bool settle = true,
      }) async {
        final service = menu_business.BusinessInsightsService(
          workspace: workspace,
          currentWorkspace: () => workspace,
          transport: menu_business.BusinessInsightsTransport(
            client: client,
            origin: Uri.https('fixture.invalid'),
            freshToken: () async => 'synthetic-token',
            requireCurrent: () {},
          ),
        );
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: InventoryPage(
                workspaceSession: workspace,
                repository: WorkspaceInventoryRepository(
                  session: workspace,
                  dataSource: _Source([]),
                ),
                menuService: service,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(Tab, 'Menu'));
        await tester.pump();
        if (settle) await tester.pumpAndSettle();
      }

      final grid = find.byKey(const ValueKey('workspace-menu-grid'));
      ScrollController scroll() => tester.widget<ListView>(grid).controller!;
      Future<void> approachEnd() async {
        final position = scroll().position;
        scroll().jumpTo(position.maxScrollExtent);
        await tester.pump();
        await tester.pump();
      }

      final failingPage = Completer<bool>();
      holdNext = failingPage;
      await openCatalog(first, settle: false);
      expect(requests, [0, 10]);
      expect(find.text('10 menus'), findsNothing);
      expect(find.text('Cafe menu 1'), findsNothing);
      failingPage.complete(false);
      await tester.pumpAndSettle();
      expect(find.text('Unable to load menus.'), findsOneWidget);
      expect(find.text('Cafe menu 1'), findsNothing);
      expect(find.text('35 menus'), findsNothing);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(requests, [0, 10, 0, 10, 20, 30]);
      expect(find.text('35 menus'), findsOneWidget);
      expect(find.text('Cafe menu 1'), findsOneWidget);
      await approachEnd();
      expect(requests, [0, 10, 0, 10, 20, 30]);
      await tester.tap(find.widgetWithText(Tab, 'Ingredients'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(Tab, 'Menu'));
      await tester.pumpAndSettle();
      expect(find.text('35 menus'), findsOneWidget);
      expect(requests, [0, 10, 0, 10, 20, 30]);
      for (final label in [
        'Coffee',
        'Tea & Matcha',
        'Other Drinks',
        'Meals',
        'Soups',
        'Bakery',
      ]) {
        expect(find.byKey(ValueKey(('menu-category', label))), findsOneWidget);
      }
      await tester.enterText(find.byType(TextField), 'Matcha Series');
      await tester.pumpAndSettle();
      expect(find.text('1 menu'), findsOneWidget);
      expect(
        find.byKey(const ValueKey(('menu-item', 'entry-33'))),
        findsOneWidget,
      );
      await tester.enterText(find.byType(TextField), '');
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey(('menu-category', 'Other Drinks'))),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey(('menu-item', 'entry-35'))),
        findsOneWidget,
      );
      final food = find.byKey(const ValueKey(('menu-category', 'Meals')));
      await tester.tap(food);
      await tester.pumpAndSettle();
      expect(find.text('Cafe menu 11'), findsOneWidget);
      expect(
        tester
            .widget<Semantics>(
              find.ancestor(of: food, matching: find.byType(Semantics)).first,
            )
            .properties
            .selected,
        true,
      );

      expect(requests, [0, 10, 0, 10, 20, 30]);
      await tester.pumpWidget(const SizedBox.shrink());
      requests.clear();
      await openCatalog(first);
      expect(requests, [0, 10, 20, 30]);
      expect(find.text('35 menus'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Cafe menu 35');
      await tester.pumpAndSettle();
      expect(requests, [0, 10, 20, 30]);
      expect(
        find.byKey(const ValueKey(('menu-item', 'entry-35'))),
        findsOneWidget,
      );

      await tester.pumpWidget(const SizedBox.shrink());
      requests.clear();
      final stalePage = Completer<bool>();
      holdNext = stalePage;
      await openCatalog(first, settle: false);
      expect(requests, [0, 10]);
      await openCatalog(second);
      stalePage.complete(true);
      await tester.pumpAndSettle();
      expect(find.text('Other workspace menu'), findsOneWidget);
      expect(find.textContaining('Cafe menu '), findsNothing);
      expect(requests, [0, 10]);
    },
  );

  test(
    'Menu photo restart observes a compact receipt before another mutation',
    () async {
      final workspace = menu_home.e8Session();
      addTearDown(workspace.dispose);
      final engine = journal.FakeTransactionalJournalEngine();
      final storage = journal.store(engine);
      final thumbnail = img.encodeJpg(img.Image(width: 256, height: 256));
      var uploads = 0;
      menu_business.BusinessJson? descriptor;
      final client = menu_mock.MockClient((request) async {
        final body = Map.of(
          menu_business.businessObject(jsonDecode(request.body)),
        );
        if (request.url.path == '/workspace-menu/photo-write') {
          expect(++uploads, 1);
          expect(body.remove('jpeg'), base64Encode(thumbnail));
          descriptor = body;
          expect(engine.values.values.single, isNot(contains('jpeg')));
          return http.Response(
            '{"error":"unavailable","outcomeUnknown":true}',
            503,
            headers: {'content-type': 'application/json'},
          );
        }
        expect(request.url.path, '/workspace-menu/photo-reconcile');
        expect(body, descriptor);
        return http.Response(
          jsonEncode({
            'schemaVersion': 1,
            'cafeId': workspace.cafeId,
            'menuId': 'menu-photo',
            'photoVersion': 1,
            'status': 'committed',
            'hasCustomPhoto': true,
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      addTearDown(client.close);
      final service = menu_business.BusinessInsightsService(
        workspace: workspace,
        currentWorkspace: () => workspace,
        transport: menu_business.BusinessInsightsTransport(
          client: client,
          origin: Uri.https('fixture.invalid'),
          freshToken: () async => 'synthetic-token',
          requireCurrent: workspace.requireActive,
        ),
      );
      menu_business.WorkspaceMenuCoordinator coordinator() =>
          menu_business.WorkspaceMenuCoordinator(
            service: service,
            journal: menu_journal.WorkspaceMenuJournal(
              store: storage,
              projectId: 'velora-73222',
              workspace: workspace,
            ),
          );
      Future<menu_business.BusinessJson> upload(
        menu_business.WorkspaceMenuCoordinator coordinator,
      ) => coordinator.mutatePhoto(
        menuId: 'menu-photo',
        expectedVersion: 1,
        photoVersion: 0,
        thumbnail: thumbnail,
      );
      await expectLater(
        upload(coordinator()),
        throwsA(
          isA<menu_business.BusinessInsightsFailure>().having(
            (error) => error.outcomeUnknown,
            'unknown outcome',
            true,
          ),
        ),
      );
      final restarted = coordinator();
      expect(await restarted.hasPendingPhoto(), isTrue);
      await expectLater(
        upload(restarted),
        throwsA(
          isA<menu_business.BusinessInsightsFailure>().having(
            (error) => error.code,
            'code',
            'pending-operation',
          ),
        ),
      );
      expect((await restarted.reconcilePhoto())?['status'], 'committed');
      expect(await restarted.hasPendingPhoto(), isFalse);
      expect(uploads, 1);
      expect(await restarted.journal.pending(), isNull);
    },
  );

  testWidgets(
    'Purchase cost distinguishes an explicit zero from missing input',
    (tester) async {
      final key = GlobalKey<IngredientPurchaseCostFieldsState>();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: IngredientPurchaseCostFields(
              key: key,
              stockUnit: 'L',
              enabled: true,
            ),
          ),
        ),
      );
      final fields = find.descendant(
        of: find.byKey(key),
        matching: find.byType(TextField),
      );
      expect(() => key.currentState!.draft(), throwsFormatException);
      await tester.enterText(fields.at(0), '0.00');
      expect(() => key.currentState!.draft(), throwsFormatException);
      expect(key.currentState!.draft(initialStockQuantity: '0.5'), {
        'amountSen': 0,
        'quantity': '0.5',
        'unit': 'L',
      });
      expect(fields, findsOneWidget);
      expect(find.text('Purchased a different quantity?'), findsNothing);
      expect(find.text('Purchase quantity'), findsNothing);
      expect(find.text('Purchase unit'), findsNothing);
      await tester.enterText(fields.at(0), '-1');
      expect(() => key.currentState!.draft(), throwsFormatException);
    },
  );

  testWidgets('Salt uses the entered 2 kg purchase basis', (tester) async {
    final key = GlobalKey<IngredientPurchaseCostFieldsState>();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: IngredientPurchaseCostFields(
            key: key,
            stockUnit: 'kg',
            initialStockQuantity: '2',
            enabled: true,
          ),
        ),
      ),
    );
    expect(find.text('Total cost for 2 kg.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '2.00');
    expect(key.currentState!.draft(initialStockQuantity: '2'), {
      'amountSen': 200,
      'quantity': '2',
      'unit': 'kg',
    });
  });

  test('Mango, Milk and Sugar costing preserves compatible units', () {
    final requirements = [
      (itemId: 'mango', quantity: '200', unit: 'g', stockUnit: 'kg'),
      (itemId: 'milk', quantity: '150', unit: 'ml', stockUnit: 'L'),
      (itemId: 'sugar', quantity: '20', unit: 'g', stockUnit: 'kg'),
    ];
    for (final (mango, cost, profit) in [(550, 221, 579), (750, 261, 539)]) {
      final rates = {
        for (final (id, price, unit) in [
          ('mango', mango, 'kg'),
          ('milk', 700, 'L'),
          ('sugar', 300, 'kg'),
        ])
          id: IngredientPurchaseCost.parse({
            'amountSen': price,
            'quantity': '1',
            'unit': unit,
          }),
      };
      final estimate = estimateMenuIngredientCost(
        requirements: requirements,
        rates: rates,
        yield: 1,
      );
      expect(estimate?.perServingSen, cost);
      expect(800 - estimate!.perServingSen, profit);
    }
  });

  testWidgets('Owner edit preserves purchase data independently of stock', (
    tester,
  ) async {
    final key = GlobalKey<IngredientPurchaseCostFieldsState>();
    final saved = IngredientPurchaseCost.parse({
      'amountSen': 4000,
      'quantity': '0.5',
      'unit': 'kg',
    });
    Future<void> show(IngredientPurchaseCost? rate) async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ms'),
          supportedLocales: const [Locale('en'), Locale('ms')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: AppTheme.dark,
          home: Scaffold(
            body: IngredientPurchaseCostFields(
              key: key,
              stockUnit: 'g',
              enabled: true,
              initial: Future.value(rate),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await show(saved);
    expect(find.text('Jumlah harga belian untuk 0.5 kg.'), findsOneWidget);
    expect(find.text('40.00'), findsOneWidget);
    expect(find.text('0.5'), findsNothing);
    await tester.tap(find.text('Sunting asas belian'));
    await tester.pumpAndSettle();
    expect(find.text('0.5'), findsOneWidget);
    expect(key.currentState!.draft(), isNull);
    await tester.enterText(find.byType(TextField).first, '80.00');
    expect(key.currentState!.draft(), {
      'amountSen': 8000,
      'quantity': '0.5',
      'unit': 'kg',
    });
    await show(
      IngredientPurchaseCost.parse({
        'amountSen': 550,
        'quantity': '1',
        'unit': 'g',
      }),
    );
    expect(find.text('Jumlah harga belian untuk 1 g.'), findsOneWidget);
    expect(key.currentState!.draft(), isNull);
    await tester.enterText(find.byType(TextField), '5.51');
    await tester.enterText(find.byType(TextField), '5.50');
    expect(key.currentState!.draft(), {
      'amountSen': 550,
      'quantity': '1',
      'unit': 'g',
    });
    await show(null);

    expect(find.text('Masukkan kuantiti'), findsOneWidget);
    expect(find.text('Pilih unit'), findsOneWidget);

    final inputs = tester
        .widgetList<TextField>(find.byType(TextField))
        .toList();

    expect(inputs.length, 2);
    expect(inputs[0].controller!.text, isEmpty);
    expect(inputs[1].controller!.text, isEmpty);

    final dropdown = find.byType(DropdownButton<String>);

    expect(tester.widget<DropdownButton<String>>(dropdown).value, isNull);

    await tester.enterText(find.byType(TextField).first, '5.50');
    await tester.enterText(find.byType(TextField).last, '2');

    expect(() => key.currentState!.draft(), throwsFormatException);

    await tester.pumpAndSettle();
    await tester.tap(dropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('kg').last);
    await tester.pumpAndSettle();

    expect(key.currentState!.draft(), {
      'amountSen': 550,
      'quantity': '2',
      'unit': 'kg',
    });

    await show(null);
    expect(() => key.currentState!.draft(), throwsFormatException);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Reopening linked Menu reads changed ingredient costs', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(393, 852);
    addTearDown(tester.view.reset);
    final workspace = menu_home.e8Session();
    addTearDown(workspace.dispose);
    final item = _item();
    final repository = _PurchaseCostRepository(
      session: workspace,
      dataSource: _Source([
        WorkspaceInventoryDocument(
          id: item.id,
          data: {...item.toMap(), 'imageUrl': '', 'quantity': 1},
        ),
      ]),
    );
    Map<String, dynamic>? submittedSale;
    final saleRoutes = <String>[];
    final engine = journal.FakeTransactionalJournalEngine();
    final cookFixture = transport.Fixture();
    addTearDown(cookFixture.close);
    const project = HttpsWorkspaceInventory.realProject;
    cookFixture.current = transport.snapshot(workspace, project: project);
    final cook = cookFixture.adapter(
      endpoint: Uri.https(HttpsWorkspaceInventory.realHost),
      project: project,
      endpointProject: project,
      guardedStore: journal.store(engine),
      recipeQualification: CookNowQualification.production,
      recipePreflight: (_) async {},
    );
    final client = menu_mock.MockClient((request) async {
      if (request.url.path.startsWith('/sales/')) {
        saleRoutes.add(request.url.path);
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        if (request.url.path == '/sales/record') {
          submittedSale = body;
          return http.Response(
            '{"schemaVersion":1}',
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        expect(body['original'], submittedSale);
        final sale = submittedSale!;
        return http.Response(
          jsonEncode({
            'schemaVersion': 1,
            'status': 'committed',
            'result': {
              'schemaVersion': 1,
              'type': 'sale',
              'eventId': List.filled(64, 'a').join(),
              'menuId': 'milk-menu',
              'menuName': 'Milk Menu',
              'quantity': sale['quantity'],
              'savedRecipeId': null,
              'photoId': null,
              'unitPriceSen': 750,
              'unitCostSen': null,
              'revenueSen': (sale['quantity'] as int) * 750,
              'grossProfitSen': null,
              'businessDate': sale['businessDate'],
              'originalEventId': null,
              'replayed': true,
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      expect(request.url.path, '/workspace-menu/list');
      return http.Response(
        jsonEncode({
          'schemaVersion': 1,
          'cafeId': workspace.cafeId,
          'menus': [
            {
              'menuId': 'milk-menu',
              'cafeId': workspace.cafeId,
              'configuration': 'registered',
              'state': 'active',
              'menuName': 'Milk Menu',
              'sellingPriceSen': 750,
              'sellingPriceBasis': 'per_serving',
              'servingYield': 2,
              'version': 1,
              'ingredientRequirements': [
                {'itemId': item.id, 'unit': 'ml', 'quantity': '200'},
              ],
            },
          ],
          'nextCursor': null,
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    });
    addTearDown(client.close);
    final service = menu_business.BusinessInsightsService(
      workspace: workspace,
      currentWorkspace: () => workspace,
      transport: menu_business.BusinessInsightsTransport(
        client: client,
        origin: Uri.https('fixture.invalid'),
        freshToken: () async => 'synthetic-token',
        requireCurrent: () {},
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: InventoryPage(
            workspaceSession: workspace,
            repository: repository,
            menuService: service,
            menuCookNow: cook,
            menuSales: menu_business.BusinessSalesCoordinator(
              service: service,
              journal: menu_business.BusinessSalesJournal(
                store: journal.store(engine),
                projectId: 'fixture',
                workspace: workspace,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(Tab, 'Menu'));
    await tester.pumpAndSettle();

    Future<void> openMenu() async {
      await tester.tap(find.text('Milk Menu'));
      await tester.pumpAndSettle();
    }

    final guidance = find.text(
      'Complete ingredient purchase information in Edit Item to view menu costing.',
    );
    await openMenu();
    expect(guidance, findsOneWidget);
    expect(find.text('Menu costing'), findsOneWidget);
    expect(find.text('?'), findsNWidgets(3));
    expect(find.text('View all ingredients'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();

    repository.rate = IngredientPurchaseCost.parse({
      'amountSen': 700,
      'quantity': '1',
      'unit': 'L',
    });
    await openMenu();
    expect(guidance, findsNothing);
    expect(find.text('RM 2.80'), findsOneWidget);
    expect(find.text('RM 12.20'), findsOneWidget);
    expect(find.text('81.33%'), findsOneWidget);
    expect(find.text('Required: 400 ml'), findsOneWidget);
    expect(find.text('Estimated batch revenue: RM 15.00'), findsOneWidget);
    final prepareButton = find.widgetWithText(OutlinedButton, 'Prepare Menu');
    final sellButton = find.widgetWithText(FilledButton, 'Sell Menu');
    expect(tester.getSize(prepareButton), tester.getSize(sellButton));
    expect(tester.getSize(prepareButton).height, 48);
    expect(tester.getTopLeft(sellButton).dx - tester.getTopRight(prepareButton).dx, 8);

    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(852, 393);
    tester.binding.platformDispatcher.textScaleFactorTestValue = 1.5;
    try {
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.getSize(prepareButton), tester.getSize(sellButton));
      expect(prepareButton.hitTestable(), findsOneWidget);
      expect(sellButton.hitTestable(), findsOneWidget);
    } finally {
      tester.binding.platformDispatcher.clearTextScaleFactorTestValue();
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    }
    await tester.pumpAndSettle();

    final increase = find.byTooltip('Increase servings');
    final decrease = find.byTooltip('Decrease servings');
    await tester.tap(increase);
    await tester.pumpAndSettle();
    expect(find.text('Required: 600 ml'), findsOneWidget);
    expect(find.text('Estimated batch revenue: RM 22.50'), findsOneWidget);
    expect(find.text('RM 4.20'), findsOneWidget);
    expect(find.text('RM 18.30'), findsOneWidget);
    expect(find.text('81.33%'), findsOneWidget);
    expect(repository.costReads, hasLength(2));
    await tester.tap(decrease);
    await tester.tap(decrease);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<IconButton>(
            find.byWidgetPredicate(
              (widget) =>
                  widget is IconButton && widget.tooltip == 'Decrease servings',
            ),
          )
          .onPressed,
      isNull,
    );
    expect(find.text('Required: 200 ml'), findsOneWidget);
    expect(find.text('Estimated batch revenue: RM 7.50'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    repository.rate = IngredientPurchaseCost.parse({
      'amountSen': 1400,
      'quantity': '1',
      'unit': 'L',
    });
    await openMenu();
    expect(find.text('RM 5.60'), findsOneWidget);
    expect(find.text('RM 9.40'), findsOneWidget);
    expect(find.text('62.67%'), findsOneWidget);
    for (var count = 2; count <= 20; count++) {
      await tester.tap(increase);
      await tester.pump();
    }
    expect(
      tester
          .widget<IconButton>(
            find.byWidgetPredicate(
              (widget) =>
                  widget is IconButton && widget.tooltip == 'Increase servings',
            ),
          )
          .onPressed,
      isNull,
    );
    expect(find.text('Check stock'), findsOneWidget);
    expect(find.text('Required: 4 L'), findsOneWidget);
    final sell = find.widgetWithText(FilledButton, 'Sell Menu');
    await tester.tap(sell);
    await tester.pumpAndSettle();
    final confirm = find.widgetWithText(FilledButton, 'Confirm Sale');
    expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
    expect(saleRoutes, isEmpty);
    await tester.tap(find.text('Prepare & sell'));
    await tester.pumpAndSettle();
    expect(find.text('Check ingredient stock'), findsOneWidget);
    expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
    expect(saleRoutes, isEmpty);
    expect(cookFixture.client.requests, isEmpty);
    await tester.ensureVisible(find.text('Already prepared'));
    await tester.tap(find.text('Already prepared'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(confirm);
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(saleRoutes, ['/sales/record', '/sales/status']);
    expect(submittedSale!['registeredSale'], {'version': 1});
    expect(submittedSale!['quantity'], 20);
    expect(find.textContaining('Sale Successful.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.tap(find.widgetWithText(OutlinedButton, 'Prepare Menu'));
    await tester.pumpAndSettle();
    final prepare = find.text('Prepare');
    await tester.scrollUntilVisible(
      prepare,
      140,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.ensureVisible(prepare);
    await tester.pumpAndSettle();
    await tester.tap(prepare);
    await tester.pumpAndSettle();
    expect(find.text('Prepare Menu'), findsOneWidget);
    expect(find.text('20'), findsOneWidget);
    expect(find.byTooltip('Increase portions'), findsNothing);
    expect(find.textContaining('Required: 4 L'), findsWidgets);
    expect(repository.costReads, List.generate(4, (_) => [item.id]));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Workspace Menu R4 Owner confirmed mutation lifecycle', (
    tester,
  ) async {
    if (_v43Evidence.isNotEmpty) {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(393, 852);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
    }
    await _loadEvidenceFonts(tester);
    final workspace = menu_home.e8Session();
    final engine = journal.FakeTransactionalJournalEngine();

    final menuJournal = menu_journal.WorkspaceMenuJournal(
      store: journal.store(engine),
      projectId: 'synthetic-project',
      workspace: workspace,
    );

    final routes = <String>[];
    final mutations = <String>[];
    final keys = <String>{};
    final records = <String, Map<String, dynamic>>{};

    Map<String, dynamic>? original;
    Map<String, dynamic>? receipt;
    String? pendingOperation;

    Object? transportError;
    var failNextToken = false;
    var rejectNextCreateForQuota = false;
    final confirmCreate = Completer<void>();

    http.Response response(Map<String, dynamic> data) => http.Response(
      jsonEncode(data),
      200,
      headers: {'content-type': 'application/json'},
    );

    final client = menu_mock.MockClient((request) async {
      try {
        final route = request.url.path;
        routes.add(route);

        final body = jsonDecode(request.body) as Map<String, dynamic>;

        if (route == '/workspace-menu/list') {
          expect(body['expectedCafeId'], workspace.cafeId);

          return response({
            'schemaVersion': 1,
            'cafeId': workspace.cafeId,
            'menus': [
              for (final record in records.values)
                if (record['state'] == body['mode']) record,
            ],
            'nextCursor': null,
          });
        }

        expect(await menuJournal.pending(), isNotNull);

        if (route == '/workspace-menu/status') {
          expect(body['operation'], pendingOperation);
          expect(body['original'], original);
          expect(receipt, isNotNull);
          if (pendingOperation == 'create') await confirmCreate.future;

          return response({
            'schemaVersion': 1,
            'status': 'committed',
            'result': {...receipt!, 'replayed': true},
          });
        }

        if (route == '/workspace-menu/create' && rejectNextCreateForQuota) {
          rejectNextCreateForQuota = false;
          return http.Response(
            '{"error":"resource-exhausted"}',
            429,
            headers: {'content-type': 'application/json'},
          );
        }

        final operation = route.split('/').last;

        expect(operation, isIn(['create', 'update', 'archive', 'restore']));

        expect(body['expectedCafeId'], workspace.cafeId);
        expect(
          body['expectedMembershipGeneration'],
          workspace.membershipGeneration,
        );

        final key = body['idempotencyKey'];
        expect(key, isA<String>());
        expect(keys.add(key as String), isTrue);

        final previous = records['menu-1'];

        if (operation == 'create') {
          expect(previous, isNull);
        } else {
          expect(previous, isNotNull);
          expect(body['menuId'], 'menu-1');
          expect(body['expectedVersion'], previous!['version']);
        }

        // Validate the submitted configuration and lifecycle separately.
        // Validate the exact submitted values independently.
        if (operation == 'create' || operation == 'update') {
          final configuration = body['configuration'] is Map
              ? Map<String, dynamic>.from(body['configuration'] as Map)
              : body;

          expect(
            configuration['menuName'],
            operation == 'create' ? 'Synthetic Soup' : 'Cappuccino',
          );

          expect(
            configuration['sellingPriceSen'],
            operation == 'create' ? 550 : 650,
          );

          expect(configuration['servingYield'], 2);
          expect(configuration.containsKey('photoId'), isFalse);
          expect(configuration.containsKey('jpeg'), isFalse);
          expect(configuration['categoryId'], 'food');
          expect(
            configuration['classificationId'],
            operation == 'create' ? 'soups' : 'breakfast',
          );
          expect(configuration['sellingPriceBasis'], 'per_serving');

          expect(configuration['ingredientRequirements'], [
            {'itemId': 'item-a', 'unit': 'L', 'quantity': '0.125'},
            if (operation == 'update')
              {'itemId': 'item-b', 'unit': 'pcs', 'quantity': '2'},
          ]);

          records['menu-1'] = {
            'menuId': 'menu-1',
            'cafeId': workspace.cafeId,
            'configuration': 'registered',
            'state': 'active',
            'menuName': configuration['menuName'],
            'sellingPriceSen': configuration['sellingPriceSen'],
            'categoryId': configuration['categoryId'],
            'classificationId': configuration['classificationId'],
            'sellingPriceBasis': configuration['sellingPriceBasis'],
            'servingYield': configuration['servingYield'],
            'photoId': configuration['photoId'],
            'ingredientRequirements': configuration['ingredientRequirements'],
            'version': operation == 'create'
                ? 1
                : (previous!['version'] as int) + 1,
          };
        } else {
          expect(
            previous!['state'],
            operation == 'archive' ? 'active' : 'archived',
          );

          records['menu-1'] = {
            ...previous,
            'state': operation == 'archive' ? 'archived' : 'active',
            'version': (previous['version'] as int) + 1,
          };
        }

        mutations.add(operation);
        pendingOperation = operation;
        original = body;

        receipt = {
          'schemaVersion': 1,
          'menuId': 'menu-1',
          'cafeId': workspace.cafeId,
          'version': records['menu-1']!['version'],
          'state': records['menu-1']!['state'],
          'replayed': false,
        };

        if (operation == 'create') {
          return http.Response(
            '{"error":"unavailable"}',
            503,
            headers: {'content-type': 'application/json'},
          );
        }
        return response(receipt!);
      } catch (error) {
        transportError = error;
        rethrow;
      }
    });

    final service = menu_business.BusinessInsightsService(
      workspace: workspace,
      currentWorkspace: () => workspace,
      transport: menu_business.BusinessInsightsTransport(
        client: client,
        origin: Uri.https('fixture.invalid', ''),
        freshToken: () async {
          if (failNextToken) {
            failNextToken = false;
            throw http.ClientException(
              'Simulated token refresh network failure',
            );
          }
          return 'synthetic-token';
        },
        requireCurrent: () {},
      ),
    );

    final coordinator = menu_business.WorkspaceMenuCoordinator(
      service: service,
      journal: menuJournal,
    );

    final source = _Source([
      WorkspaceInventoryDocument(
        id: 'item-a',
        data: {
          'name': 'Milk',
          'category': 'Dairy',
          'quantity': 0,
          'unit': 'L',
          'expiryDate': DateTime(2030, 1, 2),
          'imageUrl': '',
          'createdAt': DateTime(2026),
          'version': 1,
        },
      ),
      WorkspaceInventoryDocument(
        id: 'item-b',
        data: {
          'name': 'Egg',
          'category': 'Other',
          'quantity': 10,
          'unit': 'pcs',
          'expiryDate': DateTime(2030, 1, 2),
          'imageUrl': '',
          'createdAt': DateTime(2026),
          'version': 1,
        },
      ),
    ]);

    final originalStock = {
      for (final row in source.documents) row.id: Map.of(row.data),
    };

    final repository = _PurchaseCostRepository(
      session: workspace,
      dataSource: source,
    )..rate = IngredientPurchaseCost.parse({
      'amountSen': 800,
      'quantity': '1',
      'unit': 'L',
    });

    final aiTransport = _SmartMenuFixture();
    final ai = SecureAiService(
      pilotPolicy: AndroidPilotPolicy.parse(
        const {},
        isWeb: false,
        platform: TargetPlatform.android,
      ),
      currentSession: () => workspace,
      transport: aiTransport,
    );

    Future<void> advance(String stage) async {
      debugPrint('R4: $stage');

      for (var turn = 0; turn < 20; turn++) {
        await tester.pump(const Duration(milliseconds: 100));

        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        });
      }

      expect(transportError, isNull, reason: stage);
      expect(tester.takeException(), isNull, reason: stage);
    }

    Future<void> tap(Finder finder, String stage) async {
      expect(finder, findsOneWidget, reason: stage);
      await tester.ensureVisible(finder);
      await tester.pump();
      await tester.tap(finder);
      await advance(stage);
    }

    Future<void> enter(String label, String value) async {
      final field = find.widgetWithText(TextFormField, label);

      expect(field, findsOneWidget);
      await tester.ensureVisible(field);
      await tester.enterText(field, value);
      await tester.pump();
    }

    Future<void> selectIngredient(String name) async {
      await tap(find.text('+ Add'), 'Open local ingredient autocomplete');
      await enter('Search ingredients', name.substring(0, 2));
      await tap(find.text(name).hitTestable(), 'Select linked ingredient');
    }

    Future<void> verifyCommitted(String operation, int version) async {
      expect(mutations.last, operation);
      expect(records['menu-1']!['version'], version);
      expect(coordinator.isBusy, isFalse);

      await tester.runAsync(() async {
        expect(await menuJournal.pending(), isNull);
      });

      expect(
        routes.where((route) => route == '/workspace-menu/$operation'),
        hasLength(operation == 'create' ? 2 : 1),
      );

      expect(
        routes.where((route) => route == '/workspace-menu/status'),
        hasLength(version),
      );

      expect(engine.commits, version * 2 + 4);
    }

    final malayDark = ValueNotifier(false);
    try {
      await tester.pumpWidget(
        DefaultAssetBundle(
          bundle: _CatalogTestAssetBundle(),
          child: ValueListenableBuilder<bool>(
            valueListenable: malayDark,
            builder: (context, localized, _) => MaterialApp(
              debugShowCheckedModeBanner: false,
              locale: localized ? const Locale('ms') : const Locale('en'),
              supportedLocales: const [Locale('en'), Locale('ms')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              theme: localized ? AppTheme.dark : AppTheme.light,
              home: Scaffold(
                body: InventoryPage(
                  workspaceSession: workspace,
                  repository: repository,
                  inventoryCreator: _UnsubmittedIngredientCreator(),
                  inventoryUpdater: _Updater(const []),
                  stockAdjuster: _UnsubmittedStockAdjuster(),
                  menuService: service,
                  menuCoordinator: coordinator,
                  menuAi: ai,
                  movementReader: EmptyHistoryMovementReader(),
                  activityReader: EmptyHistoryActivityReader(),
                ),
              ),
            ),
          ),
        ),
      );

      await advance('Inventory mounted');
      if (_v43Evidence.isNotEmpty) {
        await _evidence(tester, 'inventory-main');
        await tap(find.text('Milk'), 'Ingredient Details');
        await _evidence(tester, 'ingredient-details');
        await tap(find.text('Edit Item'), 'Edit Ingredient');
        await _evidence(tester, 'edit-ingredient');
        tester.state<NavigatorState>(find.byType(Navigator).first).pop();
        await advance('Ingredient editor closed');
        await tap(find.text('Stock In'), 'Stock In');
        await _evidence(tester, 'stock-in');
        tester.state<NavigatorState>(find.byType(Navigator).first).pop();
        await advance('Stock In closed');
        await tap(
          find.byKey(const ValueKey('open-stock-history')),
          'Stock History',
        );
        await _evidence(tester, 'stock-history');
        tester.state<NavigatorState>(find.byType(Navigator).first).pop();
        await advance('Stock History closed');
        tester.state<NavigatorState>(find.byType(Navigator).first).pop();
        await advance('Details closed');
      }
      await tap(find.widgetWithText(Tab, 'Menu'), 'Menu opened');
      await _evidence(tester, 'menu-empty');

      final transferred = InventoryPage.addAiSuggestion(
        tester.element(find.byType(InventoryPage)),
        coordinator: coordinator,
        repository: repository,
        recipe: const SecureAiRecipe(
          'Transferred Soup',
          [SecureAiIngredient('item-a', 0.25, 'L')],
          ['Mix'],
          'Uses milk',
        ),
        isCurrent: () => true,
      );
      await advance('Transfer opened existing editor');
      String value(String label) => tester
          .widget<TextFormField>(find.widgetWithText(TextFormField, label))
          .controller!
          .text;
      expect(value('Menu Name'), 'Transferred Soup');
      expect(value('Serving Yield'), '1');
      expect(value('Quantity'), '0.25');
      expect(value('Selling Price (RM)'), isEmpty);
      expect(mutations, isEmpty);
      expect(aiTransport.names, isEmpty);
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await advance('Transfer cancelled');
      await transferred;

      await tap(find.byKey(const ValueKey('menu-add')), 'Create editor opened');
      await _evidence(tester, 'add-menu');

      await enter('Menu Name', 'Synthetic Soup');
      await enter('Selling Price (RM)', '5.50');
      await enter('Serving Yield', '2');

      // A menu without any configured ingredients must not mutate storage.
      final incompleteSave = find.widgetWithText(FilledButton, 'Save Menu');
      expect(incompleteSave, findsOneWidget);
      tester.testTextInput.hide();
      await tester.pump();
      await tester.ensureVisible(incompleteSave);
      await tester.pump();

      final incompleteButton = tester.widget<FilledButton>(incompleteSave);

      expect(incompleteButton.onPressed, isNull);
      expect(find.text('Add at least one ingredient.'), findsOneWidget);
      expect(mutations, isEmpty);
      expect(find.text('Find Match'), findsOneWidget);
      expect(find.text('Recover Ingredients'), findsNothing);

      expect(find.widgetWithText(TextFormField, 'Quantity'), findsNothing);

      // An all-missing result must remain a draft and never mutate storage.
      aiTransport.allMissing = true;

      aiTransport.release = Completer<void>();
      final autoFill = find.text('Find Match');
      await tester.ensureVisible(autoFill);
      await tester.pump();
      await tester.tap(autoFill);
      await tester.pump();
      final loading = find.widgetWithText(TextButton, 'Finding ingredients...');
      expect(tester.widget<TextButton>(loading).onPressed, isNull);
      await _evidence(tester, 'smart-menu-matching');
      await tester.tap(loading);
      expect(aiTransport.names, ['Synthetic Soup']);
      aiTransport.release!.complete();
      await advance('All-missing Smart Menu result');

      expect(aiTransport.names, ['Synthetic Soup']);
      expect(mutations, isEmpty);
      expect(find.widgetWithText(TextFormField, 'Quantity'), findsNothing);

      final missingFlour = find.byKey(const ValueKey(('missing', 'Flour')));
      final missingCream = find.byKey(const ValueKey(('missing', 'Cream')));

      expect(missingFlour, findsOneWidget);
      expect(missingCream, findsOneWidget);

      final flourToggle = find.descendant(
        of: missingFlour,
        matching: find.byType(Checkbox),
      );
      expect(tester.widget<Checkbox>(flourToggle).value, isTrue);
      await tap(flourToggle, 'Deselect unresolved Flour');
      expect(tester.widget<Checkbox>(flourToggle).value, isFalse);
      await tap(flourToggle, 'Reselect unresolved Flour');
      expect(tester.widget<Checkbox>(flourToggle).value, isTrue);
      if (_v43Evidence.isNotEmpty) {
        await tester.ensureVisible(missingFlour);
        await _evidence(tester, 'missing-ingredients');
      }

      final flourField = tester.widget<InputDecorator>(
        find.descendant(
          of: missingFlour,
          matching: find.byType(InputDecorator),
        ),
      );

      final creamField = tester.widget<InputDecorator>(
        find.descendant(
          of: missingCream,
          matching: find.byType(InputDecorator),
        ),
      );

      expect(flourField.decoration.labelText, 'Missing: Flour');
      expect(flourField.decoration.helperText, '60 g');
      expect(creamField.decoration.labelText, 'Missing: Cream');
      expect(creamField.decoration.helperText, '30 ml');

      tester.testTextInput.hide();
      await tester.pump();

      final blockedSave = find.widgetWithText(FilledButton, 'Save Menu');

      expect(blockedSave, findsOneWidget);
      await tester.ensureVisible(blockedSave);
      await tester.pump();

      final blockedButton = tester.widget<FilledButton>(blockedSave);

      if (blockedButton.onPressed != null) {
        await tester.tap(blockedSave);
        await tester.pump();
      }

      expect(mutations, isEmpty);
      expect(missingFlour, findsOneWidget);
      expect(missingCream, findsOneWidget);
      expect(aiTransport.names, ['Synthetic Soup']);

      malayDark.value = true;
      await advance('Malay dark draft');
      final malayAutoFill = find.text('Cari Padanan');
      expect(malayAutoFill, findsOneWidget);
      expect(find.text('Pulihkan Bahan'), findsNothing);
      expect(
        Theme.of(tester.element(malayAutoFill)).brightness,
        Brightness.dark,
      );
      malayDark.value = false;
      await advance('English light draft');

      await tap(find.text('Register Inventory Item'), 'Registration opened');
      expect(find.byType(AddItemPage), findsOneWidget);
      await _evidence(tester, 'add-ingredient');
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await advance('Registration cancelled');
      expect(value('Menu Name'), 'Synthetic Soup');
      expect(missingFlour, findsOneWidget);
      expect(missingCream, findsOneWidget);
      expect(aiTransport.names, ['Synthetic Soup']);

      await selectIngredient('Milk');
      await enter('Quantity', '0.04');
      await tap(missingCream, 'Compatible mapping opened');
      await tap(find.text('Milk').last, 'Compatible mapping selected');
      expect(missingFlour, findsOneWidget);
      expect(missingCream, findsNothing);
      expect(value('Quantity'), '0.04');
      expect(tester.widget<FilledButton>(blockedSave).onPressed, isNull);
      await tap(flourToggle, 'Exclude the remaining unresolved ingredient');
      expect(tester.widget<FilledButton>(blockedSave).onPressed, isNotNull);
      expect(value('Menu Name'), 'Synthetic Soup');
      expect(value('Selling Price (RM)'), '5.50');
      expect(mutations, isEmpty);
      expect(aiTransport.names, ['Synthetic Soup']);

      // A deliberate new match may replace the unresolved draft.
      aiTransport.allMissing = false;

      await tap(find.text('Find Match'), 'Auto-fill requested');
      await tap(find.text('Replace Ingredients'), 'Replace confirmed');

      expect(aiTransport.names, ['Synthetic Soup', 'Synthetic Soup']);
      expect(missingFlour, findsNothing);
      expect(missingCream, findsNothing);
      expect(value('Quantity'), '1');
      expect(mutations, isEmpty);

      final matchedToggle = find.byType(Checkbox).last;
      expect(tester.widget<Checkbox>(matchedToggle).value, isTrue);
      await tap(matchedToggle, 'Deselect the only matched ingredient');
      expect(tester.widget<FilledButton>(blockedSave).onPressed, isNull);
      expect(find.text('Add at least one ingredient.'), findsOneWidget);
      expect(mutations, isEmpty);
      await tap(matchedToggle, 'Reselect matched ingredient');

      // Start a separate draft and submit a manual quantity and price.
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await advance('Matched draft cancelled');
      await tap(
        find.byKey(const ValueKey('menu-add')),
        'Manual create editor opened',
      );
      await enter('Menu Name', 'Synthetic Soup');
      await enter('Selling Price (RM)', '5.5');
      await tap(
        find.byKey(const ValueKey('workspace-menu-category-field')),
        'Category opened',
      );
      await tap(find.text('Soups').hitTestable(), 'Soups category selected');
      await enter('Serving Yield', '2');
      expect(find.byType(BottomSheet), findsNothing);
      await selectIngredient('Milk');
      await tap(find.byTooltip('Clear All'), 'Clear-all confirmation opened');
      await tap(find.text('Cancel'), 'Clear-all cancellation preserves draft');
      expect(find.widgetWithText(TextFormField, 'Quantity'), findsOneWidget);
      await tap(find.byTooltip('Clear All'), 'Clear-all confirmation reopened');
      await tap(find.widgetWithText(FilledButton, 'Clear All'), 'Clear draft');
      expect(find.widgetWithText(TextFormField, 'Quantity'), findsNothing);
      await selectIngredient('Milk');
      await enter('Quantity', '0.125');
      expect(find.text('RM 2.00'), findsOneWidget);
      final costReads = repository.costReads.length;
      await enter('Quantity', '0.25');
      expect(find.text('RM 4.00'), findsOneWidget);
      await enter('Quantity', '0.125');
      expect(repository.costReads, hasLength(costReads));
      await tap(find.text('+ Add'), 'Open another ingredient search');
      await enter('Search ingredients', 'no inventory match');
      expect(tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Save Menu'),
      ).onPressed, isNull);
      await tap(find.byTooltip('Discard ingredient search'), 'Discard unmatched search');
      expect(aiTransport.names, ['Synthetic Soup', 'Synthetic Soup']);

      tester.testTextInput.hide();
      await tester.pump();

      final save = find.widgetWithText(FilledButton, 'Save Menu');
      final routesBeforeTokenFailure = routes.length;
      failNextToken = true;
      await tap(save, 'Save fails during token refresh before dispatch');
      expect(save, findsOneWidget);
      expect(tester.widget<FilledButton>(save).onPressed, isNotNull);
      expect(value('Menu Name'), 'Synthetic Soup');
      expect(value('Quantity'), '0.125');
      expect(routes, hasLength(routesBeforeTokenFailure));
      expect(mutations, isEmpty);
      await tester.runAsync(() async {
        expect(await menuJournal.pending(), isNull);
      });

      rejectNextCreateForQuota = true;
      await tap(save, 'Definitive resource exhaustion preserves the draft');
      expect(save, findsOneWidget);
      expect(tester.widget<FilledButton>(save).onPressed, isNotNull);
      expect(value('Menu Name'), 'Synthetic Soup');
      expect(value('Quantity'), '0.125');
      expect(mutations, isEmpty);
      await tester.runAsync(() async {
        expect(await menuJournal.pending(), isNull);
      });

      await enter('Quantity', '0');
      expect(tester.widget<FilledButton>(save).onPressed, isNull);
      expect(
        find.text('Enter a positive quantity valid for this unit.'),
        findsOneWidget,
      );
      expect(mutations, isEmpty);
      await enter('Quantity', '0.125');
      aiTransport.failMatch = true;
      await tap(
        find.text('Find Match'),
        'Try Find Match on the valid manual draft',
      );
      await tap(
        find.text('Replace Ingredients'),
        'Confirm Find Match attempt',
      );
      expect(
        find.text('Unable to auto-fill ingredients. Try again.'),
        findsOneWidget,
      );
      expect(tester.widget<FilledButton>(save).onPressed, isNotNull);
      expect(aiTransport.names, [
        'Synthetic Soup',
        'Synthetic Soup',
        'Synthetic Soup',
      ]);
      expect(value('Quantity'), '0.125');
      expect(find.text('L'), findsOneWidget);
      expect(missingFlour, findsNothing);
      expect(missingCream, findsNothing);
      expect(mutations, isEmpty);

      await tester.ensureVisible(save);
      await tester.pump();
      await tester.tap(save);
      await tester.tap(save);
      await advance('Repeated manual Save invokes only one create');
      expect(mutations, ['create']);
      expect(
        routes.where((route) => route == '/workspace-menu/status'),
        hasLength(1),
      );
      expect(find.text('Saving Menu...'), findsOneWidget);
      expect(find.text('Menu saved.'), findsNothing);
      confirmCreate.complete();
      await advance('Confirmed manual create returns to Menu');
      expect(find.text('Menu saved.'), findsOneWidget);

      await verifyCommitted('create', 1);
      expect(find.text('Synthetic Soup'), findsOneWidget);

      await tap(find.text('Synthetic Soup'), 'Created menu details');
      expect(find.byIcon(Icons.restaurant_menu_outlined), findsWidgets);
      expect(find.text('Estimated batch revenue'), findsNothing);
      final footer = find.byKey(const ValueKey('menu-details-footer'));
      expect(
        find.descendant(
          of: footer,
          matching: find.widgetWithText(FilledButton, 'Check Stock & Prepare'),
        ),
        findsOneWidget,
      );
      expect(find.text('Estimated batch revenue: RM 11.00'), findsOneWidget);
      expect(find.text('Batch ingredient cost'), findsNothing);
      expect(find.text('Est. batch gross profit'), findsNothing);
      await _evidence(tester, 'menu-details-cost-status');

      await tap(find.byTooltip('Manage Menu'), 'Owner menu opened');
      expect(find.text('Edit Menu').hitTestable(), findsOneWidget);
      await tap(find.text('Edit Menu'), 'Update editor opened');
      await _evidence(tester, 'edit-menu');

      final editSave = find.widgetWithText(FilledButton, 'Save Changes');
      expect(tester.getSize(editSave).height, 48);
      tester.view.devicePixelRatio = 1;
      try {
        tester.view.physicalSize = const Size(1024, 768);
        malayDark.value = true;
        await tester.pumpAndSettle();
        expect(find.text('Gambar Menu'), findsOneWidget);
        expect(find.text('Simpan Perubahan'), findsOneWidget);
        expect(tester.takeException(), isNull);

        tester.view.physicalSize = const Size(720, 390);
        tester.view.viewInsets = const FakeViewPadding(bottom: 145);
        tester.binding.platformDispatcher.textScaleFactorTestValue = 1.5;
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Simpan Perubahan'));
        await tester.pumpAndSettle();
        expect(find.text('Simpan Perubahan').hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      } finally {
        malayDark.value = false;
        tester.binding.platformDispatcher.clearTextScaleFactorTestValue();
        tester.view.resetViewInsets();
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      }
      await tester.pumpAndSettle();

      await enter('Selling Price (RM)', '');
      expect(tester.widget<FilledButton>(editSave).onPressed, isNull);
      await enter('Selling Price (RM)', '6.50');
      await enter('Serving Yield', '0');
      expect(tester.widget<FilledButton>(editSave).onPressed, isNull);
      await enter('Serving Yield', '2');
      await enter('Quantity', '0');
      expect(tester.widget<FilledButton>(editSave).onPressed, isNull);
      await enter('Quantity', '0.125');
      await selectIngredient('Egg');
      final eggRow = find.byKey(const ValueKey('item-b'));
      await tap(
        find.descendant(of: eggRow, matching: find.byTooltip('Remove')),
        'Remove only the second linked ingredient',
      );
      expect(eggRow, findsNothing);
      await selectIngredient('Egg');

      final secondQuantity = find.widgetWithText(TextFormField, 'Quantity').last;
      await tester.ensureVisible(secondQuantity);
      await tester.enterText(secondQuantity, '2');
      await tester.pump();



      await enter('Menu Name', 'Cappuccino');
      await enter('Selling Price (RM)', '6.50');
      final category = tester.widget<DropdownButtonFormField<String>>(
        find.byKey(const ValueKey('workspace-menu-category-field')),
      );
      expect(category.initialValue, 'soups');
      tester
          .state<FormFieldState<String>>(
            find.byKey(const ValueKey('workspace-menu-category-field')),
          )
          .didChange('breakfast');
      await tester.pump();

      tester.testTextInput.hide();
      await tester.pump();

      await tap(
        editSave,
        'Update submitted',
      );

      await verifyCommitted('update', 2);
      expect(find.text('Cappuccino'), findsOneWidget);
      expect(find.text('Synthetic Soup'), findsNothing);

      await tap(find.text('Cappuccino'), 'Updated menu details');
      expect(find.byIcon(Icons.restaurant_menu_outlined), findsWidgets);
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Image &&
              widget.image is AssetImage &&
              (widget.image as AssetImage).assetName ==
                  'assets/recipe_catalog/photos/cappuccino.webp',
        ),
        findsNothing,
      );

      await tap(find.byTooltip('Manage Menu'), 'Owner menu opened');
      expect(find.text('Deactivate').hitTestable(), findsOneWidget);
      await tap(find.text('Deactivate'), 'Deactivate dialog');

      expect(find.text('Deactivate Menu?'), findsOneWidget);

      await tap(find.text('Confirm'), 'Deactivate confirmed');

      await verifyCommitted('archive', 3);

      expect(records['menu-1']!['state'], 'archived');
      expect(find.text('Cappuccino'), findsNothing);

      await tap(find.byTooltip('Menu options'), 'Filter menu opened');
      await tap(
        find.widgetWithText(CheckedPopupMenuItem<String>, 'Archived Menus'),
        'Inactive list',
      );

      await tap(find.text('Cappuccino'), 'Inactive menu details');

      expect(find.text('Check Stock & Prepare'), findsNothing);

      await tap(find.byTooltip('Manage Menu'), 'Owner menu opened');
      expect(find.text('Activate').hitTestable(), findsOneWidget);
      await tap(find.text('Activate'), 'Activate dialog');

      expect(find.text('Activate Menu?'), findsOneWidget);

      await tap(find.text('Confirm'), 'Activate confirmed');

      await verifyCommitted('restore', 4);

      expect(records['menu-1']!['state'], 'active');
      expect(find.text('Cappuccino'), findsNothing);

      await tap(find.byTooltip('Menu options'), 'Filter menu reopened');
      await tap(
        find.widgetWithText(CheckedPopupMenuItem<String>, 'Active Menus'),
        'Active list restored',
      );

      expect(find.text('Cappuccino'), findsOneWidget);

      await tap(
        find.byKey(const ValueKey('menu-add')),
        'Editor opened before authority loss',
      );
      expect(find.widgetWithText(FilledButton, 'Save Menu'), findsOneWidget);
      workspace.suspendAuthority();
      await advance('Editor authority revoked');
      expect(find.text('Menu unavailable.'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Save Menu'), findsNothing);

      expect(mutations, ['create', 'update', 'archive', 'restore']);

      expect(keys, hasLength(4));
      expect(engine.commits, 12);

      // Menu management must not mutate ingredient stock.
      expect(
        {for (final row in source.documents) row.id: row.data},
        originalStock,
      );
      expect(
        routes.every((route) => route.startsWith('/workspace-menu/')),
        isTrue,
      );
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await advance('Fixture disposed');
      malayDark.dispose();
      client.close();
      workspace.dispose();
    }
  });

  for (final tablet in [false, true]) {
    testWidgets(
      'V43 catalog categories, search and batch readiness on ${tablet ? 'tablet' : 'phone'}',
      (tester) async {
        await _loadEvidenceFonts(tester);
        final workspace = menu_home.e8Session();
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = tablet
            ? const Size(820, 1000)
            : const Size(393, 852);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        final updates =
            StreamController<List<WorkspaceInventoryDocument>>.broadcast();
        addTearDown(updates.close);
        WorkspaceInventoryDocument ingredient(
          String id,
          String name,
          String category,
          int quantity,
        ) => WorkspaceInventoryDocument(
          id: id,
          data: {
            'name': name,
            'category': category,
            'quantity': quantity,
            'unit': 'g',
            'expiryDate': DateTime.utc(2099, 1),
            'imageUrl': '',
            'createdAt': DateTime.utc(2026),
            'version': 1,
          },
        );
        final dairy = ingredient('milk', 'Fresh Milk', 'Dairy', 1);
        final pantry = ingredient('chocolate', 'Chocolate', 'Pantry', 4);
        final produce = ingredient('tea', 'Tea', 'Drinks', 4);
        const detailIngredients = [
          'Unsweetened condensed coconut milk',
          'Natural vanilla bean extract',
          'Roasted salted almond flakes',
          'Dark chocolate with cocoa nibs',
          'Unsweetened whipped dairy cream',
          'Freshly ground cinnamon powder',
          'Whole roasted macadamia nuts',
          'Organic dark brown cane sugar',
          'Fine Himalayan pink sea salt',
        ];
        List<WorkspaceInventoryDocument> detailStock(String category) => [
          for (var i = 0; i < detailIngredients.length; i++)
            ingredient('detail-$i', detailIngredients[i], category, 8),
        ];
        final documents = [dairy, pantry, produce, ...detailStock('Dairy')];
        final source = _Source(documents, updates: updates.stream);
        var reads = 0;
        var photoReads = 0;
        final jpeg = base64Encode(
          img.encodeJpg(img.Image(width: 256, height: 256)),
        );
        final rows = [
          ('Iced Latte', 'iced_latte', 'milk'),
          ('Matcha Latte', 'matcha_latte', 'milk'),
          ('Iced Matcha Latte', 'iced_matcha_latte', 'milk'),
          ('Lemon Iced Tea', 'lemon_iced_tea', 'tea'),
          ('Hot Chocolate', 'hot_chocolate', 'chocolate'),
          ('Chocolate Cake', 'chocolate_cake', 'chocolate'),
          ('Chocolate Croissant', 'chocolate_croissant', 'chocolate'),
          ('Ghost Soup', 'ghost_soup', 'ghost'),
        ];
        final client = menu_mock.MockClient((request) async {
          if (request.url.path == '/workspace-menu/photo-read') {
            photoReads++;
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            expect(body['menuId'], 'iced_latte');
            expect(body['photoVersion'], 1);
            return http.Response(
              jsonEncode({
                'schemaVersion': 1,
                'cafeId': workspace.cafeId,
                'menuId': 'iced_latte',
                'photoVersion': 1,
                'jpeg': jpeg,
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          reads++;
          expect(request.url.path, '/workspace-menu/list');
          return http.Response(
            jsonEncode({
              'schemaVersion': 1,
              'cafeId': workspace.cafeId,
              'menus': [
                for (final row in rows)
                  {
                    'menuId': row.$2,
                    'cafeId': workspace.cafeId,
                    'configuration': 'registered',
                    'state': 'active',
                    'menuName': row.$1,
                    'sellingPriceSen': 500,
                    'servingYield': 2,
                    'version': 1,
                    'photoId': row.$2,
                    if (row.$2 == 'iced_latte') ...{
                      'photoVersion': 1,
                      'hasCustomPhoto': true,
                    },
                    if (row.$3 != 'ghost')
                      'categoryId': row.$3 == 'chocolate' ? 'food' : 'beverage',
                    'ingredientRequirements': [
                      {'itemId': row.$3, 'unit': 'g', 'quantity': '1'},
                      if (row.$2 == 'iced_latte')
                        for (var i = 0; i < detailIngredients.length; i++)
                          {'itemId': 'detail-$i', 'unit': 'g', 'quantity': '2'},
                    ],
                  },
              ],
              'nextCursor': null,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        });
        addTearDown(client.close);
        final service = menu_business.BusinessInsightsService(
          workspace: workspace,
          currentWorkspace: () => workspace,
          transport: menu_business.BusinessInsightsTransport(
            client: client,
            origin: Uri.https('fixture.invalid'),
            freshToken: () async => 'synthetic-token',
            requireCurrent: () {},
          ),
        );
        await tester.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            locale: Locale(tablet ? 'ms' : 'en'),
            supportedLocales: const [Locale('en'), Locale('ms')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            theme: tablet ? AppTheme.dark : AppTheme.light,
            builder: (context, child) {
              final media = MediaQuery.of(context);
              final scale = media.size.width < 350 ? 2.0 : (tablet ? 1.3 : 1.0);
              return MediaQuery(
                data: media.copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              );
            },
            home: Scaffold(
              body: InventoryPage(
                workspaceSession: workspace,
                repository: WorkspaceInventoryRepository(
                  session: workspace,
                  dataSource: source,
                ),
                menuService: service,
                showStandaloneAdd: true,
              ),
              bottomNavigationBar: VeloraBottomBar(
                currentIndex: 1,
                onTap: (_) {},
              ),
            ),
          ),
        );
        await tester.pump();
        await _evidence(
          tester,
          'inventory-loading-${tablet ? 'tablet' : 'phone'}',
        );
        updates.add(documents);
        await tester.pumpAndSettle();
        await _evidence(
          tester,
          'inventory-main-${tablet ? 'tablet-ms-dark' : 'phone-en-light'}',
        );
        final inventory = tablet ? 'Bahan' : 'Ingredients';
        const beverages = 'Beverage';
        const foods = 'Food';
        final menuGrid = find.byKey(const ValueKey('workspace-menu-grid'));
        Finder category(String name) =>
            find.byKey(ValueKey(('menu-category', name)));
        bool selected(String name) =>
            tester
                .widget<Semantics>(
                  find
                      .ancestor(
                        of: category(name),
                        matching: find.byType(Semantics),
                      )
                      .first,
                )
                .properties
                .selected ==
            true;

        if (_v43Evidence.isNotEmpty) {
          await tester.tap(find.text('Menu'));
          await tester.pumpAndSettle();
          await _evidence(
            tester,
            'menu-main-${tablet ? 'tablet-ms-dark' : 'phone-en-light'}',
          );
          await tester.tap(find.widgetWithText(Tab, inventory));
          await tester.pumpAndSettle();
        }
        expect(
          find.text(tablet ? 'Cari bahan...' : 'Search ingredients...'),
          findsOneWidget,
        );
        expect(find.byIcon(Icons.search), findsNothing);
        expect(
          find.byKey(const ValueKey('inventory-title-count')),
          findsOneWidget,
        );
        final ingredientAdd = find.byKey(
          const ValueKey('inventory-add-ingredient'),
        );
        expect(ingredientAdd.hitTestable(), findsOneWidget);
        expect(
          tester.getCenter(ingredientAdd).dx,
          greaterThan(
            tester
                .getCenter(find.text(tablet ? 'Susun mengikut' : 'Sort by'))
                .dx,
          ),
        );
        expect(tester.testTextInput.isVisible, isFalse);
        await tester.tap(find.byType(TextField));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'Chocolate');
        await tester.pumpAndSettle();
        expect(find.text('Fresh Milk'), findsNothing);
        expect(find.text('Chocolate'), findsWidgets);
        await _evidence(
          tester,
          'inventory-search-${tablet ? 'tablet-ms-dark' : 'phone-en-light'}',
        );

        expect(tester.testTextInput.isVisible, isTrue);
        final count = tester.widget<Text>(
          find.byKey(const ValueKey('inventory-title-count')),
        );
        expect(count.data, tablet ? '2 daripada 12 item' : '2 of 12 items');
        await tester.enterText(find.byType(TextField), 'NoMatchingIngredient');
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('inventory-no-matches')),
          findsOneWidget,
        );
        await _evidence(
          tester,
          'ingredients-search-empty-${tablet ? 'tablet' : 'phone'}',
        );
        await tester.enterText(find.byType(TextField), 'Chocolate');
        await tester.pumpAndSettle();
        await tester.tap(find.text('Menu'));
        await tester.pumpAndSettle();
        expect(
          find.text(tablet ? 'Cari menu...' : 'Search menu...'),
          findsOneWidget,
        );
        expect(find.text(tablet ? '8 menu' : '8 menus'), findsOneWidget);
        expect(category(beverages), findsOneWidget);
        expect(category(foods), findsOneWidget);
        expect(selected(beverages), isTrue);
        final latte = find.byKey(const ValueKey(('menu-item', 'iced_latte')));
        final matcha = find.byKey(
          const ValueKey(('menu-item', 'matcha_latte')),
        );
        Finder photo(Finder tile) =>
            find.descendant(of: tile, matching: find.byType(ClipOval));
        expect(tester.getSize(photo(latte)), tester.getSize(photo(matcha)));
        expect(tester.getSize(photo(latte)).width, tablet ? 101 : 94);
        final customImage = find.byWidgetPredicate(
          (widget) => widget is Image && widget.image is MemoryImage,
        );
        expect(
          find.descendant(of: latte, matching: customImage),
          findsOneWidget,
        );
        expect(
          find.descendant(of: matcha, matching: customImage),
          findsNothing,
        );
        // One serving is possible even though the configured batch is short.
        expect(
          find.descendant(of: latte, matching: find.byType(Text)),
          findsNWidgets(2),
        );
        expect(find.byType(TabBar), findsOneWidget);
        expect(
          tester.getTopLeft(find.text('Iced Latte')).dx,
          lessThan(tester.getTopLeft(find.text('Matcha Latte')).dx),
        );
        expect(find.byIcon(Icons.location_on_outlined), findsNothing);
        await _evidence(
          tester,
          'menu-catalog-${tablet ? 'tablet-ms-dark' : 'phone-en-light'}',
        );

        await tester.tap(category(foods));
        await tester.pumpAndSettle();
        expect(selected(foods), isTrue);
        await _evidence(
          tester,
          tablet ? 'menu-category-tablet' : 'menu-category-phone',
        );
        final controller = tester.widget<ListView>(menuGrid).controller!;
        final pantryOffset = controller.offset;
        expect(pantryOffset, greaterThan(0));
        await tester.drag(menuGrid, Offset(0, pantryOffset + 30));
        await tester.pumpAndSettle();
        expect(selected(beverages), isTrue);

        await tester.tap(category(foods));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(Tab, inventory));
        await tester.pumpAndSettle();
        expect(find.text('Chocolate'), findsWidgets);
        expect(find.text('Fresh Milk'), findsNothing);
        await tester.tap(find.text('Menu'));
        await tester.pumpAndSettle();
        expect(controller.offset, closeTo(pantryOffset, 1));

        await tester.enterText(find.byType(TextField), 'Dairy');
        await tester.pumpAndSettle();
        expect(category(foods), findsNothing);
        expect(find.text(tablet ? '3 menu' : '3 menus'), findsOneWidget);
        expect(find.text('Iced Latte'), findsOneWidget);
        await _evidence(
          tester,
          'menu-search-${tablet ? 'tablet-ms-dark' : 'phone-en-light'}',
        );
        await tester.enterText(find.byType(TextField), 'NoSuchMenu');
        await tester.pumpAndSettle();
        expect(
          find.text(tablet ? 'Tiada menu sepadan.' : 'No matching menus.'),
          findsOneWidget,
        );
        await _evidence(
          tester,
          'menu-search-empty-${tablet ? 'tablet' : 'phone'}',
        );
        await tester.tap(
          find.byTooltip(tablet ? 'Kosongkan carian' : 'Clear search'),
        );
        await tester.pumpAndSettle();
        expect(controller.offset, closeTo(pantryOffset, 1));

        updates.add([
          ingredient('milk', 'Fresh Milk', 'Bakery', 3),
          pantry,
          produce,
          ...detailStock('Bakery'),
        ]);
        await tester.pumpAndSettle();
        expect(category('Bakery'), findsNothing);
        expect(category(beverages), findsOneWidget);
        await tester.tap(category(beverages));
        await tester.pumpAndSettle();
        expect(
          find.descendant(of: latte, matching: find.byType(Text)),
          findsNWidgets(2),
        );
        expect(source.subscriptions, 1);
        expect(reads, 1);
        expect(photoReads, 1);
        final suffix = tablet ? 'tablet-ms-dark' : 'phone-en-light';
        final details = find.byKey(const ValueKey('workspace-menu-details'));
        final readiness = find.byKey(const ValueKey('menu-details-readiness'));
        final sticky = find.byKey(const ValueKey('menu-details-sticky-title'));
        final back = find.descendant(
          of: details,
          matching: find.byType(BackButton),
        );
        final footer = find.byKey(const ValueKey('menu-details-footer'));
        final prepare = find.text(
          tablet ? 'Semak Stok & Sediakan' : 'Check Stock & Prepare',
        );
        final detailScroll = find.descendant(
          of: details,
          matching: find.byType(Scrollable),
        );

        tester.view.physicalSize = tablet
            ? const Size(820, 620)
            : const Size(393, 650);
        await tester.pumpAndSettle();
        await tester.tap(latte.hitTestable());
        await tester.pumpAndSettle();
        expect(details, findsOneWidget);
        expect(tester.getSize(details), tester.view.physicalSize);
        expect(find.byType(BottomSheet), findsNothing);
        expect(find.byType(VeloraBottomBar), findsNothing);
        final ingredients = find.byKey(
          const ValueKey('menu-details-ingredients'),
        );
        expect(ingredients, findsOneWidget);
        expect(find.text('Fresh Milk'), findsOneWidget);
        expect(find.text('1 g'), findsOneWidget);
        expect(
          find.text(
            tablet
                ? 'Lengkapkan maklumat pembelian bahan dalam Edit Item untuk melihat kos menu.'
                : 'Complete ingredient purchase information in Edit Item to view menu costing.',
          ),
          findsOneWidget,
        );
        expect(find.text(tablet ? 'Tersedia' : 'Available'), findsNWidgets(3));
        final showAll = find.text(
          tablet ? 'Lihat semua bahan' : 'View all ingredients',
        );
        await tester.ensureVisible(showAll);
        await tester.tap(showAll);
        await tester.pumpAndSettle();
        expect(find.text(tablet ? 'Tersedia' : 'Available'), findsNWidgets(10));
        tester.state<ScrollableState>(detailScroll).position.jumpTo(0);
        await tester.pumpAndSettle();
        expect(
          tester.widget<Text>(readiness).data,
          tablet ? 'Kelompok sedia' : 'Batch ready',
        );
        expect(
          tester
              .getSize(
                find.byKey(const ValueKey('menu-details-photo')),
              )
              .width,
          72,
        );
        expect(find.text('Iced Latte').hitTestable(), findsOneWidget);
        expect(
          find.descendant(of: details, matching: customImage),
          findsOneWidget,
        );
        expect(
          find.descendant(of: details, matching: find.byTooltip('Manage Menu')),
          findsNothing,
        );
        expect(photoReads, 1);
        expect(sticky, findsNothing);
        expect(
          find.text(
            'RM 5.00 / ${tablet ? 'Asas belum ditetapkan' : 'Unspecified basis'}',
          ),
          findsOneWidget,
        );
        final footerPosition = tester.getRect(footer);
        final preparePosition = tester.getRect(prepare);
        final position = tester.state<ScrollableState>(detailScroll).position;
        expect(position.maxScrollExtent, greaterThan(190));
        expect(position.pixels, 0);
        await _evidence(tester, 'menu-details-upper-$suffix');

        await tester.drag(detailScroll, const Offset(0, -500));
        await tester.pumpAndSettle();
        if (position.pixels < position.maxScrollExtent) {
          await tester.drag(detailScroll, const Offset(0, -500));
          await tester.pumpAndSettle();
        }
        expect(position.pixels, greaterThan(190));
        expect(sticky.hitTestable(), findsOneWidget);
        expect(find.text('Iced Latte').hitTestable(), findsOneWidget);
        expect(tester.getRect(footer), footerPosition);
        expect(tester.getRect(prepare), preparePosition);
        expect(prepare.hitTestable(), findsOneWidget);
        await _evidence(tester, 'menu-details-lower-$suffix');

        updates.add([
          ingredient('milk', 'Fresh Milk', 'Bakery', 1),
          pantry,
          produce,
          ...detailStock('Bakery'),
        ]);
        await tester.pumpAndSettle();
        expect(
          tester.widget<Text>(readiness).data,
          tablet ? 'Semak stok' : 'Check stock',
        );

        await tester.drag(detailScroll, const Offset(0, 1200));
        await tester.pumpAndSettle();
        expect(position.pixels, 0);
        expect(sticky, findsNothing);
        expect(back.hitTestable(), findsOneWidget);
        await tester.tap(back);
        await tester.pumpAndSettle();
        expect(details, findsNothing);

        if (!tablet) {
          tester.view.physicalSize = const Size(320, 650);
          await tester.pumpAndSettle();
          await _evidence(tester, 'menu-header-large-text');
          await tester.tap(find.widgetWithText(Tab, inventory));
          await tester.pumpAndSettle();
          expect(ingredientAdd.hitTestable(), findsOneWidget);
          await _evidence(tester, 'ingredients-header-large-text');
          final menuTab = find.widgetWithText(Tab, 'Menu');
          expect(menuTab, findsOneWidget);

          // The catalog tabs remain horizontally scrollable
          // at narrow widths and enlarged accessibility text.
          await tester.ensureVisible(menuTab);
          await tester.pumpAndSettle();

          expect(menuTab.hitTestable(), findsOneWidget);
          final menuCenter = tester.getCenter(menuTab);
          final viewportWidth =
              tester.view.physicalSize.width / tester.view.devicePixelRatio;
          expect(menuCenter.dx, greaterThanOrEqualTo(0));
          expect(menuCenter.dx, lessThan(viewportWidth));

          await tester.tap(menuTab.hitTestable());
          await tester.pumpAndSettle();
          expect(category(beverages).hitTestable(), findsOneWidget);
          await tester.tap(category(beverages));
          await tester.pumpAndSettle();
          await tester.tap(latte.hitTestable());
          await tester.pumpAndSettle();
          expect(prepare.hitTestable(), findsOneWidget);
          final wrap = tester.widget<Wrap>(ingredients);
          final cell = wrap.children.first as SizedBox;
          expect(
            cell.width,
            greaterThan(tester.getSize(ingredients).width / 2),
          );
          final freshMilk = find.text('Fresh Milk');
          final coconut = find.text(detailIngredients.first);
          expect(
            tester.getTopLeft(freshMilk).dy,
            lessThan(tester.getTopLeft(coconut).dy),
          );
          expect(tester.widget<Text>(coconut).maxLines, isNull);
          expect(tester.takeException(), isNull);
          await _evidence(tester, 'menu-details-large-text');
          await tester.tap(back);
          await tester.pumpAndSettle();
          tester.view.physicalSize = const Size(393, 650);
          await tester.pumpAndSettle();
        }

        await tester.tap(category('Unclassified'));
        await tester.pumpAndSettle();
        final ghost = find.byKey(const ValueKey(('menu-item', 'ghost_soup')));
        final shortage = find.descendant(
          of: ghost,
          matching: find.text(tablet ? 'Kehabisan stok' : 'Out of stock'),
        );
        expect(shortage, findsOneWidget);
        expect(
          tester.widget<Text>(shortage).style?.color,
          (tablet ? AppTheme.dark : AppTheme.light).colorScheme.error,
        );
        await _evidence(tester, 'menu-catalog-out-of-stock-$suffix');
        await tester.tap(ghost);
        await tester.pumpAndSettle();
        expect(
          find.text(tablet ? 'Bahan tidak tersedia' : 'Unavailable ingredient'),
          findsOneWidget,
        );
        expect(
          find.text(tablet ? 'Tidak tersedia' : 'Unavailable'),
          findsWidgets,
        );
        await _evidence(tester, 'menu-details-missing-$suffix');
        await tester.tap(back);
        await tester.pumpAndSettle();
        updates.addError(StateError('Synthetic inventory read error'));
        await tester.pumpAndSettle();
        expect(
          find.text(tablet ? 'Stok tidak tersedia' : 'Stock unavailable'),
          findsWidgets,
        );
        await _evidence(tester, 'menu-catalog-stock-unavailable-$suffix');
        await tester.tap(find.widgetWithText(Tab, inventory));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('inventory-read-error')),
          findsOneWidget,
        );
        await _evidence(
          tester,
          'inventory-error-${tablet ? 'tablet' : 'phone'}',
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  group('Workspace Menu R3 qualification', () {
    for (final owner in <bool>[true, false]) {
      testWidgets('${owner ? "Owner" : "Staff"} Menu interaction', (
        tester,
      ) async {
        await _loadEvidenceFonts(tester);
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(393, 852);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        final workspace = menu_home.e8Session(
          role: owner ? CafeRole.owner : CafeRole.staff,
        );

        final routes = <String>[];
        final modes = <String>[];
        final malayTablet = ValueNotifier(false);
        addTearDown(malayTablet.dispose);
        final menuRefresh = ValueNotifier(0);
        addTearDown(menuRefresh.dispose);
        var menuRemoved = false;

        Future<void> advance(String stage) async {
          for (var turn = 0; turn < 12; turn++) {
            await tester.pump(const Duration(milliseconds: 100));

            await tester.runAsync(() async {
              await Future<void>.delayed(const Duration(milliseconds: 10));
            });
          }

          expect(tester.takeException(), isNull, reason: stage);
        }

        final client = menu_mock.MockClient((request) async {
          routes.add(request.url.path);

          if (request.url.path == '/dataset-export/read') {
            expect(owner, isTrue);
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            if (body['section'] != 'bindings') {
              expect(body['start'], '0001-01-01');
            }
            return http.Response(
              jsonEncode({
                'schemaVersion': 1,
                'cafeId': workspace.cafeId,
                'section': body['section'],
                'start': body['start'],
                'end': body['end'],
                'snapshot': '2026-12-28T00:00:00.000Z',
                'rows': [],
                'nextCursor': null,
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          expect(request.url.path, '/workspace-menu/list');

          final body = jsonDecode(request.body) as Map<String, dynamic>;

          final mode = body['mode'] as String;
          modes.add(mode);

          expect(body['expectedCafeId'], workspace.cafeId);

          return http.Response(
            jsonEncode({
              'schemaVersion': 1,
              'cafeId': workspace.cafeId,
              'menus': [
                if (!menuRemoved)
                  {
                    'menuId': 'menu-1',
                    'cafeId': workspace.cafeId,
                    'configuration': 'registered',
                    'state': mode,
                    'menuName': 'Synthetic Soup',
                    'sellingPriceSen': 500,
                    'servingYield': 2,
                    'version': 1,
                    'photoId': null,
                    'ingredientRequirements': [
                      {'itemId': 'item-a', 'unit': 'L', 'quantity': '1'},
                    ],
                  },
              ],
              'nextCursor': null,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        });

        final service = menu_business.BusinessInsightsService(
          workspace: workspace,
          currentWorkspace: () => workspace,
          transport: menu_business.BusinessInsightsTransport(
            client: client,
            origin: Uri.https('fixture.invalid', ''),
            freshToken: () async => 'synthetic-token',
            requireCurrent: () {},
          ),
        );

        final engine = journal.FakeTransactionalJournalEngine();

        final coordinator = menu_business.WorkspaceMenuCoordinator(
          service: service,
          journal: menu_journal.WorkspaceMenuJournal(
            store: journal.store(engine),
            projectId: 'synthetic-project',
            workspace: workspace,
          ),
        );

        final documents = [
          WorkspaceInventoryDocument(
            id: 'item-a',
            data: {
              'name': 'Milk',
              'category': 'Dairy',
              'quantity': 4,
              'unit': 'L',
              'expiryDate': DateTime.utc(2030, 1, 2),
              'imageUrl': '',
              'createdAt': DateTime(2026),
              'version': 1,
            },
          ),
        ];
        final source = _Source(
          documents,
          updates: Stream.multi((controller) => controller.add(documents)),
        );

        final repository = WorkspaceInventoryRepository(
          session: workspace,
          dataSource: source,
        );

        Future<void> closeModal() async {
          tester.state<NavigatorState>(find.byType(Navigator).first).pop();

          await advance('Modal dismissed');
        }

        Future<void> verifyEditor(String title) async {
          expect(find.text(title), findsWidgets);

          final save = find.widgetWithText(
            FilledButton, title == 'Add Menu' ? 'Save Menu' : 'Save Changes',
          );

          expect(save, findsOneWidget);

          expect(
            tester.widget<FilledButton>(save).onPressed,
            title == 'Add Menu' ? isNull : isNotNull,
            reason: 'An empty Add Menu draft is invalid',
          );

          expect(source.subscriptions, greaterThan(0));
        }

        Future<void> refreshMenus(String stage) async {
          final previousReads = modes.length;
          await tester.runAsync(() async {
            menuRefresh.value++;
            await Future<void>.delayed(const Duration(milliseconds: 20));
          });
          await advance(stage);
          expect(modes.length, previousReads + 1, reason: stage);
        }

        try {
          final fixtureApp = DefaultAssetBundle(
            bundle: _CatalogTestAssetBundle(),
            child: ValueListenableBuilder<bool>(
              valueListenable: malayTablet,
              builder: (context, tablet, _) => MaterialApp(
                locale: Locale(tablet ? 'ms' : 'en'),
                supportedLocales: const [Locale('en'), Locale('ms')],
                localizationsDelegates: GlobalMaterialLocalizations.delegates,
                debugShowCheckedModeBanner: false,
                theme: tablet ? AppTheme.dark : AppTheme.light,
                home: Scaffold(
                  body: InventoryPage(
                    workspaceSession: workspace,
                    repository: repository,
                    menuService: service,
                    menuCoordinator: coordinator,
                    menuCreated: menuRefresh,
                    stockAdjuster: _UnsubmittedStockAdjuster(),
                    movementReader: EmptyHistoryMovementReader(),
                    activityReader: EmptyHistoryActivityReader(),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpWidget(fixtureApp);

          await advance('Inventory mounted');
          if (owner && _v43Evidence.isNotEmpty) {
            await tester.tap(find.text('Milk'));
            await advance('Positive-stock ingredient details opened');
            await tester.tap(find.text('Stock Out'));
            await advance('Stock Out opened');
            await _evidence(tester, 'stock-out');
            await closeModal();
            await closeModal();
          }

          await tester.tap(find.text('Menu'));
          await advance('Menu loaded');

          expect(find.text('Synthetic Soup'), findsOneWidget);
          expect(modes, contains('active'));
          expect(find.text('1 menu'), findsOneWidget);
          await _evidence(
            tester,
            owner ? 'menu-header-owner' : 'menu-header-staff',
          );

          expect(
            find.byKey(const ValueKey('menu-add')),
            owner ? findsOneWidget : findsNothing,
          );

          final options = find.byTooltip('Menu options');
          final manage = find.byTooltip('Manage Menu');
          final details = find.byKey(const ValueKey('workspace-menu-details'));
          final back = find.descendant(
            of: details,
            matching: find.byType(BackButton),
          );
          expect(options, owner ? findsOneWidget : findsNothing);
          expect(find.text('Inactive'), findsNothing);

          if (owner) {
            final initialCommits = engine.commits;
            final initialRequests = routes.length;
            void delayJournal() {
              engine.readGate = Completer<void>();
              engine.enteredRead = Completer<void>();
            }

            void releaseJournal() {
              engine.readGate!.complete();
              engine.readGate = null;
              engine.enteredRead = null;
            }

            delayJournal();
            final beforeTaps = engine.transactions;
            await tester.tap(options);
            await tester.pump();
            expect(engine.enteredRead!.isCompleted, isTrue);
            await tester.tap(options);
            await tester.tap(options);
            await tester.pump();
            expect(engine.transactions - beforeTaps, 1);
            expect(find.text('Archived Menus'), findsNothing);
            releaseJournal();
            await tester.pumpAndSettle();
            expect(find.text('Archived Menus'), findsOneWidget);
            await closeModal();
            expect(find.text('Archived Menus'), findsNothing);

            delayJournal();
            await tester.tap(options);
            await tester.pump();
            expect(engine.enteredRead!.isCompleted, isTrue);
            workspace.suspendAuthority();
            workspace.resumeAuthority();
            releaseJournal();
            await tester.pumpAndSettle();
            expect(find.text('Archived Menus'), findsNothing);

            await tester.tap(options);
            await tester.pumpAndSettle();
            expect(find.text('Archived Menus'), findsOneWidget);
            workspace.suspendAuthority();
            await tester.pump();
            expect(find.widgetWithText(Tab, 'Menu'), findsOneWidget);
            expect(
              find.text('Verified online workspace required.'),
              findsOneWidget,
            );
            expect(find.text('Synthetic Soup'), findsNothing);
            await tester.tap(
              find.widgetWithText(
                CheckedPopupMenuItem<String>,
                'Archived Menus',
              ),
            );
            await tester.runAsync(() async {
              workspace.resumeAuthority();
              await Future<void>.delayed(const Duration(milliseconds: 20));
            });
            await tester.pumpAndSettle();
            expect(find.text('Archived Menus'), findsNothing);
            expect(engine.commits, initialCommits);
            await advance('Catalog reloaded after authority checks');
            expect(routes.length, greaterThan(initialRequests));
            expect(modes, everyElement('active'));
            expect(find.text('Synthetic Soup'), findsOneWidget);

            await tester.tap(options);
            await advance('Owner dataset download option');
            final archivedLabel = find.text('Archived Menus');
            final datasetLabel = find.text('Download Dataset');
            expect(
              tester.getTopLeft(datasetLabel).dx,
              closeTo(tester.getTopLeft(archivedLabel).dx, 0.5),
            );
            final archivedEntry = find.widgetWithText(
              CheckedPopupMenuItem<String>,
              'Archived Menus',
            );
            final datasetEntry = find.widgetWithText(
              PopupMenuItem<String>,
              'Download Dataset',
            );
            expect(
              tester.getSize(archivedEntry).height,
              greaterThanOrEqualTo(48),
            );
            expect(
              tester.getSize(datasetEntry).height,
              tester.getSize(archivedEntry).height,
            );
            await tester.tap(find.text('Download Dataset'));
            await advance('Owner sales date ranges');
            expect(find.text('All Time'), findsOneWidget);
            expect(find.text('This Month'), findsOneWidget);
            expect(find.text('Last Month'), findsOneWidget);
            expect(find.text('Custom'), findsOneWidget);
            await closeModal();
            expect(
              routes.where((path) => path == '/dataset-export/read'),
              isEmpty,
            );
            const channel = MethodChannel('velora/dataset_preview');
            final messenger = TestDefaultBinaryMessengerBinding
                .instance
                .defaultBinaryMessenger;
            var saves = 0;
            messenger.setMockMethodCallHandler(channel, (call) async {
              expect(call.method, 'saveDataset');
              saves++;
              final arguments = call.arguments as Map;
              expect(arguments['name'], endsWith('.xlsx'));
              final bytes = arguments['bytes'] as Uint8List;
              expect(DatasetWorkbook.hasZipSignature(bytes), isTrue);
              return saves == 1 ? null : true;
            });
            addTearDown(
              () => messenger.setMockMethodCallHandler(channel, null),
            );

            for (var attempt = 1; attempt <= 2; attempt++) {
              await tester.tap(options);
              await advance('Dataset download options');
              expect(find.text('Download Dataset'), findsOneWidget);
              await tester.runAsync(() async {
                await tester.tap(find.text('Download Dataset'));
              });
              await advance('Export range dialog');
              final option = tester.widget<SimpleDialogOption>(
                find.widgetWithText(SimpleDialogOption, 'All Time'),
              );
              await tester.runAsync(() async {
                option.onPressed!();
                await Future<void>.delayed(const Duration(milliseconds: 500));
              });
              await advance('Android dataset save completed');
              expect(saves, attempt);
              expect(
                find.textContaining('Dataset saved.'),
                attempt == 1 ? findsNothing : findsOneWidget,
              );
            }
            await tester.pump(const Duration(seconds: 5));
            await advance('Export notice dismissed');
            await tester.tap(options);
            await advance('Final Owner dataset options');
            expect(find.text('Download Dataset'), findsOneWidget);
            expect(find.text('Import Dataset'), findsNothing);
            expect(find.text('Import History'), findsNothing);
            await closeModal();
          } else {
            expect(find.text('Import Dataset'), findsNothing);
            expect(find.text('Download Dataset'), findsNothing);
            expect(find.text('Import History'), findsNothing);
          }

          await tester.tap(find.text('Synthetic Soup'));
          await advance('Menu details opened');

          await refreshMenus('Same-workspace catalog refreshed');
          malayTablet.value = true;
          await advance('Open details rebuilt after refresh');
          expect(find.text('Synthetic Soup'), findsOneWidget);
          expect(find.text('Menu tidak tersedia.'), findsNothing);
          malayTablet.value = false;
          await advance('Details returned to English');

          expect(find.text('Check Stock & Prepare'), findsOneWidget);
          expect(
            find.text('Menu costing'),
            owner ? findsOneWidget : findsNothing,
          );

          expect(manage.hitTestable(), owner ? findsOneWidget : findsNothing);
          expect(find.text('Edit Menu'), findsNothing);
          expect(find.text('Deactivate'), findsNothing);
          if (!owner) await _evidence(tester, 'menu-details-staff');

          if (owner && _v43Evidence.isNotEmpty) {
            await tester.tap(find.text('Check Stock & Prepare'));
            await advance('Menu preparation opened');
            expect(find.text('Maximum servings: 4'), findsOneWidget);
            await _evidence(tester, 'menu-preparation');
            final cook = find.text('Prepare');
            if (cook.evaluate().isEmpty) {
              await tester.scrollUntilVisible(
                cook,
                140,
                scrollable: find.byType(Scrollable).last,
              );
            }
            await tester.ensureVisible(cook);
            await tester.tap(cook);
            await advance('Cook Now review opened');
            expect(find.text('Confirm & Prepare'), findsOneWidget);
            await _evidence(tester, 'cook-now-review');
            await closeModal();
            await closeModal();
            await tester.tap(find.text('Synthetic Soup'));
            await advance('Menu details reopened');
          }

          if (owner) {
            await tester.tap(manage);
            await advance('Owner management opened');
            expect(find.text('Edit Menu').hitTestable(), findsOneWidget);
            expect(find.text('Deactivate').hitTestable(), findsOneWidget);
            await _evidence(tester, 'menu-details-owner-actions');
            await tester.tap(find.text('Edit Menu'));
            await advance('Edit Menu opened');

            await verifyEditor('Edit Menu');

            final nameField = find.byWidgetPredicate(
              (widget) =>
                  widget is TextFormField &&
                  widget.controller?.text == 'Synthetic Soup',
            );

            expect(nameField, findsOneWidget);

            await refreshMenus('Same menu refreshed with editor open');
            await verifyEditor('Edit Menu');
            menuRemoved = true;
            await refreshMenus('Menu removal confirmed with editor open');
            expect(find.text('Menu unavailable.'), findsOneWidget);
            expect(
              find.widgetWithText(FilledButton, 'Save Menu'),
              findsNothing,
            );
            await closeModal();
            menuRemoved = false;
            await refreshMenus('Fixture menu restored to catalog');

            // Normalize navigation if details remain open.
            if (find.text('Check Stock & Prepare').evaluate().isNotEmpty) {
              await closeModal();
            }

            await tester.tap(find.byKey(const ValueKey('menu-add')));
            await advance('Add Menu opened');

            await verifyEditor('Add Menu');
            await closeModal();

            await tester.tap(find.text('Synthetic Soup'));
            await advance('Active details opened');

            await tester.tap(manage);
            await advance('Active management opened');
            expect(find.text('Deactivate').hitTestable(), findsOneWidget);
            await tester.tap(find.text('Deactivate'));
            await advance('Deactivate confirmation');

            expect(find.text('Deactivate Menu?'), findsOneWidget);

            await tester.tap(find.text('Cancel'));
            await advance('Deactivate cancelled');

            if (find.text('Check Stock & Prepare').evaluate().isNotEmpty) {
              await closeModal();
            }

            await tester.tap(options);
            await advance('Catalog options opened');
            expect(find.text('Check pending operation'), findsNothing);

            // Close the existing popup before changing durable state.
            await closeModal();

            final recoveryJournal = coordinator.journal;
            final commitsBeforeRecoveryFixture = engine.commits;

            expect(await recoveryJournal.pending(), isNull);

            // Simulate a durable unresolved Menu operation.
            final recoveryHash = await recoveryJournal.claim(
              'create',
              <String, Object?>{
                'expectedCafeId': workspace.cafeId,
                'expectedMembershipGeneration': workspace.membershipGeneration,
                'idempotencyKey': 'contextual-visibility-fixture',
              },
            );

            expect((await recoveryJournal.pending())?.hash, recoveryHash);

            expect(
              engine.commits,
              commitsBeforeRecoveryFixture + 1,
              reason: 'Fixture claim must contribute exactly one commit.',
            );

            final committedBeforeVisibility = engine.commits;

            // A fresh popup must observe the current durable state.
            await tester.tap(options);
            await advance('Pending recovery visibility');

            expect(
              find.text('Check pending operation'),
              findsOneWidget,
              reason: 'Pending journal must not be hidden by stale UI state.',
            );

            expect(engine.commits, committedBeforeVisibility);

            await closeModal();

            // Reconstruct the journal over the same persistent store.
            final restartedJournal = menu_journal.WorkspaceMenuJournal(
              store: journal.store(engine),
              projectId: 'synthetic-project',
              workspace: workspace,
            );

            expect((await restartedJournal.pending())?.hash, recoveryHash);

            await tester.tap(options);
            await advance('Persisted recovery visibility');

            expect(find.text('Check pending operation'), findsOneWidget);

            await closeModal();

            // Simulate a confirmed resolution in the fixture only.
            expect(
              engine.commits,
              committedBeforeVisibility,
              reason: 'Reconstructed journal visibility must remain read-only.',
            );

            await restartedJournal.clearResolved(recoveryHash);

            expect(
              engine.commits,
              committedBeforeVisibility + 1,
              reason: 'Fixture resolution must contribute exactly one commit.',
            );
            expect(await recoveryJournal.pending(), isNull);

            await tester.tap(options);
            await advance('Resolved recovery visibility');

            expect(
              find.text('Check pending operation'),
              findsNothing,
              reason: 'Confirmed empty journal must hide recovery.',
            );

            await closeModal();

            // A failed journal read must not hide recovery access.
            engine.failRead = true;

            try {
              await tester.tap(options);
              await advance('Uncertain recovery visibility');

              expect(
                find.text('Check pending operation'),
                findsOneWidget,
                reason: 'Unknown journal state must remain recoverable.',
              );

              await closeModal();
            } finally {
              engine.failRead = false;
            }

            expect(
              engine.commits,
              commitsBeforeRecoveryFixture + 2,
              reason: 'Recovery visibility must not introduce extra commits.',
            );

            // Restore the original fixture navigation.
            await tester.tap(options);
            await advance('Catalog options restored');

            expect(find.text('Check pending operation'), findsNothing);
            await tester.tap(
              find.widgetWithText(
                CheckedPopupMenuItem<String>,
                'Archived Menus',
              ),
            );
            await advance('Inactive Menu loaded');

            expect(modes, contains('archived'));
            expect(find.byKey(const ValueKey('menu-add')), findsNothing);

            await tester.tap(find.text('Synthetic Soup'));
            await advance('Inactive details opened');

            expect(find.text('Check Stock & Prepare'), findsNothing);
            await _evidence(tester, 'menu-details-inactive');
            await tester.tap(manage);
            await advance('Inactive management opened');
            expect(find.text('Activate').hitTestable(), findsOneWidget);
            expect(find.text('Edit Menu'), findsNothing);
            await tester.tap(find.text('Activate'));
            await advance('Activate confirmation');

            expect(find.text('Activate Menu?'), findsOneWidget);

            await tester.tap(find.text('Cancel'));
            await advance('Activate cancelled');
            await tester.tap(find.text('Synthetic Soup'));
            await advance('Inactive details reopened');
            await tester.tap(manage);
            await advance('Management opened before authority revocation');
            expect(find.text('Activate').hitTestable(), findsOneWidget);
          } else {
            expect(modes, everyElement('active'));
          }

          workspace.suspendAuthority();
          await advance('Authority revoked while details open');
          expect(find.text('Menu unavailable.'), findsOneWidget);
          expect(find.text('Activate'), findsNothing);
          expect(find.text('Synthetic Soup'), findsNothing);
          expect(find.text('Check Stock & Prepare'), findsNothing);
          expect(manage, findsNothing);
          expect(back.hitTestable(), findsOneWidget);
          await tester.tap(back);
          await advance('Details exited after authority revocation');
          expect(details, findsNothing);

          expect(routes, isNotEmpty);
          expect(
            routes.where((path) => path != '/dataset-export/read'),
            everyElement('/workspace-menu/list'),
          );
          final deliberateFixtureCommits = owner ? 2 : 0;

          expect(
            engine.commits - deliberateFixtureCommits,
            0,
            reason:
                'Read-only application interactions must not commit transactions.',
          );

          expect(
            engine.commits,
            deliberateFixtureCommits,
            reason:
                'Total must include only the two deliberate Owner fixture writes.',
          );
          expect(find.byTooltip('Menu options'), findsNothing);
          expect(find.text('Import History'), findsNothing);
          expect(tester.takeException(), isNull);
          if (owner) {
            final commitsBeforeDisposal = engine.commits;
            await tester.pumpWidget(const SizedBox.shrink());
            workspace.resumeAuthority();
            malayTablet.value = false;
            await tester.pumpWidget(fixtureApp);
            await advance('Inventory remounted for disposal check');
            await tester.tap(find.text('Menu'));
            await advance('Menu reopened for disposal check');
            engine.readGate = Completer<void>();
            engine.enteredRead = Completer<void>();
            await tester.tap(
              find.byKey(const ValueKey('menu-catalog-options')),
            );
            await tester.pump();
            expect(engine.enteredRead!.isCompleted, isTrue);
            await tester.pumpWidget(const SizedBox.shrink());
            engine.readGate!.complete();
            engine.readGate = null;
            await tester.pumpAndSettle();
            expect(find.text('Archived Menus'), findsNothing);
            expect(engine.commits, commitsBeforeDisposal);
            expect(tester.takeException(), isNull);
          }
        } finally {
          await tester.pumpWidget(const SizedBox.shrink());
          await advance('Fixture disposed');
          client.close();
          workspace.dispose();
        }
      });
    }
  });

  setUpAll(() async {
    _preloadedInventoryCatalog = await rootBundle.loadString(
      InventoryCatalog.asset,
    );
  });

  for (final theme in [AppTheme.light, AppTheme.dark]) {
    testWidgets('Edit Item form respects ${theme.brightness.name} theme', (
      tester,
    ) async {
      final item = _item();
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: EditItemPage(
            item: item,
            workspaceSession: _session,
            updater: _Updater([]),
            repository: _repository(item),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final scaffold = tester.element(find.byType(Scaffold));
      expect(
        Theme.of(scaffold).scaffoldBackgroundColor,
        theme.colorScheme.surface,
      );
      final stock = tester.widget<Container>(
        find.byKey(const ValueKey('edit-current-stock')),
      );
      expect(
        (stock.decoration! as BoxDecoration).color,
        theme.colorScheme.surfaceContainer,
      );
      expect(find.text('Save Changes'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
  for (final mode in ['changed', 'unchanged', 'lost']) {
    testWidgets('REAL guarded Edit Item confirms and refreshes: $mode', (
      tester,
    ) async {
      final lost = mode == 'lost';
      final changed = mode != 'unchanged';
      final initial = _item();
      final confirmed = changed
          ? _item(name: 'Fresh Milk', version: 2)
          : initial;
      final result = {
        'cafeId': 'cafe',
        'itemId': initial.id,
        'updated': changed,
        'version': confirmed.version,
      };
      final source = _Source([
        WorkspaceInventoryDocument(id: initial.id, data: initial.toMap()),
      ]);
      final engine = journal.FakeTransactionalJournalEngine();
      final store = journal.store(engine);
      final fixture = transport.Fixture();
      addTearDown(fixture.close);
      const project = HttpsWorkspaceInventory.realProject;
      Map<String, dynamic>? original;
      var receiptChecks = 0;
      final delayedReceipt =
          lost && const bool.fromEnvironment('VELORA_TEST_DELAYED_RECEIPT');
      void publishConfirmedItem() {
        source.documents = [
          WorkspaceInventoryDocument(id: confirmed.id, data: confirmed.toMap()),
        ];
      }

      fixture.client = transport.FakeClient((sent) async {
        final data =
            jsonDecode((sent as http.Request).body) as Map<String, dynamic>;
        if (sent.url.path == '/inventory/reconcile') {
          expectSync(data, {'operation': 'update', 'request': original});
          receiptChecks++;

          if (delayedReceipt && receiptChecks == 1) {
            return transport.response({'state': 'unknown'});
          }

          publishConfirmedItem();
          return transport.response({'state': 'committed', 'result': result});
        }
        expect(sent.url.path, '/inventory/update');
        expect(original, isNull);
        original = data;
        expect(data, {
          'idempotencyKey': data['idempotencyKey'],
          'itemId': initial.id,
          'expectedVersion': initial.version,
          'expectedCafeId': 'cafe',
          'expectedMembershipGeneration': 3,
          'name': confirmed.name,
          'category': initial.category,
          'unit': initial.unit,
          'expiryDate': '2030-01-02T00:00:00.000Z',
          'imageUrl': initial.imageUrl,
        });
        final key = jsonEncode([
          project,
          'staff',
          'update',
          data['idempotencyKey'],
        ]);
        expect((await store.mutations.read(key) as Map)['state'], 'dispatched');
        if (lost) throw http.ClientException('synthetic lost response');
        publishConfirmedItem();
        return transport.response(result);
      });

      Future<void> openInventory(int revision) async {
        final workspace = transport.workspace(uid: 'staff', generation: 3);
        fixture.current = transport.snapshot(
          workspace,
          uid: 'staff',
          project: project,
          revision: revision,
        );
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: InventoryPage(
              workspaceSession: workspace,
              repository: WorkspaceInventoryRepository(
                session: workspace,
                dataSource: source,
              ),
              inventoryUpdater: fixture.realAdapter(journal.store(engine)),
              movementReader: EmptyHistoryMovementReader(),
              activityReader: EmptyHistoryActivityReader(),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      Future<void> editItem() async {
        await tester.tap(find.text(initial.name));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Edit Item'));
        await tester.pumpAndSettle();
        if (changed) {
          await tester.enterText(find.byType(TextField).first, confirmed.name);
        }
        await _save(tester);
        await _settleMutation(tester);
      }

      await openInventory(1);
      final before = source.subscriptions;
      await editItem();

      if (delayedReceipt) {
        final pendingNote = find.textContaining('Confirmation pending');

        expect(pendingNote, findsOneWidget);
        expect(receiptChecks, 1);
        if (const bool.fromEnvironment('VELORA_TEST_RECONNECT_RECEIPT')) {
          final workspace = fixture.current!.workspace;
          workspace.suspendAuthority();
          await tester.pump(const Duration(seconds: 3));
          expect(receiptChecks, 1);
          expect(pendingNote, findsOneWidget);
          workspace.resumeAuthority();
          await tester.pump();
        }

        expect(
          fixture.client.requests.where(
            (request) => request.url.path == '/inventory/update',
          ),
          hasLength(1),
        );

        for (var tick = 0; tick < 240; tick++) {
          await tester.pump(const Duration(milliseconds: 10));

          for (var turn = 0; turn < 3; turn++) {
            await tester.pump();
            await tester.runAsync(() => Future<void>.delayed(Duration.zero));
          }

          if (pendingNote.evaluate().isEmpty) break;
        }

        expect(receiptChecks, 2);

        expect(
          pendingNote,
          findsNothing,
          reason: 'Delayed confirmation must complete Save Changes.',
        );

        expect(
          fixture.client.requests.where(
            (request) => request.url.path == '/inventory/update',
          ),
          hasLength(1),
          reason: 'Receipt recovery must never replay the update.',
        );

        await tester.pumpAndSettle();

        debugPrint('B78_R7A_EDIT_DELAYED_QUALIFIED');
      }

      expect(find.textContaining('Confirmation pending'), findsNothing);
      expect(find.widgetWithText(FilledButton, 'Save Changes'), findsNothing);
      expect(
        find.text(
          changed ? 'Item updated successfully' : 'No changes were needed.',
        ),
        findsOneWidget,
      );
      expect(find.text(confirmed.name), findsOneWidget);
      expect(source.subscriptions, before + 1);
      await tester.tap(find.text(confirmed.name));
      await tester.pumpAndSettle();
      final history = find.byKey(const ValueKey('open-stock-history'));
      await tester.scrollUntilVisible(history, 240);
      expect(history.hitTestable(), findsOneWidget);
      expect(fixture.client.requests.map((request) => request.url.path), [
        '/inventory/update',
        if (lost) '/inventory/reconcile',
        if (delayedReceipt) '/inventory/reconcile',
      ]);
    });
  }

  testWidgets(
    'verified Edit requires an explicit updater before allocating a key',
    (tester) async {
      var keys = 0;
      await tester.pumpWidget(
        _app(item: _item(), keyFactory: () => 'edit-key-${++keys}'),
      );
      await _open(tester);
      await _save(tester);
      await tester.pump();

      expect(
        find.text('Secure inventory updates are unavailable.'),
        findsOneWidget,
      );
      expect(find.byType(EditItemPage), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(keys, 0);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'uncertain HTTPS edit neither auto-retries nor offers stale reload',
    (tester) async {
      var keys = 0;
      final updater = _Updater([
        InventoryHttpsUpdateException(
          WorkspaceInventoryUpdateFailure.stale,
          const InventoryHttpsFailure('aborted', outcomeUnknown: true),
        ),
      ]);
      await tester.pumpWidget(
        _app(
          item: _item(),
          updater: updater,
          keyFactory: () => 'unknown-edit-${++keys}',
        ),
      );
      await _open(tester);
      await _save(tester);
      await tester.pumpAndSettle();

      expect(
        find.textContaining('The item update could not be confirmed'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('reload-latest-item')), findsNothing);
      expect(find.byType(EditItemPage), findsOneWidget);
      expect(updater.requests, hasLength(1));
      expect(keys, 1);
    },
  );

  for (final invalid in [false, true]) {
    testWidgets('direct Edit invalid=$invalid rejects injected updater', (
      tester,
    ) async {
      final updater = _Updater([]);
      var keys = 0;
      await tester.pumpWidget(
        AndroidPilotAuthScope(
          dependencies: AndroidPilotAuthDependencies(
            policy: _pilotPolicy(invalid),
          ),
          child: MaterialApp(
            home: EditItemPage(
              item: _item(),
              workspaceSession: _session,
              updater: updater,
              idempotencyKeyFactory: () {
                keys++;
                return 'edit-request-01';
              },
            ),
          ),
        ),
      );
      expect(find.byType(PilotAccessBlockedPage), findsOneWidget);
      expect(updater.requests, isEmpty);
      expect(keys, 0);
      await tester.pumpWidget(const SizedBox());
    });
    testWidgets(
      'captured valid Edit callback invalid=$invalid allocates nothing',
      (tester) async {
        var policy = _normalPolicy;
        late StateSetter update;
        final updater = _Updater([]), item = _item();
        var keys = 0;
        await tester.pumpWidget(
          StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return AndroidPilotAuthScope(
                dependencies: AndroidPilotAuthDependencies(policy: policy),
                child: MaterialApp(
                  home: EditItemPage(
                    item: item,
                    workspaceSession: _session,
                    updater: updater,
                    idempotencyKeyFactory: () {
                      keys++;
                      return 'edit-request-01';
                    },
                  ),
                ),
              );
            },
          ),
        );
        final submit = tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Save Changes'),
            )
            .onPressed!;
        update(() => policy = _pilotPolicy(invalid));
        await tester.pump();
        submit();
        submit();
        await tester.pump();
        expect(updater.requests, isEmpty);
        expect(keys, 0);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
  testWidgets('pending Edit does not publish after policy replacement', (
    tester,
  ) async {
    final pending = Completer<WorkspaceInventoryUpdateResult>(), item = _item();
    final updater = _Updater([pending.future]);
    var policy = _normalPolicy;
    late StateSetter update;
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) {
          update = setState;
          return AndroidPilotAuthScope(
            dependencies: AndroidPilotAuthDependencies(policy: policy),
            child: MaterialApp(
              home: EditItemPage(
                item: item,
                workspaceSession: _session,
                updater: updater,
              ),
            ),
          );
        },
      ),
    );
    tester
        .widget<FilledButton>(find.widgetWithText(FilledButton, 'Save Changes'))
        .onPressed!();
    await tester.pump();
    expect(updater.requests, hasLength(1));
    update(() => policy = _pilotPolicy(false));
    await tester.pump();
    pending.complete(
      const WorkspaceInventoryUpdateResult(
        itemId: 'item-a',
        updated: true,
        version: 2,
      ),
    );
    await tester.pump();
    expect(find.text('Item updated successfully'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  test('legacy items use version 1 while invalid versions fail closed', () {
    final legacy = InventoryItem.fromMap('legacy', {
      'name': 'Legacy',
      'category': 'General',
      'quantity': 1,
      'expiryDate': DateTime(2030),
      'createdAt': DateTime(2029),
    });
    expect(legacy.version, 1);
    expect(
      () => InventoryItem.fromMap('invalid', {
        'name': 'Invalid',
        'category': 'General',
        'quantity': 1,
        'expiryDate': DateTime(2030),
        'createdAt': DateTime(2029),
        'version': 0,
      }),
      throwsFormatException,
    );
  });

  testWidgets('prefills metadata and keeps quantity read-only', (tester) async {
    final updater = _Updater([
      const WorkspaceInventoryUpdateResult(
        itemId: 'item-a',
        updated: false,
        version: 1,
      ),
    ]);
    await tester.pumpWidget(
      DefaultAssetBundle(
        bundle: _CatalogTestAssetBundle(),
        child: _app(item: _item(), updater: updater),
      ),
    );
    await _open(tester);

    expect(find.text('Milk'), findsOneWidget);
    expect(find.text('Dairy'), findsOneWidget);
    expect(find.text('4 L'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('edit-current-stock')),
        matching: find.byType(EditableText),
      ),
      findsNothing,
    );
    expect(find.byType(DropdownButton<String>), findsOneWidget);
    await tester.tap(find.text('Change photo'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.byType(TextFormField), findsNothing);
    expect(find.text('Take photo'), findsNothing);
    expect(find.text('Choose from gallery'), findsNothing);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    final image = tester.widget<Image>(find.byType(Image).first);
    expect((image.image as NetworkImage).url, 'https://example.test/milk.png');
    await _save(tester);
    await tester.pumpAndSettle();
    expect(updater.requests.single.imageUrl, 'https://example.test/milk.png');
  });

  testWidgets(
    'Edit category validates, cancels and applies a normalized name',
    (tester) async {
      final updater = _Updater([]);
      await tester.pumpWidget(_app(item: _item(), updater: updater));
      await _open(tester);
      Future<void> openCategory() async {
        await tester.tap(find.byType(DropdownButton<String>));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Custom category…').last);
        await tester.pumpAndSettle();
      }

      await openCategory();
      final dialog = find.byType(AlertDialog);
      final input = find.descendant(
        of: dialog,
        matching: find.byType(TextFormField),
      );
      await tester.tap(find.text('Use category'));
      await tester.pumpAndSettle();
      expect(
        find.text('Enter a category name of up to 60 characters.'),
        findsOneWidget,
      );
      await tester.enterText(input, 'Fresh produce');
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Dairy'), findsOneWidget);
      await openCategory();
      await tester.enterText(input, '  Fresh   produce  ');
      await tester.tap(find.text('Use category'));
      await tester.pumpAndSettle();
      expect(dialog, findsNothing);
      expect(find.text('Fresh produce'), findsOneWidget);
      expect(updater.requests, isEmpty);

      final expiry = find.byKey(const ValueKey('edit-expiry-date'));
      await tester.ensureVisible(expiry);
      await tester.tap(expiry);
      await tester.pumpAndSettle();
      expect(find.byType(DatePickerDialog), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(DatePickerDialog), findsNothing);
      await tester.tap(expiry);
      await tester.pumpAndSettle();
      final picker = find.byType(DatePickerDialog);
      await tester.tap(find.descendant(of: picker, matching: find.text('15')));
      await tester.tap(find.descendant(of: picker, matching: find.text('OK')));
      await tester.pumpAndSettle();
      expect(picker, findsNothing);
      await tester.tap(expiry);
      await tester.pumpAndSettle();
      expect(
        tester.widget<DatePickerDialog>(picker).initialDate,
        DateTime(2030, 1, 15),
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    },
  );

  testWidgets('Edit replaces an HTTPS photo with the matched catalog asset', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final updater = _Updater([
      const WorkspaceInventoryUpdateException(
        WorkspaceInventoryUpdateFailure.unavailable,
      ),
      const WorkspaceInventoryUpdateResult(
        itemId: 'item-a',
        updated: true,
        version: 2,
      ),
    ]);
    await tester.pumpWidget(
      DefaultAssetBundle(
        bundle: _CatalogTestAssetBundle(),
        child: MaterialApp(
          theme: AppTheme.dark,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(2)),
            child: child!,
          ),
          home: EditItemPage(
            item: _item(),
            workspaceSession: _session,
            updater: updater,
          ),
        ),
      ),
    );
    await tester.tap(find.text('Change photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use catalog photo'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Image>(find.byType(Image).first).image,
      isA<AssetImage>(),
    );
    await _save(tester);
    await tester.pumpAndSettle();
    expect(find.byType(EditItemPage), findsOneWidget);
    expect(find.textContaining('Check your connection'), findsOneWidget);
    tester
        .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
        .clearSnackBars();
    await tester.pumpAndSettle();
    await _save(tester);
    await tester.pumpAndSettle();
    expect(updater.requests.map((request) => request.imageUrl), [
      'https://velora.invalid/inventory-catalog/v1/fresh-milk',
      'https://velora.invalid/inventory-catalog/v1/fresh-milk',
    ]);
    expect(
      updater.requests.first.idempotencyKey,
      updater.requests.last.idempotencyKey,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'a catalog photo replaces a custom item photo without changing its metadata',
    (tester) async {
      final updater = _Updater([
        const WorkspaceInventoryUpdateResult(
          itemId: 'item-a',
          updated: true,
          version: 2,
        ),
      ]);
      await tester.pumpWidget(
        DefaultAssetBundle(
          bundle: _CatalogTestAssetBundle(),
          child: _app(
            item: _item(name: 'House blend'),
            updater: updater,
          ),
        ),
      );
      await _open(tester);
      await tester.tap(find.text('Change photo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Choose from catalog'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Search catalog photos'),
        'pisang',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, 'Banana'));
      await tester.pumpAndSettle();
      await _save(tester);
      await tester.pumpAndSettle();
      final request = updater.requests.single;
      expect(request.name, 'House blend');
      expect(request.category, 'Dairy');
      expect(request.unit, 'L');
      expect(
        request.imageUrl,
        'https://velora.invalid/inventory-catalog/v1/banana',
      );
    },
  );

  testWidgets('removing an item photo only clears its metadata reference', (
    tester,
  ) async {
    final updater = _Updater([
      const WorkspaceInventoryUpdateResult(
        itemId: 'item-a',
        updated: true,
        version: 2,
      ),
    ]);
    await tester.pumpWidget(
      DefaultAssetBundle(
        bundle: _CatalogTestAssetBundle(),
        child: _app(
          item: _item(name: 'House blend no. 8'),
          updater: updater,
        ),
      ),
    );
    await _open(tester);
    await tester.tap(find.text('Change photo'));
    await tester.pumpAndSettle();
    expect(find.text('Use catalog photo'), findsNothing);
    await tester.tap(find.text('Remove photo'));
    await tester.pumpAndSettle();
    expect(find.text('Add photo'), findsOneWidget);
    expect(find.text('Change photo'), findsNothing);
    expect(find.byIcon(Icons.water_drop_outlined), findsOneWidget);
    await _save(tester);
    await tester.pumpAndSettle();
    final request = updater.requests.single;
    expect(request.imageUrl, isEmpty);
    expect(request.unit, 'L');
    expect(request.toCallableData().containsKey('quantity'), isFalse);
  });

  testWidgets('missing workspace or item identity fails closed', (
    tester,
  ) async {
    final updater = _Updater(const []);
    await tester.pumpWidget(
      _app(
        item: _item(id: ''),
        updater: updater,
        verified: false,
      ),
    );
    await _open(tester);
    await _save(tester);
    await tester.pump();

    expect(
      find.textContaining('requires a verified workspace'),
      findsOneWidget,
    );
    expect(updater.requests, isEmpty);
  });

  testWidgets('success disables duplicate taps and returns to Inventory', (
    tester,
  ) async {
    final pending = Completer<WorkspaceInventoryUpdateResult>();
    final updater = _Updater([pending.future]);
    await tester.pumpWidget(
      _app(
        item: _item(),
        updater: updater,
        keyFactory: () => 'fixed-update-key-001',
      ),
    );
    await _open(tester);
    await tester.enterText(find.byType(TextField).first, 'Whole Milk');
    await _save(tester);
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    await tester.tap(find.byType(FilledButton), warnIfMissed: false);
    expect(updater.requests, hasLength(1));
    final request = updater.requests.single;
    expect(request.itemId, 'item-a');
    expect(request.name, 'Whole Milk');
    expect(request.category, 'Dairy');
    expect(request.unit, 'L');
    expect(request.expiryDate, DateTime(2030, 1, 2));
    expect(request.imageUrl, 'https://example.test/milk.png');
    expect(request.expectedVersion, 1);
    expect(request.idempotencyKey, 'fixed-update-key-001');

    pending.complete(
      const WorkspaceInventoryUpdateResult(
        itemId: 'item-a',
        updated: true,
        version: 2,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Open Edit'), findsOneWidget);
  });

  testWidgets('unchanged retry keeps key and changed form rotates it', (
    tester,
  ) async {
    var keyIndex = 0;
    final updater = _Updater([
      const WorkspaceInventoryUpdateException(
        WorkspaceInventoryUpdateFailure.unavailable,
      ),
      const WorkspaceInventoryUpdateException(
        WorkspaceInventoryUpdateFailure.unavailable,
      ),
      const WorkspaceInventoryUpdateResult(
        itemId: 'item-a',
        updated: true,
        version: 2,
      ),
    ]);
    await tester.pumpWidget(
      _app(
        item: _item(),
        updater: updater,
        keyFactory: () => 'update-key-${++keyIndex}'.padRight(16, '0'),
      ),
    );
    await _open(tester);
    await tester.enterText(find.byType(TextField).first, 'Whole Milk');
    await _save(tester);
    await tester.pumpAndSettle();
    tester
        .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
        .clearSnackBars();
    await tester.pumpAndSettle();
    await _save(tester);
    await tester.pumpAndSettle();
    expect(
      updater.requests[1].idempotencyKey,
      updater.requests[0].idempotencyKey,
    );

    tester
        .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
        .clearSnackBars();
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Oat Milk');
    await _save(tester);
    await tester.pumpAndSettle();
    expect(
      updater.requests[2].idempotencyKey,
      isNot(updater.requests[1].idempotencyKey),
    );
  });

  testWidgets('stale edit requires explicit reload before resubmission', (
    tester,
  ) async {
    final refreshed = _item(name: 'Remote Milk', version: 2);
    final updater = _Updater([
      const WorkspaceInventoryUpdateException(
        WorkspaceInventoryUpdateFailure.stale,
      ),
      const WorkspaceInventoryUpdateResult(
        itemId: 'item-a',
        updated: true,
        version: 3,
      ),
    ]);
    await tester.pumpWidget(
      _app(
        item: _item(),
        updater: updater,
        repository: _repository(refreshed),
        keyFactory: () => 'refresh-update-key',
      ),
    );
    await _open(tester);
    await tester.enterText(find.byType(TextField).first, 'Local Milk');
    await _save(tester);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('reload-latest-item')), findsOneWidget);
    expect(find.textContaining('changed elsewhere'), findsWidgets);
    final reload = find.byKey(const ValueKey('reload-latest-item'));
    await tester.ensureVisible(reload);
    await tester.tap(reload);
    await tester.pumpAndSettle();
    expect(find.text('Remote Milk'), findsOneWidget);
    tester
        .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
        .clearSnackBars();
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'Reviewed Milk');
    await _save(tester);
    await tester.pumpAndSettle();
    expect(updater.requests[1].expectedVersion, 2);
  });
}
