import 'package:flutter_test/flutter_test.dart';
import 'package:velora/logic/inventory_batch_policy.dart';

void main() {
  final today = DateTime.utc(2026, 12, 8);

  InventoryBatch batch(
    String id,
    int quantity,
    int? expiry, {
    int received = 1,
    BatchUnit unit = BatchUnit.millilitre,
  }) {
    return InventoryBatch(
      id: id,
      unit: unit,
      quantity: quantity,
      expiryDate: expiry == null ? null : DateTime.utc(2026, 12, expiry),
      receivedAt: DateTime.utc(2026, 12, received),
    );
  }

  test('physical stock includes expired and unknown stock', () {
    final batches = [
      batch('expired', 2000, 7),
      batch('soon', 3000, 10),
      batch('fresh', 5000, 15),
      batch('unknown', 1000, null),
    ];

    expect(InventoryBatchPolicy.physicalStock(batches), 11000);
    expect(InventoryBatchPolicy.usableStock(batches, today), 8000);
  });

  test('expiry today remains usable', () {
    expect(batch('today', 1000, 8).isUsable(today), isTrue);
  });

  test('expired and unknown expiry are excluded', () {
    expect(batch('expired', 1000, 7).isUsable(today), isFalse);
    expect(batch('unknown', 1000, null).isUsable(today), isFalse);
  });

  test('FEFO splits deduction across eligible batches', () {
    final batches = [
      batch('fresh', 5000, 15),
      batch('expired', 2000, 7),
      batch('soon', 3000, 10),
    ];

    final result = InventoryBatchPolicy.planDeduction(
      batches: batches,
      quantity: 4000,
      businessDate: today,
    );

    expect(result.map((e) => e.batchId), ['soon', 'fresh']);
    expect(result.map((e) => e.quantity), [3000, 1000]);
    expect(InventoryBatchPolicy.physicalStock(batches), 10000);
  });

  test('same expiry prioritizes earliest receipt', () {
    final result = InventoryBatchPolicy.planDeduction(
      batches: [
        batch('later', 1000, 15, received: 3),
        batch('earlier', 1000, 15, received: 1),
      ],
      quantity: 500,
      businessDate: today,
    );

    expect(result.single.batchId, 'earlier');
  });

  test('same expiry and receipt use deterministic identity order', () {
    final result = InventoryBatchPolicy.planDeduction(
      batches: [batch('b', 1000, 15), batch('a', 1000, 15)],
      quantity: 500,
      businessDate: today,
    );

    expect(result.single.batchId, 'a');
  });

  test('insufficient usable stock rejects entire deduction', () {
    final batches = [batch('expired', 5000, 7), batch('fresh', 1000, 15)];

    expect(
      () => InventoryBatchPolicy.planDeduction(
        batches: batches,
        quantity: 2000,
        businessDate: today,
      ),
      throwsStateError,
    );

    expect(InventoryBatchPolicy.physicalStock(batches), 6000);
  });

  test('fractional litres use exact integer millilitres', () {
    final result = InventoryBatchPolicy.planDeduction(
      batches: [batch('milk', 1500, 15)],
      quantity: 250,
      businessDate: today,
    );

    expect(result.single.quantity, 250);
  });

  test('duplicate identities rejected', () {
    expect(
      () => InventoryBatchPolicy.physicalStock([
        batch('a', 1000, 15),
        batch('a', 1000, 15),
      ]),
      throwsArgumentError,
    );
  });

  test('mixed units rejected', () {
    expect(
      () => InventoryBatchPolicy.physicalStock([
        batch('a', 1000, 15),
        batch('b', 1000, 15, unit: BatchUnit.gram),
      ]),
      throwsArgumentError,
    );
  });

  test('negative quantities rejected', () {
    expect(() => batch('a', -1, 15), throwsArgumentError);
  });

  test('invalid identities rejected', () {
    expect(() => batch('a/b', 1, 15), throwsArgumentError);
  });

  test('unsafe aggregate quantities rejected', () {
    expect(
      () => InventoryBatchPolicy.physicalStock([
        batch('a', InventoryBatch.maxQuantity, 15),
        batch('b', 1, 15),
      ]),
      throwsArgumentError,
    );
  });

  test('non-calendar business timestamp rejected', () {
    expect(
      () => InventoryBatchPolicy.usableStock([
        batch('a', 1000, 15),
      ], DateTime.utc(2026, 12, 8, 12)),
      throwsArgumentError,
    );
  });

  test('zero deduction rejected', () {
    expect(
      () => InventoryBatchPolicy.planDeduction(
        batches: [batch('a', 1000, 15)],
        quantity: 0,
        businessDate: today,
      ),
      throwsArgumentError,
    );
  });
}
