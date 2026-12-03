import '../../../core/theme/app_tokens.dart';
import 'package:flutter/foundation.dart';
import 'dart:io';

import 'package:flutter/material.dart';

import '../../../models/inventory_item.dart';
import '../../../logic/low_stock_policy.dart';
import '../../../logic/inventory_expiry_policy.dart';

class InventoryCard extends StatelessWidget {
  final InventoryItem item;
  final VoidCallback onTap;
  final VoidCallback? onHistory;
  final DateTime? now;

  const InventoryCard({
    super.key,
    required this.item,
    required this.onTap,
    this.onHistory,
    this.now,
  });

  bool get hasImage => item.imageUrl.trim().isNotEmpty;

  IconData _icon(String category) {
    final value = category.toLowerCase();

    if (value.contains('dairy')) return Icons.local_drink_outlined;
    if (value.contains('meat')) return Icons.restaurant_outlined;
    if (value.contains('vegetable')) return Icons.eco_outlined;
    if (value.contains('fruit')) return Icons.apple_outlined;
    if (value.contains('grain')) return Icons.rice_bowl_outlined;

    return Icons.inventory_2_outlined;
  }

  Widget _imageOrIcon(BuildContext context) {
    const size = 40.0;

    return Container(
      height: size,
      width: size,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(8),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: hasImage
            ? kIsWeb
                  ? Icon(
                      _icon(item.category),
                      color: Theme.of(context).colorScheme.onSurface,
                      size: AppIconSize.standard,
                    )
                  : Image.file(
                      File(item.imageUrl),
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stack) => Icon(
                        _icon(item.category),
                        color: Theme.of(context).colorScheme.onSurface,
                        size: AppIconSize.standard,
                      ),
                    )
            : Icon(
                _icon(item.category),
                color: Theme.of(context).colorScheme.onSurface,
                size: AppIconSize.standard,
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final expiryText = InventoryExpiryPolicy.label(item.expiryDate, now: now);
    final days = InventoryExpiryPolicy.daysUntil(item.expiryDate, now: now);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final (expiryColor, expirySurface) = switch (days) {
      < 0 => (
        dark ? AppDarkColors.error : AppColors.danger,
        dark ? AppDarkColors.errorSurface : AppColors.dangerSurface,
      ),
      <= InventoryExpiryPolicy.nearExpiryDays => (
        dark ? AppDarkColors.warning : AppColors.warning,
        dark ? AppDarkColors.warningSurface : AppColors.warningSurface,
      ),
      _ => (
        dark ? AppDarkColors.success : AppColors.success,
        dark ? AppDarkColors.successSurface : AppColors.successSurface,
      ),
    };
    final attention = LowStockPolicy.attention(item);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final secondary = theme.textTheme.bodySmall?.copyWith(
      color: colors.onSurfaceVariant,
    );
    final quantity = Text(
      '${item.quantity} ${item.unit} in stock',
      style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
    );
    final status = Wrap(
      spacing: AppSpacing.xs,
      runSpacing: AppSpacing.xs,
      children: [
        if (attention != null)
          _tag(
            attention.label,
            dark ? AppDarkColors.error : AppColors.danger,
            dark ? AppDarkColors.errorSurface : AppColors.dangerSurface,
          ),
        _tag(expiryText, expiryColor, expirySurface),
      ],
    );
    return Material(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(
            vertical: AppSpacing.sm,
            horizontal: AppSpacing.xs,
          ),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
            ),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final columns =
                  constraints.maxWidth >= 640 &&
                  MediaQuery.textScalerOf(context).scale(14) <= 19;
              return Row(
                crossAxisAlignment: columns
                    ? CrossAxisAlignment.center
                    : CrossAxisAlignment.start,
                children: [
                  _imageOrIcon(context),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    flex: 4,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item.name, style: theme.textTheme.titleSmall),
                        if (columns)
                          Text(item.category, style: secondary)
                        else ...[
                          const SizedBox(height: AppSpacing.xs),
                          Wrap(
                            spacing: AppSpacing.sm,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              quantity,
                              Text(item.category, style: secondary),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          status,
                        ],
                      ],
                    ),
                  ),
                  if (columns) ...[
                    const SizedBox(width: AppSpacing.lg),
                    Expanded(flex: 2, child: quantity),
                    const SizedBox(width: AppSpacing.lg),
                    Expanded(flex: 3, child: status),
                  ],
                  const SizedBox(width: AppSpacing.xs),
                  if (onHistory != null)
                    IconButton(
                      tooltip: 'Stock history for ${item.name}',
                      onPressed: onHistory,
                      icon: const Icon(Icons.history_rounded),
                    )
                  else
                    Icon(Icons.chevron_right, color: colors.onSurfaceVariant),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _tag(String text, Color color, Color background) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      text,
      style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600),
    ),
  );
}
