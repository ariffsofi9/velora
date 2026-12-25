import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class DiscoverRecipePhotoCatalog {
  DiscoverRecipePhotoCatalog._();

  static Map<String, String>? _catalog;
  static Future<Map<String, String>>? _loading;

  static final _wordSeparators = RegExp(r'[\s_\-\u2010-\u2015]+');

  static String normalize(String title) {
    var value = title.trim().replaceFirst(RegExp(r'[.!?]+$'), '').trimRight();
    if ((value.startsWith('"') && value.endsWith('"')) ||
        (value.startsWith("'") && value.endsWith("'")) ||
        (value.startsWith('‘') && value.endsWith('’')) ||
        (value.startsWith('“') && value.endsWith('”'))) {
      if (value.length > 1) value = value.substring(1, value.length - 1);
    }
    return value
        .toLowerCase()
        .replaceAll('&', ' and ')
        .replaceAll(_wordSeparators, ' ')
        .trimRight()
        .replaceFirst(RegExp(r'[.!?]+$'), '')
        .trim();
  }

  static String titleWithVerifiedIngredients(
    String title,
    Iterable<String> ingredients,
  ) {
    final key = normalize(title);
    final isCharKueyTeow = RegExp(
      r'^char (?:(?:kway|kuey|koay|kuay) teow|kuetiau)$',
    ).hasMatch(key);
    const meeGoreng = {
      'mee goreng',
      'mi goreng',
      'mee goreng ayam',
      'mi goreng ayam',
      'chicken fried noodles',
    };
    if (!isCharKueyTeow && !meeGoreng.contains(key)) return title;

    final flatRice = RegExp(
      r'\b(?:flat rice noodles?|kuetiau|(?:kway|kuey|koay|kuay) teow)\b',
    );
    final names = ingredients.map(normalize);
    final hasFlatRice = names.any(flatRice.hasMatch);
    if (!isCharKueyTeow) return hasFlatRice ? '' : title;

    final yellow = RegExp(r'\b(?:yellow noodles?|m(?:i|ee) kuning)\b');
    return hasFlatRice && !names.any(yellow.hasMatch) ? title : '';
  }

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

      final catalogId = asset.split('/').last.split('.').first;
      for (final title in [...titles, catalogId]) {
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
      final catalog = parse(raw);
      if (catalog.isNotEmpty) _catalog = catalog;
      return catalog;
    } catch (_) {
      return const {};
    } finally {
      _loading = null;
    }
  }

  /// Catalog-only identities. No network or custom storage access.
  static Future<Map<String, String>> menuPhotoAssets() async {
    final catalog = _catalog ?? await (_loading ??= _load());
    final result = <String, String>{};

    for (final asset in catalog.values) {
      final id = asset.split('/').last.split('.').first;
      result[id] = asset;
    }

    return Map.unmodifiable(result);
  }

  /// Resolves an existing verified catalog title.
  static Future<String?> menuTitleForPhotoId(String id) async {
    final asset = await resolveMenuPhotoId(id);
    if (asset == null) return null;

    try {
      final raw = await rootBundle.loadString(
        'assets/recipe_catalog/recipes.json',
      );
      final decoded = jsonDecode(raw);
      final verified = parse(raw);

      for (final entry in decoded['recipes'] as List) {
        if (entry is! Map || entry['asset'] != asset) continue;

        final titles = entry['titles'];
        if (titles is! List) continue;

        for (final title in titles) {
          if (title is String &&
              title.trim().isNotEmpty &&
              title.trim().length <= 120 &&
              verified[normalize(title)] == asset) {
            return title.trim();
          }
        }
      }
    } catch (_) {
      return null;
    }

    return null;
  }

  static Future<String?> resolveMenuPhotoId(String id) async {
    final assets = await menuPhotoAssets();
    return assets[id];
  }

  static Future<String?> matchMenuPhoto(
    String title,
    Iterable<String> ingredients,
  ) async {
    final verified = titleWithVerifiedIngredients(title, ingredients);
    if (verified.isEmpty) return null;

    final asset = await resolve(verified);
    if (asset == null) return null;

    final id = asset.split('/').last.split('.').first;
    final assets = await menuPhotoAssets();

    return assets[id] == asset ? id : null;
  }

  static Future<String?> resolve(String title) {
    final key = normalize(title);
    final catalog = _catalog;
    if (catalog != null) return Future.value(catalog[key]);
    return (_loading ??= _load()).then((catalog) => catalog[key]);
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

          if (snapshot.connectionState != ConnectionState.done) {
            return fallback();
          }
          if (snapshot.hasError || asset == null) {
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
