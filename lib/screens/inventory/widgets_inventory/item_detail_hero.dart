import 'package:flutter/material.dart';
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
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox.square(
            dimension: isSmall ? 64 : 76,
            child: ColoredBox(
              color: dark ? colors.primaryContainer : iconBg,
              child: InventoryItemPhoto(
                reference: item.imageUrl.trim(),
                fallback: Icon(
                  icon,
                  size: 32,
                  color: dark ? colors.onPrimaryContainer : iconColor,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(item.name, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                item.category,
                style: TextStyle(color: colors.onSurfaceVariant),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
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
        : (dark ? colors.surfaceContainer : colors.surface);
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
