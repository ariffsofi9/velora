enum BatchUnit { gram, millilitre, piece }

class InventoryBatch {
  static const maxQuantity = 9007199254740991;

  final String id;
  final BatchUnit unit;
  final int quantity;
  final DateTime? expiryDate;
  final DateTime receivedAt;

  InventoryBatch({
    required this.id,
    required this.unit,
    required this.quantity,
    required this.expiryDate,
    required this.receivedAt,
  }) {
    if (id.isEmpty || id.trim() != id || id.contains('/') || id.length > 128) {
      throw ArgumentError('Invalid batch identity.');
    }

    if (quantity < 0 || quantity > maxQuantity) {
      throw ArgumentError('Invalid batch quantity.');
    }

    if (expiryDate != null) {
      validateDate(expiryDate!);
    }
  }

  static void validateDate(DateTime date) {
    if (date.year < 1 ||
        date.year > 9999 ||
        date != DateTime.utc(date.year, date.month, date.day)) {
      throw ArgumentError('Expected UTC calendar date.');
    }
  }

  bool isUsable(DateTime businessDate) {
    validateDate(businessDate);
    return quantity > 0 &&
        expiryDate != null &&
        !expiryDate!.isBefore(businessDate);
  }
}

class BatchDeduction {
  final String batchId;
  final int quantity;

  const BatchDeduction(this.batchId, this.quantity);
}

class InventoryBatchPolicy {
  static List<InventoryBatch> _validate(Iterable<InventoryBatch> batches) {
    final result = batches.toList(growable: false);
    final ids = <String>{};
    BatchUnit? unit;
    var total = 0;

    for (final batch in result) {
      if (!ids.add(batch.id)) {
        throw ArgumentError('Duplicate batch identity.');
      }

      unit ??= batch.unit;
      if (unit != batch.unit) {
        throw ArgumentError('Mixed batch units.');
      }

      if (batch.quantity > InventoryBatch.maxQuantity - total) {
        throw ArgumentError('Batch total exceeds supported range.');
      }

      total += batch.quantity;
    }

    return result;
  }

  static int physicalStock(Iterable<InventoryBatch> batches) {
    return _validate(
      batches,
    ).fold<int>(0, (total, batch) => total + batch.quantity);
  }

  static int usableStock(
    Iterable<InventoryBatch> batches,
    DateTime businessDate,
  ) {
    InventoryBatch.validateDate(businessDate);

    return _validate(batches)
        .where((batch) => batch.isUsable(businessDate))
        .fold<int>(0, (total, batch) => total + batch.quantity);
  }

  static List<BatchDeduction> planDeduction({
    required Iterable<InventoryBatch> batches,
    required int quantity,
    required DateTime businessDate,
  }) {
    InventoryBatch.validateDate(businessDate);

    if (quantity <= 0 || quantity > InventoryBatch.maxQuantity) {
      throw ArgumentError('Invalid deduction quantity.');
    }

    final eligible = _validate(
      batches,
    ).where((batch) => batch.isUsable(businessDate)).toList();

    eligible.sort((a, b) {
      final expiry = a.expiryDate!.compareTo(b.expiryDate!);
      if (expiry != 0) return expiry;

      final received = a.receivedAt.compareTo(b.receivedAt);
      if (received != 0) return received;

      return a.id.compareTo(b.id);
    });

    final available = eligible.fold<int>(
      0,
      (total, batch) => total + batch.quantity,
    );

    if (available < quantity) {
      throw StateError('Insufficient usable stock.');
    }

    var remaining = quantity;
    final result = <BatchDeduction>[];

    for (final batch in eligible) {
      if (remaining == 0) break;

      final amount = remaining < batch.quantity ? remaining : batch.quantity;

      result.add(BatchDeduction(batch.id, amount));
      remaining -= amount;
    }

    return List.unmodifiable(result);
  }
}
