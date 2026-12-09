import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';
import '../../logic/low_stock_policy.dart';

class InventoryOverview extends StatelessWidget {
  final int total;
  final int nearExpiry;
  final int lowStock;
  final int outOfStock;
  final int expired;
  final VoidCallback onTap;
  final ValueChanged<StockAttention>? onStockTap;

  const InventoryOverview({
    super.key,
    required this.total,
    required this.nearExpiry,
    required this.lowStock,
    required this.outOfStock,
    required this.expired,
    required this.onTap,
    this.onStockTap,
  });

  Widget _metric(
    BuildContext context, {
    required String label,
    required int value,
    required IconData icon,
    required Color color,
    required String valueKey,
    StockAttention? attention,
  }) {
    final theme = Theme.of(context);

    return InkWell(
      onTap: attention != null && onStockTap != null
          ? () => onStockTap!(attention)
          : onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(icon, size: 14, color: color),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    label,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 7),
            Text(
              '$value',
              key: ValueKey(valueKey),
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w600,
                color: theme.colorScheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final border = colors.outlineVariant;
    final warning = theme.brightness == Brightness.dark
        ? AppDarkColors.warning
        : AppColors.warning;

    Widget pair(Widget left, Widget right) {
      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: left),
            VerticalDivider(width: 1, thickness: 1, color: border),
            Expanded(child: right),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final scale = MediaQuery.textScalerOf(context).scale(14) / 14;

            final title = Text(
              'Inventory Overview',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            );

            final action = TextButton(
              onPressed: onTap,
              style: TextButton.styleFrom(
                textStyle: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w400,
                ),
                foregroundColor: colors.primary,
                padding: EdgeInsets.zero,
              ),
              child: const Text('View Inventory'),
            );

            if (constraints.maxWidth / scale < 290) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [title, action],
              );
            }

            return Row(
              children: [
                Expanded(child: title),
                Flexible(
                  child: Align(alignment: Alignment.centerRight, child: action),
                ),
              ],
            );
          },
        ),
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            border: Border.all(color: border),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Material(
            color: colors.surface,
            child: Column(
              children: [
                pair(
                  _metric(
                    context,
                    label: 'Total Items',
                    value: total,
                    icon: Icons.inventory_2_outlined,
                    color: colors.primary,
                    valueKey: 'total-count',
                  ),
                  _metric(
                    context,
                    label: StockAttention.lowStock.label,
                    value: lowStock,
                    icon: Icons.trending_down,
                    color: warning,
                    valueKey: 'low-stock-count',
                    attention: StockAttention.lowStock,
                  ),
                ),
                Divider(height: 1, color: border),
                pair(
                  _metric(
                    context,
                    label: 'Expiring Soon',
                    value: nearExpiry,
                    icon: Icons.schedule_outlined,
                    color: warning,
                    valueKey: 'near-expiry-count',
                  ),
                  _metric(
                    context,
                    label: StockAttention.outOfStock.label,
                    value: outOfStock,
                    icon: Icons.remove_circle_outline,
                    color: colors.error,
                    valueKey: 'out-of-stock-count',
                    attention: StockAttention.outOfStock,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
