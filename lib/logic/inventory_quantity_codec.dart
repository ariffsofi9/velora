import '../models/inventory_item.dart';
import 'inventory_batch_policy.dart';

class InventoryQuantityCodec {
  /// Computes the exact positive requirement in base units for 1–20 portions.
  static int recipeRequirementBase(String quantity, String unit, int portions) {
    if (portions < 1 || portions > 20) {
      throw const FormatException('Invalid recipe quantity.');
    }
    final required = parse(quantity, unit);
    if (required <= 0 || required > InventoryBatch.maxQuantity ~/ portions) {
      throw const FormatException('Invalid recipe deduction quantity.');
    }
    return required * portions;
  }

  /// Calculates exact recipe deduction without persisting inventory.
  /// Existing records retain their storage unit whenever possible.
  static ({
    int quantity,
    String unit,
    int deductedBase,
    int previousBase,
    int remainingBase,
  })
  planRecipeDeduction({
    required int stockQuantity,
    required String stockUnit,
    required String requiredQuantity,
    required String requiredUnit,
    int portions = 1,
  }) {
    final deduction = recipeRequirementBase(
      requiredQuantity,
      requiredUnit,
      portions,
    );
    if (baseUnit(stockUnit) != baseUnit(requiredUnit)) {
      throw const FormatException('Incompatible inventory units.');
    }

    final available = fromLegacyQuantity(stockQuantity, stockUnit);

    if (deduction > available) {
      throw const FormatException('Insufficient stock.');
    }

    final remaining = available - deduction;
    final factor = scale(stockUnit);

    if (remaining % factor == 0) {
      return (
        quantity: remaining ~/ factor,
        unit: stockUnit,
        deductedBase: deduction,
        previousBase: available,
        remainingBase: remaining,
      );
    }

    final storageUnit = switch (stockUnit) {
      'kg' => 'g',
      'L' => 'ml',
      _ => throw const FormatException('Unsupported fractional stock.'),
    };

    return (
      quantity: remaining,
      unit: storageUnit,
      deductedBase: deduction,
      previousBase: available,
      remainingBase: remaining,
    );
  }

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

/// A current private rate. Purchase quantity is stored in the entered unit.
class IngredientPurchaseCost {
  const IngredientPurchaseCost._(this.amountSen, this.quantity, this.unit);

  final int amountSen;
  final String quantity;
  final String unit;

  factory IngredientPurchaseCost.parse(Object? value) {
    if (value is! Map ||
        value.length != 3 ||
        value['amountSen'] is! int ||
        value['quantity'] is! String ||
        value['unit'] is! String) {
      throw const FormatException('Invalid purchase cost.');
    }
    final amount = value['amountSen'] as int;
    final quantity = value['quantity'] as String;
    final unit = value['unit'] as String;
    if (amount < 0 ||
        amount > 100000000 ||
        InventoryQuantityCodec.recipeRequirementBase(quantity, unit, 1) <= 0) {
      throw const FormatException('Invalid purchase cost.');
    }
    return IngredientPurchaseCost._(amount, quantity, unit);
  }

  Map<String, Object> toJson() => {
    'amountSen': amountSen,
    'quantity': quantity,
    'unit': unit,
  };
}

/// Rounds each displayed total once, after summing exact rational costs.
({int perServingSen, int batchSen})? estimateMenuIngredientCost({
  required Iterable<
    ({String itemId, String quantity, String unit, String? stockUnit})
  >
  requirements,
  required Map<String, IngredientPurchaseCost> rates,
  required int yield,
}) {
  try {
    if (yield < 1 || yield > 20 || requirements.isEmpty) return null;
    var numerator = BigInt.zero;
    var denominator = BigInt.one;
    for (final row in requirements) {
      final rate = rates[row.itemId];
      final stockUnit = row.stockUnit;
      if (rate == null || stockUnit == null) return null;
      final dimension = InventoryQuantityCodec.baseUnit(row.unit);
      if (InventoryQuantityCodec.baseUnit(rate.unit) != dimension ||
          InventoryQuantityCodec.baseUnit(stockUnit) != dimension) {
        return null;
      }
      final required = BigInt.from(
        InventoryQuantityCodec.recipeRequirementBase(
              row.quantity,
              row.unit,
              yield,
            ) ~/
            yield,
      );
      final purchase = BigInt.from(
        InventoryQuantityCodec.recipeRequirementBase(
          rate.quantity,
          rate.unit,
          1,
        ),
      );
      numerator =
          numerator * purchase +
          BigInt.from(rate.amountSen) * required * denominator;
      denominator *= purchase;
      final divisor = numerator.gcd(denominator);
      numerator ~/= divisor;
      denominator ~/= divisor;
    }
    BigInt round(BigInt value) =>
        (value * BigInt.two + denominator) ~/ (denominator * BigInt.two);
    final serving = round(numerator);
    final batch = round(numerator * BigInt.from(yield));
    if (batch > BigInt.from(9007199254740991)) return null;
    return (perServingSen: serving.toInt(), batchSen: batch.toInt());
  } on FormatException {
    return null;
  }
}

/// Gross margin as hundredths of a percentage point, without floating money.
String? menuGrossMarginLabel(int grossProfitSen, int unitSellingPriceSen) {
  if (unitSellingPriceSen <= 0) return null;
  final price = BigInt.from(unitSellingPriceSen);
  final numerator = BigInt.from(grossProfitSen).abs() * BigInt.from(10000);
  final rounded = (numerator * BigInt.two + price) ~/ (price * BigInt.two);
  final hundreds = BigInt.from(100);
  final sign = grossProfitSen < 0 && rounded != BigInt.zero ? '-' : '';
  final fractional = (rounded % hundreds).toString().padLeft(2, '0');
  return '$sign${rounded ~/ hundreds}.$fractional%';
}
