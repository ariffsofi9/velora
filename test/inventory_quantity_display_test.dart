import 'package:flutter_test/flutter_test.dart';
import 'package:velora/logic/inventory_quantity_display.dart';

void main() {
  final cases = <(Object?, Object?, String)>[
    (0, 'ml', '0 ml'),
    (1, 'ml', '1 ml'),
    (500, 'ml', '500 ml'),
    (999, 'ml', '999 ml'),
    (1000, 'ml', '1 L'),
    (1001, 'ml', '1.001 L'),
    (1010, 'ml', '1.01 L'),
    (1100, 'ml', '1.1 L'),
    (1500, 'ml', '1.5 L'),
    (4510, 'ml', '4.51 L'),
    (6510, 'ml', '6.51 L'),
    (10000, 'ml', '10 L'),
    (0, 'g', '0 g'),
    (750, 'g', '750 g'),
    (999, 'g', '999 g'),
    (1000, 'g', '1 kg'),
    (1001, 'g', '1.001 kg'),
    (1250, 'g', '1.25 kg'),
    (2500, 'g', '2.5 kg'),
    (2, 'kg', '2 kg'),
    (3, 'L', '3 L'),
    (20, 'pcs', '20 pcs'),
    (1500, 'pcs', '1500 pcs'),
    (-1, 'g', '-1 g'),
    (1.5, 'kg', '1.5 kg'),
    ('1500', 'ml', '1500 ml'),
    (1000, 'unknown', '1000 unknown'),
    (9007199254740991, 'ml', '9007199254740.991 L'),
  ];

  for (final (quantity, unit, expected) in cases) {
    test('$quantity $unit displays as $expected', () {
      expect(inventoryQuantityDisplay(quantity, unit), expected);
    });
  }

  test('master repair exact balance and base display', () {
    expect(inventoryQuantityDisplay(4510, 'ml'), '4.51 L');
    expect(inventoryQuantityDisplay(2000, 'ml'), '2 L');
    expect(inventoryQuantityDisplay(6510, 'ml'), '6.51 L');
    expect(inventoryQuantityDisplay(1250, 'g'), '1.25 kg');
    expect(inventoryQuantityDisplay(1250, 'ml'), '1.25 L');
    expect(inventoryQuantityDisplay(750, 'g'), '750 g');
    expect(inventoryQuantityDisplay(999, 'ml'), '999 ml');
    expect(inventoryQuantityDisplay(1000, 'ml'), '1 L');
    expect(inventoryQuantityDisplay(1001, 'ml'), '1.001 L');
    expect(inventoryQuantityDisplay(20, 'pcs'), '20 pcs');

    expect(inventoryBaseQuantityDisplay(500, 'kg'), '500 g');
    expect(inventoryBaseQuantityDisplay(1000, 'kg'), '1 kg');
    expect(inventoryBaseQuantityDisplay(1001, 'kg'), '1.001 kg');
    expect(inventoryBaseQuantityDisplay(400, 'L'), '400 ml');
    expect(inventoryBaseQuantityDisplay(4510, 'L'), '4.51 L');
    expect(inventoryBaseQuantityDisplay(20, 'pcs'), '20 pcs');
    expect(inventoryBaseQuantityDisplay(0, 'kg'), '0 g');
    expect(inventoryBaseQuantityDisplay(0, 'L'), '0 ml');
  });
}
