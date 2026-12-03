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

  Widget _status(
    BuildContext context,
    String label,
    int value,
    IconData icon,
    Color color,
    String key, {
    StockAttention? stockAttention,
  }) => Expanded(
    child: Material(
      color: Theme.of(context).colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: color.withValues(alpha: .22)),
      ),
      child: InkWell(
        onTap: stockAttention != null && onStockTap != null
            ? () => onStockTap!(stockAttention)
            : onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: 6,
            vertical: AppSpacing.sm,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 6,
                children: [
                  Icon(icon, color: color, size: 18),
                  Text(
                    '$value',
                    key: ValueKey(key),
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                label,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Material(
        color: Theme.of(context).colorScheme.secondaryContainer,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.card),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Total Items',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSecondaryContainer,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    '$total',
                    key: const ValueKey('total-count'),
                    textAlign: TextAlign.end,
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSecondaryContainer,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      const SizedBox(height: 12),
      LayoutBuilder(
        builder: (context, constraints) {
          final statuses = [
            _status(
              context,
              StockAttention.lowStock.label,
              lowStock,
              Icons.inventory_2_outlined,
              Theme.of(context).colorScheme.error,
              'low-stock-count',
              stockAttention: StockAttention.lowStock,
            ),
            _status(
              context,
              StockAttention.outOfStock.label,
              outOfStock,
              Icons.remove_circle_outline,
              Theme.of(context).colorScheme.error,
              'out-of-stock-count',
              stockAttention: StockAttention.outOfStock,
            ),
            _status(
              context,
              'Near Expiry',
              nearExpiry,
              Icons.schedule_outlined,
              Theme.of(context).brightness == Brightness.dark
                  ? AppDarkColors.warning
                  : AppColors.warning,
              'near-expiry-count',
            ),
            _status(
              context,
              'Expired',
              expired,
              Icons.event_busy_outlined,
              Theme.of(context).colorScheme.error,
              'expired-count',
            ),
          ];
          Widget row(List<Widget> tiles) => IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var index = 0; index < tiles.length; index++) ...[
                  if (index > 0) const SizedBox(width: 8),
                  tiles[index],
                ],
              ],
            ),
          );
          if (constraints.maxWidth >= 345 &&
              MediaQuery.textScalerOf(context).scale(12) <= 16) {
            return row(statuses);
          }
          return Column(
            children: [
              row(statuses.sublist(0, 2)),
              const SizedBox(height: 8),
              row(statuses.sublist(2)),
            ],
          );
        },
      ),
    ],
  );
}
