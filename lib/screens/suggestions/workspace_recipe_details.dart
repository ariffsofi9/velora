import 'package:velora/logic/inventory_quantity_display.dart';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../inventory/widgets_inventory/catalog_ingredient_text.dart';
import '../../core/localization/recipe_title.dart';
import 'widgets_suggestions/discover_recipe_thumbnail.dart';

import '../../logic/inventory_business_date.dart';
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
  });

  final SavedRecipeContent recipe;
  final ValueListenable<Map<String, InventoryItem>?> inventory;
  final ValueListenable<bool> access;
  final bool Function() isCurrent;
  final Widget? bookmark;
  final Widget? metadata;
  final WorkspaceInventoryTransport? cookNow;
  final VoidCallback? onCooked;

  @override
  State<WorkspaceRecipeDetails> createState() => _WorkspaceRecipeDetailsState();
}

class _WorkspaceRecipeDetailsState extends State<WorkspaceRecipeDetails> {
  int _portions = 1;
  bool _ingredientsExpanded = false;
  bool _cooking = false;
  static const int _visibleIngredientLimit = 3;
  late Listenable _changes = Listenable.merge([
    widget.inventory,
    widget.access,
  ]);

  late Future<String?> _recipePhoto = DiscoverRecipePhotoCatalog.resolve(
    widget.recipe.title,
  );

  @override
  void didUpdateWidget(covariant WorkspaceRecipeDetails oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.inventory != widget.inventory ||
        oldWidget.access != widget.access) {
      _changes = Listenable.merge([widget.inventory, widget.access]);
    }

    if (oldWidget.recipe != widget.recipe) {
      _ingredientsExpanded = false;
    }

