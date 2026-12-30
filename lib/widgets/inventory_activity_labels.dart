import 'package:flutter/material.dart';

import '../models/workspace_activity.dart';

class InventoryActivityLabels {
  const InventoryActivityLabels._();

  static const removalIcon = Icons.delete_outline;

  static String title(
    BuildContext context,
    WorkspaceActivity activity, {
    required String createdLabel,
  }) => switch (activity.type) {
    WorkspaceActivityType.sale => _isMalay(context) ? 'Jualan' : 'Sale',
    WorkspaceActivityType.saleReversal => _isMalay(context) ? 'Jualan Dibalikkan' : 'Sale Reversed',
    WorkspaceActivityType.inventoryCreated => createdLabel,
    WorkspaceActivityType.inventoryUpdated => 'Item Updated',
    WorkspaceActivityType.inventoryUpdateNoop => 'Update Checked',
    WorkspaceActivityType.inventoryStockAdjusted =>
      activity.direction == 'in' ? 'Stock In' : 'Stock Out',
    WorkspaceActivityType.inventoryArchived => removed(context),
    WorkspaceActivityType.inventoryRestored => 'Item Restored',
  };

  static IconData icon(
    WorkspaceActivity activity, {
    required IconData restoredIcon,
  }) => switch (activity.type) {
    WorkspaceActivityType.sale => Icons.point_of_sale,
    WorkspaceActivityType.saleReversal => Icons.undo,
    WorkspaceActivityType.inventoryCreated => Icons.add,
    WorkspaceActivityType.inventoryUpdated => Icons.edit_outlined,
    WorkspaceActivityType.inventoryUpdateNoop => Icons.check_circle_outline,
    WorkspaceActivityType.inventoryStockAdjusted =>
      activity.direction == 'in' ? Icons.south_west : Icons.north_east,
    WorkspaceActivityType.inventoryArchived => removalIcon,
    WorkspaceActivityType.inventoryRestored => restoredIcon,
  };

  static String removed(BuildContext context) =>
      _isMalay(context) ? 'Item Dialih Keluar' : 'Item Removed';

  static String removalDetails(BuildContext context) => _isMalay(context)
      ? 'Dialih keluar daripada inventori aktif'
      : 'Removed from active inventory';

  static String itemName(BuildContext context, String? name) {
    final knownName = name?.trim();
    if (knownName != null && knownName.isNotEmpty) return knownName;
    return _isMalay(context)
        ? 'Nama item tidak tersedia'
        : 'Item name unavailable';
  }

  static bool _isMalay(BuildContext context) =>
      Localizations.localeOf(context).languageCode == 'ms';
}
