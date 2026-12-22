import 'package:flutter_test/flutter_test.dart';
import 'package:velora/models/inventory_item.dart';
import 'package:velora/models/saved_recipe.dart';
import 'package:velora/logic/recipe_stock_preview.dart';

void main() {
  final now = DateTime.utc(2026, 12, 11);

  InventoryItem stock(int quantity, String unit, {bool expired = false}) {
    return InventoryItem(
      id: 'ingredient-1',
      name: 'Test ingredient',
      category: 'Other',
      quantity: quantity,
      unit: unit,
      imageUrl: '',
      expiryDate: now.add(Duration(days: expired ? -2 : 7)),
      createdAt: now,
    );
  }

  SavedRecipeIngredient ingredient(num quantity, String unit) {
    return SavedRecipeContent.parse({
      'title': 'Test recipe',
      'steps': ['Prepare and cook the ingredient.'],
      'whyRecommended': 'Uses available ingredients.',
      'ingredients': [
        {'itemId': 'ingredient-1', 'quantity': quantity, 'unit': unit},
      ],
    }).ingredients.single;
  }

  test(
    'classified seasonings are required and optional rows never enter deduction',
    () {
      final base = {
        'title': 'Test recipe',
        'steps': ['Cook.'],
        'whyRecommended': 'Uses stock.',
        'ingredients': [ingredient(0.125, 'kg').toJson()],
        'classification': {
          'version': 1,
          'seasonings': <int>[],
          'optionalIngredients': [
            {'name': 'Lime', 'quantity': 1, 'unit': 'pcs'},
            {'name': 'Mint', 'quantity': 2, 'unit': 'g'},
            {'name': 'Sesame', 'quantity': 1, 'unit': 'g'},
          ],
        },
      };
      final item = stock(1, 'kg');
      final inventory = {item.id: item};
      final recipe = SavedRecipeContent.parse(base);
      expect(recipe.classification!.optionalIngredients, hasLength(3));
      expect(
        SavedRecipeContent.parse(recipe.toJson()).toJson(),
        recipe.toJson(),
      );
      expect(previewRecipeAvailability(recipe, inventory, now).issues, isEmpty);
      expect(
        recipeStockOutPlan(recipe, inventory, now, 1)!.ingredients,
        hasLength(1),
      );
      final withSalt = SavedRecipeContent.parse({
        ...base,
        'missingIngredients': [
          {'name': 'Salt', 'quantity': 2, 'unit': 'g'},
        ],
        'classification': {
          ...base['classification'] as Map,
          'seasonings': [1],
        },
      });
      expect(
        previewRecipeAvailability(withSalt, inventory, now).issues,
        contains(RecipeAvailability.missing),
      );
      expect(recipeStockOutPlan(withSalt, inventory, now, 1), isNull);
      final salt = InventoryItem(
        id: 'salt',
        name: 'Salt',
        category: 'Other',
        quantity: 200,
        unit: 'g',
        imageUrl: '',
        expiryDate: now.add(const Duration(days: 7)),
        createdAt: now,
      );
      final matched = SavedRecipeContent.parse({
        ...base,
        'ingredients': [
          ingredient(0.125, 'kg').toJson(),
          {'itemId': salt.id, 'quantity': 2, 'unit': 'g'},
        ],
        'classification': {
          ...base['classification'] as Map,
          'seasonings': [1],
        },
      });
      final available = {...inventory, salt.id: salt};
      expect(
        previewRecipeAvailability(matched, available, now).issues,
        isEmpty,
      );
      final plan = recipeStockOutPlan(matched, available, now, 1)!;
      expect(plan.ingredients.map((row) => row['itemId']), [item.id, salt.id]);
      expect(plan.requirements.last, {'quantity': '2', 'unit': 'g'});
      expect(
        () => SavedRecipeContent.parse({
          ...base,
          'classification': {
            ...base['classification'] as Map,
            'optionalIngredients': List.filled(4, {
              'name': 'Mint',
              'quantity': 2,
              'unit': 'g',
            }),
          },
        }),
        throwsFormatException,
      );
    },
  );

  test(
    'Cook Now only plans verified, sufficient stock and scales exact units',
    () {
      final recipe = SavedRecipeContent.parse({
        'title': 'Test recipe',
        'steps': ['Cook.'],
        'whyRecommended': 'Uses stock.',
        'ingredients': [ingredient(0.125, 'kg').toJson()],
      });
      final item = stock(1, 'kg');
      final inventory = {item.id: item};
      final plan = recipeStockOutPlan(recipe, inventory, now, 2)!;
      expect(plan.ingredients, [
        {'itemId': item.id, 'expectedVersion': 1, 'quantity': 250, 'unit': 'g'},
      ]);
      expect(plan.requirements, [
        {'quantity': '0.125', 'unit': 'kg'},
      ]);
      expect(
        recipeStockOutPlan(
          recipe,
          inventory,
          now,
          8,
        )!.ingredients.single['unit'],
        'kg',
      );
      expect(recipeStockOutPlan(recipe, inventory, now, 9), isNull);
      expect(recipeStockOutPlan(recipe, inventory, now, 21), isNull);
      expect(recipeStockOutPlan(recipe, null, now, 1), isNull);
      expect(
        recipeStockOutPlan(
          recipe,
          {item.id: stock(1, 'kg', expired: true)},
          now,
          1,
        ),
        isNull,
      );
    },
  );

  test(
    'Declared ingredients resolve only against a unique valid exact name',
    () {
      final input = SavedRecipeContent.parse({
        'title': 'Test recipe',
        'steps': ['Cook.'],
        'whyRecommended': 'Uses stock.',
        'ingredients': [ingredient(1, 'pcs').toJson()],
        'missingIngredients': [
          {'name': 'Ginger Root', 'quantity': 0.2, 'unit': 'kg'},
          {'name': 'Oil', 'quantity': 100, 'unit': 'ml'},
        ],
      });
      final original = input.toJson();
      InventoryItem item(
        String id,
        String name,
        int quantity,
        String unit, {
        DateTime? expiry,
      }) => InventoryItem(
        id: id,
        name: name,
        category: 'Other',
        quantity: quantity,
        unit: unit,
        imageUrl: '',
        expiryDate: expiry ?? now.add(const Duration(days: 1)),
        createdAt: now,
      );

      final known = stock(2, 'pcs');
      final ginger = item('ginger', 'GINGER  Root', 500, 'g');
      final oil = item('oil', 'Oil', 1, 'L');
      final available = {known.id: known, ginger.id: ginger, oil.id: oil};
      final complete = previewRecipeAvailability(input, available, now);
      expect(complete.issues, isEmpty);
      expect(
        complete.declaredIngredients.values,
        everyElement(RecipeAvailability.available),
      );
      expect(complete.nearExpiry, isTrue);
      expect(input.toJson(), original);

      final cases = [
        (
          item('ginger', 'Fresh Ginger Root', 500, 'g'),
          RecipeAvailability.missing,
        ),
        (
          item('ginger', 'Ginger Root', 199, 'g'),
          RecipeAvailability.insufficient,
        ),
        (
          item('ginger', 'Ginger Root', 500, 'ml'),
          RecipeAvailability.unsupported,
        ),
        (
          item(
            'ginger',
            'Ginger Root',
            500,
            'g',
            expiry: now.subtract(const Duration(days: 1)),
          ),
          RecipeAvailability.expired,
        ),
        (
          item(
            'ginger',
            'Ginger Root',
            500,
            'g',
            expiry: now.add(const Duration(hours: 1)),
          ),
          RecipeAvailability.unsupported,
        ),
      ];
      for (final (replacement, expected) in cases) {
        expect(
          previewRecipeAvailability(input, {
            ...available,
            ginger.id: replacement,
          }, now).declaredIngredients['Ginger Root'],
          expected,
        );
      }
      final duplicate = item('other-ginger', 'Ginger Root', 500, 'g');
      final ambiguous = previewRecipeAvailability(input, {
        ...available,
        duplicate.id: duplicate,
      }, now);
      expect(
        ambiguous.declaredIngredients['Ginger Root'],
        RecipeAvailability.missing,
      );
      expect(ambiguous.issues, contains(RecipeAvailability.missing));
      final absent = previewRecipeAvailability(input, {known.id: known}, now);
      expect(absent.issues, {RecipeAvailability.missing});
      final reserved = item(known.id, 'Ginger Root', 500, 'g');
      expect(
        previewRecipeAvailability(input, {
          known.id: reserved,
        }, now).declaredIngredients['Ginger Root'],
        RecipeAvailability.missing,
      );
      expect(previewRecipeAvailability(input, null, now).issues, {
        RecipeAvailability.unknown,
      });
    },
  );

  group('Discover exact stock availability', () {
    final cases = [
      (2, 'kg', 0.2, 'kg', '1.8 kg'),
      (3, 'kg', 300, 'g', '2.7 kg'),
      (2, 'L', 250, 'ml', '1.75 L'),
      (500, 'g', 0.1, 'kg', '400 g'),
      (500, 'ml', 0.2, 'L', '300 ml'),
      (30, 'pcs', 3, 'pcs', '27 pcs'),
      (1, 'kg', 1000, 'g', '0 g'),
      (1, 'L', 1000, 'ml', '0 ml'),
    ];

    for (final entry in cases) {
      test('${entry.$1} ${entry.$2} minus '
          '${entry.$3} ${entry.$4}', () {
        final item = stock(entry.$1, entry.$2);

        final row = checkRecipeStock(
          ingredient(entry.$3, entry.$4),
          {item.id: item},
          now,
          availabilityOnly: true,
        );

        expect(row.status, RecipeAvailability.available);
        expect(row.remaining, entry.$5);
      });
    }

    test('Insufficient stock remains insufficient', () {
      final item = stock(100, 'g');

      final row = checkRecipeStock(
        ingredient(0.2, 'kg'),
        {item.id: item},
        now,
        availabilityOnly: true,
      );

      expect(row.status, RecipeAvailability.insufficient);
      expect(row.shortage, '100 g');
    });

    test('Expired stock cannot become available', () {
      final item = stock(2, 'kg', expired: true);

      final row = checkRecipeStock(
        ingredient(0.2, 'kg'),
        {item.id: item},
        now,
        availabilityOnly: true,
      );

      expect(row.status, RecipeAvailability.expired);
    });

    test('Missing inventory identity stays missing', () {
      final row = checkRecipeStock(
        ingredient(1, 'pcs'),
        {},
        now,
        availabilityOnly: true,
      );

      expect(row.status, RecipeAvailability.missing);
    });

    test('Unknown inventory stays unknown', () {
      final row = checkRecipeStock(
        ingredient(1, 'pcs'),
        null,
        now,
        availabilityOnly: true,
      );

      expect(row.status, RecipeAvailability.unknown);
    });

    test('Incompatible mass and volume remain unsupported', () {
      final item = stock(2, 'kg');

      final row = checkRecipeStock(
        ingredient(250, 'ml'),
        {item.id: item},
        now,
        availabilityOnly: true,
      );

      expect(row.status, RecipeAvailability.unsupported);
    });

    test('Strict existing deduction guard remains unchanged', () {
      final item = stock(2, 'kg');

      final row = checkRecipeStock(ingredient(0.2, 'kg'), {item.id: item}, now);

      expect(row.status, RecipeAvailability.unsupported);
    });

    test(
      'Preview rejects invalid portions before reporting stock availability',
      () {
        final item = stock(25, 'pcs');
        for (final portions in [-1, 0, 21]) {
          final row = checkRecipeStock(
            ingredient(1, 'pcs'),
            {item.id: item},
            now,
            portions: portions,
            availabilityOnly: true,
          );
          expect(row.status, RecipeAvailability.unsupported);
          expect(row.remaining, isNull);
        }
      },
    );

    test('A stock map key cannot substitute a different item identity', () {
      final original = stock(2, 'pcs');
      final other = InventoryItem(
        id: 'another-id',
        name: original.name,
        category: original.category,
        quantity: original.quantity,
        unit: original.unit,
        imageUrl: '',
        expiryDate: original.expiryDate,
        createdAt: original.createdAt,
      );
      final row = checkRecipeStock(ingredient(1, 'pcs'), {
        original.id: other,
      }, now);
      expect(row.status, RecipeAvailability.missing);
      expect(row.item, isNull);
      expect(row.remaining, isNull);
    });

    test('Multiple portions use exact quantities', () {
      final item = stock(2, 'kg');

      final row = checkRecipeStock(
        ingredient(0.2, 'kg'),
        {item.id: item},
        now,
        portions: 3,
        availabilityOnly: true,
      );

      expect(row.status, RecipeAvailability.available);
      expect(row.required, '600 g');
      expect(row.remaining, '1.4 kg');
    });

    test('Multiple portions detect insufficient stock', () {
      final item = stock(500, 'g');

      final row = checkRecipeStock(
        ingredient(0.2, 'kg'),
        {item.id: item},
        now,
        portions: 3,
        availabilityOnly: true,
      );

      expect(row.status, RecipeAvailability.insufficient);
      expect(row.shortage, '100 g');
    });
  });
}