    if (oldWidget.recipe.title != widget.recipe.title) {
      _recipePhoto = DiscoverRecipePhotoCatalog.resolve(widget.recipe.title);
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
              ms ? 'Tiada gambar resipi' : 'No recipe photo',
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
        child: FutureBuilder<String?>(
          future: _recipePhoto,
          builder: (context, snapshot) {
            final asset = snapshot.data;

            if (snapshot.connectionState != ConnectionState.done) {
              return const SizedBox.shrink();
            }
            if (snapshot.hasError || asset == null) {
              return fallback();
            }

            return Image.asset(
              asset,
              fit: BoxFit.cover,
              width: double.infinity,
              semanticLabel: ms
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

  Widget _ingredientsHeader(bool ms) {
    final count =
        widget.recipe.ingredients.length +
        widget.recipe.missingIngredients.length;

    return Row(
      children: [
        Expanded(
          child: Text(
            ms ? 'Bahan-bahan' : 'Ingredients',
            style: _sectionStyle(context),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          ms ? '$count bahan' : '$count items',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  Widget _ingredientsToggle(bool ms, int count) {
    final theme = Theme.of(context);

    final label = _ingredientsExpanded
        ? (ms ? 'Tunjuk kurang' : 'Show less')
        : (ms ? 'Lihat semua $count bahan' : 'View all $count ingredients');

    return Semantics(
      expanded: _ingredientsExpanded,
      child: TextButton(
        key: const ValueKey('recipe-ingredients-toggle'),
        onPressed: () {
          setState(() {
            _ingredientsExpanded = !_ingredientsExpanded;
          });
        },
        style: TextButton.styleFrom(
          minimumSize: const Size(0, 48),
          foregroundColor: theme.colorScheme.primary,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 6),
            AnimatedRotation(
              turns: _ingredientsExpanded ? 0.5 : 0,
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 200),
              child: const Icon(Icons.keyboard_arrow_down, size: 20),
            ),
          ],
        ),
      ),
    );
  }

  Widget _ingredientRows(bool ms, {int? limit}) {
    final now = DateTime.now();
    final ingredients = widget.recipe.ingredients;
    final visible = limit == null ? ingredients : ingredients.take(limit);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final ingredient in visible)
          Builder(
            builder: (context) {
              final theme = Theme.of(context);
              final colors = theme.colorScheme;
              final row = checkRecipeStock(
                ingredient,
                widget.inventory.value,
                now,
                portions: 1,
                allowUnitNormalization: true,
              );

              final available = row.status == RecipeAvailability.available;
              final statusColor = _statusColor(context, row.status);
              final details = [
                _label(row.status, ms),
                if (row.item case final item?)
                  '${inventoryQuantityDisplay(item.quantity, item.unit)} ${ms ? 'dalam stok' : 'in stock'}',
                if (row.shortage case final shortage?)
                  '${ms ? 'Kekurangan' : 'Shortage'} $shortage',
              ];

              final quantity = Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      row.required,
                      textAlign: TextAlign.end,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontSize: 13,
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

              return Column(
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 52),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final compact =
                              constraints.maxWidth < 300 ||
                              MediaQuery.textScalerOf(context).scale(13) > 18;

                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: SizedBox.square(
                                  dimension: 36,
                                  child: InventoryItemPhoto(
                                    reference: row.item?.imageUrl ?? '',
                                    fallback: Icon(
                                      Icons.kitchen_outlined,
                                      size: 18,
                                      color: colors.onSurfaceVariant,
                                    ),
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
                                      fallback: ms
                                          ? 'Bahan tiada'
                                          : 'Unavailable',
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w500,
                                          ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      details.first,
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            fontSize: 12,
                                            height: 1.25,
                                            color: statusColor,
                                          ),
                                    ),
                                    for (final detail in details.skip(1))
                                      Text(
                                        detail,
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                              fontSize: 12,
                                              height: 1.25,
                                              color: colors.onSurfaceVariant,
                                            ),
                                      ),
                                    if (compact) ...[
                                      const SizedBox(height: 4),
                                      quantity,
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
                    ),
                  ),
                  const Divider(height: 1),
                ],
              );
            },
          ),
      ],
    );
  }

  Widget _instruction(BuildContext context, int index, String step, bool ms) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 26,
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
              style: _bodyStyle(context)?.copyWith(height: 1.5),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _review(bool ms) async {
    if (!mounted || _cooking || !widget.access.value || !widget.isCurrent()) {
      return;
    }

    _portions = 1;
    final recipe = widget.recipe;
    final transport = widget.cookNow;
    final enabled = transport?.supportsRecipeStockOut == true;
    final reviewChanges = Listenable.merge([
      _changes,
      transport?.currentSession()?.workspace,
    ]);
    String? operationId;
    String? submittedPlan;
    String? feedback;
    var finished = false;
    var uncertain = false;

    bool current() =>
        mounted &&
        identical(recipe, widget.recipe) &&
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
            final portions = _portions;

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
                          allowUnitNormalization: enabled,
                        ),
                      )
                      .toList()
                : null;

            final ready =
                hasAccess &&
                widget.recipe.ingredients.isNotEmpty &&
                widget.recipe.missingIngredients.isEmpty &&
                rows?.every(
                      (row) => row.status == RecipeAvailability.available,
                    ) ==
                    true;

            final plan = enabled && ready
                ? recipeStockOutPlan(recipe, stock, now, portions)
                : null;
            final planKey = plan == null
                ? null
                : jsonEncode([portions, plan.ingredients, plan.requirements]);

            Future<void> confirm() async {
              if (!current() ||
                  transport?.canAccessRecipeStockOut != true ||
                  _cooking ||
                  finished) {
                return;
              }
              if (!uncertain) {
                final latest = recipeStockOutPlan(
                  recipe,
                  widget.inventory.value,
                  DateTime.now(),
                  _portions,
                );
                if (latest == null ||
                    plan == null ||
                    planKey !=
                        jsonEncode([
                          _portions,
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
                    requirements: plan.requirements,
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
                                        ms ? 'Masak Sekarang' : 'Cook Now',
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
                                      _stepper(
                                        ms,
                                        () => setSheetState(() {}),
                                        enabled:
                                            !_cooking &&
                                            !uncertain &&
                                            !finished,
                                      ),
                                    ],
                                  ),
                                  Text(
                                    ms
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
                                    for (final row in rows)
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 7,
                                        ),
                                        child: Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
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
                portions: 1,
              ).declaredIngredients
            : const <String, RecipeAvailability>{};
        final rows = current
            ? widget.recipe.ingredients
                  .map(
                    (i) => checkRecipeStock(
                      i,
                      widget.inventory.value,
                      now,
                      portions: 1,
                    ),
                  )
                  .toList()
            : null;
        final ready =
            declared.values.every(
              (status) => status == RecipeAvailability.available,
            ) &&
            rows?.every((r) => r.status == RecipeAvailability.available) ==
                true;
        final nearExpiry =
            rows?.any(
              (r) =>
                  r.status == RecipeAvailability.available &&
                  InventoryBusinessDate.daysUntil(r.item!.expiryDate, now) <=
                      InventoryExpiryPolicy.nearExpiryDays,
            ) ==
            true;
        return Scaffold(
          appBar: AppBar(
            title: Text(
              ms ? 'Butiran Resipi' : 'Recipe Details',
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
                              ? (ms ? 'Sedia untuk dimasak' : 'Ready to make')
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
                        if (nearExpiry) ...[
                          const SizedBox(height: 8),
                          _statusLine(
                            context,
                            icon: Icons.schedule_outlined,
                            text: ms
                                ? 'Menggunakan bahan yang hampir luput'
                                : 'Uses ingredients nearing expiry',
                            color: theme.brightness == Brightness.dark
                                ? const Color(0xFFF0C078)
                                : const Color(0xFF956118),
                          ),
                        ],
                        const SizedBox(height: 8),
                        _divider(),
                        _ingredientsHeader(ms),
                        const SizedBox(height: 4),
                        AnimatedSize(
                          key: const ValueKey('recipe-ingredients-list'),
                          duration: MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : const Duration(milliseconds: 220),
                          curve: Curves.easeInOutCubic,
                          alignment: Alignment.topCenter,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _ingredientRows(
                                ms,

                                limit: _ingredientsExpanded
                                    ? null
                                    : _visibleIngredientLimit,
                              ),
                              for (final item
                                  in widget.recipe.missingIngredients.take(
                                    _ingredientsExpanded
                                        ? widget
                                              .recipe
                                              .missingIngredients
                                              .length
                                        : (_visibleIngredientLimit -
                                                  widget
                                                      .recipe
                                                      .ingredients
                                                      .length)
                                              .clamp(0, _visibleIngredientLimit)
                                              .toInt(),
                                  ))
                                ListTile(
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  minTileHeight: 52,
                                  title: Text(
                                    item.name,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  subtitle: Text(
                                    declared[item.name] ==
                                            RecipeAvailability.missing
                                        ? (ms ? 'Bahan tiada' : 'Unavailable')
                                        : _label(declared[item.name]!, ms),
                                  ),
                                  trailing: Text(
                                    inventoryQuantityDisplay(
                                      item.quantity,
                                      item.unit,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (widget.recipe.ingredients.length +
                                widget.recipe.missingIngredients.length >
                            _visibleIngredientLimit)
                          _ingredientsToggle(
                            ms,
                            widget.recipe.ingredients.length +
                                widget.recipe.missingIngredients.length,
                          ),
                        const SizedBox(height: 16),
                        Text(
                          ms ? 'Cara Penyediaan' : 'Instructions',
                          style: _sectionStyle(context),
                        ),
                        const SizedBox(height: 12),
                        for (final (index, step) in widget.recipe.steps.indexed)
                          _instruction(context, index, step, ms),
                        const SizedBox(height: 4),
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
                            ms ? 'Masak Sekarang' : 'Cook Now',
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
