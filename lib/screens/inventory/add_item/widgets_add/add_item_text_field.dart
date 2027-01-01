import 'dart:convert';

import 'package:flutter/material.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../models/cafe_workspace.dart';
import '../../../../logic/inventory_quantity_codec.dart';
import '../../../../services/business_insights_service.dart'
    show businessMoneyLabel, businessMoneySen;
import 'add_item_dropdown.dart';

class InventoryFormField extends StatelessWidget {
  const InventoryFormField({
    super.key,
    required this.label,
    required this.child,
  });

  final String label;
  final Widget child;

  static InputDecoration decoration(
    BuildContext context, {
    String? hint,
    String? error,
    EdgeInsetsGeometry padding = const EdgeInsets.symmetric(
      horizontal: 14,
      vertical: 12,
    ),
  }) {
    final scheme = Theme.of(context).colorScheme;
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(24),
      borderSide: BorderSide(color: color),
    );
    return InputDecoration(
      hintText: hint,
      errorText: error,
      errorMaxLines: 4,
      isDense: true,
      filled: false,
      constraints: const BoxConstraints(minHeight: AppSpacing.minTouchTarget),
      contentPadding: padding,
      border: border(scheme.outlineVariant),
      enabledBorder: border(scheme.outlineVariant),
      disabledBorder: border(scheme.outlineVariant),
      focusedBorder: border(scheme.primary),
      errorBorder: border(scheme.error),
      focusedErrorBorder: border(scheme.error),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: Theme.of(
          context,
        ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
      ),
      const SizedBox(height: 4),
      Semantics(label: label, child: child),
    ],
  );
}

class AddItemTextField extends StatelessWidget {
  const AddItemTextField({
    super.key,
    required this.label,
    required this.controller,
    required this.hint,
    required this.enabled,
    this.focusNode,
    this.onChanged,
    this.error,
    this.keyboardType,
    this.helperText,
  });

  final String label;
  final TextEditingController controller;
  final String hint;
  final bool enabled;
  final FocusNode? focusNode;
  final ValueChanged<String>? onChanged;
  final String? error;
  final String? helperText;
  final TextInputType? keyboardType;

  @override
  Widget build(BuildContext context) => InventoryFormField(
    label: label,
    child: TextField(
      controller: controller,
      enabled: enabled,
      focusNode: focusNode,
      onChanged: onChanged,
      keyboardType: keyboardType,
      textInputAction: keyboardType == null
          ? TextInputAction.next
          : TextInputAction.done,
      style: Theme.of(context).textTheme.bodyMedium,
      decoration: InventoryFormField.decoration(
        context,
        hint: hint,
        error: error,
      ).copyWith(helperText: helperText, helperMaxLines: 2),
    ),
  );
}

IconData inventoryCategoryIcon(String category) => switch (category) {
  'Meat' => Icons.set_meal_outlined,
  'Dairy' => Icons.water_drop_outlined,
  'Vegetable' => Icons.eco_outlined,
  'Fruit' => Icons.apple_outlined,
  'Bakery' => Icons.bakery_dining_outlined,
  _ => Icons.inventory_2_outlined,
};

class InventoryFormPhoto extends StatefulWidget {
  const InventoryFormPhoto({
    super.key,
    required this.reference,
    required this.category,
    required this.nameController,
    required this.enabled,
    this.onChanged,
  });

  final String reference;
  final String category;
  final TextEditingController nameController;
  final bool enabled;
  final ValueChanged<String>? onChanged;

  @override
  State<InventoryFormPhoto> createState() => _InventoryFormPhotoState();
}

