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
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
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
    final ms = Localizations.localeOf(context).languageCode == 'ms';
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

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        border: Border.all(
          color: theme.brightness == Brightness.dark
              ? border
              : AppColors.cardBorder,
        ),
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Material(
        color: theme.brightness == Brightness.dark
            ? const Color(0xFF29292B)
            : AppColors.card,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final scale = MediaQuery.textScalerOf(context).scale(14) / 14;

                  final title = Text(
                    ms ? 'Ringkasan Inventori' : 'Inventory Overview',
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
                    child: Text(ms ? 'Lihat Inventori' : 'View Inventory'),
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
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: action,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            Divider(height: 1, color: border),
            pair(
              _metric(
                context,
                label: ms ? 'Jumlah Item' : 'Total Items',
                value: total,
                icon: Icons.inventory_2_outlined,
                color: colors.primary,
                valueKey: 'total-count',
              ),
              _metric(
                context,
                label: ms ? 'Stok Rendah' : StockAttention.lowStock.label,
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
                label: ms ? 'Hampir Luput' : 'Expiring Soon',
                value: nearExpiry,
                icon: Icons.schedule_outlined,
                color: warning,
                valueKey: 'near-expiry-count',
              ),
              _metric(
                context,
                label: ms ? 'Kehabisan Stok' : StockAttention.outOfStock.label,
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
    );
  }
}
