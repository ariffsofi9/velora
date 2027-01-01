import 'item_history_test_reader.dart';
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:velora/core/theme/app_theme.dart';
import 'package:velora/logic/item_history_merge.dart';
import 'package:velora/models/cafe_workspace.dart';
import 'package:velora/models/inventory_item.dart';
import 'package:velora/models/inventory_movement.dart';
import 'package:velora/repositories/workspace_inventory_movement_repository.dart';
import 'package:velora/repositories/workspace_inventory_repository.dart';
import 'package:velora/screens/inventory/add_item/add_item_page.dart';
import 'package:velora/screens/inventory/add_item/widgets_add/add_item_save_button.dart';
import 'package:velora/screens/inventory/add_item/widgets_add/add_item_dropdown.dart';
import 'package:velora/screens/inventory/add_item/widgets_add/add_item_text_field.dart';
import 'package:velora/screens/inventory/inventory_page.dart';
import 'package:velora/screens/inventory/edit_item_page.dart';
import 'package:velora/screens/inventory/stock/stock_history_page.dart';
import 'package:velora/screens/inventory/widgets_inventory/inventory_card.dart';
import 'package:velora/services/workspace_inventory_create_service.dart';
import 'package:velora/services/workspace_inventory_https_transport.dart';
import 'package:velora/services/workspace_session.dart';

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

class _Creator implements WorkspaceInventoryCreator {
  final List<WorkspaceInventoryCreateRequest> requests = [];
  final List<Object> outcomes;

  _Creator(this.outcomes);

  @override
  Future<WorkspaceInventoryCreateResult> createItem(
    WorkspaceInventoryCreateRequest request,
  ) async {
    requests.add(request);
    final outcome = outcomes.removeAt(0);
    if (outcome is Future<WorkspaceInventoryCreateResult>) return outcome;
    if (outcome is WorkspaceInventoryCreateResult) return outcome;
    throw outcome;
  }
}

Widget _app({
  WorkspaceInventoryCreator? creator,
  WorkspaceSession? session,
  ThemeData? theme,
  TextScaler? textScaler,
  required String Function() keyFactory,
}) => MaterialApp(
  theme: theme ?? AppTheme.light,
  builder: textScaler == null
      ? null
      : (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: textScaler),
          child: child!,
        ),
  home: Builder(
    builder: (context) => Scaffold(
      body: TextButton(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => AddItemPage(
              workspaceSession: session ?? _session,
              creator: creator,
              idempotencyKeyFactory: keyFactory,
            ),
          ),
        ),
        child: const Text('Open Add Item'),
      ),
    ),
  ),
);

Future<void> _openAndFill(WidgetTester tester) async {
  await tester.tap(find.text('Open Add Item'));
  await tester.pumpAndSettle();
  await _fill(tester);
}

Future<void> _fill(WidgetTester tester, {String quantity = '4'}) async {
  final fields = find.byType(TextField);
  await tester.enterText(fields.at(0), 'Fresh Milk');
  await tester.enterText(fields.at(1), quantity);
  await tester.ensureVisible(find.text('Select date'));
  await tester.tap(find.text('Select date'));
  await tester.pumpAndSettle();
  await tester.tap(find.byIcon(Icons.chevron_right).last);
  await tester.pumpAndSettle();
  await tester.tap(find.text('15').last);
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
}

Future<void> _settleMutation(WidgetTester tester) async {
  // Let stream cancellation futures complete before advancing the fake
  // animation clock across the adapter's cleanup deadline.
  for (var turn = 0; turn < 3; turn++) {
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  }
  await tester.pumpAndSettle();
}

class _InventorySource implements WorkspaceInventoryDataSource {
  InventoryItem? item;
  int subscriptions = 0;

  @override
  Future<List<WorkspaceInventoryDocument>> readCollection(String path) async {
    expect(path, 'cafes/cafe/inventory');
    final current = item;
    return [
      if (current != null)
        WorkspaceInventoryDocument(id: current.id, data: current.toMap()),
    ];
  }

  @override
  Stream<List<WorkspaceInventoryDocument>> watchCollection(String path) {
    subscriptions++;
    return Stream.fromFuture(readCollection(path));
  }
}

class _InitialStockReader implements WorkspaceInventoryMovementReader {
  final _InventorySource source;
  _InitialStockReader(this.source);

