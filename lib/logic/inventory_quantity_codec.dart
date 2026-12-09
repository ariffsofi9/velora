import '../models/inventory_item.dart';
import 'inventory_batch_policy.dart';

class InventoryQuantityCodec {
  /// Normalize new fractional stock without changing legacy records.
  /// Integer quantities retain their original storage unit.
  static ({int quantity, String unit}) normalizeNewQuantity(
    String input,
    String unit,
  ) {
    final base = parse(input, unit);
    final factor = scale(unit);

    if (base % factor == 0) {
      return (quantity: base ~/ factor, unit: unit);
    }

    final storageUnit = switch (unit) {
      'kg' => 'g',
      'L' => 'ml',
      _ => throw const FormatException('Unsupported fractional quantity.'),
    };

    return (quantity: base, unit: storageUnit);
  }

  static BatchUnit baseUnit(String unit) => switch (unit) {
    'kg' || 'g' => BatchUnit.gram,
    'L' || 'ml' => BatchUnit.millilitre,
    'pcs' => BatchUnit.piece,
    _ => throw const FormatException('Unsupported inventory unit.'),
  };

  static int scale(String unit) {
    baseUnit(unit);
    return unit == 'kg' || unit == 'L' ? 1000 : 1;
  }

  static int parse(String input, String unit) {
    final factor = scale(unit);
    final text = input.trim();

    if (text.length > 32 || !RegExp(r'^[0-9]+(?:\.[0-9]+)?$').hasMatch(text)) {
      throw const FormatException('Invalid quantity.');
    }

    final parts = text.split('.');
    final whole = int.tryParse(parts.first);

    if (whole == null || whole > InventoryBatch.maxQuantity ~/ factor) {
      throw const FormatException('Quantity exceeds supported range.');
    }

    final fraction = parts.length == 2
        ? parts[1].replaceFirst(RegExp(r'0+$'), '')
        : '';

    final precision = factor == 1000 ? 3 : 0;

    if (fraction.length > precision) {
      throw const FormatException('Unsupported quantity precision.');
    }

    final remainder = fraction.isEmpty
        ? 0
        : int.parse(fraction.padRight(precision, '0'));

    final base = whole * factor;

    if (remainder > InventoryBatch.maxQuantity - base) {
      throw const FormatException('Quantity exceeds supported range.');
    }

    return base + remainder;
  }

  static String format(int quantity, String unit) {
    final factor = scale(unit);

    if (quantity < 0 || quantity > InventoryBatch.maxQuantity) {
      throw const FormatException('Invalid base quantity.');
    }

    final whole = quantity ~/ factor;
    final remainder = quantity % factor;

    if (remainder == 0) return '$whole';

    final fraction = remainder
        .toString()
        .padLeft(3, '0')
        .replaceFirst(RegExp(r'0+$'), '');

    return '$whole.$fraction';
  }

  static int fromLegacyQuantity(int quantity, String unit) {
    if (quantity < 0 || quantity > InventoryBatch.maxQuantity) {
      throw const FormatException('Invalid legacy quantity.');
    }

    return parse(quantity.toString(), unit);
  }
}

/// Read-only compatibility preview.
/// Does not persist batches or change inventory schema.
class LegacyInventoryBatchAdapter {
  static InventoryBatch preview(InventoryItem item) {
    if (item.isArchived) {
      throw StateError('Archived inventory is not eligible.');
    }

    final expiry = item.expiryDate;

    if (!expiry.isUtc) {
      throw const FormatException(
        'Legacy expiry requires verified UTC calendar semantics.',
      );
    }

    InventoryBatch.validateDate(expiry);

    return InventoryBatch(
      id: item.id,
      unit: InventoryQuantityCodec.baseUnit(item.unit),
      quantity: InventoryQuantityCodec.fromLegacyQuantity(
        item.quantity,
        item.unit,
      ),
      expiryDate: expiry,
      receivedAt: item.createdAt.toUtc(),
    );
  }
}
