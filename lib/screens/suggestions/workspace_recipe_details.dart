import 'package:velora/logic/inventory_quantity_display.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../inventory/widgets_inventory/catalog_ingredient_text.dart';
import '../../core/localization/recipe_title.dart';
import 'widgets_suggestions/discover_recipe_thumbnail.dart';

import '../../logic/inventory_business_date.dart';
import '../../logic/inventory_quantity_codec.dart';
import '../../services/business_insights_service.dart';
import '../../logic/inventory_expiry_policy.dart';
import '../../logic/recipe_stock_preview.dart';
import '../../models/inventory_item.dart';
import '../../models/saved_recipe.dart';
import '../../services/workspace_inventory_https_transport.dart';
import '../inventory/add_item/widgets_add/add_item_text_field.dart';

class WorkspaceRecipeDetails extends StatefulWidget {
  const WorkspaceRecipeDetails({
    super.key,
    required this.recipe,
    required this.inventory,
    required this.access,
    required this.isCurrent,
    this.bookmark,
    this.metadata,
    this.cookNow,
    this.onCooked,
  }) : _menu = null,
       _menuPhoto = null,
       readPreparationCosts = null,
       _selectedPortions = null;

  const WorkspaceRecipeDetails._menuPreparation({
    super.key,
    required this.recipe,
    required this.inventory,
    required this.access,
    required this.isCurrent,
    required this.cookNow,
    required this.onCooked,
    required this.readPreparationCosts,
    required int? selectedPortions,
    required Future<Uint8List?> Function()? menuPhoto,
    required ({String id, String cafeId, int version, int servingYield}) menu,
  }) : _menu = menu,
       _selectedPortions = selectedPortions,
       _menuPhoto = menuPhoto,
       bookmark = null,
       metadata = null;

  factory WorkspaceRecipeDetails.menuPreparation({
    Key? key,
    required Map<String, Object?> registeredMenu,
    required ValueListenable<Map<String, InventoryItem>?> inventory,
    required ValueListenable<bool> access,
    required bool Function() isCurrent,
    WorkspaceInventoryTransport? cookNow,
    VoidCallback? onCooked,
    int? selectedPortions,
    Future<Uint8List?> Function()? menuPhoto,
    Future<Map<String, IngredientPurchaseCost>> Function(Iterable<String>)?
    readPreparationCosts,
  }) {
    final menuId = registeredMenu['menuId'];
    final cafeId = registeredMenu['cafeId'];
    final version = registeredMenu['version'];
    final servingYield = registeredMenu['servingYield'];
    final name = registeredMenu['menuName'];
    final requirements = registeredMenu['ingredientRequirements'];
    if ((selectedPortions != null &&
            (selectedPortions < 1 || selectedPortions > 20)) ||
        registeredMenu['configuration'] != 'registered' ||
        registeredMenu['state'] != 'active' ||
        !SavedRecipeValidation.id(menuId) ||
        !SavedRecipeValidation.id(cafeId) ||
        version is! int ||
        version < 1 ||
        version > 9007199254740991 ||
        servingYield is! int ||
        servingYield < 1 ||
        servingYield > 20 ||
        name is! String ||
        requirements is! List<Object?>) {
      throw const FormatException('Invalid registered menu.');
    }
    return WorkspaceRecipeDetails._menuPreparation(
      key: key,
      recipe: SavedRecipeContent.menuPreparation(name, requirements),
      inventory: inventory,
      access: access,
      isCurrent: isCurrent,
      cookNow: cookNow,
      onCooked: onCooked,
      selectedPortions: selectedPortions,
      readPreparationCosts: readPreparationCosts,
      menuPhoto: menuPhoto,
      menu: (
        id: menuId as String,
        cafeId: cafeId as String,
        version: version,
        servingYield: servingYield,
      ),
    );
  }

  final ({String id, String cafeId, int version, int servingYield})? _menu;
  final Future<Uint8List?> Function()? _menuPhoto;
  final int? _selectedPortions;

  final SavedRecipeContent recipe;
  final ValueListenable<Map<String, InventoryItem>?> inventory;
  final ValueListenable<bool> access;
  final bool Function() isCurrent;
  final Widget? bookmark;
  final Widget? metadata;
  final WorkspaceInventoryTransport? cookNow;
  final VoidCallback? onCooked;
  final Future<Map<String, IngredientPurchaseCost>> Function(Iterable<String>)?
  readPreparationCosts;

  @override
  State<WorkspaceRecipeDetails> createState() => _WorkspaceRecipeDetailsState();
}

class _WorkspaceRecipeDetailsState extends State<WorkspaceRecipeDetails> {
  int _portions = 1;
  bool _showInstructions = false;
  bool _showAllIngredients = false;
  bool _cooking = false;
  late Listenable _changes = Listenable.merge([
    widget.inventory,
    widget.access,
  ]);

