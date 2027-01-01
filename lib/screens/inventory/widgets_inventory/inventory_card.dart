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
  final bool listPresentation;

  const InventoryCard({
    super.key,
    required this.item,
    required this.onTap,
    this.onHistory,
    this.now,
    this.listPresentation = true,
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

    final quantityLabel = inventoryQuantityDisplay(
      item.quantity,
      item.unit,
      compact: true,
    );
    final quantityStyle = style(12, colors.onSurface);
    final quantity = Text(
      quantityLabel,
      textAlign: TextAlign.end,
      style: quantityStyle,
    );

    final chevron = Icon(
      Icons.chevron_right_rounded,
      size: 15,
      color: colors.onSurfaceVariant,
    );
    final photo = InventoryItemPhoto(
      reference: item.imageUrl.trim(),
      fit: listPresentation ? BoxFit.contain : BoxFit.cover,
      fallback: Icon(
        inventoryCategoryIcon(item.category),
        color: colors.primary,
        size: 19,
      ),
    );
    // Keep the wrapping and height of the previous text layout while the
    // visible quantity and chevron are aligned to the full card.
    final quantitySlot = listPresentation
        ? Opacity(
            opacity: 0,
            child: RichText(
              textScaler: MediaQuery.textScalerOf(context),
              locale: Localizations.localeOf(context),
              textAlign: TextAlign.end,
              text: TextSpan(
                text: quantityLabel,
                style: DefaultTextStyle.of(context).style.merge(quantityStyle),
              ),
            ),
          )
        : quantity;
    final chevronSlot = listPresentation
        ? const SizedBox.square(dimension: 15)
        : chevron;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: listPresentation
            ? (dark ? colors.surfaceContainerLow : colors.surface)
            : dark
            ? Color.alphaBlend(
                colors.primary.withValues(alpha: .065),
                colors.surface,
              )
            : AppColors.card,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: listPresentation
              ? BorderSide(
                  color: colors.outlineVariant.withValues(alpha: .65),
                  width: .8,
                )
              : dark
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
                if (listPresentation)
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: dark
                          ? colors.surfaceContainerLow
                          : Color.alphaBlend(
                              colors.outlineVariant.withValues(alpha: .1),
                              colors.surface,
                            ),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: dark
                            ? Color.alphaBlend(
                                colors.outlineVariant.withValues(alpha: .55),
                                colors.surfaceContainerLow,
                              )
                            : colors.outlineVariant,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(7),
                      child: SizedBox.expand(child: photo),
                    ),
                  )
                else
                  Container(
                    width: 38,
                    height: 38,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: colors.outlineVariant),
                    ),
                    child: SizedBox.expand(child: photo),
                  ),
                const SizedBox(width: 8),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final scale =
                          MediaQuery.textScalerOf(context).scale(13) / 13;

                      final compact = constraints.maxWidth / scale < 210;

                      final details = Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (compact) ...[
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: identity),
                                const SizedBox(width: 6),
                                chevronSlot,
                              ],
                            ),
                            const SizedBox(height: 4),
                            Align(
                              alignment: Alignment.centerRight,
                              child: quantitySlot,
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
                                  child: quantitySlot,
                                ),
                                const SizedBox(width: 5),
                                chevronSlot,
                              ],
                            ),
                          const SizedBox(height: 4),
                          metadata,
                        ],
                      );
                      if (!listPresentation) return details;
                      return Stack(
                        children: [
                          details,
                          Positioned.fill(
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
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
                            ),
                          ),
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
