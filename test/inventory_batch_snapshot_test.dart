import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:velora/logic/inventory_batch_policy.dart';
import 'package:velora/logic/inventory_batch_snapshot.dart';
import 'package:velora/logic/inventory_business_date.dart';

void main() {
  final beforeMidnight = DateTime.utc(2026, 12, 8, 15, 59, 59);
  final midnight = DateTime.utc(2026, 12, 8, 16);
  final expiry = DateTime.utc(2026, 12, 8);

  InventoryBatch batch(String id, int quantity, DateTime? date) =>
      InventoryBatch(
        id: id,
        unit: BatchUnit.gram,
        quantity: quantity,
        expiryDate: date,
        receivedAt: DateTime.utc(2026, 12, 1),
      );

  InventoryBatchSnapshot snapshot() => InventoryBatchSnapshot(
    itemId: 'flour',
    displayUnit: 'kg',
    version: 1,
    batches: [
      batch('first', 1500, expiry),
      batch('second', 2500, DateTime.utc(2026, 12, 10)),
      batch('unknown', 500, null),
    ],
  );

  test('Malaysia date before midnight', () {
    expect(InventoryBusinessDate.at(beforeMidnight), expiry);
  });

  test('Malaysia date at midnight', () {
    expect(InventoryBusinessDate.at(midnight), DateTime.utc(2026, 12, 9));
  });

  test('expiry remains usable throughout expiry day', () {
    expect(InventoryBusinessDate.isExpired(expiry, beforeMidnight), isFalse);
  });

  test('expiry changes at Malaysia midnight', () {
    expect(InventoryBusinessDate.isExpired(expiry, midnight), isTrue);
  });

  test('Malaysia year rollover', () {
    expect(
      InventoryBusinessDate.at(DateTime.utc(2026, 12, 31, 16)),
      DateTime.utc(2027, 1, 1),
    );
  });

  test('physical stock includes unknown and expired', () {
    expect(snapshot().physicalStock, 4500);
  });

  test('usable stock excludes unknown', () {
    expect(snapshot().usableStockAt(beforeMidnight), 4000);
  });

  test('usable stock excludes expired', () {
    expect(snapshot().usableStockAt(midnight), 2500);
  });

  test('unavailable stock is separately calculated', () {
    expect(snapshot().unavailableStockAt(midnight), 2000);
  });

  test('fractional display is exact', () {
    expect(snapshot().physicalDisplay, '4.5');
    expect(snapshot().usableDisplayAt(midnight), '2.5');
  });

  test('JSON persistence round trip', () {
    final original = snapshot();
    final decoded = InventoryBatchSnapshot.fromMap(
      Map<String, Object?>.from(
        jsonDecode(jsonEncode(original.toMap())) as Map,
      ),
    );

    expect(decoded.toMap(), original.toMap());
  });

  test('unknown expiry survives round trip', () {
    final restored = InventoryBatchSnapshot.fromMap(snapshot().toMap());
    expect(restored.batches.last.expiryDate, isNull);
  });

  test('incorrect aggregate is rejected', () {
    final data = snapshot().toMap();
    data['physicalBaseQuantity'] = 1;

    expect(() => InventoryBatchSnapshot.fromMap(data), throwsFormatException);
  });

  test('unsupported schema is rejected', () {
    final data = snapshot().toMap();
    data['schemaVersion'] = 1;

    expect(() => InventoryBatchSnapshot.fromMap(data), throwsFormatException);
  });

  test('stock in creates a separate batch', () {
    final original = snapshot();
    final result = original.stockIn(
      incoming: batch('delivery', 750, expiry),
      expectedVersion: 1,
    );

    expect(result.batches.length, 4);
    expect(result.physicalStock, 5250);
    expect(result.version, 2);
    expect(original.physicalStock, 4500);
  });

  test('fractional stock out follows FEFO', () {
    final result = snapshot().stockOut(
      quantity: '1.75',
      expectedVersion: 1,
      instant: beforeMidnight,
    );

    expect(result.batches.first.quantity, 0);
    expect(result.batches[1].quantity, 2250);
    expect(result.physicalStock, 2750);
    expect(result.version, 2);
  });

  test('stock out rejects stale version', () {
    expect(
      () => snapshot().stockOut(
        quantity: '1',
        expectedVersion: 2,
        instant: midnight,
      ),
      throwsStateError,
    );
  });

  test('stock out rejects insufficient usable stock', () {
    expect(
      () => snapshot().stockOut(
        quantity: '3',
        expectedVersion: 1,
        instant: midnight,
      ),
      throwsStateError,
    );
  });

  test('expired disposal requires a reason', () {
    expect(
      () => snapshot().disposeExpired(
        batchId: 'first',
        quantity: '1',
        reason: ' ',
        expectedVersion: 1,
        instant: midnight,
      ),
      throwsArgumentError,
    );
  });

  test('expired disposal conserves usable stock', () {
    final result = snapshot().disposeExpired(
      batchId: 'first',
      quantity: '1',
      reason: 'Expired ingredient',
      expectedVersion: 1,
      instant: midnight,
    );

    expect(result.physicalStock, 3500);
    expect(result.usableStockAt(midnight), 2500);
    expect(result.version, 2);
  });

  test('snapshot batches are immutable', () {
    expect(() => snapshot().batches.clear(), throwsUnsupportedError);
  });
}
