import 'package:flutter_test/flutter_test.dart';
import 'package:velora/logic/inventory_quantity_codec.dart';

void main() {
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
