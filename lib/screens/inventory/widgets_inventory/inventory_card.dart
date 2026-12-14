import 'package:velora/logic/inventory_quantity_display.dart';
import 'catalog_ingredient_text.dart';
import '../../../core/theme/app_tokens.dart';

import 'package:flutter/material.dart';

import '../../../models/inventory_item.dart';
import '../../../logic/low_stock_policy.dart';
import '../../../logic/inventory_expiry_policy.dart';
import '../add_item/widgets_add/add_item_text_field.dart';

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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;

    final days = InventoryExpiryPolicy.daysUntil(item.expiryDate, now: now);

    final expiryText = InventoryExpiryPolicy.label(item.expiryDate, now: now);

    final attention = LowStockPolicy.attention(item);

    final warning = dark ? AppDarkColors.warning : AppColors.warning;

    final danger = colors.error;

    TextStyle? style(
      double size,
      Color color, {
      FontWeight weight = FontWeight.w400,
    }) {
      return theme.textTheme.bodySmall?.copyWith(
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: 1.25,
      );
    }

    Widget statusLabel(String label, Color color) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
        decoration: BoxDecoration(
          color: color.withValues(alpha: dark ? .16 : .09),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(
          Localizations.localeOf(context).languageCode == 'ms'
              ? (const <String, String>{
                      'Low Stock': 'Stok Rendah',
                      'Expiring Soon': 'Hampir Luput',
                      'Expired': 'Luput',
                      'Out of Stock': 'Kehabisan Stok',
                      'In Stock': 'Dalam Stok',
                    }[label] ??
                    label)
              : label,
          style: style(10, color),
        ),
      );
    }

    final expiryDate = MaterialLocalizations.of(
      context,
    ).formatMediumDate(item.expiryDate);

    final metadata = Wrap(
      spacing: 5,
      runSpacing: 3,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text('Exp. $expiryDate', style: style(10, colors.onSurfaceVariant)),
        if (attention != null)
          statusLabel(
            attention.label,
            attention == StockAttention.outOfStock ? danger : warning,
          ),
        if (days <= InventoryExpiryPolicy.nearExpiryDays)
          statusLabel(expiryText, days < 0 ? danger : warning),
      ],
    );

    final identity = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CatalogIngredientText(
          item,
          style: style(13, colors.onSurface, weight: FontWeight.w500),
        ),
        const SizedBox(height: 2),
        Text(
          Localizations.localeOf(context).languageCode == 'ms'
              ? (const <String, String>{
                      'Meat': 'Daging',
                      'Dairy': 'Tenusu',
                      'Vegetable': 'Sayur-sayuran',
                      'Fruit': 'Buah-buahan',
                      'Bakery': 'Bakeri',
                      'Other': 'Lain-lain',
                    }[item.category] ??
                    item.category)
              : item.category,
          style: style(11, colors.onSurfaceVariant),
        ),
      ],
    );

    final quantity = Text(
      inventoryQuantityDisplay(item.quantity, item.unit),
      textAlign: TextAlign.end,
      style: style(12, colors.onSurface),
    );

    final chevron = Icon(
      Icons.chevron_right_rounded,
      size: 15,
      color: colors.onSurfaceVariant,
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: dark
            ? Color.alphaBlend(
                colors.primary.withValues(alpha: .065),
                colors.surface,
              )
            : AppColors.card,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: dark
              ? BorderSide(
                  color: Color.alphaBlend(
                    colors.primary.withValues(alpha: .12),
                    colors.outlineVariant,
                  ),
                  width: .8,
                )
              : const BorderSide(color: AppColors.cardBorder),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: colors.outlineVariant),
                  ),
                  child: SizedBox.expand(
                    child: InventoryItemPhoto(
                      reference: item.imageUrl.trim(),
                      fallback: Icon(
                        inventoryCategoryIcon(item.category),
                        color: colors.primary,
                        size: 19,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final scale =
                          MediaQuery.textScalerOf(context).scale(13) / 13;

                      final compact = constraints.maxWidth / scale < 210;

                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (compact) ...[
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: identity),
                                const SizedBox(width: 6),
                                chevron,
                              ],
                            ),
                            const SizedBox(height: 4),
                            Align(
                              alignment: Alignment.centerRight,
                              child: quantity,
                            ),
                          ] else
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(child: identity),
                                const SizedBox(width: 8),
                                ConstrainedBox(
                                  constraints: BoxConstraints(
                                    maxWidth: constraints.maxWidth * .35,
                                  ),
                                  child: quantity,
                                ),
                                const SizedBox(width: 5),
                                chevron,
                              ],
                            ),
                          const SizedBox(height: 4),
                          metadata,
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
