import 'package:flutter_test/flutter_test.dart';
import 'package:velora/models/saved_recipe.dart';

Map<String, Object?> recipe() => {
  'title': 'Chicken Curry',
  'ingredients': [
    {'itemId': 'chicken', 'quantity': 1, 'unit': 'kg'},
  ],
  'steps': ['Cook chicken.'],
  'whyRecommended': 'Uses available chicken.',
};

Map<String, Object?> missing(String name, num quantity, String unit) => {
  'name': name,
  'quantity': quantity,
  'unit': unit,
};

void main() {
  test('Legacy recipe serialization is unchanged', () {
    final original = recipe();
    final parsed = SavedRecipeContent.parse(original);
    expect(parsed.missingIngredients, isEmpty);
    expect(parsed.toJson(), original);
  });

  test('Empty optional field preserves legacy shape', () {
    final parsed = SavedRecipeContent.parse({
      ...recipe(),
      'missingIngredients': [],
    });
    expect(parsed.toJson(), recipe());
  });

  test('Two missing ingredients survive round trip', () {
    final input = {
      ...recipe(),
      'missingIngredients': [
        missing('Ginger', 50, 'g'),
        missing('Sesame Oil', 0.1, 'L'),
      ],
    };

    final parsed = SavedRecipeContent.parse(input);
    expect(parsed.missingIngredients.length, 2);
    expect(parsed.toJson(), input);
    expect(SavedRecipeContent.parse(parsed.toJson()).toJson(), input);
  });

  test('Three missing ingredients are rejected', () {
    expect(
      () => SavedRecipeContent.parse({
        ...recipe(),
        'missingIngredients': [
          missing('Ginger', 50, 'g'),
          missing('Oil', 100, 'ml'),
          missing('Egg', 1, 'pcs'),
        ],
      }),
      throwsA(isA<FormatException>()),
    );
  });

  test('Duplicate missing names are rejected', () {
    expect(
      () => SavedRecipeContent.parse({
        ...recipe(),
        'missingIngredients': [
          missing('Ginger', 50, 'g'),
          missing('ginger', 100, 'g'),
        ],
      }),
      throwsA(isA<FormatException>()),
    );
  });

  test('Fake inventory ID field is rejected', () {
    expect(
      () => SavedRecipeContent.parse({
        ...recipe(),
        'missingIngredients': [
          {...missing('Ginger', 50, 'g'), 'itemId': 'fake'},
        ],
      }),
      throwsA(isA<FormatException>()),
    );
  });

  for (final invalid in [
    missing('Egg', 0.5, 'pcs'),
    missing('Oil', 0.0001, 'L'),
    missing('Ginger', -1, 'g'),
    missing('Ginger', 0, 'g'),
    missing('Oil', 1, 'cup'),
    missing('', 1, 'kg'),
    missing(' Ginger ', 1, 'kg'),
  ]) {
    test('Reject invalid missing ingredient $invalid', () {
      expect(
        () => SavedRecipeContent.parse({
          ...recipe(),
          'missingIngredients': [invalid],
        }),
        throwsA(isA<FormatException>()),
      );
    });
  }

  test('Missing ingredients cannot replace all inventory ingredients', () {
    expect(
      () => SavedRecipeContent.parse({
        ...recipe(),
        'ingredients': [],
        'missingIngredients': [missing('Ginger', 50, 'g')],
      }),
      throwsA(isA<FormatException>()),
    );
  });
}
