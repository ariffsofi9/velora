import 'package:velora/screens/suggestions/widgets_suggestions/discover_recipe_thumbnail.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:image/image.dart' as img;
import 'package:velora/logic/inventory_quantity_codec.dart';
import 'package:velora/logic/recipe_stock_preview.dart';

import 'package:velora/models/inventory_item.dart';
import 'package:velora/models/saved_recipe.dart';
import 'package:velora/screens/suggestions/workspace_recipe_details.dart';

import 'workspace_inventory_https_transport_test.dart' show Fixture;
import 'platform_journal_store_test.dart'
    show FakeTransactionalJournalEngine, store;

void main() {
  group('AI Batch 05B Smart Restock', () {
    final target = DateTime.utc(2026, 12, 26);

    InventoryItem milk(int quantity, {DateTime? expiry}) => InventoryItem(
      id: 'milk',
      name: 'Fresh Milk',
      category: 'Dairy',
      quantity: quantity,
      unit: 'L',
      imageUrl: '',
      expiryDate: expiry ?? DateTime.utc(2099),
      createdAt: DateTime.utc(2026),
    );

    SavedRecipeContent recipe(String quantity, String unit) =>
        SavedRecipeContent.menuPreparation('Test Menu', [
          {'itemId': 'milk', 'quantity': quantity, 'unit': unit},
        ]);

    List<({InventoryItem item, int requiredBase, int shortageBase})>? calculate(
      List<({SavedRecipeContent recipe, double demand})> plans,
      InventoryItem item,
    ) => forecastRestockShortages(plans, {'milk': item}, target);

    test('shared ingredient is aggregated before stock subtraction', () {
      final result = calculate([
        (recipe: recipe('200', 'ml'), demand: 20.0),
        (recipe: recipe('0.15', 'L'), demand: 15.0),
      ], milk(5))!;

      expect(result, hasLength(1));
      expect(result.single.requiredBase, 6250);
      expect(result.single.shortageBase, 1250);
    });

    test('sufficient stock produces no shortage', () {
      expect(
        calculate([(recipe: recipe('200', 'ml'), demand: 20.0)], milk(5)),
        isEmpty,
      );
    });

    test('zero stock requires the full forecast quantity', () {
      final result = calculate([
        (recipe: recipe('200', 'ml'), demand: 10.0),
      ], milk(0))!;

      expect(result.single.shortageBase, 2000);
    });

    test('expired stock is not usable on the forecast date', () {
      final result = calculate([
        (recipe: recipe('200', 'ml'), demand: 10.0),
      ], milk(10, expiry: DateTime.utc(2026, 12, 24)))!;

      expect(result.single.shortageBase, 2000);
    });

    test('planning supports demand beyond transaction limit', () {
      final result = calculate([
        (recipe: recipe('200', 'ml'), demand: 50.0),
      ], milk(6))!;

      expect(result.single.shortageBase, 4000);
    });

    test('fractional forecast rounds upward to whole servings', () {
      final result = calculate([
        (recipe: recipe('200', 'ml'), demand: 2.1),
      ], milk(0))!;

      expect(result.single.shortageBase, 600);
    });

    test('incompatible dimensions fail closed', () {
      expect(
        calculate([(recipe: recipe('200', 'g'), demand: 10.0)], milk(5)),
        isNull,
      );
    });

    test('missing inventory fails closed', () {
      expect(
        forecastRestockShortages(
          [(recipe: recipe('200', 'ml'), demand: 10.0)],
          {},
          target,
        ),
        isNull,
      );
    });

    test('invalid forecast fails closed', () {
      for (final demand in [-1.0, double.nan, double.infinity]) {
        expect(
          calculate([(recipe: recipe('200', 'ml'), demand: demand)], milk(5)),
          isNull,
        );
      }
    });

    test('empty and zero demand produce no shortage', () {
      expect(calculate([], milk(0)), isEmpty);

      expect(
        calculate([(recipe: recipe('200', 'ml'), demand: 0.0)], milk(0)),
        isEmpty,
      );
    });

    test('forecast quantity overflow fails closed', () {
      expect(
        calculate([
          (recipe: recipe('200', 'ml'), demand: 9007199254740991.0),
        ], milk(0)),
        isNull,
      );
    });

    test('planning never changes inventory quantity', () {
      final item = milk(2);

      final result = calculate([
        (recipe: recipe('200', 'ml'), demand: 20.0),
      ], item)!;

      expect(result.single.shortageBase, 2000);
      expect(item.quantity, 2);
    });
  });
  group('AI Batch 04B Smart Prepare', () {
    final now = DateTime.utc(2026, 12, 25);

    InventoryItem item(
      String id,
      int quantity,
      String unit, {
      DateTime? expiry,
    }) => InventoryItem(
      id: id,
      name: id,
      category: 'Dry',
      quantity: quantity,
      unit: unit,
      imageUrl: '',
      expiryDate: expiry ?? DateTime.utc(2099),
      createdAt: DateTime.utc(2026),
    );

    SavedRecipeContent recipe() =>
        SavedRecipeContent.menuPreparation('Test Menu', [
          {'itemId': 'milk', 'quantity': '200', 'unit': 'ml'},
          {'itemId': 'flour', 'quantity': '0.1', 'unit': 'kg'},
        ]);

    Map<String, InventoryItem> stock({int milk = 2, int flour = 1500}) => {
      'milk': item('milk', milk, 'L'),
      'flour': item('flour', flour, 'g'),
    };

    test('all ingredients constrain preparation capacity', () {
      expect(recipeServingCapacity(recipe(), stock(), now), 10);
      expect(recipeServingCapacity(recipe(), stock(flour: 500), now), 5);
    });

    test('forecast above stock is capped', () {
      expect(recommendedPreparationServings(18, 10), 10);
    });

    test('forecast below capacity rounds to whole servings', () {
      expect(recommendedPreparationServings(7.2, 10), 8);
    });

    test('zero stock yields zero capacity', () {
      expect(recipeServingCapacity(recipe(), stock(milk: 0), now), 0);
      expect(recommendedPreparationServings(18, 0), 0);
    });

    test('missing or unknown stock fails closed', () {
      expect(recipeServingCapacity(recipe(), null, now), isNull);
      final incomplete = stock()..remove('milk');
      expect(recipeServingCapacity(recipe(), incomplete, now), isNull);
    });

    test('expired stock is excluded', () {
      final expired = stock();
      expired['milk'] = item(
        'milk',
        2,
        'L',
        expiry: DateTime.utc(2026, 12, 24),
      );
      expect(recipeServingCapacity(recipe(), expired, now), isNull);
    });

    test('incompatible ingredient units fail closed', () {
      final incompatible = stock();
      incompatible['milk'] = item('milk', 2, 'kg');
      expect(recipeServingCapacity(recipe(), incompatible, now), isNull);
    });

    test('invalid forecast is not a recommendation', () {
      expect(recommendedPreparationServings(null, 10), isNull);
      expect(recommendedPreparationServings(-1, 10), isNull);
      expect(recommendedPreparationServings(double.nan, 10), isNull);
      expect(recommendedPreparationServings(double.infinity, 10), isNull);
      expect(recommendedPreparationServings(10, null), isNull);
    });

    test('zero forecast produces zero preparation', () {
      expect(recommendedPreparationServings(0, 10), 0);
    });

    test(
      'V45 target-day expiry constrains prepare and restock consistently',
      () {
        final inventory = stock();
        inventory['milk'] = item('milk', 2, 'L', expiry: now);
        final tomorrow = DateTime.utc(2026, 12, 26);
        final content = recipe();

        expect(recipeStockOutPlan(content, inventory, now, 5), isNotNull);
        expect(recipeStockOutPlan(content, inventory, tomorrow, 5), isNull);
        expect(
          recommendedPreparationServings(
            4.2,
            recipeServingCapacity(content, inventory, tomorrow),
          ),
          isNull,
        );

        final shortages = forecastRestockShortages(
          [(recipe: content, demand: 4.2)],
          inventory,
          tomorrow,
        )!;
        expect(shortages.single.item.id, 'milk');
        expect(shortages.single.requiredBase, 1000);
        expect(shortages.single.shortageBase, 1000);
        expect(inventory['milk']!.quantity, 2);
      },
    );

    test('planning does not modify stock or batch readiness', () {
      final inventory = stock();
      final content = recipe();

      expect(recipeServingCapacity(content, inventory, now), 10);
      expect(recipeStockOutPlan(content, inventory, now, 5), isNotNull);
      expect(recipeStockOutPlan(content, inventory, now, 11), isNull);
      expect(inventory['milk']!.quantity, 2);
      expect(inventory['milk']!.unit, 'L');
      expect(inventory['flour']!.quantity, 1500);
    });

    test('planning capacity may exceed transaction portion limit', () {
      final inventory = stock(milk: 10, flour: 10000);
      expect(recipeServingCapacity(recipe(), inventory, now), 50);
      expect(recommendedPreparationServings(35, 50), 35);
    });
  });

  group('Workspace Menu presentation qualification', () {
    Map<String, InventoryItem> stock(int grams) => {
      'flour': InventoryItem(
        id: 'flour',
        name: 'Flour',
        category: 'Dry',
        quantity: grams,
        unit: 'g',
        imageUrl: '',
        expiryDate: DateTime.utc(2099),
        createdAt: DateTime.utc(2026),
      ),
    };

    Map<String, Object?> menu(String? photoId) => {
      'configuration': 'registered',
      'state': 'active',
      'menuId': 'pancakes',
      'cafeId': 'cafe',
      'menuName': 'Pancakes',
      'version': 1,
      'servingYield': 5,
      'photoId': photoId,
      'ingredientRequirements': [
        {'itemId': 'flour', 'quantity': '100', 'unit': 'g'},
      ],
    };

    for (final (locale, width) in [('en', 393.0), ('ms', 1024.0)]) {
      testWidgets(
        'registered menu preparation terminology fits $locale at $width',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = Size(width, 852);
          addTearDown(tester.view.reset);
          final inventory = ValueNotifier<Map<String, InventoryItem>?>(
            stock(500),
          );
          final access = ValueNotifier(true);
          addTearDown(inventory.dispose);
          addTearDown(access.dispose);
          await tester.pumpWidget(
            MaterialApp(
              locale: Locale(locale),
              supportedLocales: const [Locale('en'), Locale('ms')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              home: WorkspaceRecipeDetails.menuPreparation(
                registeredMenu: menu(null),
                selectedPortions: 3,
                inventory: inventory,
                access: access,
                isCurrent: () => true,
              ),
            ),
          );
          await tester.pumpAndSettle();
          final ms = locale == 'ms';
          expect(
            find.text(ms ? 'Butiran Menu' : 'Menu Details'),
            findsOneWidget,
          );
          expect(
            find.text(ms ? 'Tiada gambar menu' : 'No menu photo'),
            findsOneWidget,
          );
          final prepare = find.text(ms ? 'Sediakan' : 'Prepare');
          await tester.scrollUntilVisible(prepare, 150);
          await tester.tap(prepare);
          await tester.pumpAndSettle();
          expect(
            find.text(ms ? 'Sediakan Menu' : 'Prepare Menu'),
            findsOneWidget,
          );
          expect(
            find.byTooltip(ms ? 'Tambah hidangan' : 'Increase portions'),
            findsNothing,
          );
          expect(find.text('3'), findsOneWidget);
          expect(find.textContaining('300 g'), findsWidgets);
          expect(inventory.value!['flour']!.quantity, 500);
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets(
      'registered preparation shows the private photo or the placeholder',
      (tester) async {
        final photos = await DiscoverRecipePhotoCatalog.menuPhotoAssets();
        final legacyId = photos.keys.first;
        final legacyAsset = await DiscoverRecipePhotoCatalog.resolveMenuPhotoId(
          legacyId,
        );
        expect(legacyAsset, isNotNull);
        final privatePhoto = img.encodeJpg(img.Image(width: 256, height: 256));
        final inventory = ValueNotifier<Map<String, InventoryItem>?>(
          stock(500),
        );
        final access = ValueNotifier(true);
        addTearDown(inventory.dispose);
        addTearDown(access.dispose);

        Future<void> show({required bool custom}) async {
          await tester.pumpWidget(
            MaterialApp(
              home: WorkspaceRecipeDetails.menuPreparation(
                registeredMenu: menu(legacyId),
                inventory: inventory,
                access: access,
                isCurrent: () => true,
                menuPhoto: custom ? () async => privatePhoto : null,
              ),
            ),
          );
          await tester.pumpAndSettle();
        }

        final catalogImage = find.byWidgetPredicate(
          (widget) =>
              widget is Image &&
              widget.image is AssetImage &&
              (widget.image as AssetImage).assetName == legacyAsset,
        );
        final thumbnail = find.byWidgetPredicate(
          (widget) => widget is Image && widget.image is MemoryImage,
        );
        await show(custom: false);
        expect(find.text('No menu photo'), findsOneWidget);
        expect(catalogImage, findsNothing);
        await show(custom: true);
        expect(thumbnail, findsOneWidget);
        expect(catalogImage, findsNothing);
        await show(custom: false);
        expect(thumbnail, findsNothing);
        expect(find.text('No menu photo'), findsOneWidget);
      },
    );

    testWidgets('maximum servings follows live verified stock', (tester) async {
      final inventory = ValueNotifier<Map<String, InventoryItem>?>(stock(100));
      final access = ValueNotifier(true);

      addTearDown(inventory.dispose);
      addTearDown(access.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: WorkspaceRecipeDetails.menuPreparation(
            registeredMenu: menu(null),
            inventory: inventory,
            access: access,
            isCurrent: () => true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final label = find.byKey(const ValueKey('menu-maximum-servings'));

      void capacity(String expected) {
        expect(label, findsOneWidget);
        expect(tester.widget<Text>(label).data, expected);
      }

      capacity('Maximum servings: 1');
      expect(find.text('Ready to prepare'), findsNothing);

      for (final entry in {
        400: 4,
        500: 5,
        1000: 10,
        2000: 20,
        3000: 20,
        0: 0,
      }.entries) {
        inventory.value = stock(entry.key);
        await tester.pumpAndSettle();

        capacity('Maximum servings: ${entry.value}');
        expect(inventory.value!['flour']!.quantity, entry.key);
      }

      inventory.value = null;
      await tester.pumpAndSettle();

      capacity('Maximum servings: Unverified');
      expect(find.text('Ready to prepare'), findsNothing);

      access.value = false;
      await tester.pumpAndSettle();

      expect(label, findsNothing);
    });

    testWidgets(
      'Owner Prepare toggles a draft selection and its batch estimate',
      (tester) async {
        final transport = Fixture();
        addTearDown(transport.close);
        final inventory = ValueNotifier<Map<String, InventoryItem>?>(
          stock(500),
        );
        final access = ValueNotifier(true);
        addTearDown(inventory.dispose);
        addTearDown(access.dispose);
        await tester.pumpWidget(
          MaterialApp(
            home: WorkspaceRecipeDetails.menuPreparation(
              registeredMenu: menu(null),
              inventory: inventory,
              access: access,
              isCurrent: () => true,
              cookNow: transport.adapter(
                enableIsolatedRecipeStockOut: true,
                guardedStore: store(FakeTransactionalJournalEngine()),
              ),
              readPreparationCosts: (_) async => {
                'flour': IngredientPurchaseCost.parse({
                  'amountSen': 200,
                  'quantity': '100',
                  'unit': 'g',
                }),
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        final prepare = find.text('Prepare');
        await tester.scrollUntilVisible(prepare, 150);
        await tester.tap(prepare);
        await tester.pumpAndSettle();
        final toggle = find.byKey(
          const ValueKey(('prepare-ingredient', 'flour')),
        );
        await tester.ensureVisible(toggle);
        expect(tester.widget<Checkbox>(toggle).value, isTrue);
        expect(
          find.text('Estimated preparation cost: RM 10.00'),
          findsOneWidget,
        );
        await tester.tap(toggle);
        await tester.pumpAndSettle();
        expect(tester.widget<Checkbox>(toggle).value, isFalse);
        expect(
          find.text('Selected ingredients differ from the standard recipe.'),
          findsOneWidget,
        );
        expect(
          find.text('Estimated preparation cost: Unavailable'),
          findsOneWidget,
        );
        expect(inventory.value!['flour']!.quantity, 500);
      },
    );

    testWidgets('open Menu review hides confirmation after authority loss', (
      tester,
    ) async {
      final inventory = ValueNotifier<Map<String, InventoryItem>?>(stock(500));
      final access = ValueNotifier(true);

      addTearDown(inventory.dispose);
      addTearDown(access.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: WorkspaceRecipeDetails.menuPreparation(
            registeredMenu: menu(null),
            inventory: inventory,
            access: access,
            isCurrent: () => access.value,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final cook = find.text('Prepare');
      await tester.scrollUntilVisible(cook, 200);
      await tester.tap(cook);
      await tester.pumpAndSettle();

      expect(find.text('5\u00d7'), findsOneWidget);
      expect(find.text('Confirm & Prepare'), findsOneWidget);

      access.value = false;
      await tester.pumpAndSettle();

      expect(find.text('Confirm & Prepare'), findsNothing);
      expect(inventory.value!['flour']!.quantity, 500);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();

      expect(find.text('Confirm & Prepare'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('Workspace Menu batch readiness qualification', () {
    Map<String, InventoryItem> stock(int grams) => {
      'flour': InventoryItem(
        id: 'flour',
        name: 'Flour',
        category: 'Dry',
        quantity: grams,
        unit: 'g',
        imageUrl: '',
        expiryDate: DateTime.utc(2099),
        createdAt: DateTime.utc(2026),
      ),
    };

    Future<void> openMenu(
      WidgetTester tester,
      ValueNotifier<Map<String, InventoryItem>?> inventory,
    ) async {
      final access = ValueNotifier(true);

      addTearDown(inventory.dispose);
      addTearDown(access.dispose);

      final details = WorkspaceRecipeDetails.menuPreparation(
        registeredMenu: const {
          'configuration': 'registered',
          'state': 'active',
          'menuId': 'pancakes',
          'cafeId': 'cafe',
          'menuName': 'Pancakes',
          'version': 1,
          'servingYield': 5,
          'ingredientRequirements': [
            {'itemId': 'flour', 'quantity': '100', 'unit': 'g'},
          ],
        },
        inventory: inventory,
        access: access,
        isCurrent: () => true,
      );

      await tester.pumpWidget(MaterialApp(home: details));
      await tester.pumpAndSettle();
    }

    testWidgets('one serving does not qualify a five-serving batch', (
      tester,
    ) async {
      final inventory = ValueNotifier<Map<String, InventoryItem>?>(stock(100));

      await openMenu(tester, inventory);

      expect(find.text('Ready to prepare'), findsNothing);
      expect(find.text('Check ingredients'), findsOneWidget);
      expect(inventory.value!['flour']!.quantity, 100);
    });

    testWidgets('exact full batch qualifies', (tester) async {
      final inventory = ValueNotifier<Map<String, InventoryItem>?>(stock(500));

      await openMenu(tester, inventory);

      expect(find.text('Ready to prepare'), findsOneWidget);
      expect(find.text('Check ingredients'), findsNothing);
      expect(inventory.value!['flour']!.quantity, 500);
    });

    testWidgets('live stock reduction invalidates batch readiness', (
      tester,
    ) async {
      final inventory = ValueNotifier<Map<String, InventoryItem>?>(stock(500));

      await openMenu(tester, inventory);

      expect(find.text('Ready to prepare'), findsOneWidget);

      inventory.value = stock(100);
      await tester.pumpAndSettle();

      expect(find.text('Ready to prepare'), findsNothing);
      expect(find.text('Check ingredients'), findsOneWidget);
      expect(inventory.value!['flour']!.quantity, 100);

      inventory.value = stock(500);
      await tester.pumpAndSettle();

      expect(find.text('Ready to prepare'), findsOneWidget);
      expect(inventory.value!['flour']!.quantity, 500);
    });

    testWidgets('unverified stock cannot qualify batch', (tester) async {
      final inventory = ValueNotifier<Map<String, InventoryItem>?>(null);

      await openMenu(tester, inventory);

      expect(find.text('Ready to prepare'), findsNothing);
      expect(inventory.value, isNull);

      inventory.value = stock(500);
      await tester.pumpAndSettle();

      expect(find.text('Ready to prepare'), findsOneWidget);

      inventory.value = null;
      await tester.pumpAndSettle();

      expect(find.text('Ready to prepare'), findsNothing);
      expect(inventory.value, isNull);
    });
  });

  group('Workspace Menu catalog behavioral qualification', () {
    TestWidgetsFlutterBinding.ensureInitialized();

    test('all 94 catalog IDs resolve to bundled photo paths', () async {
      final photos = await DiscoverRecipePhotoCatalog.menuPhotoAssets();

      expect(photos.length, 94);

      for (final entry in photos.entries) {
        expect(entry.key, isNotEmpty);
        expect(entry.value, startsWith('assets/recipe_catalog/photos/'));

        expect(
          await DiscoverRecipePhotoCatalog.resolveMenuPhotoId(entry.key),
          entry.value,
        );
      }
    });

    test('registered photo identity resolves independently of title', () async {
      final photos = await DiscoverRecipePhotoCatalog.menuPhotoAssets();

      expect(photos.containsKey('spaghetti_carbonara'), isTrue);

      expect(
        await DiscoverRecipePhotoCatalog.resolveMenuPhotoId(
          'spaghetti_carbonara',
        ),
        photos['spaghetti_carbonara'],
      );
    });

    test('unknown photo identity does not fabricate a photo', () async {
      expect(
        await DiscoverRecipePhotoCatalog.resolveMenuPhotoId(
          'unknown_velora_test_photo',
        ),
        isNull,
      );
    });

    test('empty photo identity does not fabricate a photo', () async {
      expect(await DiscoverRecipePhotoCatalog.resolveMenuPhotoId(''), isNull);
    });

    test('known menu title matches canonical photo identity', () async {
      expect(
        await DiscoverRecipePhotoCatalog.matchMenuPhoto('Spaghetti Carbonara', [
          'Spaghetti',
          'Egg',
          'Cheese',
        ]),
        'spaghetti_carbonara',
      );
    });

    test('unknown menu title does not select unrelated photo', () async {
      expect(
        await DiscoverRecipePhotoCatalog.matchMenuPhoto(
          'Unknown Velora Test Dish',
          ['Rice'],
        ),
        isNull,
      );
    });

    test('catalog lookup remains stable across repeated reads', () async {
      final first = await DiscoverRecipePhotoCatalog.menuPhotoAssets();

      final second = await DiscoverRecipePhotoCatalog.menuPhotoAssets();

      expect(second, first);
    });
  });

  testWidgets(
    'menu Cook Now starts at full batch and uses the same custom portion preview',
    (tester) async {
      final inventory = ValueNotifier<Map<String, InventoryItem>?>({
        'flour': InventoryItem(
          id: 'flour',
          name: 'Flour',
          category: 'Dry',
          quantity: 2,
          unit: 'kg',
          imageUrl: '',
          expiryDate: DateTime.utc(2099),
          createdAt: DateTime.utc(2026),
        ),
      });
      final access = ValueNotifier(true);
      addTearDown(inventory.dispose);
      addTearDown(access.dispose);
      final details = WorkspaceRecipeDetails.menuPreparation(
        registeredMenu: const {
          'configuration': 'registered',
          'state': 'active',
          'menuId': 'pancakes',
          'cafeId': 'cafe',
          'menuName': 'Pancakes',
          'version': 1,
          'servingYield': 5,
          'ingredientRequirements': [
            {'itemId': 'flour', 'quantity': '100', 'unit': 'g'},
          ],
        },
        inventory: inventory,
        access: access,
        isCurrent: () => true,
      );
      final now = DateTime.utc(2026, 12, 24);
      expect(
        recipeStockOutPlan(
          details.recipe,
          inventory.value,
          now,
          5,
        )!.ingredients.single['quantity'],
        500,
      );
      expect(
        recipeStockOutPlan(
          details.recipe,
          inventory.value,
          now,
          3,
        )!.ingredients.single['quantity'],
        300,
      );
      await tester.pumpWidget(MaterialApp(home: details));
      await tester.pumpAndSettle();
      final cook = find.text('Prepare');
      await tester.scrollUntilVisible(cook, 200);
      await tester.tap(cook);
      await tester.pumpAndSettle();
      expect(find.text('5\u00d7'), findsOneWidget);
      final decrease = find.byIcon(Icons.remove);
      await tester.tap(decrease);
      await tester.pumpAndSettle();
      await tester.tap(decrease);
      await tester.pumpAndSettle();
      expect(find.text('3\u00d7'), findsOneWidget);
    },
  );

  testWidgets('compatible Flour is ready while deduction stays unavailable', (
    tester,
  ) async {
    final recipe = SavedRecipeContent.parse({
      'title': 'Banana Pancake',
      'steps': ['Mix and cook the batter.'],
      'whyRecommended': 'Uses available flour.',
      'ingredients': [
        {'itemId': 'flour', 'quantity': 100, 'unit': 'g'},
      ],
    });
    final inventory = ValueNotifier<Map<String, InventoryItem>?>({
      'flour': InventoryItem(
        id: 'flour',
        name: 'Flour',
        category: 'Dry',
        quantity: 2,
        unit: 'kg',
        imageUrl: '',
        expiryDate: DateTime.utc(2099),
        createdAt: DateTime.utc(2026),
      ),
    });
    final access = ValueNotifier(true);
    addTearDown(inventory.dispose);
    addTearDown(access.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: WorkspaceRecipeDetails(
          recipe: recipe,
          inventory: inventory,
          access: access,
          isCurrent: () => true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Ready to make'), findsOneWidget);
    final cook = find.text('Cook Now');
    await tester.scrollUntilVisible(cook, 200);
    await tester.tap(cook);
    await tester.pumpAndSettle();
    expect(
      find.text('Stock deduction is currently unavailable.'),
      findsOneWidget,
    );
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Confirm & Cook'),
          )
          .onPressed,
      isNull,
    );
  });

  test('reported four-ingredient drink produces an exact versioned plan', () {
    final now = DateTime.utc(2026, 12, 22, 15, 28);
    const rows = [
      ('espresso', 100, 'ml', 50, 'ml'),
      ('milk', 2500, 'ml', 0.2, 'L'),
      ('banana', 10, 'pcs', 1, 'pcs'),
      ('strawberries', 1700, 'g', 0.1, 'kg'),
    ];
    final recipe = SavedRecipeContent.parse({
      'title': 'Reported recipe fixture',
      'steps': ['Prepare and serve.'],
      'whyRecommended': 'Stock plan regression fixture.',
      'ingredients': [
        for (final row in rows)
          {'itemId': row.$1, 'quantity': row.$4, 'unit': row.$5},
      ],
    });
    final stock = {
      for (final row in rows)
        row.$1: InventoryItem(
          id: row.$1,
          name: row.$1,
          category: 'Food',
          quantity: row.$2,
          unit: row.$3,
          imageUrl: '',
          expiryDate: DateTime.utc(2026, 12, 24),
          createdAt: DateTime.utc(2026, 12, 22),
          version: 2,
        ),
    };
    expect(previewRecipeAvailability(recipe, stock, now).issues, isEmpty);
    final plan = recipeStockOutPlan(recipe, stock, now, 1)!;
    expect(plan.ingredients.map((row) => row['quantity']), [50, 200, 1, 100]);
    expect(plan.ingredients.map((row) => row['unit']), [
      'ml',
      'ml',
      'pcs',
      'g',
    ]);
    expect(plan.ingredients.map((row) => row['expectedVersion']), [2, 2, 2, 2]);
  });

  group('Cook Now real-device quantity regression', () {
    final cases = [
      (10, 'kg', '1', 'kg', 2000, 8000),
      (10, 'L', '0.5', 'L', 1000, 9000),
      (3, 'kg', '0.2', 'kg', 400, 2600),
      (1, 'kg', '0.03', 'kg', 60, 940),
      (500, 'g', '30', 'g', 60, 440),
      (2, 'kg', '0.1', 'kg', 200, 1800),
      (2510, 'ml', '0.1', 'L', 200, 2310),
    ];

    for (final entry in cases) {
      test('${entry.$3} ${entry.$4} at 2x', () {
        final plan = InventoryQuantityCodec.planRecipeDeduction(
          stockQuantity: entry.$1,
          stockUnit: entry.$2,
          requiredQuantity: entry.$3,
          requiredUnit: entry.$4,
          portions: 2,
        );

        expect(plan.deductedBase, entry.$5);
        expect(plan.remainingBase, entry.$6);
      });
    }

    for (final portions in [1, 2, 10, 20]) {
      test('reject fractional ml at ${portions}x without rounding', () {
        expect(
          () => InventoryQuantityCodec.planRecipeDeduction(
            stockQuantity: 2510,
            stockUnit: 'ml',
            requiredQuantity: '0.1',
            requiredUnit: 'ml',
            portions: portions,
          ),
          throwsFormatException,
        );
      });
    }

    test('reported Flour and Salad balances use exact base quantities', () {
      for (final entry in [
        (2, 'kg', '100', 'g', 1900),
        (1150, 'g', '200', 'g', 950),
        (1, 'pcs', '1', 'pcs', 0),
        (379, 'g', '5', 'g', 374),
      ]) {
        final plan = InventoryQuantityCodec.planRecipeDeduction(
          stockQuantity: entry.$1,
          stockUnit: entry.$2,
          requiredQuantity: entry.$3,
          requiredUnit: entry.$4,
        );
        expect(plan.remainingBase, entry.$5);
      }
    });

    test('normalize fractional kg deduction exactly', () {
      final plan = InventoryQuantityCodec.planRecipeDeduction(
        stockQuantity: 3,
        stockUnit: 'kg',
        requiredQuantity: '0.2',
        requiredUnit: 'kg',
      );

      expect(plan.quantity, 2800);
      expect(plan.unit, 'g');
    });

    test('retain whole litre storage when possible', () {
      final plan = InventoryQuantityCodec.planRecipeDeduction(
        stockQuantity: 10,
        stockUnit: 'L',
        requiredQuantity: '0.5',
        requiredUnit: 'L',
        portions: 2,
      );

      expect(plan.quantity, 9);
      expect(plan.unit, 'L');
    });

    test('reject insufficient stock', () {
      expect(
        () => InventoryQuantityCodec.planRecipeDeduction(
          stockQuantity: 100,
          stockUnit: 'g',
          requiredQuantity: '0.2',
          requiredUnit: 'kg',
        ),
        throwsFormatException,
      );
    });

    test('reject incompatible units', () {
      expect(
        () => InventoryQuantityCodec.planRecipeDeduction(
          stockQuantity: 100,
          stockUnit: 'ml',
          requiredQuantity: '50',
          requiredUnit: 'g',
        ),
        throwsFormatException,
      );
    });

    test('reject fractional pieces', () {
      expect(
        () => InventoryQuantityCodec.recipeRequirementBase('0.5', 'pcs', 2),
        throwsFormatException,
      );
    });

    test('reject invalid serving multiplier', () {
      for (final portions in [0, 21]) {
        expect(
          () =>
              InventoryQuantityCodec.recipeRequirementBase('1', 'kg', portions),
          throwsFormatException,
        );
      }
    });
  });
}
