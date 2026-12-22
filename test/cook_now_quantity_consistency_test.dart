import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:velora/logic/inventory_quantity_codec.dart';
import 'package:velora/logic/recipe_stock_preview.dart';

import 'package:velora/models/inventory_item.dart';
import 'package:velora/models/saved_recipe.dart';
import 'package:velora/screens/suggestions/workspace_recipe_details.dart';

void main() {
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
    expect(plan.ingredients.map((row) => row['unit']), ['ml', 'ml', 'pcs', 'g']);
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
