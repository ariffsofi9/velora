import 'package:flutter/material.dart';

class InventoryHealthCard extends StatelessWidget {
  final int total;
  final int nearExpiry;
  final int lowStock;
  final int outOfStock;
  final int expired;
  final bool unavailable;
  final VoidCallback? onTap;

  const InventoryHealthCard({
    super.key,
    this.total = 0,
    this.nearExpiry = 0,
    this.lowStock = 0,
    this.outOfStock = 0,
    this.expired = 0,
    this.unavailable = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final attention =
        nearExpiry > 0 || lowStock > 0 || outOfStock > 0 || expired > 0;

    final details = <String>[
      if (lowStock > 0) '$lowStock low stock',
      if (nearExpiry > 0) '$nearExpiry expiring soon',
      if (outOfStock > 0) '$outOfStock out of stock',
      if (expired > 0) '$expired expired',
    ];

    final title = unavailable
        ? 'Inventory unavailable'
        : total == 0
        ? 'Your inventory is empty'
        : attention
        ? 'Inventory needs attention'
        : 'Your inventory is healthy';

    final message = unavailable
        ? 'Check your connection and try again.'
        : total == 0
        ? 'Add items to get started'
        : attention
        ? details.join(' · ')
        : 'Your stock levels are looking good';

    return Material(
      color: colors.primary.withValues(alpha: .065),
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Icon(
                attention || unavailable
                    ? Icons.info_outline
                    : Icons.check_circle_outline,
                size: 17,
                color: colors.primary,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      message,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (onTap != null)
                Icon(Icons.chevron_right, size: 18, color: colors.primary),
            ],
          ),
        ),
      ),
    );
  }
}