  Future<InventoryCatalog>? _ingredientCatalog;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ingredientCatalog = InventoryCatalog.load(DefaultAssetBundle.of(context));
  }

  Future<ImageProvider?> _resolveRecipePhoto() async {
    if (widget._menu != null) {
      final bytes = await widget._menuPhoto?.call();
      return bytes == null ? null : MemoryImage(bytes);
    }
    final asset = await DiscoverRecipePhotoCatalog.resolve(widget.recipe.title);
    return asset == null ? null : AssetImage(asset);
  }

  late Future<ImageProvider?> _recipePhoto = _resolveRecipePhoto();

  void _evictMenuPhoto() {
    unawaited(
      _recipePhoto.then<void>((provider) async {
        if (provider is MemoryImage) await provider.evict();
      }, onError: (Object _, StackTrace _) {}),
    );
  }

  @override
  void dispose() {
    if (widget._menuPhoto != null) _evictMenuPhoto();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant WorkspaceRecipeDetails oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.inventory != widget.inventory ||
        oldWidget.access != widget.access) {
      _changes = Listenable.merge([widget.inventory, widget.access]);
    }

    if (oldWidget.recipe != widget.recipe) {
      _showInstructions = false;
      _showAllIngredients = false;
    }

    if (oldWidget.recipe.title != widget.recipe.title ||
        oldWidget._menu != widget._menu ||
        oldWidget._menuPhoto != widget._menuPhoto) {
      if (oldWidget._menuPhoto != null) _evictMenuPhoto();
      _recipePhoto = _resolveRecipePhoto();
    }
  }

  Widget _recipeHero(BuildContext context, bool ms) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    Widget fallback() => ColoredBox(
      color: colors.surfaceContainerLow,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.restaurant_menu_outlined,
              size: 32,
              color: colors.onSurfaceVariant,
            ),
            const SizedBox(height: 8),
            Text(
              widget._menu != null
                  ? (ms ? 'Tiada gambar menu' : 'No menu photo')
                  : (ms ? 'Tiada gambar resipi' : 'No recipe photo'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: FutureBuilder<ImageProvider?>(
          key: ValueKey(_recipePhoto),
          future: _recipePhoto,
          builder: (context, snapshot) {
            final verifiedTitle =
                DiscoverRecipePhotoCatalog.titleWithVerifiedIngredients(
                  widget.recipe.title,
                  [
                    for (final ingredient in widget.recipe.ingredients)
                      if (widget.inventory.value?[ingredient.itemId]
                          case final item?
                          when item.id == ingredient.itemId && !item.isArchived)
                        item.name,
                    for (final ingredient in widget.recipe.missingIngredients)
                      ingredient.name,
                  ],
                );
            final photo = widget._menu != null
                ? snapshot.data
                : (verifiedTitle.isEmpty ? null : snapshot.data);

            if (snapshot.connectionState != ConnectionState.done) {
              return const SizedBox.shrink();
            }
            if (snapshot.hasError || photo == null) {
              return fallback();
            }

            return Image(
              image: photo,
              fit: BoxFit.cover,
              width: double.infinity,
              semanticLabel: widget._menu != null
                  ? (ms ? 'Gambar menu' : 'Menu photo')
                  : ms
                  ? 'Gambar rujukan ${recipeTitleForDisplay(widget.recipe.title, 'ms')}'
                  : 'Reference photo of ${recipeTitleForDisplay(widget.recipe.title, 'en')}',
              frameBuilder: (context, child, frame, synchronous) {
                return synchronous || frame != null
                    ? child
                    : const SizedBox.shrink();
              },
              errorBuilder: (_, _, _) => fallback(),
            );
          },
        ),
      ),
    );
  }

  String _label(RecipeAvailability status, bool ms) => switch (status) {
    RecipeAvailability.available => ms ? 'Sedia digunakan' : 'Ready to use',
    RecipeAvailability.missing => ms ? 'Bahan tiada' : 'Unavailable',
    RecipeAvailability.insufficient =>
      ms ? 'Stok tidak mencukupi' : 'Insufficient stock',
    RecipeAvailability.expired => ms ? 'Telah luput' : 'Expired',
    RecipeAvailability.unsupported =>
      ms ? 'Kuantiti atau unit tidak disokong' : 'Unsupported quantity or unit',
    RecipeAvailability.unknown =>
      ms ? 'Stok belum disahkan' : 'Stock unverified',
  };

  TextStyle? _sectionStyle(BuildContext context) => Theme.of(
    context,
  ).textTheme.titleSmall?.copyWith(fontSize: 14, fontWeight: FontWeight.w600);

  TextStyle? _bodyStyle(BuildContext context) => Theme.of(
    context,
  ).textTheme.bodyMedium?.copyWith(fontSize: 13, height: 1.45);

  Color _statusColor(BuildContext context, RecipeAvailability status) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;

    return switch (status) {
      RecipeAvailability.available =>
        dark ? const Color(0xFF86C99A) : const Color(0xFF287744),
      RecipeAvailability.expired => theme.colorScheme.error,
      RecipeAvailability.insufficient ||
      RecipeAvailability.unsupported ||
      RecipeAvailability.missing => theme.colorScheme.error,
      RecipeAvailability.unknown => theme.colorScheme.onSurfaceVariant,
    };
  }

  Widget _statusLine(
    BuildContext context, {
    required IconData icon,
    required String text,
    required Color color,
  }) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, size: 16, color: color),
      const SizedBox(width: 6),
      Expanded(
        child: Text(
          text,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            fontSize: 12,
            height: 1.4,
            color: color,
          ),
        ),
      ),
    ],
  );

  Widget _divider() => const Padding(
    padding: EdgeInsets.symmetric(vertical: 8),
    child: Divider(height: 1),
  );

  Widget _stepper(bool ms, VoidCallback updateSheet, {required bool enabled}) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    Widget control({
      required IconData icon,
      required String tooltip,
      required VoidCallback? onPressed,
    }) => IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      padding: EdgeInsets.zero,
      icon: Container(
        width: 26,
        height: 26,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: onPressed == null ? colors.outlineVariant : colors.outline,
          ),
        ),
        child: Icon(icon, size: 16),
      ),
    );

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        control(
          icon: Icons.remove,
          tooltip: ms ? 'Kurangkan hidangan' : 'Decrease portions',
          onPressed: !enabled || _portions <= 1
              ? null
              : () {
                  setState(() => _portions--);
                  updateSheet();
                },
        ),
        Flexible(
          child: Text(
            '$_portions×',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        control(
          icon: Icons.add,
          tooltip: ms ? 'Tambah hidangan' : 'Increase portions',
          onPressed: !enabled || _portions >= 20
              ? null
              : () {
                  setState(() => _portions++);
                  updateSheet();
                },
        ),
      ],
    );
  }

  Widget _sectionTabs(BuildContext context, bool ms) {
    if (widget._menu != null) {
      return const SizedBox.shrink();
    }

    final colors = Theme.of(context).colorScheme;
    return Row(
      children: [
        for (final instructions in [false, true])
          Expanded(
            child: Semantics(
              selected: instructions == _showInstructions,
              child: Container(
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      width: 2,
                      color: instructions == _showInstructions
                          ? colors.primary
                          : colors.outlineVariant,
                    ),
                  ),
                ),
                child: TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    foregroundColor: instructions == _showInstructions
                        ? colors.primary
                        : colors.onSurfaceVariant,
                    textStyle: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  onPressed: () =>
                      setState(() => _showInstructions = instructions),
                  child: Text(
                    instructions
                        ? (ms ? 'Cara Penyediaan' : 'Instructions')
                        : (ms ? 'Bahan-bahan' : 'Ingredients'),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _ingredientCard(BuildContext context, Widget child) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return Container(
      constraints: const BoxConstraints(minHeight: 54),
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: dark
            ? theme.colorScheme.surfaceContainerLow
            : const Color(0xFFFCFCFC),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: dark
              ? theme.colorScheme.outlineVariant
              : const Color(0xFFDDDDDD),
        ),
      ),
      child: child,
    );
  }

  Widget _ingredientPhoto(InventoryItem? item, Widget fallback) =>
      FutureBuilder<InventoryCatalog>(
        future: _ingredientCatalog,
        builder: (context, snapshot) {
          final stored = item?.imageUrl ?? '';
          final reference = stored.isNotEmpty
              ? stored
              : item == null
              ? ''
              : snapshot.data?.photoForName(item.name) ?? '';
          return InventoryItemPhoto(
            reference: reference,
            fit: BoxFit.contain,
            fallback: fallback,
          );
        },
      );

  Widget _ingredientRows(
    bool ms,
    DateTime now,
    Iterable<SavedRecipeIngredient> ingredients,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final ingredient in ingredients)
          Builder(
            builder: (context) {
              final theme = Theme.of(context);
              final colors = theme.colorScheme;
              final row = checkRecipeStock(
                ingredient,
                widget.inventory.value,
                now,
                portions:
                    widget._selectedPortions ?? widget._menu?.servingYield ?? 1,
                allowUnitNormalization: true,
              );

              final available = row.status == RecipeAvailability.available;
              final statusColor = _statusColor(context, row.status);
              final details = [
                if (row.status == RecipeAvailability.insufficient &&
                    row.shortage != null)
                  ms
                      ? 'Perlu ${row.shortage} lagi'
                      : 'Need ${row.shortage} more'
                else if (row.status == RecipeAvailability.insufficient)
                  ms ? 'Stok tidak cukup' : 'Not enough stock'
                else if (row.status == RecipeAvailability.missing)
                  ms ? 'Tiada dalam inventori' : 'Not in inventory'
                else
                  _label(row.status, ms),
                if (row.item case final item?)
                  '${inventoryQuantityDisplay(item.quantity, item.unit)} ${ms ? 'dalam stok' : 'in stock'}',
              ];

              final quantity = Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      row.required,
                      textAlign: TextAlign.end,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    available ? Icons.check_circle_outline : Icons.info_outline,
                    color: statusColor,
                    size: 16,
                  ),
                ],
              );

              final days = row.item == null
                  ? null
                  : InventoryBusinessDate.daysUntil(row.item!.expiryDate, now);
              final expiry = switch (days) {
                null => null,
                < 0 => ms ? 'Telah luput' : 'Expired',
                0 => ms ? 'Luput hari ini' : 'Expires today',
                1 => ms ? 'Luput esok' : 'Expires tomorrow',
                <= InventoryExpiryPolicy.nearExpiryDays =>
                  ms ? 'Luput dalam $days hari' : 'Expires in $days days',
                _ => null,
              };
              return _ingredientCard(
                context,
                LayoutBuilder(
                  builder: (context, constraints) {
                    final compact =
                        constraints.maxWidth < 300 ||
                        MediaQuery.textScalerOf(context).scale(13) > 18;

                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          clipBehavior: Clip.antiAlias,
                          decoration: BoxDecoration(
                            color: colors.surface,
                            borderRadius: BorderRadius.circular(7),
                          ),
                          foregroundDecoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(7),
                            border: Border.all(
                              color: theme.brightness == Brightness.dark
                                  ? colors.outlineVariant
                                  : const Color(0xFFDDDDDD),
                            ),
                          ),
                          child: _ingredientPhoto(
                            row.item,
                            Icon(
                              inventoryCategoryIcon(row.item?.category ?? ''),
                              size: 18,
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              CatalogIngredientText(
                                row.item,
                                fallback: ms ? 'Bahan tiada' : 'Unavailable',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                details.first,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontSize: 11,
                                  height: 1.2,
                                  color: statusColor,
                                ),
                              ),
                              for (final detail in details.skip(1))
                                Text(
                                  detail,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    fontSize: 11,
                                    height: 1.2,
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                              if (expiry != null)
                                Text(
                                  expiry,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    fontSize: 11,
                                    color: days! < 0
                                        ? colors.error
                                        : theme.brightness == Brightness.dark
                                        ? const Color(0xFFF0C078)
                                        : const Color(0xFF956118),
                                  ),
                                ),
                              if (compact) ...[
                                const SizedBox(height: 4),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: quantity,
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (!compact) ...[
                          const SizedBox(width: 8),
                          Flexible(
                            flex: 0,
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: constraints.maxWidth * .33,
                              ),
                              child: quantity,
                            ),
                          ),
                        ],
                      ],
                    );
                  },
                ),
              );
            },
          ),
      ],
    );
  }

  Widget _missingIngredient(
    BuildContext context,
    RecipeMissingIngredient item,
    RecipeAvailability status,
    InventoryItem? stock,
    bool ms,
  ) => _ingredientCard(
    context,
    Row(
      children: [
        if (stock != null)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: SizedBox.square(
              dimension: 34,
              child: _ingredientPhoto(
                stock,
                Icon(inventoryCategoryIcon(stock.category), size: 18),
              ),
            ),
          ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.name,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
              Text(_label(status, ms), style: const TextStyle(fontSize: 12)),
              if (stock != null)
                Text(
                  '${inventoryQuantityDisplay(stock.quantity, stock.unit)} ${ms ? 'dalam stok' : 'in stock'}',
                  style: const TextStyle(fontSize: 12),
                ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Align(
            alignment: Alignment.centerRight,
            child: Text(
              inventoryQuantityDisplay(item.quantity, item.unit),
              textAlign: TextAlign.end,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _instruction(BuildContext context, int index, String step) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: MediaQuery.textScalerOf(context).scale(24),
            child: Text(
              '${index + 1}.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.primary,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                height: 1.5,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              step,
              style: _bodyStyle(context)?.copyWith(fontSize: 13, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }

  int? _maximumMenuServings(Map<String, InventoryItem>? stock, DateTime now) {
    if (stock == null) return null;

    for (var portions = 20; portions >= 1; portions--) {
      if (recipeStockOutPlan(widget.recipe, stock, now, portions) != null) {
        return portions;
      }
    }
    return 0;
  }

  Future<void> _review(bool ms) async {
    if (!mounted || _cooking || !widget.access.value || !widget.isCurrent()) {
      return;
    }

    final menu = widget._menu;
    _portions = widget._selectedPortions ?? menu?.servingYield ?? 1;
    final recipe = widget.recipe;
    final transport = widget.cookNow;
    final enabled = transport?.supportsRecipeStockOut == true;
    final reviewChanges = Listenable.merge([
      _changes,
      transport?.currentSession()?.workspace,
    ]);
    final excluded = <String>{};
    final rates = widget.readPreparationCosts?.call(
      recipe.ingredients.map((row) => row.itemId),
    );
    rates?.ignore();
    String? operationId;
    String? submittedPlan;
    String? feedback;
    var finished = false;
    var uncertain = false;

    bool current() =>
        mounted &&
        identical(recipe, widget.recipe) &&
        menu == widget._menu &&
        identical(transport, widget.cookNow) &&
        widget.access.value &&
        widget.isCurrent();

    final messenger = ScaffoldMessenger.maybeOf(context);
    await showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
          ? AnimationStyle.noAnimation
          : null,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => ListenableBuilder(
          listenable: reviewChanges,
          builder: (context, _) {
            final hasAccess = current();
            final now = DateTime.now();
            final stock = widget.inventory.value;
            final ownerOverride =
                menu != null &&
                transport?.currentSession()?.workspace.isOwner == true;
            final subset = excluded.isNotEmpty;
            final portions = subset ? menu!.servingYield : _portions;
            final selected = recipe.ingredients
                .where((row) => !excluded.contains(row.itemId))
                .toList();
            final requirements = selected
                .map(
                  (row) => {
                    'itemId': row.itemId,
                    'quantity': row.quantity.toString(),
                    'unit': row.unit,
                  },
                )
                .toList();
            final preparation = subset && selected.isNotEmpty
                ? SavedRecipeContent.menuPreparation(recipe.title, requirements)
                : recipe;

            final theme = Theme.of(context);
            final colors = theme.colorScheme;

            final rows = hasAccess
                ? widget.recipe.ingredients
                      .map(
                        (ingredient) => checkRecipeStock(
                          ingredient,
                          stock,
                          now,
                          portions: portions,
                          allowUnitNormalization: true,
                        ),
                      )
                      .toList()
                : null;

            final ready =
                hasAccess &&
                selected.isNotEmpty &&
                (!subset || ownerOverride) &&
                widget.recipe.missingIngredients.isEmpty &&
                rows != null &&
                rows.indexed.every(
                  (entry) =>
                      excluded.contains(recipe.ingredients[entry.$1].itemId) ||
                      entry.$2.status == RecipeAvailability.available,
                );

            final plan = enabled && ready
                ? recipeStockOutPlan(preparation, stock, now, portions)
                : null;
            final planKey = plan == null
                ? null
                : jsonEncode([portions, plan.ingredients, plan.requirements]);

            Future<void> confirm() async {
              if (!current() ||
                  transport?.canAccessRecipeStockOut != true ||
                  (menu != null &&
                      transport?.currentSession()?.workspace.cafeId !=
                          menu.cafeId) ||
                  _cooking ||
                  finished) {
                return;
              }
              if (!uncertain) {
                final latest = recipeStockOutPlan(
                  preparation,
                  widget.inventory.value,
                  DateTime.now(),
                  portions,
                );
                if (latest == null ||
                    plan == null ||
                    planKey !=
                        jsonEncode([
                          portions,
                          latest.ingredients,
                          latest.requirements,
                        ])) {
                  return;
                }
                if (submittedPlan != planKey) {
                  final random = Random.secure();
                  operationId = List.generate(
                    16,
                    (_) =>
                        random.nextInt(256).toRadixString(16).padLeft(2, '0'),
                  ).join();
                  submittedPlan = planKey;
                }
              }
              final key = operationId!;
              setSheetState(() {
                _cooking = true;
                feedback = null;
              });
              try {
                if (!uncertain) {
                  await transport!.deductRecipe(
                    operationId: key,
                    ingredients: plan!.ingredients,
                    portions: portions,
                    requirements: menu == null ? plan.requirements : null,
                    menuId: menu?.id,
                    expectedMenuVersion: menu?.version,
                    subset: subset,
                  );
                } else if (await transport!.confirmOperation(
                      'recipe-stock-out',
                      key,
                      allowGuardedObservation: true,
                    ) ==
                    null) {
                  throw const InventoryHttpsFailure(
                    'unconfirmed',
                    outcomeUnknown: true,
                  );
                }
                finished = true;
                uncertain = false;
                feedback = ms
                    ? 'Stok berjaya ditolak.'
                    : 'Stock deducted successfully.';
                if (current()) {
                  widget.onCooked?.call();
                  if (current() &&
                      context.mounted &&
                      ModalRoute.of(context)?.isCurrent == true) {
                    Navigator.of(context).pop();
                    if (messenger != null && messenger.mounted) {
                      messenger.showSnackBar(
                        SnackBar(
                          content: Text(feedback!),
                          behavior: SnackBarBehavior.floating,
                          duration: const Duration(seconds: 3),
                        ),
                      );
                    }
                  }
                }
              } on InventoryHttpsFailure catch (error) {
                uncertain = error.outcomeUnknown;
                if (error.code == 'inventory-operation-pending') {
                  await transport!.recoverPending();
                  finished = true;
                }
                feedback = finished
                    ? (ms
                          ? 'Semak perubahan stok terdahulu.'
                          : 'Review the earlier stock change.')
                    : uncertain
                    ? (ms
                          ? 'Potongan stok belum disahkan.'
                          : 'Stock deduction is unconfirmed.')
                    : (ms
                          ? 'Potongan stok gagal. Semak stok sebelum mencuba lagi.'
                          : 'Stock deduction failed. Check stock before trying again.');
                if (veloraCookNowInAppDiagnostics) {
                  final diagnostic = veloraCookNowFailureDiagnostic(error);
                  feedback =
                      '$feedback\n\n${diagnostic ?? 'Diagnostic details unavailable.\nOutcome unknown: ${error.outcomeUnknown}'}';
                }
              } finally {
                _cooking = false;
                if (context.mounted) setSheetState(() {});
              }
            }

            final small = theme.textTheme.bodySmall?.copyWith(
              fontSize: 12,
              height: 1.4,
            );

            return SafeArea(
              top: false,
              child: Center(
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: 520,
                    maxHeight: MediaQuery.sizeOf(context).height * .82,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Flexible(
                          child: SingleChildScrollView(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        widget._menu != null
                                            ? (ms
                                                  ? 'Sediakan Menu'
                                                  : 'Prepare Menu')
                                            : (ms
                                                  ? 'Masak Sekarang'
                                                  : 'Cook Now'),
                                        style: theme.textTheme.titleMedium
                                            ?.copyWith(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w600,
                                            ),
                                      ),
                                    ),
                                    CloseButton(
                                      onPressed: () => Navigator.pop(context),
                                    ),
                                  ],
                                ),
                                if (!hasAccess)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: Text(
                                      ms
                                          ? 'Akses ruang kerja telah berubah.'
                                          : 'Workspace access has changed.',
                                      style: small,
                                    ),
                                  )
                                else ...[
                                  Text(
                                    recipeTitleForDisplay(
                                      widget.recipe.title,
                                      ms ? 'ms' : 'en',
                                    ),
                                    style: small?.copyWith(
                                      color: colors.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Wrap(
                                    alignment: WrapAlignment.spaceBetween,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    spacing: 8,
                                    runSpacing: 4,
                                    children: [
                                      Text(
                                        ms ? 'Hidangan' : 'Servings',
                                        style: _sectionStyle(context),
                                      ),
                                      if (widget._selectedPortions != null)
                                        Text('$portions')
                                      else
                                        _stepper(
                                          ms,
                                          () => setSheetState(() {}),
                                          enabled:
                                              !_cooking &&
                                              !uncertain &&
                                              !finished &&
                                              !subset,
                                        ),
                                    ],
                                  ),
                                  if (widget._selectedPortions == null)
                                    Text(
                                      widget._menu != null
                                          ? (ms
                                                ? '1× menggunakan kuantiti asal bahan.'
                                                : '1× uses the original ingredient quantities.')
                                          : ms
                                          ? '1× menggunakan kuantiti asal resipi.'
                                          : '1× uses the original recipe quantities.',
                                      style: small?.copyWith(
                                        color: colors.onSurfaceVariant,
                                      ),
                                    ),
                                  const SizedBox(height: 12),
                                  const Divider(height: 1),
                                  const SizedBox(height: 16),
                                  Text(
                                    ms
                                        ? 'Stok untuk ditolak'
                                        : 'Stock to deduct',
                                    style: _sectionStyle(context),
                                  ),
                                  const SizedBox(height: 8),
                                  if (rows != null)
                                    for (final (index, row) in rows.indexed)
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 7,
                                        ),
                                        child: Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            if (ownerOverride)
                                              Checkbox(
                                                key: ValueKey((
                                                  'prepare-ingredient',
                                                  recipe
                                                      .ingredients[index]
                                                      .itemId,
                                                )),
                                                value: !excluded.contains(
                                                  recipe
                                                      .ingredients[index]
                                                      .itemId,
                                                ),
                                                onChanged:
                                                    _cooking ||
                                                        uncertain ||
                                                        finished
                                                    ? null
                                                    : (include) {
                                                        final id = recipe
                                                            .ingredients[index]
                                                            .itemId;
                                                        setSheetState(() {
                                                          if (include == true) {
                                                            excluded.remove(id);
                                                          } else {
                                                            excluded.add(id);
                                                            if (widget
                                                                    ._selectedPortions ==
                                                                null) {
                                                              _portions = menu
                                                                  .servingYield;
                                                            }
                                                          }
                                                        });
                                                      },
                                              ),
                                            Expanded(
                                              flex: 5,
                                              child: CatalogIngredientText(
                                                row.item,
                                                fallback: ms
                                                    ? 'Bahan tiada'
                                                    : 'Unavailable',
                                                style: small?.copyWith(
                                                  color: colors.onSurface,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              flex: 3,
                                              child: Text(
                                                [
                                                  ms
                                                      ? 'Perlu: ${row.required}'
                                                      : 'Required: ${row.required}',
                                                  if (row.available
                                                      case final available?)
                                                    ms
                                                        ? 'Ada: $available'
                                                        : 'Available: $available',
                                                  if (!excluded.contains(
                                                        recipe
                                                            .ingredients[index]
                                                            .itemId,
                                                      ) &&
                                                      row.shortage != null)
                                                    ms
                                                        ? 'Tambah stok: ${row.shortage}'
                                                        : 'Restock: ${row.shortage}',
                                                  if (row.status !=
                                                      RecipeAvailability
                                                          .available)
                                                    _label(row.status, ms),
                                                ].join('\n'),
                                                textAlign: TextAlign.end,
                                                style: small?.copyWith(
                                                  color: colors.onSurface,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            Tooltip(
                                              message: _label(row.status, ms),
                                              child: Icon(
                                                row.status ==
                                                        RecipeAvailability
                                                            .available
                                                    ? Icons.check_circle_outline
                                                    : Icons.info_outline,
                                                size: 15,
                                                color: _statusColor(
                                                  context,
                                                  row.status,
                                                ),
                                                semanticLabel: _label(
                                                  row.status,
                                                  ms,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                  if (subset)
                                    Text(
                                      ms
                                          ? 'Bahan dipilih berbeza daripada resipi standard.'
                                          : 'Selected ingredients differ from the standard recipe.',
                                      style: small,
                                    ),
                                  if (ownerOverride && rates != null)
                                    FutureBuilder<
                                      Map<String, IngredientPurchaseCost>
                                    >(
                                      future: rates,
                                      builder: (context, snapshot) {
                                        final costs = snapshot.data;
                                        final estimate = costs == null
                                            ? null
                                            : estimateMenuIngredientCost(
                                                requirements: selected.map(
                                                  (row) => (
                                                    itemId: row.itemId,
                                                    quantity: row.quantity
                                                        .toString(),
                                                    unit: row.unit,
                                                    stockUnit:
                                                        stock?[row.itemId]
                                                            ?.unit,
                                                  ),
                                                ),
                                                rates: costs,
                                                yield: portions,
                                              );
                                        final value = estimate == null
                                            ? (ms
                                                  ? 'Tidak tersedia'
                                                  : 'Unavailable')
                                            : businessMoneyLabel(
                                                estimate.batchSen,
                                              );
                                        return Text(
                                          ms
                                              ? 'Anggaran kos penyediaan: $value'
                                              : 'Estimated preparation cost: $value',
                                          style: small,
                                        );
                                      },
                                    ),
                                  if (!ready || (enabled && plan == null)) ...[
                                    const SizedBox(height: 8),
                                    _statusLine(
                                      context,
                                      icon: Icons.info_outline,
                                      text: widget.inventory.value == null
                                          ? _label(
                                              RecipeAvailability.unknown,
                                              ms,
                                            )
                                          : (ms
                                                ? 'Semak bahan'
                                                : 'Check ingredients'),
                                      color: _statusColor(
                                        context,
                                        widget.inventory.value == null
                                            ? RecipeAvailability.unknown
                                            : RecipeAvailability.insufficient,
                                      ),
                                    ),
                                  ],
                                ],
                              ],
                            ),
                          ),
                        ),
                        if (hasAccess) ...[
                          const SizedBox(height: 12),
                          const Divider(height: 1),
                          const SizedBox(height: 12),
                          Text(
                            !hasAccess || !enabled
                                ? (ms
                                      ? 'Potongan stok untuk resipi belum tersedia.'
                                      : 'Stock deduction is currently unavailable.')
                                : feedback ??
                                      (ms
                                          ? 'Semak potongan stok sebelum mengesahkan.'
                                          : 'Review the stock deductions before confirming.'),
                            style: small?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 10),
                          FilledButton(
                            onPressed:
                                hasAccess &&
                                    transport?.canAccessRecipeStockOut ==
                                        true &&
                                    (plan != null || uncertain) &&
                                    !_cooking &&
                                    !finished
                                ? confirm
                                : null,
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 48),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: Text(
                              _cooking
                                  ? (ms ? 'Menyemak…' : 'Checking…')
                                  : uncertain
                                  ? (ms ? 'Semak status' : 'Check status')
                                  : widget._menu != null
                                  ? (ms
                                        ? 'Sahkan & Sediakan'
                                        : 'Confirm & Prepare')
                                  : (ms
                                        ? 'Sahkan dan Masak'
                                        : 'Confirm & Cook'),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );

    if (mounted) {
      setState(() => _portions = 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ms = Localizations.localeOf(context).languageCode == 'ms';
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: _changes,
      builder: (context, _) {
        final current = widget.access.value && widget.isCurrent();
        final now = DateTime.now();
        final declared = current && widget.recipe.missingIngredients.isNotEmpty
            ? previewRecipeAvailability(
                widget.recipe,
                widget.inventory.value,
                now,
                portions:
                    widget._selectedPortions ?? widget._menu?.servingYield ?? 1,
              )
            : null;
        final rows = current
            ? widget.recipe.ingredients
                  .map(
                    (i) => checkRecipeStock(
                      i,
                      widget.inventory.value,
                      now,
                      portions:
                          widget._selectedPortions ??
                          widget._menu?.servingYield ??
                          1,
                      allowUnitNormalization: true,
                    ),
                  )
                  .toList()
            : null;
        final ready =
            (declared?.issues.isEmpty ?? true) &&
            rows?.every((r) => r.status == RecipeAvailability.available) ==
                true;
        final expiringCount =
            rows
                ?.map((row) => row.item)
                .whereType<InventoryItem>()
                .where(
                  (item) => InventoryExpiryPolicy.isNearExpiry(
                    item.expiryDate,
                    now: now,
                  ),
                )
                .map((item) => item.id)
                .toSet()
                .length ??
            0;
        final maximumMenuServings = current && widget._menu != null
            ? _maximumMenuServings(widget.inventory.value, now)
            : null;
        final classification = widget.recipe.classification;
        final ingredientCount =
            widget.recipe.ingredients.length +
            widget.recipe.missingIngredients.length;
        final visibleCount = _showAllIngredients
            ? ingredientCount
            : min(3, ingredientCount);
        final visibleRegular = min(
          visibleCount,
          widget.recipe.ingredients.length,
        );
        final visibleMissing = visibleCount - visibleRegular;
        return Scaffold(
          appBar: AppBar(
            title: Text(
              widget._menu != null
                  ? (ms ? 'Butiran Menu' : 'Menu Details')
                  : (ms ? 'Butiran Resipi' : 'Recipe Details'),
              style: theme.textTheme.titleMedium?.copyWith(
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            actions: [if (current && widget.bookmark != null) widget.bookmark!],
          ),
          body: !current
              ? Center(
                  child: Text(
                    ms
                        ? 'Akses ruang kerja telah berubah.'
                        : 'This recipe is no longer available because workspace access changed.',
                  ),
                )
              : Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 600),
                    child: ListView(
                      padding: EdgeInsets.fromLTRB(
                        MediaQuery.sizeOf(context).width < 375 ? 12 : 16,
                        12,
                        MediaQuery.sizeOf(context).width < 375 ? 12 : 16,
                        24 + MediaQuery.paddingOf(context).bottom,
                      ),
                      children: [
                        _recipeHero(context, ms),
                        if (widget._menu != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              maximumMenuServings == null
                                  ? (ms
                                        ? 'Hidangan maksimum: Belum disahkan'
                                        : 'Maximum servings: Unverified')
                                  : (ms
                                        ? 'Hidangan maksimum: $maximumMenuServings'
                                        : 'Maximum servings: $maximumMenuServings'),
                              key: const ValueKey('menu-maximum-servings'),
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                        const SizedBox(height: 12),
                        Text(
                          recipeTitleForDisplay(
                            widget.recipe.title,
                            ms ? 'ms' : 'en',
                          ),
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            height: 1.25,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          widget.recipe.whyRecommended,
                          style: _bodyStyle(context)?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        if (widget.metadata != null) ...[
                          const SizedBox(height: 8),
                          widget.metadata!,
                        ],
                        const SizedBox(height: 12),
                        _statusLine(
                          context,
                          icon: ready
                              ? Icons.check_circle_outline
                              : Icons.info_outline,
                          text: ready
                              ? (widget._menu != null
                                    ? (ms
                                          ? 'Sedia untuk disediakan'
                                          : 'Ready to prepare')
                                    : (ms
                                          ? 'Sedia untuk dimasak'
                                          : 'Ready to make'))
                              : widget.inventory.value == null
                              ? _label(RecipeAvailability.unknown, ms)
                              : (ms ? 'Semak bahan' : 'Check ingredients'),
                          color: _statusColor(
                            context,
                            ready
                                ? RecipeAvailability.available
                                : RecipeAvailability.unknown,
                          ),
                        ),
                        const SizedBox(height: 8),
                        _divider(),
                        _sectionTabs(context, ms),
                        const SizedBox(height: 12),
                        AnimatedSize(
                          duration: MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : const Duration(milliseconds: 180),
                          alignment: Alignment.topCenter,
                          child: widget._menu == null && _showInstructions
                              ? Column(
                                  children: [
                                    for (final (index, step)
                                        in widget.recipe.steps.indexed)
                                      _instruction(context, index, step),
                                  ],
                                )
                              : Column(
                                  key: const ValueKey(
                                    'recipe-ingredients-list',
                                  ),
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    if (expiringCount > 0)
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          bottom: 6,
                                        ),
                                        child: Text(
                                          ms
                                              ? '$expiringCount bahan hampir luput'
                                              : expiringCount == 1
                                              ? '1 ingredient expiring soon'
                                              : '$expiringCount ingredients expiring soon',
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(fontSize: 11),
                                        ),
                                      ),
                                    if (classification == null) ...[
                                      _ingredientRows(
                                        ms,
                                        now,
                                        widget.recipe.ingredients.take(
                                          visibleRegular,
                                        ),
                                      ),
                                      for (final item
                                          in widget.recipe.missingIngredients
                                              .take(visibleMissing))
                                        _missingIngredient(
                                          context,
                                          item,
                                          declared?.declaredIngredients[item
                                                  .name] ??
                                              RecipeAvailability.missing,
                                          declared?.declaredStock[item.name],
                                          ms,
                                        ),
                                    ] else ...[
                                      for (final role in [false, true]) ...[
                                        Text(
                                          role
                                              ? (ms
                                                    ? 'Perasa dan Keperluan Memasak'
                                                    : 'Seasonings & Cooking Essentials')
                                              : (ms
                                                    ? 'Bahan Utama'
                                                    : 'Main Ingredients'),
                                          style: theme.textTheme.titleSmall,
                                        ),
                                        _ingredientRows(ms, now, [
                                          for (final (index, item)
                                              in widget
                                                  .recipe
                                                  .ingredients
                                                  .indexed)
                                            if (classification.seasonings
                                                    .contains(index) ==
                                                role)
                                              item,
                                        ]),
                                        for (final (index, item)
                                            in widget
                                                .recipe
                                                .missingIngredients
                                                .indexed)
                                          if (classification.seasonings
                                                  .contains(
                                                    widget
                                                            .recipe
                                                            .ingredients
                                                            .length +
                                                        index,
                                                  ) ==
                                              role)
                                            _missingIngredient(
                                              context,
                                              item,
                                              declared?.declaredIngredients[item
                                                      .name] ??
                                                  RecipeAvailability.missing,
                                              declared?.declaredStock[item
                                                  .name],
                                              ms,
                                            ),
                                      ],
                                      if (classification
                                          .optionalIngredients
                                          .isNotEmpty) ...[
                                        Text(
                                          ms
                                              ? 'Bahan Pilihan'
                                              : 'Optional Ingredients',
                                          style: theme.textTheme.titleSmall,
                                        ),
                                        for (final item
                                            in classification
                                                .optionalIngredients)
                                          _ingredientCard(
                                            context,
                                            Text(
                                              '${item.name} ? ${inventoryQuantityDisplay(item.quantity, item.unit)}',
                                            ),
                                          ),
                                      ],
                                    ],
                                    if (classification == null &&
                                        ingredientCount > 3)
                                      TextButton(
                                        key: const ValueKey(
                                          'recipe-view-all-ingredients',
                                        ),
                                        style: TextButton.styleFrom(
                                          minimumSize: const Size(0, 48),
                                          textStyle: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                        onPressed: () => setState(
                                          () => _showAllIngredients =
                                              !_showAllIngredients,
                                        ),
                                        child: Text(
                                          _showAllIngredients
                                              ? (ms
                                                    ? 'Lihat kurang'
                                                    : 'Show less')
                                              : (ms
                                                    ? 'Lihat semua $ingredientCount bahan'
                                                    : 'View all $ingredientCount ingredients'),
                                          textAlign: TextAlign.center,
                                        ),
                                      ),
                                  ],
                                ),
                        ),
                        const SizedBox(height: 8),
                        FilledButton(
                          onPressed: widget.recipe.missingIngredients.isNotEmpty
                              ? null
                              : () {
                                  if (!mounted ||
                                      !widget.access.value ||
                                      !widget.isCurrent()) {
                                    return;
                                  }
                                  _review(ms);
                                },
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 48),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),

                          child: Text(
                            widget._menu != null
                                ? (ms ? 'Sediakan' : 'Prepare')
                                : (ms ? 'Masak Sekarang' : 'Cook Now'),
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          ms
                              ? 'Semak potongan bahan sebelum mengesahkan.'
                              : 'Review ingredient deductions before confirming.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontSize: 11,
                            height: 1.4,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
        );
      },
    );
  }
}
