import 'package:flutter/material.dart';

class InventoryHeaderSummary extends StatelessWidget {
  final int totalItems;
  final int visibleItems;
  final bool showTitle;

  const InventoryHeaderSummary({
    super.key,
    required this.totalItems,
    required this.visibleItems,
    this.showTitle = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ms = Localizations.localeOf(context).languageCode == 'ms';
    final totalLabel = ms
        ? '$totalItems item'
        : '$totalItems ${totalItems == 1 ? 'item' : 'items'}';
    final filtered = visibleItems != totalItems;
    final count = !filtered
        ? totalLabel
        : ms
        ? '$visibleItems daripada $totalLabel'
        : '$visibleItems of $totalLabel';
    final announcedCount = !filtered
        ? count
        : ms
        ? '$count ditunjukkan'
        : '$count shown';
    final countLabel = Text(
      count,
      key: const ValueKey('inventory-title-count'),
      semanticsLabel: announcedCount,
      textAlign: TextAlign.end,
      style: theme.textTheme.bodySmall?.copyWith(
        fontSize: 12,
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
    if (!showTitle) {
      return Align(
        alignment: AlignmentDirectional.centerStart,
        child: countLabel,
      );
    }
    return Row(
      children: [
        Expanded(
          child: Text(
            ms ? 'Inventori' : 'Inventory',
            style: theme.textTheme.titleLarge?.copyWith(
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: countLabel,
          ),
        ),
      ],
    );
  }
}
