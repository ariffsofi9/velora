import 'package:flutter_test/flutter_test.dart';

import 'package:velora/models/recipe_history.dart';

const now = 1796515200000;
const retention = 30 * 24 * 60 * 60 * 1000;

Map<String, Object?> entry({
  int index = 0,
  int generatedAt = now,
  bool canPrepare = true,
  List<String> missing = const [],
}) => {
  'id': index.toRadixString(16).padLeft(64, '0'),
  'generatedAt': generatedAt,
  'provider': 'gemini',
  'recipe': {
    'title': 'Rice bowl',
    'whyRecommended': 'Uses available ingredients',
    'ingredients': [
      {'itemId': 'rice', 'quantity': 1, 'unit': 'kg'},
    ],
    'steps': ['Cook rice'],
  },
  'availability': {
    'canPrepare': canPrepare,
    'missingIngredients': missing,
    'checkedAt': now,
  },
};

Map<String, Object?> history(List<Object?> entries, {String cafeId = 'cafe'}) =>
    {'schemaVersion': 1, 'cafeId': cafeId, 'entries': entries};

RecipeHistory parse(Object? value) =>
    RecipeHistory.parse(value, expectedCafeId: 'cafe');

void main() {
  test('parses a reusable recipe', () {
    final result = parse(history([entry()]));

    expect(result.entries.single.recipe.title, 'Rice bowl');
    expect(result.entries.single.provider, 'gemini');
    expect(result.entries.single.canPrepare, isTrue);
  });

  test('supports empty history', () {
    expect(parse(history([])).entries, isEmpty);
  });

  test('supports 50 distinct recipes', () {
    final result = parse(
      history([for (var i = 0; i < 50; i++) entry(index: i)]),
    );

    expect(result.entries.length, 50);
  });

  test('rejects history beyond 50 recipes', () {
    expect(
      () => parse(history([for (var i = 0; i < 51; i++) entry(index: i)])),
      throwsFormatException,
    );
  });

  test('rejects another workspace', () {
    expect(() => parse(history([], cafeId: 'other')), throwsFormatException);
  });

  test('rejects duplicate recipe IDs', () {
    expect(() => parse(history([entry(), entry()])), throwsFormatException);
  });

  test('supports unavailable ingredients', () {
    final result = parse(
      history([
        entry(canPrepare: false, missing: ['rice']),
      ]),
    );

    expect(result.entries.single.canPrepare, isFalse);
    expect(result.entries.single.missingIngredients, ['rice']);
  });

  for (final declared in [
    [
      {'name': 'Ginger', 'quantity': 25, 'unit': 'g'},
    ],
    [
      {'name': 'Ginger', 'quantity': 25, 'unit': 'g'},
      {'name': 'Oil', 'quantity': 0.125, 'unit': 'L'},
    ],
  ]) {
    test(
      'history preserves ${declared.length} declared missing ingredients',
      () {
        Map<String, Object?> withAvailability(bool canPrepare) {
          final input = entry(canPrepare: canPrepare);
          final recipe = input['recipe']! as Map<String, Object?>;
          return {
            ...input,
            'recipe': {...recipe, 'missingIngredients': declared},
          };
        }

        final parsed = parse(history([withAvailability(false)])).entries.single;
        expect(parsed.canPrepare, isFalse);
        expect(parsed.missingIngredients, isEmpty);
        expect(parsed.recipe.toJson()['missingIngredients'], declared);
        expect(
          () => parse(history([withAvailability(true)])),
          throwsFormatException,
        );
      },
    );
  }

  test('rejects inconsistent availability', () {
    expect(
      () => parse(
        history([
          entry(canPrepare: true, missing: ['rice']),
        ]),
      ),
      throwsFormatException,
    );
  });

  test('rejects expired history', () {
    expect(
      () => parse(history([entry(generatedAt: now - retention)])),
      throwsFormatException,
    );
  });

  test('accepts history immediately before expiry', () {
    final result = parse(history([entry(generatedAt: now - retention + 1)]));

    expect(result.entries.length, 1);
  });

  test('rejects future generation time', () {
    expect(
      () => parse(history([entry(generatedAt: now + 1)])),
      throwsFormatException,
    );
  });
}
