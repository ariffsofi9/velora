import 'inventory_batch_policy.dart';

enum BatchMutationKind { stockIn, stockOut, expiredDisposal }

class BatchMutationResult {
  final BatchMutationKind kind;
  final List<InventoryBatch> batches;
  final List<BatchDeduction> deductions;
  final int physicalBefore;
  final int physicalAfter;

  BatchMutationResult._({
    required this.kind,
    required Iterable<InventoryBatch> batches,
    required Iterable<BatchDeduction> deductions,
    required this.physicalBefore,
    required this.physicalAfter,
  }) : batches = List.unmodifiable(batches),
       deductions = List.unmodifiable(deductions);
}

class InventoryBatchMutations {
  static InventoryBatch _withQuantity(InventoryBatch batch, int quantity) {
    return InventoryBatch(
      id: batch.id,
      unit: batch.unit,
      quantity: quantity,
      expiryDate: batch.expiryDate,
      receivedAt: batch.receivedAt,
    );
  }

  static BatchMutationResult stockIn({
    required Iterable<InventoryBatch> batches,
    required InventoryBatch incoming,
    required BatchUnit expectedUnit,
  }) {
    final current = batches.toList(growable: false);
    final before = InventoryBatchPolicy.physicalStock(current);

    if (incoming.quantity <= 0) {
      throw ArgumentError('Incoming quantity must be positive.');
    }

    if (incoming.unit != expectedUnit ||
        current.any((batch) => batch.unit != expectedUnit)) {
      throw ArgumentError('Inventory unit mismatch.');
    }

    if (current.any((batch) => batch.id == incoming.id)) {
      throw StateError('Batch identity already exists.');
    }

    final updated = [...current, incoming];
    final after = InventoryBatchPolicy.physicalStock(updated);

    if (after - before != incoming.quantity) {
      throw StateError('Stock conservation failure.');
    }

    return BatchMutationResult._(
      kind: BatchMutationKind.stockIn,
      batches: updated,
      deductions: const [],
      physicalBefore: before,
      physicalAfter: after,
    );
  }

  static BatchMutationResult stockOut({
    required Iterable<InventoryBatch> batches,
    required int quantity,
    required DateTime businessDate,
  }) {
    final current = batches.toList(growable: false);

    final deductions = InventoryBatchPolicy.planDeduction(
      batches: current,
      quantity: quantity,
      businessDate: businessDate,
    );

    return _applyDeduction(
      batches: current,
      deductions: deductions,
      quantity: quantity,
      kind: BatchMutationKind.stockOut,
    );
  }

  static BatchMutationResult disposeExpired({
    required Iterable<InventoryBatch> batches,
    required String batchId,
    required int quantity,
    required DateTime businessDate,
  }) {
    InventoryBatch.validateDate(businessDate);

    final current = batches.toList(growable: false);
    InventoryBatchPolicy.physicalStock(current);

    if (quantity <= 0) {
      throw ArgumentError('Disposal quantity must be positive.');
    }

    final matches = current.where((batch) => batch.id == batchId);

    if (matches.isEmpty) {
      throw StateError('Batch not found.');
    }

    final batch = matches.single;
    final expiry = batch.expiryDate;

    if (expiry == null || !expiry.isBefore(businessDate)) {
      throw StateError('Batch is not confirmed expired.');
    }

    if (quantity > batch.quantity) {
      throw StateError('Insufficient batch quantity.');
    }

    return _applyDeduction(
      batches: current,
      deductions: [BatchDeduction(batchId, quantity)],
      quantity: quantity,
      kind: BatchMutationKind.expiredDisposal,
    );
  }

  static BatchMutationResult _applyDeduction({
    required List<InventoryBatch> batches,
    required List<BatchDeduction> deductions,
    required int quantity,
    required BatchMutationKind kind,
  }) {
    final before = InventoryBatchPolicy.physicalStock(batches);

    final amounts = {
      for (final deduction in deductions) deduction.batchId: deduction.quantity,
    };

    if (amounts.length != deductions.length) {
      throw StateError('Duplicate deduction identity.');
    }

    final updated = batches
        .map((batch) {
          final amount = amounts.remove(batch.id) ?? 0;

          if (amount < 0 || amount > batch.quantity) {
            throw StateError('Invalid batch deduction.');
          }

          return amount == 0
              ? batch
              : _withQuantity(batch, batch.quantity - amount);
        })
        .toList(growable: false);

    if (amounts.isNotEmpty) {
      throw StateError('Unknown deduction batch.');
    }

    final after = InventoryBatchPolicy.physicalStock(updated);

    if (before - after != quantity) {
      throw StateError('Stock conservation failure.');
    }

    return BatchMutationResult._(
      kind: kind,
      batches: updated,
      deductions: deductions,
      physicalBefore: before,
      physicalAfter: after,
    );
  }
}
