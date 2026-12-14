import 'package:flutter/material.dart';
import 'catalog_ingredient_text.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../models/inventory_item.dart';
import '../add_item/widgets_add/add_item_text_field.dart';

class ItemDetailHero extends StatelessWidget {
  final InventoryItem item;
  final bool hasImage;
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String expiryText;
  final Color expiryColor;
  final Color expiryBg;
  final bool isSmall;
  final bool showExpiryBadge;

  const ItemDetailHero({
    super.key,
    required this.item,
    required this.hasImage,
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.expiryText,
    required this.expiryColor,
    required this.expiryBg,
    required this.isSmall,
    this.showExpiryBadge = true,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    final expired = expiryText.trim().toLowerCase().startsWith('expired');
    final badgeBg = dark
        ? (expired
              ? AppDarkColors.errorSurface
              : colors.surfaceContainerHighest)
        : expiryBg;
    final badgeText = dark
        ? (expired ? AppDarkColors.error : colors.onSurface)
        : expiryColor;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        InventoryDetailThumbnail(
          item: item,
          dimension: isSmall ? 64 : 76,
          icon: icon,
          iconBg: iconBg,
          iconColor: iconColor,
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CatalogIngredientText(
                item,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                item.category,
                style: TextStyle(color: colors.onSurfaceVariant),
              ),
              if (showExpiryBadge) const SizedBox(height: 6),
              if (showExpiryBadge)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: badgeBg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    expiryText,
                    style: TextStyle(fontSize: 11, color: badgeText),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class ItemDetailTipsCard extends StatelessWidget {
  final String expiryText;
  final Color expiryColor;

  const ItemDetailTipsCard({
    super.key,
    required this.expiryText,
    required this.expiryColor,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    final expired = expiryText.trim().toLowerCase().startsWith('expired');
    final foreground = expired
        ? (dark ? AppDarkColors.error : AppColors.danger)
        : colors.onSurface;
    final background = expired
        ? (dark ? AppDarkColors.errorSurface : AppColors.dangerSurface)
        : (dark ? colors.surfaceContainer : AppColors.card);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Row(
        children: [
          Icon(
            expired ? Icons.warning_amber_rounded : Icons.lightbulb_outline,
            color: expired ? foreground : colors.primary,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              expired
                  ? 'Do not use expired ingredients. Review and record disposal.'
                  : 'Check expiry and ingredient condition before use. Prioritize safe near-expiry ingredients.',
              style: TextStyle(
                height: 1.4,
                fontWeight: FontWeight.w400,
                color: foreground,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

IconData inventoryDetailCategoryIcon(String category) {
  final value = category.toLowerCase();

  if (value.contains('dairy')) return Icons.local_drink_rounded;
  if (value.contains('meat')) return Icons.restaurant_rounded;
  if (value.contains('vegetable')) return Icons.eco_rounded;
  if (value.contains('fruit')) return Icons.apple_rounded;
  if (value.contains('grain')) return Icons.rice_bowl_rounded;

  return Icons.inventory_2_rounded;
}

/// Shared inventory detail thumbnail.
/// Retains the existing image loader and category fallback.
class InventoryDetailThumbnail extends StatelessWidget {
  final InventoryItem item;
  final double dimension;
  final IconData? icon;
  final Color? iconBg;
  final Color? iconColor;

  const InventoryDetailThumbnail({
    super.key,
    required this.item,
    required this.dimension,
    this.icon,
    this.iconBg,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox.square(
        dimension: dimension,
        child: ColoredBox(
          color: dark ? colors.primaryContainer : iconBg ?? AppColors.nude,
          child: InventoryItemPhoto(
            reference: item.imageUrl.trim(),
            fallback: Icon(
              icon ?? inventoryDetailCategoryIcon(item.category),
              size: dimension * 0.42,
              color: dark
                  ? colors.onPrimaryContainer
                  : iconColor ?? AppColors.primary,
            ),
          ),
        ),
      ),
    );
  }
}
