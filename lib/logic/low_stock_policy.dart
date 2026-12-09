import '../models/inventory_item.dart';

enum StockAttention {
  lowStock('Low Stock'),
  outOfStock('Out of Stock');

  const StockAttention(this.label);
  final String label;
}

/// Shared fallback policy until a trusted item-specific threshold exists.
abstract final class LowStockPolicy {
  static const int fallbackThreshold = 5;

  /// Equivalent physical quantities share the same threshold.
  /// This remains an internal policy, not a user-editable field.
  static int thresholdForUnit(String unit) => switch (unit) {
    'g' || 'ml' => fallbackThreshold * 1000,
    _ => fallbackThreshold,
  };

  static StockAttention? attention(InventoryItem item) {
    if (item.isArchived) return null;
    if (item.quantity == 0) {
      return StockAttention.outOfStock;
    }

    if (item.quantity > 0 && item.quantity <= thresholdForUnit(item.unit)) {
      return StockAttention.lowStock;
    }

    return null;
  }

  /// The existing low-stock filter includes all items needing replenishment.
  static bool isLowStock(InventoryItem item) => attention(item) != null;
}