class _InventoryFormPhotoState extends State<InventoryFormPhoto> {
  AssetBundle? _bundle;
  late Future<InventoryCatalog> _catalog;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bundle = DefaultAssetBundle.of(context);
    if (!identical(bundle, _bundle)) {
      _bundle = bundle;
      _catalog = InventoryCatalog.load(bundle);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<InventoryCatalog>(
    future: _catalog,
    builder: (context, catalog) => ValueListenableBuilder<TextEditingValue>(
      valueListenable: widget.nameController,
      builder: (context, name, _) => _buildPhoto(
        context,
        catalog.data,
        catalog.data?.photoForName(name.text),
      ),
    ),
  );

  Widget _buildPhoto(
    BuildContext context,
    InventoryCatalog? catalog,
    String? catalogPhoto,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final ms = Localizations.localeOf(context).languageCode == 'ms';
    final reference = widget.onChanged == null
        ? catalogPhoto ?? widget.reference
        : widget.reference;
    final hasPhoto = reference.isNotEmpty;

    var photoLabel = hasPhoto
        ? (ms ? 'Foto item' : 'Item photo')
        : (ms ? 'Tiada gambar' : 'No photo');

    if (hasPhoto && catalog != null) {
      for (final item in catalog.items) {
        if (item.hasPhoto && item.photoReference == reference) {
          photoLabel = item.displayName(ms ? 'ms' : 'en');
          break;
        }
      }
    }
    final canBrowse = catalog?.items.any((item) => item.hasPhoto) ?? false;
    final hasAction = widget.onChanged != null && (hasPhoto || canBrowse);
    final action = hasPhoto
        ? (ms ? 'Tukar foto' : 'Change photo')
        : (ms ? 'Tambah foto' : 'Add photo');
    Future<void> change() async {
      final name = widget.nameController.text;
      final category = widget.category;
      var browsing = false;
      var query = '';
      final value = await showModalBottomSheet<String>(
        context: context,
        sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
            ? AnimationStyle.noAnimation
            : null,
        useSafeArea: true,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (sheetContext) => StatefulBuilder(
          builder: (sheetContext, setSheetState) =>
              FutureBuilder<InventoryCatalog>(
                future: _catalog,
                builder: (context, catalog) {
                  final photo =
                      catalog.data?.photoForName(name) ?? catalogPhoto;
                  final available = catalog.data;
                  if (browsing && available != null) {
                    final keyboard = MediaQuery.viewInsetsOf(
                      sheetContext,
                    ).bottom;
                    final results = query.trim().isEmpty
                        ? available.items
                              .where((item) => item.hasPhoto)
                              .toList()
                        : available.search(
                            query,
                            photosOnly: true,
                            limit: available.items.length,
                          );
                    return Padding(
                      padding: EdgeInsets.fromLTRB(16, 0, 16, keyboard + 12),
                      child: SizedBox(
                        height:
                            MediaQuery.sizeOf(sheetContext).height *
                            (keyboard > 0 ? 1 : .68),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                BackButton(
                                  onPressed: () =>
                                      setSheetState(() => browsing = false),
                                ),
                                Expanded(
                                  child: Text(
                                    ms ? 'Foto katalog' : 'Catalog photos',
                                    style: theme.textTheme.titleMedium,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const CloseButton(),
                              ],
                            ),
                            TextField(
                              decoration: InputDecoration(
                                labelText: ms
                                    ? 'Cari foto katalog'
                                    : 'Search catalog photos',
                              ),
                              onChanged: (value) =>
                                  setSheetState(() => query = value),
                            ),
                            Expanded(
                              child: results.isEmpty
                                  ? Center(
                                      child: Text(
                                        ms
                                            ? 'Tiada foto sepadan'
                                            : 'No matching photos',
                                      ),
                                    )
                                  : ListView.builder(
                                      keyboardDismissBehavior:
                                          ScrollViewKeyboardDismissBehavior
                                              .onDrag,
                                      itemCount: results.length,
                                      itemBuilder: (context, index) {
                                        final item = results[index];
                                        return ListTile(
                                          leading: _CatalogPhotoThumbnail(
                                            reference: item.photoReference,
                                            category: item.category,
                                          ),
                                          title: Text(
                                            item.displayName(ms ? 'ms' : 'en'),
                                          ),
                                          onTap: () => Navigator.pop(
                                            sheetContext,
                                            item.photoReference,
                                          ),
                                        );
                                      },
                                    ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }
                  return SafeArea(
                    top: false,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  action,
                                  style: theme.textTheme.titleMedium,
                                ),
                              ),
                              const CloseButton(),
                            ],
                          ),
                          if (photo != null)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: _CatalogPhotoThumbnail(
                                reference: photo,
                                category: category,
                              ),
                              title: Text(
                                ms ? 'Guna foto katalog' : 'Use catalog photo',
                              ),
                              trailing: const Icon(Icons.chevron_right_rounded),
                              onTap: () => Navigator.pop(sheetContext, photo),
                            ),
                          if (available?.items.any((item) => item.hasPhoto) ??
                              false)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(Icons.photo_library_outlined),
                              title: Text(
                                ms
                                    ? 'Pilih daripada katalog'
                                    : 'Choose from catalog',
                              ),
                              trailing: const Icon(Icons.chevron_right_rounded),
                              onTap: () => setSheetState(() {
                                query = '';
                                browsing = true;
                              }),
                            ),
                          if (hasPhoto) ...[
                            if (photo != null) const Divider(),
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(Icons.delete_outline),
                              iconColor: colors.error,
                              textColor: colors.error,
                              title: Text(ms ? 'Buang foto' : 'Remove photo'),
                              onTap: () => Navigator.pop(sheetContext, ''),
                            ),
                          ],
                          const SizedBox(height: 8),
                          OutlinedButton(
                            onPressed: () => Navigator.pop(sheetContext),
                            child: Text(ms ? 'Batal' : 'Cancel'),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
        ),
      );
      if (mounted && value != null) widget.onChanged?.call(value);
    }

    final tile = Container(
      width: 72,
      height: 72,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: colors.brightness == Brightness.dark
            ? colors.surfaceContainer
            : Color.alphaBlend(
                colors.onSurface.withValues(alpha: .035),
                colors.surface,
              ),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: InventoryItemPhoto(
        reference: reference,
        fallback: Center(
          child: Icon(
            inventoryCategoryIcon(widget.category),
            color: colors.primary,
            size: 23,
          ),
        ),
      ),
    );

    return Row(
      children: [
        if (hasPhoto)
          Semantics(image: true, label: 'Item photo preview', child: tile)
        else if (hasAction && widget.enabled)
          Tooltip(
            message: action,
            child: InkWell(
              onTap: change,
              borderRadius: BorderRadius.circular(8),
              child: tile,
            ),
          )
        else
          tile,
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                photoLabel,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: hasPhoto ? FontWeight.w700 : null,
                ),
              ),
              if (hasAction) ...[
                const SizedBox(height: 6),
                TextButton(
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    alignment: hasPhoto
                        ? Alignment.centerLeft
                        : Alignment.center,
                  ),
                  onPressed: widget.enabled ? change : null,
                  child: Text(action),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _CatalogPhotoThumbnail extends StatelessWidget {
  const _CatalogPhotoThumbnail({
    required this.reference,
    required this.category,
  });

  final String reference;
  final String category;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 38,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: InventoryItemPhoto(
        reference: reference,
        fallback: Icon(
          inventoryCategoryIcon(category),
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    ),
  );
}

class InventoryItemPhoto extends StatelessWidget {
  const InventoryItemPhoto({
    super.key,
    required this.reference,
    required this.fallback,
    this.fit = BoxFit.cover,
  });

  final String reference;
  final Widget fallback;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final asset = InventoryCatalog.photoAsset(reference);
    if (asset != null) {
      return Image.asset(
        asset,
        fit: fit,
        excludeFromSemantics: true,
        errorBuilder: (_, _, _) => fallback,
      );
    }
    final uri = Uri.tryParse(reference);
    if (uri != null &&
        uri.scheme == 'https' &&
        uri.host.isNotEmpty &&
        !uri.authority.contains('@') &&
        !InventoryCatalog.isBundledReference(reference)) {
      return Image.network(
        reference,
        fit: fit,
        excludeFromSemantics: true,
        frameBuilder: (_, child, frame, _) => frame == null ? fallback : child,
        errorBuilder: (_, _, _) => fallback,
      );
    }
    return fallback;
  }
}

class InventoryCatalogItem {
  final String id;
  final String name;
  final String nameMs;
  final String category;
  final String unit;
  final List<String> alternatives;
  final List<String> aliases;
  final Set<String> workspaceTypes;
  final bool hasPhoto;

  InventoryCatalogItem._({
    required this.id,
    required this.name,
    required this.nameMs,
    required this.category,
    required this.unit,
    required Iterable<String> alternatives,
    required Iterable<String> aliases,
    required Iterable<String> workspaceTypes,
    required this.hasPhoto,
  }) : alternatives = List.unmodifiable(alternatives),
       aliases = List.unmodifiable(aliases),
       workspaceTypes = Set.unmodifiable(workspaceTypes);

  String displayName(String languageCode) =>
      languageCode == 'ms' ? nameMs : name;

  String get photoReference =>
      hasPhoto ? '${InventoryCatalog._photoPrefix}$id' : '';
}

class InventoryCatalog {
  static const categories = [
    'Meat',
    'Dairy',
    'Vegetable',
    'Fruit',
    'Bakery',
    'Other',
  ];
  static const units = ['kg', 'g', 'L', 'ml', 'pcs'];
  static const asset = 'assets/inventory_catalog/items.json';

  // The existing imageUrl field accepts HTTPS references. This reserved,
  // non-network namespace gives bundled photos stable IDs under that contract.
  static const _photoHost = 'velora.invalid';
  static const _photoPrefix = 'https://$_photoHost/inventory-catalog/v1/';
  static final _validId = RegExp(r'^[a-z0-9]+(?:-[a-z0-9]+)*$');
  static final _spaces = RegExp(r'[^a-z0-9]+');

  final List<InventoryCatalogItem> items;

  InventoryCatalog._(Iterable<InventoryCatalogItem> items)
    : items = List.unmodifiable(items);

  static Future<InventoryCatalog> load(AssetBundle bundle) async {
    final json = jsonDecode(await bundle.loadString(asset)) as List<dynamic>;
    final ids = <String>{};
    return InventoryCatalog._(
      json.map((entry) {
        final item = entry as Map<String, dynamic>;
        final id = item['id'] as String;
        final category = item['category'] as String;
        final unit = item['unit'] as String;
        final alternatives = (item['alternatives'] as List<dynamic>)
            .cast<String>();
        if (!_validId.hasMatch(id) ||
            !ids.add(id) ||
            !categories.contains(category) ||
            !units.contains(unit) ||
            alternatives.any((alternative) => !units.contains(alternative))) {
          throw FormatException('Invalid inventory catalog entry', id);
        }
        return InventoryCatalogItem._(
          id: id,
          name: item['name'] as String,
          nameMs: item['nameMs'] as String? ?? item['name'] as String,
          category: category,
          unit: unit,
          alternatives: alternatives,
          aliases: (item['aliases'] as List<dynamic>).cast<String>(),
          workspaceTypes: (item['workspaceTypes'] as List<dynamic>? ?? const [])
              .cast<String>(),
          hasPhoto: item['photo'] == true,
        );
      }),
    );
  }

  static String _normalize(String text) =>
      text.toLowerCase().replaceAll(_spaces, ' ').trim();

  String? photoForName(String name) {
    final query = _normalize(name);
    if (query.isEmpty) return null;
    for (final item in items) {
      if (_normalize(item.name) == query) {
        return item.hasPhoto ? item.photoReference : null;
      }
    }
    final matches = items.where(
      (item) => [
        item.nameMs,
        ...item.aliases,
      ].any((alias) => _normalize(alias) == query),
    );
    return matches.length == 1 && matches.single.hasPhoto
        ? matches.single.photoReference
        : null;
  }

  List<InventoryCatalogItem> search(
    String input, {
    String? workspaceType,
    bool photosOnly = false,
    int limit = 4,
  }) {
    final query = _normalize(input);
    if (query.length < 2) return const [];
    final type = workspaceType == null
        ? null
        : CafeWorkspace.canonicalBusinessType(workspaceType);
    final knownType = CafeWorkspace.categoryLabels.containsKey(type)
        ? type
        : null;
    final matches = <({InventoryCatalogItem item, int rank})>[];
    for (final item in items) {
      if (photosOnly && !item.hasPhoto) continue;
      final name = _normalize(item.name);
      final aliases = [...item.aliases, item.nameMs].map(_normalize);
      final rank = switch (name) {
        _ when name == query => 0,
        _ when aliases.contains(query) => 1,
        _ when name.startsWith(query) => 2,
        _ when aliases.any((alias) => alias.startsWith(query)) => 3,
        _ when name.split(' ').any((word) => word.startsWith(query)) => 4,
        _ => null,
      };
      if (rank != null) matches.add((item: item, rank: rank));
    }
    matches.sort((a, b) {
      final rank = a.rank.compareTo(b.rank);
      if (rank != 0) return rank;
      final aRelevant = a.item.workspaceTypes.any(
        (type) => CafeWorkspace.canonicalBusinessType(type) == knownType,
      );
      final bRelevant = b.item.workspaceTypes.any(
        (type) => CafeWorkspace.canonicalBusinessType(type) == knownType,
      );
      if (aRelevant != bRelevant) return aRelevant ? -1 : 1;

      // Preserve broad two-character workspace suggestions.
      // Prefer concise name matches for more specific searches.
      if (query.length >= 3 && a.rank == 2) {
        final length = _normalize(
          a.item.name,
        ).length.compareTo(_normalize(b.item.name).length);
        if (length != 0) return length;
      }

      return a.item.id.compareTo(b.item.id);
    });
    return matches.take(limit).map((match) => match.item).toList();
  }

  static bool isBundledReference(String value) =>
      Uri.tryParse(value)?.host == _photoHost;

  static String? photoAsset(String value) {
    if (!value.startsWith(_photoPrefix)) return null;
    final id = value.substring(_photoPrefix.length);
    return _validId.hasMatch(id)
        ? 'assets/inventory_catalog/photos/$id.webp'
        : null;
  }
}

class IngredientPurchaseCostFields extends StatefulWidget {
  const IngredientPurchaseCostFields({
    super.key,
    required this.stockUnit,
    required this.enabled,
    this.initial,
    this.initialStockQuantity,
  });

  final String stockUnit;
  final bool enabled;
  final Future<IngredientPurchaseCost?>? initial;
  final String? initialStockQuantity;

  @override
  State<IngredientPurchaseCostFields> createState() =>
      IngredientPurchaseCostFieldsState();
}

class IngredientPurchaseCostFieldsState
    extends State<IngredientPurchaseCostFields> {
  final _amount = TextEditingController();
  final _quantity = TextEditingController();
  String? _unit;
  bool _dirty = false;
  bool _ready = false;
  bool _failed = false;
  bool _customQuantity = false;
  String? _priceError;
  String? _basisError;

  String _text(String en, String ms) =>
      Localizations.localeOf(context).languageCode == 'ms' ? ms : en;

  List<String> get _units => switch (widget.stockUnit) {
    'kg' || 'g' => const ['kg', 'g'],
    'L' || 'ml' => const ['L', 'ml'],
    _ => const ['pcs'],
  };

  @override
  void initState() {
    super.initState();
    _unit = widget.initial == null ? widget.stockUnit : null;
    final initial = widget.initial;
    _ready = initial == null;
    initial?.then(
      (rate) {
        if (!mounted) return;
        setState(() {
          _ready = true;
          _customQuantity = rate == null || !_units.contains(rate.unit);
          if (rate != null) {
            _amount.text = businessMoneyLabel(rate.amountSen).substring(3);
            _quantity.text = rate.quantity;
            _unit = rate.unit;
          }
        });
      },
      onError: (Object _) {
        if (mounted) setState(() => _failed = true);
      },
    );
  }

  @override
  void dispose() {
    _amount.dispose();
    _quantity.dispose();
    super.dispose();
  }

  Map<String, Object>? draft({String? initialStockQuantity}) {
    if (!_ready || _failed) {
      throw const FormatException('Purchase information unavailable.');
    }
    final useStock = widget.initial == null;
    final unit = useStock ? widget.stockUnit : (_unit ?? '');
    final quantity = (useStock ? initialStockQuantity ?? '' : _quantity.text)
        .trim();
    int? price;
    try {
      price = businessMoneySen(_amount.text);
    } on FormatException {
      setState(
        () => _priceError = _text(
          'Enter a valid purchase price in RM.',
          'Masukkan harga belian yang sah dalam RM.',
        ),
      );
    }
    try {
      if (!_units.contains(unit)) {
        throw const FormatException('Incompatible purchase unit.');
      }
      InventoryQuantityCodec.recipeRequirementBase(quantity, unit, 1);
    } on FormatException {
      setState(() {
        _customQuantity = !useStock;
        _basisError = _text(
          'Enter a positive purchase quantity and a compatible unit.',
          'Masukkan kuantiti belian positif dan unit yang serasi.',
        );
      });
      throw const FormatException('Invalid purchase basis.');
    }
    if (price == null) throw const FormatException('Invalid purchase price.');
    final rate = IngredientPurchaseCost.parse({
      'amountSen': price,
      'quantity': quantity,
      'unit': unit,
    });
    return widget.initial != null && !_dirty ? null : rate.toJson();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.enabled && _ready && !_failed;
    final editing = widget.initial != null;
    final units = {..._units, ?_unit};
    final quantity =
        (editing ? _quantity.text : widget.initialStockQuantity ?? '').trim();
    final basisUnit = editing ? _unit : widget.stockUnit;
    final hasBasis = quantity.isNotEmpty && _units.contains(basisUnit);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_failed)
          Text(
            _text(
              'Purchase information unavailable. Reopen Edit Item to retry.',
              'Maklumat pembelian tidak tersedia. Buka semula Sunting Item.',
            ),
          )
        else if (!_ready)
          Text(
            _text(
              'Loading purchase information...',
              'Memuatkan maklumat pembelian...',
            ),
          )
        else ...[
          AddItemTextField(
            label: _text('Purchase Price (RM)', 'Harga Belian (RM)'),
            controller: _amount,
            hint: '0.00',
            helperText: _text(
              hasBasis
                  ? editing
                        ? 'Total purchase price for $quantity $basisUnit.'
                        : 'Total cost for $quantity $basisUnit.'
                  : 'Enter the total purchase cost.',
              hasBasis
                  ? editing
                        ? 'Jumlah harga belian untuk $quantity $basisUnit.'
                        : 'Jumlah kos untuk $quantity $basisUnit.'
                  : 'Masukkan jumlah kos pembelian.',
            ),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            enabled: enabled,
            error: _priceError,
            onChanged: (_) => setState(() {
              _dirty = true;
              _priceError = null;
            }),
          ),
          if (editing)
            TextButton(
              onPressed: enabled
                  ? () => setState(() => _customQuantity = !_customQuantity)
                  : null,
              child: Text(
                _customQuantity
                    ? _text('Hide purchase basis', 'Sembunyikan asas belian')
                    : _text('Edit purchase basis', 'Sunting asas belian'),
              ),
            ),
          if (_customQuantity) ...[
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: AddItemTextField(
                    label: _text('Purchase quantity', 'Kuantiti belian'),
                    controller: _quantity,
                    hint: _text('Enter quantity', 'Masukkan kuantiti'),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    enabled: enabled,
                    error: _basisError,
                    onChanged: (_) => setState(() {
                      _dirty = true;
                      _basisError = null;
                    }),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: AddItemDropdown(
                    label: _text('Purchase unit', 'Unit belian'),
                    value: _unit,
                    hint: _text('Select unit', 'Pilih unit'),
                    items: units.toList(),
                    onChanged: enabled
                        ? (value) => setState(() {
                            _unit = value;
                            _basisError = null;
                            _dirty = true;
                          })
                        : null,
                  ),
                ),
              ],
            ),
          ],
        ],
      ],
    );
  }
}
