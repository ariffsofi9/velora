import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';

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

    final ms = Localizations.localeOf(context).languageCode == 'ms';
    final attention =
        nearExpiry > 0 || lowStock > 0 || outOfStock > 0 || expired > 0;

    final details = <String>[
      if (lowStock > 0) ms ? '$lowStock stok rendah' : '$lowStock low stock',
      if (nearExpiry > 0)
        ms ? '$nearExpiry hampir luput' : '$nearExpiry expiring soon',
      if (outOfStock > 0)
        ms ? '$outOfStock kehabisan stok' : '$outOfStock out of stock',
      if (expired > 0) ms ? '$expired luput' : '$expired expired',
    ];

    final title = unavailable
        ? (ms ? 'Inventori tidak tersedia' : 'Inventory unavailable')
        : total == 0
        ? (ms ? 'Inventori anda kosong' : 'Your inventory is empty')
        : attention
        ? (ms ? 'Inventori memerlukan perhatian' : 'Inventory needs attention')
        : (ms
              ? 'Inventori anda dalam keadaan baik'
              : 'Your inventory is healthy');

    final message = unavailable
        ? (ms
              ? 'Semak sambungan anda dan cuba lagi.'
              : 'Check your connection and try again.')
        : total == 0
        ? (ms ? 'Tambah item untuk bermula' : 'Add items to get started')
        : attention
        ? details.join(' \u00b7 ')
        : (ms
              ? 'Paras stok anda dalam keadaan baik'
              : 'Your stock levels are looking good');

    return Material(
      color: colors.primary.withValues(alpha: .065),
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.card),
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
