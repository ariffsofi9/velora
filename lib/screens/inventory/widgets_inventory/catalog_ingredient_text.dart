import 'package:flutter/material.dart';

import '../../../models/inventory_item.dart';
import '../add_item/widgets_add/add_item_text_field.dart';

/// Resolves presentation labels only when the record retains its catalog
/// photo reference and canonical name. Custom names remain verbatim.
class CatalogIngredientLabels extends StatelessWidget {
  const CatalogIngredientLabels({
    super.key,
    required this.items,
    required this.builder,
  });

  final Iterable<InventoryItem?> items;
  final Widget Function(String Function(InventoryItem) label) builder;

  static final _catalogs = Expando<Future<InventoryCatalog?>>();

  static Future<InventoryCatalog?> _load(AssetBundle bundle) async {
    try {
      return await InventoryCatalog.load(bundle);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    // VeloraApp binds these route localizations to AppLanguage.locale.
    final language = Localizations.localeOf(context).languageCode;
    if (language != 'ms' ||
        !items.any(
          (item) =>
              item != null &&
              InventoryCatalog.photoAsset(item.imageUrl) != null,
        )) {
      return builder((item) => item.name);
    }

    final bundle = DefaultAssetBundle.of(context);
    return FutureBuilder<InventoryCatalog?>(
      future: _catalogs[bundle] ??= _load(bundle),
      builder: (context, snapshot) => builder((item) {
        final match = snapshot.data?.items
            .where(
              (catalogItem) =>
                  catalogItem.hasPhoto &&
                  catalogItem.photoReference == item.imageUrl &&
                  catalogItem.name == item.name,
            )
            .firstOrNull;
        return match?.displayName(language) ?? item.name;
      }),
    );
  }
}

class CatalogIngredientText extends StatelessWidget {
  const CatalogIngredientText(
    this.item, {
    super.key,
    this.fallback = '',
    this.style,
    this.maxLines,
    this.overflow,
    this.textAlign,
  });

  final InventoryItem? item;
  final String fallback;
  final TextStyle? style;
  final int? maxLines;
  final TextOverflow? overflow;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) => CatalogIngredientLabels(
    items: [item],
    builder: (label) => Text(
      item == null ? fallback : label(item!),
      style: style,
      maxLines: maxLines,
      overflow: overflow,
      textAlign: textAlign,
    ),
  );
}