  @override
  Future<WorkspaceMovementPage> getItemMovements(
    String itemId, {
    WorkspaceMovementCursor? cursor,
  }) async {
    final item = source.item!;
    expect(itemId, item.id);
    expect(cursor, isNull);
    return WorkspaceMovementPage(
      movements: [
        InventoryMovement(
          id: 'initial',
          cafeId: 'cafe',
          itemId: item.id,
          actorUid: 'staff',
          type: InventoryMovementType.initialStock,
          direction: null,
          quantity: item.quantity,
          delta: null,
          previousQuantity: null,
          resultingQuantity: null,
          unit: item.unit,
          reason: null,
          createdAt: item.createdAt,
          fromVersion: null,
          resultVersion: null,
          requestHash: 'synthetic',
        ),
      ],
    );
  }
}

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

void main() {
  setUpAll(() async {
    _preloadedInventoryCatalog = await rootBundle.loadString(
      InventoryCatalog.asset,
    );
  });

  test('workspace relevance breaks ties after exact matches', () async {
    final catalog = await InventoryCatalog.load(rootBundle);
    expect(
      catalog.search('coffee beans', workspaceType: 'cafe').first.id,
      'coffee-beans',
    );
    for (final (id, hasPhoto) in [
      ('matcha-powder', true),
      ('oat-milk', false),
      ('croissant', true),
      ('caramel-syrup', false),
    ]) {
      final hit = catalog
          .search(id.replaceAll('-', ' '), workspaceType: 'cafe')
          .first;
      expect(hit.id, id);
      expect(hit.hasPhoto, hasPhoto);
    }
    expect(
      catalog.search('ba', workspaceType: 'Beverage Shop').first.id,
      'banana',
    );
    expect(
      catalog.search('ba', workspaceType: 'Bakery').first.id,
      'baking-powder',
    );
    expect(
      catalog.search('ba', workspaceType: 'cafe').map((item) => item.id),
      catalog.search('ba', workspaceType: 'Caf\u00e9').map((item) => item.id),
    );
    expect(
      catalog
          .search('ba', workspaceType: 'Future category')
          .map((item) => item.id),
      catalog.search('ba').map((item) => item.id),
    );
    expect(
      catalog.search('baking soda', workspaceType: 'Beverage Shop').first.id,
      'baking-soda',
    );
    expect(catalog.search('ayam', workspaceType: 'Bakery').first.id, 'chicken');
    expect(
      catalog.items.expand((item) => item.workspaceTypes).toSet(),
      containsAll([
        'Restaurant',
        'Caf\u00e9',
        'Bakery',
        'Beverage Shop',
        'Catering',
        'Food Stall / Kiosk',
        'Food Truck',
        'Cloud Kitchen',
      ]),
    );
    expect(
      catalog.search('ba', workspaceType: 'Other').map((item) => item.id),
      catalog.search('ba').map((item) => item.id),
    );
  });

  testWidgets(
    'Beverage Shop Add Item prioritizes relevant suggestions and can select Chicken',
    (tester) async {
      final creator = _Creator([
        const WorkspaceInventoryCreateResult(itemId: 'chicken', created: true),
      ]);
      final session = WorkspaceSession.fromVerified(
        const CafeWorkspace(
          cafeId: 'beverages',
          uid: 'staff-a',
          ownerUid: 'owner-a',
          role: CafeRole.staff,
          businessType: 'Beverage Shop',
        ),
      );
      await tester.pumpWidget(
        DefaultAssetBundle(
          bundle: _CatalogTestAssetBundle(),
          child: _app(
            creator: creator,
            session: session,
            keyFactory: () => 'workspace-catalog-key',
          ),
        ),
      );
      await _openAndFill(tester);
      final name = find.byType(TextField).first;
      await tester.ensureVisible(name);
      await tester.tap(name);
      await tester.enterText(name, 'ba');
      await tester.pumpAndSettle();
      expect(
        tester.widget<ListTile>(find.byType(ListTile).first).title,
        isA<Text>().having((text) => text.data, 'name', 'Banana'),
      );
      await tester.enterText(name, 'ayam');
      await tester.pumpAndSettle();
      final chicken = find.widgetWithText(ListTile, 'Chicken');
      await tester.ensureVisible(chicken);
      await tester.tap(chicken);
      await tester.pumpAndSettle();
      final save = find.text('Save Item');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      final request = creator.requests.single;
      expect(request.name, 'Chicken');
      expect(request.category, 'Meat');
      expect(request.unit, 'kg');
      expect(request.quantity, 4);
    },
  );

  test(
    'bundled catalog resolves aliases, units and real photo assets',
    () async {
      final catalog = await InventoryCatalog.load(rootBundle);
      expect(catalog.items, hasLength(196));
      expect(catalog.search('bana').first.id, 'banana');
      expect(catalog.search('banana').first.id, 'banana');
      expect(catalog.search('banana leaves').first.id, 'banana-leaves');
      expect(catalog.search('pisang').first.id, 'banana');
      expect(catalog.items.map((item) => item.id).toSet(), hasLength(196));

      // Malaysia-first catalog must remain searchable in Malay.
      for (final (query, name) in [
        ('ikan bilis', 'Dried Anchovies'),
        ('kangkung', 'Water Spinach'),
        ('sawi', 'Mustard Greens'),
        ('bendi', 'Okra'),
        ('serai', 'Lemongrass'),
        ('lengkuas', 'Galangal'),
        ('cili padi', "Bird's Eye Chili"),
        ('daun kesum', 'Vietnamese Coriander'),
        ('belacan', 'Shrimp Paste'),
        ('budu', 'Fermented Fish Sauce'),
        ('tempoyak', 'Fermented Durian'),
        ('gula melaka', 'Palm Sugar'),
        ('mi kuning', 'Yellow Noodles'),
        ('kuetiau', 'Flat Rice Noodles'),
        ('limau kasturi', 'Calamansi'),
      ]) {
        expect(
          catalog.search(query).first.name,
          name,
          reason: 'Malay catalog lookup: $query',
        );
      }
      expect(
        catalog.items.expand((item) => item.workspaceTypes),
        isNot(contains('Food Stall/Kiosk')),
      );
      for (final (query, name) in [
        ('  SUSU ', 'Fresh Milk'),
        ('ayam', 'Chicken'),
        ('tepung', 'Flour'),
        ('telur', 'Eggs'),
        ('beras', 'Rice'),
        ('cawan kertas', 'Paper Cups'),
        ('pisang', 'Banana'),
      ]) {
        expect(catalog.search(query).first.name, name);
      }
      expect(catalog.search('unlisted spice blend'), isEmpty);
      expect(catalog.search('c'), isEmpty);
      final photographed = catalog.items.where((item) => item.hasPhoto);
      expect(photographed, hasLength(183));
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      final photoAssets = manifest.listAssets().where(
        (path) => path.startsWith('assets/inventory_catalog/photos/'),
      );
      expect(
        photoAssets,
        unorderedEquals(
          photographed.map(
            (item) => InventoryCatalog.photoAsset(item.photoReference),
          ),
        ),
      );
      final credits = await rootBundle.loadString(
        'assets/inventory_catalog/attribution.md',
      );
      for (final item in photographed) {
        final asset = InventoryCatalog.photoAsset(item.photoReference);
        final bytes = await rootBundle.load(asset!);
        expect(String.fromCharCodes(bytes.buffer.asUint8List(8, 4)), 'WEBP');
        expect(credits, contains('| `${item.id}.webp` |'));
      }
      expect(catalog.search('susu').first.alternatives, ['ml', 'kg', 'g']);
      expect(catalog.photoForName('beras'), isNotNull);
      expect(catalog.photoForName('krim putar'), isNotNull);
      expect(catalog.photoForName('yellowtail scad'), isNotNull);
      expect(
        catalog.photoForName('budu'),
        'https://velora.invalid/inventory-catalog/v1/fermented-fish-sauce',
      );
      expect(catalog.photoForName('unlisted spice blend'), isNull);
      expect(
        InventoryCatalog.photoAsset(
          'https://velora.invalid/inventory-catalog/v1/../fresh-milk',
        ),
        isNull,
      );
    },
  );

  testWidgets(
    'Banana suggestion saves the photo used by Edit and Inventory List',
    (tester) async {
      const asset = 'assets/inventory_catalog/photos/banana.webp';
      const reference = 'https://velora.invalid/inventory-catalog/v1/banana';
      final creator = _Creator([
        const WorkspaceInventoryCreateResult(itemId: 'banana', created: true),
      ]);
      await tester.pumpWidget(
        DefaultAssetBundle(
          bundle: _CatalogTestAssetBundle(),
          child: _app(creator: creator, keyFactory: () => 'banana-photo-key'),
        ),
      );
      await _openAndFill(tester);
      final name = find.byType(TextField).first;
      await tester.ensureVisible(name);
      await tester.tap(name);
      await tester.enterText(name, 'pisang');
      await tester.pumpAndSettle();
      final suggestion = find.widgetWithText(ListTile, 'Banana');
      await tester.ensureVisible(suggestion);
      await tester.tap(suggestion);
      await tester.pumpAndSettle();
      final preview = find.descendant(
        of: find.byType(InventoryFormPhoto),
        matching: find.byType(Image),
      );
      expect(
        (tester.widget<Image>(preview).image as AssetImage).assetName,
        asset,
      );
      final save = find.text('Save Item');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();

      final draft = creator.requests.single;
      expect(draft.imageUrl, reference);
      final saved = InventoryItem(
        id: 'banana',
        name: draft.name,
        category: draft.category,
        quantity: draft.quantity,
        unit: draft.unit,
        expiryDate: draft.expiryDate,
        imageUrl: draft.imageUrl,
        createdAt: DateTime(2026),
      );
      for (final (theme, screen) in [
        (AppTheme.dark, EditItemPage(item: saved, workspaceSession: _session)),
        (
          AppTheme.light,
          Scaffold(
            body: InventoryCard(item: saved, onTap: () {}),
          ),
        ),
      ]) {
        await tester.pumpWidget(
          DefaultAssetBundle(
            bundle: _CatalogTestAssetBundle(),
            child: MaterialApp(theme: theme, home: screen),
          ),
        );
        await tester.pumpAndSettle();
        final image = tester.widget<Image>(find.byType(Image));
        expect((image.image as AssetImage).assetName, asset);
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets('an unmatched custom ingredient saves with its placeholder', (
    tester,
  ) async {
    final creator = _Creator([
      const WorkspaceInventoryCreateResult(itemId: 'custom', created: true),
    ]);
    await tester.pumpWidget(
      DefaultAssetBundle(
        bundle: _CatalogTestAssetBundle(),
        child: _app(creator: creator, keyFactory: () => 'custom-catalog-photo'),
      ),
    );
    await _openAndFill(tester);
    await tester.enterText(find.byType(TextField).first, 'House blend');
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.set_meal_outlined), findsOneWidget);
    expect(find.text('Add photo'), findsNothing);
    await tester.enterText(find.byType(TextField).first, 'House blend Reserve');
    await tester.pumpAndSettle();
    final save = find.text('Save Item');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    final request = creator.requests.single;
    expect(request.name, 'House blend Reserve');
    expect(request.category, 'Meat');
    expect(request.unit, 'kg');
    expect(request.quantity, 4);
    expect(request.imageUrl, isEmpty);
  });

  for (final (width, theme) in [
    (320.0, AppTheme.dark),
    (430.0, AppTheme.light),
  ]) {
    testWidgets(
      'automatic ingredient matching stays usable with the keyboard at width $width',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 640);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetViewInsets);
        await tester.pumpWidget(
          DefaultAssetBundle(
            bundle: _CatalogTestAssetBundle(),
            child: _app(
              theme: theme,
              textScaler: TextScaler.linear(width == 320 ? 2 : 1),
              keyFactory: () => 'photo-layout-check',
            ),
          ),
        );
        await tester.tap(find.text('Open Add Item'));
        await tester.pumpAndSettle();
        final name = find.byType(TextField).first;
        await tester.enterText(name, 'pisang');
        tester.view.viewInsets = const FakeViewPadding(bottom: 260);
        await tester.pumpAndSettle();
        final banana = find.widgetWithText(ListTile, 'Banana');
        expect(name.hitTestable(), findsOneWidget);
        await tester.ensureVisible(banana);
        await tester.tap(banana.hitTestable());
        await tester.pumpAndSettle();
        expect(tester.widget<TextField>(name).controller!.text, 'Banana');
        expect(find.text('Add photo'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'catalog applies defaults and saves a photo without manual selection',
    (tester) async {
      final creator = _Creator([
        const WorkspaceInventoryCreateResult(itemId: 'created', created: true),
      ]);
      await tester.pumpWidget(
        DefaultAssetBundle(
          bundle: _CatalogTestAssetBundle(),
          child: _app(creator: creator, keyFactory: () => 'catalog-create-key'),
        ),
      );
      await _openAndFill(tester);
      final fields = find.byType(TextField);
      await tester.ensureVisible(fields.first);
      await tester.enterText(fields.first, 'Unlisted spice blend');
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.set_meal_outlined), findsOneWidget);
      await tester.tap(fields.first);
      await tester.enterText(fields.first, 'susu');
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(fields.first).focusNode!.hasFocus,
        isTrue,
      );
      await tester.tap(find.widgetWithText(ListTile, 'Fresh Milk'));
      await tester.pumpAndSettle();

      expect(find.text('Add photo'), findsNothing);
      expect(find.text('Change photo'), findsNothing);

      final dropdowns = find.byType(AddItemDropdown);
      expect(tester.widget<AddItemDropdown>(dropdowns.first).value, 'Dairy');
      final unit = tester.widget<AddItemDropdown>(dropdowns.last);
      expect(unit.value, 'L');
      expect(unit.items, containsAll(InventoryCatalog.units));
      expect(tester.widget<TextField>(fields.at(1)).controller!.text, '4');
      expect(find.text('Suggested items'), findsNothing);

      final categoryMenu = find.descendant(
        of: dropdowns.first,
        matching: find.byType(DropdownButton<String>),
      );
      await tester.tap(categoryMenu);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Other').hitTestable().last);
      await tester.pumpAndSettle();

      final unitMenu = find.descendant(
        of: dropdowns.last,
        matching: find.byType(DropdownButton<String>),
      );
      await tester.ensureVisible(unitMenu);
      await tester.tap(unitMenu);
      await tester.pumpAndSettle();
      await tester.tap(find.text('pcs').hitTestable().last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Save Item'));
      await tester.tap(find.text('Save Item'));
      await tester.pumpAndSettle();

      final request = creator.requests.single;
      expect(request.name, 'Fresh Milk');
      expect(request.quantity, 4);
      expect(request.expiryDate.day, 15);
      expect(request.category, 'Other');
      expect(request.unit, 'pcs');
      expect(
        request.imageUrl,
        'https://velora.invalid/inventory-catalog/v1/fresh-milk',
      );
    },
  );

  const quantityCases = [
    ('pcs', '1.5', '0', 0, 'pcs'),
    ('pcs', '-1', '10', 10, 'pcs'),
    ('kg', '0.0001', '1.5', 1500, 'g'),
    ('L', '0.0001', '0.5', 500, 'ml'),
    ('kg', '-1', '2', 2, 'kg'),
    ('g', '0.5', '250', 250, 'g'),
    ('ml', '0.5', '500', 500, 'ml'),
  ];

  for (final entry in quantityCases) {
    testWidgets('custom item rejects ${entry.$2} ${entry.$1} '
        'and saves ${entry.$3} ${entry.$1} exactly', (tester) async {
      final creator = _Creator([
        const WorkspaceInventoryCreateResult(itemId: 'created', created: true),
      ]);
      await tester.pumpWidget(
        DefaultAssetBundle(
          bundle: _CatalogTestAssetBundle(),
          child: _app(creator: creator, keyFactory: () => 'custom-create-key'),
        ),
      );
      await _openAndFill(tester);
      final fields = find.byType(TextField);
      await tester.ensureVisible(fields.first);
      await tester.enterText(fields.first, 'susu');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Use custom item name'));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(fields.first).controller!.text, 'susu');
      expect(find.text('Suggested items'), findsNothing);
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Image &&
              widget.image is AssetImage &&
              (widget.image as AssetImage).assetName ==
                  'assets/inventory_catalog/photos/fresh-milk.webp',
        ),
        findsWidgets,
      );

      final dropdowns = find.byType(AddItemDropdown);
      final unitMenu = find.descendant(
        of: dropdowns.last,
        matching: find.byType(DropdownButton<String>),
      );

      await tester.ensureVisible(unitMenu);
      await tester.tap(unitMenu);
      await tester.pumpAndSettle();
      await tester.tap(find.text(entry.$1).hitTestable().last);
      await tester.pumpAndSettle();

      expect(tester.widget<AddItemDropdown>(dropdowns.last).value, entry.$1);

      await tester.enterText(fields.at(1), entry.$2);

      final save = find.text('Save Item');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();

      expect(
        find.text('Enter a valid quantity for the selected unit.'),
        findsOneWidget,
      );

      expect(creator.requests, isEmpty);

      await tester.enterText(fields.at(1), entry.$3);
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();

      final request = creator.requests.single;

      expect(request.name, 'susu');
      expect(request.quantity, entry.$4);
      expect(request.unit, entry.$5);
      expect(request.expiryDate.day, 15);
      expect(
        request.imageUrl,
        'https://velora.invalid/inventory-catalog/v1/fresh-milk',
      );
    });
  }
  testWidgets(
    'temporary Firebase loss disables save and preserves the open draft',
    (tester) async {
      final creator = _Creator([]);
      addTearDown(_session.resumeAuthority);
      await tester.pumpWidget(
        _app(creator: creator, keyFactory: () => 'offline-form-operation'),
      );
      await _openAndFill(tester);
      _session.suspendAuthority();
      await tester.pump();
      expect(
        tester
            .widget<AddItemSaveButton>(find.byType(AddItemSaveButton))
            .enabled,
        false,
      );
      expect(
        tester.widget<TextField>(find.byType(TextField).first).controller!.text,
        'Fresh Milk',
      );
      _session.resumeAuthority();
      await tester.pump();
      expect(
        tester
            .widget<AddItemSaveButton>(find.byType(AddItemSaveButton))
            .enabled,
        true,
      );
      expect(creator.requests, isEmpty);
    },
  );
  for (final lost in [false, true]) {
    testWidgets('REAL Add Item refreshes inventory, lost response=$lost', (
      tester,
    ) async {
      final fixture = transport.Fixture();
      addTearDown(fixture.close);
      final engine = journal.FakeTransactionalJournalEngine();
      final store = journal.store(engine);
      final source = _InventorySource();
      const project = HttpsWorkspaceInventory.realProject;
      final result = transport.acknowledgement('create');
      Map<String, dynamic>? original;
      var receiptChecks = 0;
      final delayedReceipt =
          lost && const bool.fromEnvironment('VELORA_TEST_DELAYED_RECEIPT');
      void publishItem() {
        source.item = InventoryItem(
          id: result['itemId'] as String,
          name: 'Fresh Milk',
          category: 'Meat',
          quantity: lost ? 0 : 4,
          unit: 'kg',
          expiryDate: DateTime.utc(2030),
          imageUrl: '',
          createdAt: DateTime.utc(2029),
        );
      }

      fixture.client = transport.FakeClient((sent) async {
        final body =
            jsonDecode((sent as http.Request).body) as Map<String, dynamic>;
        if (sent.url.path == '/inventory/reconcile') {
          expectSync(body, {'operation': 'create', 'request': original});
          receiptChecks++;

          if (delayedReceipt && receiptChecks == 1) {
            return transport.response({'state': 'unknown'});
          }

          publishItem();
          return transport.response({'state': 'committed', 'result': result});
        }
        expect(sent.url.path, '/inventory/create');
        expect(original, isNull);
        original = body;
        expect(body['expectedCafeId'], 'cafe');
        expect(body['expectedMembershipGeneration'], 3);
        expect(body['quantity'], lost ? 0 : 4);
        final key = jsonEncode([
          project,
          'staff',
          'create',
          body['idempotencyKey'],
        ]);
        expect((await store.mutations.read(key) as Map)['state'], 'dispatched');
        if (lost) throw http.ClientException('synthetic lost response');
        publishItem();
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
        final adapter = fixture.realAdapter(journal.store(engine));
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: InventoryPage(
              workspaceSession: workspace,
              repository: WorkspaceInventoryRepository(
                session: workspace,
                dataSource: source,
              ),
              inventoryCreator: adapter,
              movementReader: _InitialStockReader(source),
              activityReader: EmptyHistoryActivityReader(),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      Future<void> addItem() async {
        await tester.tap(find.byType(FloatingActionButton));
        await tester.pumpAndSettle();
        await _fill(tester, quantity: lost ? '0' : '4');
        final save = find.text('Save Item');
        await tester.ensureVisible(save);
        await tester.tap(save);
        await _settleMutation(tester);
      }

      await openInventory(1);
      final before = source.subscriptions;
      await addItem();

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

        // Advance the fake clock in small increments.
        // Flush asynchronous cancellation between increments.
        for (var tick = 0; tick < 240; tick++) {
          await tester.pump(const Duration(milliseconds: 10));

          for (var turn = 0; turn < 3; turn++) {
            await tester.pump();
            await tester.runAsync(() => Future<void>.delayed(Duration.zero));
          }

          if (pendingNote.evaluate().isEmpty) break;
        }

        final journalKey = jsonEncode([
          project,
          'staff',
          'create',
          original!['idempotencyKey'],
        ]);

        final record = await tester.runAsync(
          () => store.mutations.read(journalKey),
        );

        final state = record is Map ? record['state'] : null;

        final hasResult = record is Map && record['result'] != null;

        debugPrint('B78: receipt checks=$receiptChecks');
        debugPrint('B78: journal state=$state');
        debugPrint('B78: journal has result=$hasResult');

        expect(receiptChecks, 2);
        expect(record, isA<Map>());
        expect(state, 'acknowledged');
        expect(hasResult, true);
        await tester.pumpAndSettle();
        expect(pendingNote, findsNothing);
        debugPrint('B78_R7A_ADD_DELAYED_QUALIFIED');

        await tester.pumpAndSettle();
      }

      expect(find.textContaining('Confirmation pending'), findsNothing);
      expect(source.subscriptions, before + 1);
      expect(find.text('Fresh Milk'), findsOneWidget);
      expect(find.byType(AddItemPage), findsNothing);
      expect(fixture.client.requests.map((request) => request.url.path), [
        '/inventory/create',
        if (lost) '/inventory/reconcile',
        if (delayedReceipt) '/inventory/reconcile',
      ]);
      await tester.tap(find.text('Fresh Milk'));
      await tester.pumpAndSettle();
      final history = find.byKey(const ValueKey('open-stock-history'));

      tester
          .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
          .clearSnackBars();

      await tester.pumpAndSettle();

      if (history.evaluate().isEmpty) {
        await tester.scrollUntilVisible(history, 180);
      }

      expect(history, findsOneWidget);

      await tester.ensureVisible(history);
      await tester.pumpAndSettle();

      expect(
        history.hitTestable(),
        findsOneWidget,
        reason: 'Stock History action must be tappable',
      );

      await tester.tap(history);
      await tester.pumpAndSettle();

      expect(
        find.text('Item History'),
        findsOneWidget,
        reason: 'Item History route must actually open',
      );

      final initialMovement = find.byKey(const ValueKey('movement-initial'));

      if (initialMovement.evaluate().isEmpty) {
        await tester.scrollUntilVisible(initialMovement, 180);
      }

      expect(initialMovement, findsOneWidget);
      expect(
        tester.widget<UnifiedItemHistoryRow>(initialMovement).record.kind,
        ItemHistoryKind.initialStock,
      );

      expect(
        find.descendant(of: initialMovement, matching: find.text('Stock In')),
        findsOneWidget,
      );
    });
  }

  testWidgets(
    'verified Add requires an explicit creator before allocating a key',
    (tester) async {
      var keys = 0;
      await tester.pumpWidget(_app(keyFactory: () => 'add-key-${++keys}'));
      await _openAndFill(tester);
      await tester.ensureVisible(find.text('Save Item'));
      await tester.tap(find.text('Save Item'));
      await tester.pump();

      expect(
        find.text('Secure inventory updates are unavailable.'),
        findsOneWidget,
      );
      expect(find.byType(AddItemPage), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(keys, 0);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('unknown HTTPS creation remains unconfirmed without auto-retry', (
    tester,
  ) async {
    var keys = 0;
    final creator = _Creator([
      InventoryHttpsCreateException(
        WorkspaceInventoryCreateFailure.unavailable,
        const InventoryHttpsFailure('unavailable', outcomeUnknown: true),
      ),
    ]);
    await tester.pumpWidget(
      _app(creator: creator, keyFactory: () => 'unknown-add-${++keys}'),
    );
    await _openAndFill(tester);
    await tester.ensureVisible(find.text('Save Item'));
    await tester.tap(find.text('Save Item'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Item creation could not be confirmed'),
      findsOneWidget,
    );
    expect(find.byType(AddItemPage), findsOneWidget);
    expect(creator.requests, hasLength(1));
    expect(keys, 1);
  });

  testWidgets(
    'unverified direct route fails closed without a callable request',
    (tester) async {
      final creator = _Creator(const []);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: AddItemPage(creator: creator),
        ),
      );

      await tester.ensureVisible(find.text('Save Item'));
      await tester.tap(find.text('Save Item'));
      await tester.pump();

      expect(
        find.textContaining('requires a verified workspace'),
        findsOneWidget,
      );
      expect(creator.requests, isEmpty);
    },
  );

  testWidgets(
    'pending submission disables duplicate taps and returns success',
    (tester) async {
      final pending = Completer<WorkspaceInventoryCreateResult>();
      final creator = _Creator([pending.future]);
      await tester.pumpWidget(
        DefaultAssetBundle(
          bundle: _CatalogTestAssetBundle(),
          child: _app(creator: creator, keyFactory: () => 'fixed-request-key'),
        ),
      );
      await _openAndFill(tester);

      await tester.ensureVisible(find.text('Save Item'));
      await tester.tap(find.text('Save Item'));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.tap(find.byType(AddItemSaveButton));
      expect(creator.requests, hasLength(1));

      pending.complete(
        const WorkspaceInventoryCreateResult(itemId: 'item-a', created: true),
      );
      await tester.pumpAndSettle();
      expect(find.text('Open Add Item'), findsOneWidget);
      final request = creator.requests.single;
      expect(
        request.imageUrl,
        'https://velora.invalid/inventory-catalog/v1/fresh-milk',
      );
      expect(request.name, 'Fresh Milk');
      expect(request.category, 'Meat');
      expect(request.quantity, 4);
      expect(request.unit, 'kg');
      expect(request.expiryDate.day, 15);
      expect(request.idempotencyKey, 'fixed-request-key');
    },
  );

  testWidgets('retry keeps its key until the submission changes', (
    tester,
  ) async {
    var keyIndex = 0;
    final creator = _Creator([
      const WorkspaceInventoryCreateException(
        WorkspaceInventoryCreateFailure.unavailable,
      ),
      const WorkspaceInventoryCreateException(
        WorkspaceInventoryCreateFailure.unavailable,
      ),
      const WorkspaceInventoryCreateResult(itemId: 'item-b', created: true),
    ]);
    await tester.pumpWidget(
      _app(
        creator: creator,
        keyFactory: () => 'request-key-${++keyIndex}'.padRight(16, '0'),
      ),
    );
    await _openAndFill(tester);

    await tester.ensureVisible(find.text('Save Item'));
    await tester.tap(find.text('Save Item'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Check your connection'), findsOneWidget);
    tester
        .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
        .clearSnackBars();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save Item'));
    await tester.tap(find.text('Save Item'));
    await tester.pumpAndSettle();
    expect(
      creator.requests[1].idempotencyKey,
      creator.requests[0].idempotencyKey,
    );

    tester
        .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
        .clearSnackBars();
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(1), '5');
    await tester.ensureVisible(find.text('Save Item'));
    await tester.tap(find.text('Save Item'));
    await tester.pumpAndSettle();
    expect(
      creator.requests[2].idempotencyKey,
      isNot(creator.requests[1].idempotencyKey),
    );
    expect(creator.requests[2].quantity, 5);
  });

  testWidgets('permission rejection remains visible and does not pop', (
    tester,
  ) async {
    final creator = _Creator([
      const WorkspaceInventoryCreateException(
        WorkspaceInventoryCreateFailure.permissionDenied,
      ),
    ]);
    await tester.pumpWidget(
      _app(creator: creator, keyFactory: () => 'permission-key-01'),
    );
    await _openAndFill(tester);

    await tester.ensureVisible(find.text('Save Item'));
    await tester.tap(find.text('Save Item'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('do not have permission to add an item'),
      findsOneWidget,
    );
    expect(creator.requests, hasLength(1));
    expect(find.byType(AddItemPage), findsOneWidget);
  });
}
