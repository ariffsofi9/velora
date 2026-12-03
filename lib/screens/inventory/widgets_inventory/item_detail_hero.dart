import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../models/inventory_item.dart';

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
    return Container(
      padding: EdgeInsets.all(isSmall ? 18 : 22),
      decoration: BoxDecoration(
        color: dark ? colors.surfaceContainer : colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Column(
        children: [
          _ImageBox(
            item: item,
            hasImage: hasImage,
            icon: icon,
            iconBg: dark ? colors.primaryContainer : iconBg,
            iconColor: dark ? colors.onPrimaryContainer : iconColor,
            isSmall: isSmall,
          ),
          const SizedBox(height: 18),
          Text(
            item.name,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: isSmall ? 22 : 25,
              fontWeight: FontWeight.w700,
              color: colors.onSurface,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            item.category,
            style: TextStyle(
              fontWeight: FontWeight.w400,
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(
              color: badgeBg,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              expiryText,
              style: TextStyle(fontWeight: FontWeight.w600, color: badgeText),
            ),
          ),
        ],
      ),
    );
  }
}

class _ImageBox extends StatelessWidget {
  final InventoryItem item;
  final bool hasImage;
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final bool isSmall;

  const _ImageBox({
    required this.item,
    required this.hasImage,
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.isSmall,
  });

  @override
  Widget build(BuildContext context) {
    final height = isSmall ? 150.0 : 180.0;

    return Container(
      height: height,
      width: double.infinity,
      decoration: BoxDecoration(
        color: iconBg,
        borderRadius: BorderRadius.circular(18),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: hasImage && !kIsWeb
            ? Image.file(
                File(item.imageUrl),
                fit: BoxFit.cover,
                errorBuilder: (context, error, stack) => _fallbackIcon(),
              )
            : _fallbackIcon(),
      ),
    );
  }

  Widget _fallbackIcon() {
    return Icon(icon, size: isSmall ? 58 : 70, color: iconColor);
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
