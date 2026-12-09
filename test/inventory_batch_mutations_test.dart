import 'package:flutter_test/flutter_test.dart';
import 'package:velora/logic/inventory_batch_policy.dart';
import 'package:velora/logic/inventory_batch_mutations.dart';

void main() {
  final today = DateTime.utc(2026, 12, 8);

  InventoryBatch batch(
    String id,
    int quantity,
    int? expiry, {
    BatchUnit unit = BatchUnit.millilitre,
  }) {
    return InventoryBatch(
      id: id,
      unit: unit,
      quantity: quantity,
      expiryDate: expiry == null ? null : DateTime.utc(2026, 12, expiry),
      receivedAt: DateTime.utc(2026, 12, 1),
    );
  }

  List<InventoryBatch> original() => [
    batch('expired', 2000, 7),
    batch('soon', 3000, 10),
    batch('fresh', 5000, 15),
  ];

  test('stock in creates a separate batch', () {
    final current = original();

    final result = InventoryBatchMutations.stockIn(
      batches: current,
      incoming: batch('new', 1500, 20),
      expectedUnit: BatchUnit.millilitre,
    );

    expect(result.batches.length, 4);
    expect(result.physicalBefore, 10000);
    expect(result.physicalAfter, 11500);
    expect(current.length, 3);
    expect(result.kind, BatchMutationKind.stockIn);
  });

  test('stock in rejects duplicate batch identities', () {
    expect(
      () => InventoryBatchMutations.stockIn(
        batches: original(),
        incoming: batch('fresh', 1000, 20),
        expectedUnit: BatchUnit.millilitre,
      ),
      throwsStateError,
    );
  });

  test('stock in rejects zero quantity', () {
    expect(
      () => InventoryBatchMutations.stockIn(
        batches: original(),
        incoming: batch('new', 0, 20),
        expectedUnit: BatchUnit.millilitre,
      ),
      throwsArgumentError,
    );
  });

  test('stock in rejects incompatible units', () {
    expect(
      () => InventoryBatchMutations.stockIn(
        batches: original(),
        incoming: batch('new', 1000, 20, unit: BatchUnit.gram),
        expectedUnit: BatchUnit.millilitre,
      ),
      throwsArgumentError,
    );
  });

  test('empty inventory still enforces expected unit', () {
    expect(
      () => InventoryBatchMutations.stockIn(
        batches: [],
        incoming: batch('new', 1000, 20),
        expectedUnit: BatchUnit.gram,
      ),
      throwsArgumentError,
    );
  });

  test('stock out applies FEFO without modifying input', () {
    final current = original();

    final result = InventoryBatchMutations.stockOut(
      batches: current,
      quantity: 4000,
      businessDate: today,
    );

    expect(result.batches.map((b) => b.quantity), [2000, 0, 4000]);

    expect(result.deductions.map((d) => d.batchId), ['soon', 'fresh']);

    expect(result.physicalAfter, 6000);

    expect(InventoryBatchPolicy.usableStock(result.batches, today), 4000);

    expect(current.map((b) => b.quantity), [2000, 3000, 5000]);
  });

  test('stock out supports partial batch consumption', () {
    final result = InventoryBatchMutations.stockOut(
      batches: original(),
      quantity: 250,
      businessDate: today,
    );

    expect(result.batches[1].quantity, 2750);
    expect(result.deductions.single.quantity, 250);
  });

  test('insufficient usable stock rejects whole mutation', () {
    final current = original();

    expect(
      () => InventoryBatchMutations.stockOut(
        batches: current,
        quantity: 8001,
        businessDate: today,
      ),
      throwsStateError,
    );

    expect(InventoryBatchPolicy.physicalStock(current), 10000);
  });

  test('unknown expiry is not consumed', () {
    final result = InventoryBatchMutations.stockOut(
      batches: [batch('unknown', 5000, null), batch('known', 1000, 15)],
      quantity: 500,
      businessDate: today,
    );

    expect(result.batches.first.quantity, 5000);
    expect(result.batches.last.quantity, 500);
  });

  test('expired disposal reduces physical stock only', () {
    final result = InventoryBatchMutations.disposeExpired(
      batches: original(),
      batchId: 'expired',
      quantity: 2000,
      businessDate: today,
    );

    expect(result.physicalAfter, 8000);
    expect(result.batches.first.quantity, 0);

    expect(InventoryBatchPolicy.usableStock(result.batches, today), 8000);

    expect(result.kind, BatchMutationKind.expiredDisposal);
  });

  test('partial disposal preserves remaining expired stock', () {
    final result = InventoryBatchMutations.disposeExpired(
      batches: original(),
      batchId: 'expired',
      quantity: 500,
      businessDate: today,
    );

    expect(result.batches.first.quantity, 1500);
    expect(result.physicalAfter, 9500);
  });

  test('disposal rejects fresh and unknown expiry batches', () {
    for (final expiry in [8, 15, null]) {
      expect(
        () => InventoryBatchMutations.disposeExpired(
          batches: [batch('item', 1000, expiry)],
          batchId: 'item',
          quantity: 500,
          businessDate: today,
        ),
        throwsStateError,
      );
    }
  });

  test('disposal rejects excessive quantity', () {
    expect(
      () => InventoryBatchMutations.disposeExpired(
        batches: original(),
        batchId: 'expired',
        quantity: 2001,
        businessDate: today,
      ),
      throwsStateError,
    );
  });

  test('disposal rejects missing batch identity', () {
    expect(
      () => InventoryBatchMutations.disposeExpired(
        batches: original(),
        batchId: 'missing',
        quantity: 100,
        businessDate: today,
      ),
      throwsStateError,
    );
  });

  test('mutation result collections are immutable', () {
    final result = InventoryBatchMutations.stockOut(
      batches: original(),
      quantity: 500,
      businessDate: today,
    );

    expect(() => result.batches.clear(), throwsUnsupportedError);
    expect(() => result.deductions.clear(), throwsUnsupportedError);
  });

  test('sequential operations conserve total stock', () {
    final added = InventoryBatchMutations.stockIn(
      batches: original(),
      incoming: batch('new', 1500, 20),
      expectedUnit: BatchUnit.millilitre,
    );

    final consumed = InventoryBatchMutations.stockOut(
      batches: added.batches,
      quantity: 4250,
      businessDate: today,
    );

    final disposed = InventoryBatchMutations.disposeExpired(
      batches: consumed.batches,
      batchId: 'expired',
      quantity: 1000,
      businessDate: today,
    );

    expect(disposed.physicalAfter, 6250);
    expect(InventoryBatchPolicy.usableStock(disposed.batches, today), 5250);
  });
}
