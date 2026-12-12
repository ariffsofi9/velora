import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class DiscoverRecipePhotoCatalog {
  DiscoverRecipePhotoCatalog._();

  static Future<Map<String, String>>? _cached;

  static String normalize(String title) =>
      title.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  static Map<String, String> parse(String raw) {
    final decoded = jsonDecode(raw);

    if (decoded is! Map<String, dynamic> ||
        decoded['schemaVersion'] != 1 ||
        decoded['recipes'] is! List) {
      return const {};
    }

    final result = <String, String>{};
    final ambiguous = <String>{};

    for (final entry in decoded['recipes'] as List) {
      if (entry is! Map<String, dynamic>) continue;

      final asset = entry['asset'];
      final titles = entry['titles'];

      if (asset is! String ||
          !RegExp(
            r'^assets/recipe_catalog/photos/[a-zA-Z0-9_-]+\.(jpg|jpeg|png|webp)$',
          ).hasMatch(asset) ||
          titles is! List) {
        continue;
      }

      if (['source', 'license', 'credit'].any(
        (field) =>
            entry[field] is! String || (entry[field] as String).trim().isEmpty,
      )) {
        continue;
      }

      for (final title in titles) {
        if (title is! String) continue;

        final key = normalize(title);
        if (key.isEmpty) continue;

        if (result.containsKey(key) && result[key] != asset) {
          ambiguous.add(key);
        } else {
          result[key] = asset;
        }
      }
    }

    for (final key in ambiguous) {
      result.remove(key);
    }

    return Map.unmodifiable(result);
  }

  static Future<Map<String, String>> _load() async {
    try {
      final raw = await rootBundle.loadString(
        'assets/recipe_catalog/recipes.json',
      );
      return parse(raw);
    } catch (_) {
      return const {};
    }
  }

  static Future<String?> resolve(String title) async {
    final catalog = await (_cached ??= _load());
    return catalog[normalize(title)];
  }
}

class DiscoverRecipeThumbnail extends StatefulWidget {
  final String title;
  final bool ms;

  const DiscoverRecipeThumbnail({
    super.key,
    required this.title,
    required this.ms,
  });

  @override
  State<DiscoverRecipeThumbnail> createState() =>
      _DiscoverRecipeThumbnailState();
}

class _DiscoverRecipeThumbnailState extends State<DiscoverRecipeThumbnail> {
  late Future<String?> _asset;

  @override
  void initState() {
    super.initState();
    _asset = DiscoverRecipePhotoCatalog.resolve(widget.title);
  }

  @override
  void didUpdateWidget(covariant DiscoverRecipeThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.title != widget.title) {
      _asset = DiscoverRecipePhotoCatalog.resolve(widget.title);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    Widget fallback() => Semantics(
      label: widget.ms ? 'Tiada gambar resipi' : 'No recipe photo',
      child: Icon(
        Icons.restaurant_menu_outlined,
        color: colors.primary,
        size: 24,
      ),
    );

    return Container(
      width: MediaQuery.sizeOf(context).width < 360 ? 56 : 72,
      height: MediaQuery.sizeOf(context).width < 360 ? 56 : 72,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
      ),
      child: FutureBuilder<String?>(
        future: _asset,
        builder: (context, snapshot) {
          final asset = snapshot.data;

          if (snapshot.connectionState != ConnectionState.done ||
              snapshot.hasError ||
              asset == null) {
            return fallback();
          }

          return Image.asset(
            asset,
            fit: BoxFit.cover,
            semanticLabel: widget.ms
                ? 'Gambar rujukan ${widget.title}'
                : 'Reference photo of ${widget.title}',
            frameBuilder: (context, child, frame, synchronous) {
              return synchronous || frame != null ? child : fallback();
            },
            errorBuilder: (_, _, _) => fallback(),
          );
        },
      ),
    );
  }
}
