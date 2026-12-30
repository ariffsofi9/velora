import 'package:flutter_test/flutter_test.dart';
import 'package:velora/logic/inventory_batch_policy.dart';
import 'package:velora/logic/inventory_quantity_codec.dart';
import 'package:velora/models/inventory_item.dart';

void main() {
  test(
    'equivalent purchase rates produce the same ingredient profit and margin',
    () {
      const requirement = (
        itemId: 'coffee',
        quantity: '18',
        unit: 'g',
        stockUnit: 'g',
      );
      for (final (amount, quantity, unit) in [
        (8000, '1', 'kg'),
        (4000, '0.5', 'kg'),
        (4000, '500', 'g'),
      ]) {
        final cost = estimateMenuIngredientCost(
          requirements: [requirement],
          rates: {
            'coffee': IngredientPurchaseCost.parse({
              'amountSen': amount,
              'quantity': quantity,
              'unit': unit,
            }),
          },
          yield: 1,
        );
        expect(cost, (batchSen: 144, perServingSen: 144));
        final profit = 750 - cost!.perServingSen;
        expect(profit, 606);
        expect(menuGrossMarginLabel(profit, 750), '80.80%');
        expect(menuGrossMarginLabel(profit, 0), isNull);
      }
    },
  );

  test(
    'menu costing converts litres, kilograms and pieces with exact rounding',
    () {
      IngredientPurchaseCost rate(int amount, String quantity, String unit) =>
          IngredientPurchaseCost.parse({
            'amountSen': amount,
            'quantity': quantity,
            'unit': unit,
          });
      const milk = (
        itemId: 'milk',
        quantity: '200',
        unit: 'ml',
        stockUnit: 'L',
      );
      const flour = (
        itemId: 'flour',
        quantity: '100',
        unit: 'g',
        stockUnit: 'kg',
      );
      const egg = (itemId: 'egg', quantity: '1', unit: 'pcs', stockUnit: 'pcs');
      final rates = {
        'milk': rate(700, '1', 'L'),
        'flour': rate(500, '1', 'kg'),
        'egg': rate(1500, '30', 'pcs'),
      };
      expect(
        estimateMenuIngredientCost(
          requirements: [milk],
          rates: rates,
          yield: 1,
        ),
        (perServingSen: 140, batchSen: 140),
      );
      expect(
        estimateMenuIngredientCost(
          requirements: [milk, flour, egg],
          rates: rates,
          yield: 4,
        ),
        (perServingSen: 240, batchSen: 960),
      );
      expect(
        estimateMenuIngredientCost(
          requirements: [egg],
          rates: {'egg': rate(1, '2', 'pcs')},
          yield: 3,
        ),
        (perServingSen: 1, batchSen: 2),
      );
      expect(
        estimateMenuIngredientCost(
          requirements: [milk],
          rates: {'milk': rate(0, '1', 'L')},
          yield: 1,
        ),
        (perServingSen: 0, batchSen: 0),
      );
      expect(
        estimateMenuIngredientCost(
          requirements: [milk],
          rates: {'milk': rate(100, '1', 'kg')},
          yield: 1,
        ),
        isNull,
      );
      expect(
        estimateMenuIngredientCost(
          requirements: [milk, egg],
          rates: {'milk': rates['milk']!},
          yield: 1,
        ),
        isNull,
      );
      expect(() => rate(-1, '1', 'kg'), throwsFormatException);
      expect(() => rate(100, '0', 'kg'), throwsFormatException);
      expect(() => rate(100, '1', 'oz'), throwsFormatException);
      expect(() => rate(100000001, '1', 'kg'), throwsFormatException);
      expect(menuGrossMarginLabel(150, 450), '33.33%');
      expect(menuGrossMarginLabel(-150, 450), '-33.33%');
      expect(menuGrossMarginLabel(-150, 0), isNull);
    },
  );

  test('Recipe multiplication rejects unsafe totals before multiplying', () {
    final safeHalf = InventoryBatch.maxQuantity ~/ 2;
    expect(
      InventoryQuantityCodec.recipeRequirementBase('$safeHalf', 'pcs', 2),
      safeHalf * 2,
    );
    expect(
      () => InventoryQuantityCodec.recipeRequirementBase(
        '${safeHalf + 1}',
        'pcs',
        2,
      ),
      throwsFormatException,
    );
  });

  group('Cook Now exact deduction planner', () {
    final cases = [
      (2, 'kg', '0.5', 'kg', 1, 1500, 'g'),
      (3, 'kg', '300', 'g', 1, 2700, 'g'),
      (2, 'L', '250', 'ml', 1, 1750, 'ml'),
      (3, 'kg', '1', 'kg', 1, 2, 'kg'),
      (500, 'g', '0.1', 'kg', 1, 400, 'g'),
      (500, 'ml', '0.2', 'L', 1, 300, 'ml'),
      (10, 'pcs', '3', 'pcs', 1, 7, 'pcs'),
      (2, 'kg', '250', 'g', 3, 1250, 'g'),
      (2, 'kg', '500', 'g', 4, 0, 'kg'),
      (1, 'L', '0.125', 'L', 2, 750, 'ml'),
      (2, 'kg', '0.125', 'kg', 2, 1750, 'g'),
    ];

    for (final entry in cases) {
      test('${entry.$1} ${entry.$2} minus '
          '${entry.$3} ${entry.$4} x${entry.$5}', () {
        final result = InventoryQuantityCodec.planRecipeDeduction(
          stockQuantity: entry.$1,
          stockUnit: entry.$2,
          requiredQuantity: entry.$3,
          requiredUnit: entry.$4,
          portions: entry.$5,
        );

        expect(result.quantity, entry.$6);
        expect(result.unit, entry.$7);

        expect(result.previousBase - result.deductedBase, result.remainingBase);

        expect(
          InventoryQuantityCodec.fromLegacyQuantity(
            result.quantity,
            result.unit,
          ),
          result.remainingBase,
        );
      });
    }

    final invalid = [
      (1, 'kg', '1500', 'g', 1),
      (2, 'kg', '250', 'ml', 1),
      (5, 'pcs', '0.5', 'pcs', 1),
      (2, 'kg', '0.0001', 'kg', 1),
      (2, 'kg', '0', 'g', 1),
      (2, 'kg', '-100', 'g', 1),
      (2, 'kg', '100', 'g', 0),
      (2, 'kg', '100', 'g', 21),
      (-1, 'kg', '100', 'g', 1),
      (1, 'kg', '600', 'g', 2),
    ];

    for (final entry in invalid) {
      test('reject ${entry.$1} ${entry.$2}, '
          '${entry.$3} ${entry.$4} x${entry.$5}', () {
        expect(
          () => InventoryQuantityCodec.planRecipeDeduction(
            stockQuantity: entry.$1,
            stockUnit: entry.$2,
            requiredQuantity: entry.$3,
            requiredUnit: entry.$4,
            portions: entry.$5,
          ),
          throwsA(isA<FormatException>()),
        );
      });
    }
  });

  test('kilograms convert exactly to grams', () {
    expect(InventoryQuantityCodec.parse('1.25', 'kg'), 1250);
    expect(InventoryQuantityCodec.parse('0.001', 'kg'), 1);
  });

  test('litres convert exactly to millilitres', () {
    expect(InventoryQuantityCodec.parse('0.125', 'L'), 125);
    expect(InventoryQuantityCodec.parse('2.5', 'L'), 2500);
  });

  test('base units remain unchanged', () {
    expect(InventoryQuantityCodec.parse('500', 'g'), 500);
    expect(InventoryQuantityCodec.parse('250', 'ml'), 250);
    expect(InventoryQuantityCodec.parse('12', 'pcs'), 12);
  });

  test('zero and trailing decimal zeros are supported', () {
    expect(InventoryQuantityCodec.parse('0', 'kg'), 0);
    expect(InventoryQuantityCodec.parse('1.2500', 'kg'), 1250);
    expect(InventoryQuantityCodec.parse('12.00', 'pcs'), 12);
  });

  test('unsupported precision is rejected without rounding', () {
    for (final unit in ['kg', 'L']) {
      expect(
        () => InventoryQuantityCodec.parse('0.0001', unit),
        throwsFormatException,
      );
    }

    for (final unit in ['g', 'ml', 'pcs']) {
      expect(
        () => InventoryQuantityCodec.parse('1.5', unit),
        throwsFormatException,
      );
    }
  });

  test('invalid quantity syntax is rejected', () {
    for (final input in [
      '',
      '-1',
      '+1',
      '1e3',
      'NaN',
      'Infinity',
      '1,5',
      '1,000',
      '1.2.3',
    ]) {
      expect(
        () => InventoryQuantityCodec.parse(input, 'kg'),
        throwsFormatException,
      );
    }
  });

  test('unsupported units are rejected', () {
    expect(
      () => InventoryQuantityCodec.parse('1', 'box'),
      throwsFormatException,
    );
  });

  test('unsafe quantity is rejected', () {
    expect(
      () => InventoryQuantityCodec.parse('9007199254740992', 'pcs'),
      throwsFormatException,
    );

    expect(
      () => InventoryQuantityCodec.parse('9007199254740.992', 'kg'),
      throwsFormatException,
    );
  });

  test('maximum safe quantity remains exact', () {
    expect(
      InventoryQuantityCodec.parse('9007199254740.991', 'kg'),
      InventoryBatch.maxQuantity,
    );
  });

  test('display formatting removes unnecessary zeros', () {
    expect(InventoryQuantityCodec.format(1250, 'kg'), '1.25');
    expect(InventoryQuantityCodec.format(1000, 'L'), '1');
    expect(InventoryQuantityCodec.format(125, 'L'), '0.125');
    expect(InventoryQuantityCodec.format(12, 'pcs'), '12');
  });

  test('quantity round trip remains exact', () {
    for (final unit in ['kg', 'g', 'L', 'ml', 'pcs']) {
      for (final value in [
        0,
        1,
        125,
        999,
        1000,
        1250,
        InventoryBatch.maxQuantity,
      ]) {
        expect(
          InventoryQuantityCodec.parse(
            InventoryQuantityCodec.format(value, unit),
            unit,
          ),
          value,
        );
      }
    }
  });

  test('legacy integer quantities preserve original units', () {
    expect(InventoryQuantityCodec.fromLegacyQuantity(2, 'kg'), 2000);
    expect(InventoryQuantityCodec.fromLegacyQuantity(2, 'pcs'), 2);
  });

  InventoryItem legacyItem({DateTime? expiry, bool archived = false}) {
    return InventoryItem(
      id: 'milk',
      name: 'Fresh Milk',
      category: 'Dairy',
      quantity: 2,
      unit: 'L',
      expiryDate: expiry ?? DateTime.utc(2026, 12, 15),
      imageUrl: '',
      createdAt: DateTime.utc(2026, 12, 1),
      lifecycleState: archived
          ? InventoryLifecycleState.archived
          : InventoryLifecycleState.active,
    );
  }

  test('legacy preview does not mutate original item', () {
    final item = legacyItem();
    final batch = LegacyInventoryBatchAdapter.preview(item);

    expect(batch.id, item.id);
    expect(batch.quantity, 2000);
    expect(batch.unit, BatchUnit.millilitre);
    expect(batch.expiryDate, item.expiryDate);
    expect(item.quantity, 2);
    expect(item.unit, 'L');
    expect(item.version, 1);
  });

  test('archived legacy items are rejected', () {
    expect(
      () => LegacyInventoryBatchAdapter.preview(legacyItem(archived: true)),
      throwsStateError,
    );
  });

  test('ambiguous local expiry is rejected', () {
    expect(
      () => LegacyInventoryBatchAdapter.preview(
        legacyItem(expiry: DateTime(2026, 12, 15)),
      ),
      throwsFormatException,
    );
  });

  test('non-midnight expiry requires qualification', () {
    expect(
      () => LegacyInventoryBatchAdapter.preview(
        legacyItem(expiry: DateTime.utc(2026, 12, 15, 12)),
      ),
      throwsArgumentError,
    );
  });
}
