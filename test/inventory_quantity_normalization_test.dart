import 'package:flutter_test/flutter_test.dart';
import 'package:velora/logic/inventory_quantity_codec.dart';

void main() {
  final cases = [
    ('1.5', 'kg', 1500, 'g'),
    ('0.25', 'kg', 250, 'g'),
    ('0.001', 'kg', 1, 'g'),
    ('2.5', 'L', 2500, 'ml'),
    ('0.5', 'L', 500, 'ml'),
    ('0.001', 'L', 1, 'ml'),
    ('2', 'kg', 2, 'kg'),
    ('2.000', 'kg', 2, 'kg'),
    ('5', 'L', 5, 'L'),
    ('250', 'g', 250, 'g'),
    ('500', 'ml', 500, 'ml'),
    ('10', 'pcs', 10, 'pcs'),
    ('0', 'kg', 0, 'kg'),
    ('0', 'pcs', 0, 'pcs'),
  ];

  for (final entry in cases) {
    test('Normalizes ${entry.$1} ${entry.$2} exactly', () {
      final result = InventoryQuantityCodec.normalizeNewQuantity(
        entry.$1,
        entry.$2,
      );

      expect(result.quantity, entry.$3);
      expect(result.unit, entry.$4);

      expect(
        InventoryQuantityCodec.fromLegacyQuantity(result.quantity, result.unit),
        InventoryQuantityCodec.parse(entry.$1, entry.$2),
      );
    });
  }

  final invalid = [
    ('1.5', 'pcs'),
    ('0.5', 'g'),
    ('0.5', 'ml'),
    ('0.0001', 'kg'),
    ('0.0001', 'L'),
    ('-1', 'kg'),
    ('NaN', 'kg'),
    ('Infinity', 'L'),
    ('1e3', 'g'),
    ('', 'kg'),
    ('1', 'unsupported'),
    ('9007199254740992', 'pcs'),
  ];

  for (final entry in invalid) {
    test('Rejects ${entry.$1} ${entry.$2}', () {
      expect(
        () => InventoryQuantityCodec.normalizeNewQuantity(entry.$1, entry.$2),
        throwsFormatException,
      );
    });
  }

  test('Does not reinterpret existing legacy quantities', () {
    expect(InventoryQuantityCodec.fromLegacyQuantity(2, 'kg'), 2000);

    expect(InventoryQuantityCodec.fromLegacyQuantity(2, 'g'), 2);
  });
}
