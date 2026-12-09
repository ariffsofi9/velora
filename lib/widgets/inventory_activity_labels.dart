import 'package:flutter/material.dart';

class InventoryActivityLabels {
  const InventoryActivityLabels._();

  static const removalIcon = Icons.delete_outline;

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
