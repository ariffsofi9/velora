import '../../models/inventory_item.dart';
import '../../logic/inventory_expiry_policy.dart';

class RestockSuggestion {
  final String itemName;
  final InventoryItem? sourceItem;
  final String category;
  final String reason;
  final String suggestion;
  final int quantity;
  final String unit;
  final int priority;
  final int? daysLeft;

  const RestockSuggestion({
    required this.itemName,
    this.sourceItem,
    required this.category,
    required this.reason,
    required this.suggestion,
    required this.quantity,
    this.unit = 'pcs',
    required this.priority,
    this.daysLeft,
  });

  String get priorityLabel {
    if (quantity > 0 && daysLeft != null && daysLeft! < 0) {
      return 'Expired';
    }

    if (quantity <= 0) return 'Out of stock';
    if (quantity <= 2) return 'Low stock';
    return 'Near expiry';
  }
}

class RestockSuggestionService {
  int _daysLeft(DateTime expiryDate) =>
      InventoryExpiryPolicy.daysUntil(expiryDate);

  List<RestockSuggestion> generateSuggestions(List<InventoryItem> items) {
    final suggestions = <RestockSuggestion>[];
    final addedIds = <String>{};

    for (final item in items) {
      if (item.isArchived || !addedIds.add(item.id)) {
        continue;
      }

      final name = item.name.trim().isEmpty ? 'Item' : item.name.trim();

      final category = item.category.trim().isEmpty
          ? 'General'
          : item.category.trim();

      final quantity = item.quantity;
      final unit = item.unit;

      final daysLeft = item.expiryDate.millisecondsSinceEpoch == 0
          ? null
          : _daysLeft(item.expiryDate);

      final expired = quantity > 0 && daysLeft != null && daysLeft < 0;

      final nearExpiry =
          quantity > 0 &&
          daysLeft != null &&
          daysLeft >= 0 &&
          daysLeft <= InventoryExpiryPolicy.nearExpiryDays;

      if (!expired && quantity > 2 && !nearExpiry) {
        continue;
      }

      late final String reason;
      late final String guidance;
      late final int priority;

      if (expired) {
        priority = 1;
        reason = '$name has $quantity $unit of expired stock.';
        guidance = 'Review and remove expired stock before replenishing.';
      } else if (quantity <= 0) {
        priority = 1;
        reason = '$name is out of stock.';
        guidance = 'Review demand and replenish when needed.';
      } else if (quantity <= 2) {
        priority = 2;
        reason = '$name has only $quantity $unit remaining.';
        guidance = nearExpiry
            ? 'Check expiry before use and review replenishment needs.'
            : 'Review current demand and replenish stock when needed.';
      } else {
        priority = 3;
        reason = '$name is nearing expiry.';
        guidance =
            'Prioritize safe use before expiry and review replacement needs.';
      }

      suggestions.add(
        RestockSuggestion(
          itemName: name,
          sourceItem: item,
          category: category,
          quantity: quantity,
          unit: unit,
          daysLeft: daysLeft,
          priority: priority,
          reason: reason,
          suggestion: guidance,
        ),
      );
    }

    suggestions.sort((a, b) {
      final priorityCompare = a.priority.compareTo(b.priority);
      if (priorityCompare != 0) return priorityCompare;

      final quantityCompare = a.quantity.compareTo(b.quantity);
      if (quantityCompare != 0) return quantityCompare;

      return a.itemName.compareTo(b.itemName);
    });

    return suggestions.take(5).toList();
  }
}
