import 'package:velora/logic/inventory_quantity_display.dart';
import '../widgets_inventory/catalog_ingredient_text.dart';
import '../widgets_inventory/item_detail_hero.dart';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show appFlavor;
import '../../../services/android_pilot_policy.dart';
import '../../auth/workspace_gate.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../models/inventory_item.dart';
import '../../../logic/inventory_quantity_codec.dart';
import '../../../repositories/workspace_inventory_repository.dart';
import '../../../services/workspace_inventory_https_transport.dart'
    show HttpsWorkspaceInventory, InventoryHttpsStockException;
import '../../../services/workspace_inventory_stock_service.dart';
import '../../../services/workspace_session.dart';

enum StockAdjustmentType { stockIn, stockOut }

class StockInPage extends StatelessWidget {
  final InventoryItem item;
  final WorkspaceSession? workspaceSession;
  final WorkspaceInventoryRepository? repository;
  final WorkspaceInventoryStockAdjuster? adjuster;
  final String Function()? idempotencyKeyFactory;
  const StockInPage({
    super.key,
    required this.item,
    this.workspaceSession,
    this.repository,
    this.adjuster,
    this.idempotencyKeyFactory,
  });

  @override
  Widget build(BuildContext context) => StockAdjustmentPage(
    item: item,
    type: StockAdjustmentType.stockIn,
    workspaceSession: workspaceSession,
    repository: repository,
    adjuster: adjuster,
    idempotencyKeyFactory: idempotencyKeyFactory,
  );
}

class StockOutPage extends StatelessWidget {
  final InventoryItem item;
  final WorkspaceSession? workspaceSession;
  final WorkspaceInventoryRepository? repository;
  final WorkspaceInventoryStockAdjuster? adjuster;
  final String Function()? idempotencyKeyFactory;
  const StockOutPage({
    super.key,
    required this.item,
    this.workspaceSession,
    this.repository,
    this.adjuster,
    this.idempotencyKeyFactory,
  });

  @override
  Widget build(BuildContext context) => StockAdjustmentPage(
    item: item,
    type: StockAdjustmentType.stockOut,
    workspaceSession: workspaceSession,
    repository: repository,
    adjuster: adjuster,
    idempotencyKeyFactory: idempotencyKeyFactory,
  );
}

class StockAdjustmentPage extends StatefulWidget {
  final InventoryItem item;
  final StockAdjustmentType type;
  final WorkspaceSession? workspaceSession;
  final WorkspaceInventoryRepository? repository;
  final WorkspaceInventoryStockAdjuster? adjuster;
  final String Function()? idempotencyKeyFactory;
  const StockAdjustmentPage({
    super.key,
    required this.item,
    required this.type,
    this.workspaceSession,
    this.repository,
    this.adjuster,
    this.idempotencyKeyFactory,
  });

  @override
  State<StockAdjustmentPage> createState() => _StockAdjustmentPageState();
}

class _StockAdjustmentPageState extends State<StockAdjustmentPage> {
  late final _buildPolicy = AndroidPilotPolicy.fromBuildConfiguration(
    isWeb: kIsWeb,
    platform: defaultTargetPlatform,
    androidFlavor: appFlavor,
  );
  AndroidPilotPolicy get _policy =>
      AndroidPilotAuthScope.read(context)?.policy ?? _buildPolicy;
  AndroidPilotPolicy? _boundPolicy;
  bool _policyBlocked = false;
  bool get _allowed =>
      !_policyBlocked &&
      widget.workspaceSession?.canReadCached != false &&
      (_policy.state == AndroidPilotState.normal ||
          _policy.permits(AndroidPilotCapability.inventoryMutations));
  bool get _current => mounted && _allowed;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    context.dependOnInheritedWidgetOfExactType<AndroidPilotAuthScope>();
    if (!identical(_boundPolicy, _policy)) _policyBlocked = true;
  }

  @override
  void didUpdateWidget(covariant StockAdjustmentPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.workspaceSession, widget.workspaceSession) ||
        !identical(oldWidget.adjuster, widget.adjuster) ||
        !identical(oldWidget.repository, widget.repository) ||
        !identical(oldWidget.item, widget.item) ||
        !identical(oldWidget.type, widget.type)) {
      _policyBlocked = true;
    }
  }

  static const maxSafeInteger = 9007199254740991;
  final quantityController = TextEditingController();
  late InventoryItem item;
  late String inputUnit;
  String removalReason = 'Food preparation';

  bool get ms => Localizations.localeOf(context).languageCode == 'ms';

  String tr(String en, String bm) => ms ? bm : en;

  List<String> get compatibleUnits => switch (item.unit) {
    'kg' || 'g' => ['kg', 'g'],
    'L' || 'ml' => ['L', 'ml'],
    _ => [item.unit],
  };

  int? get enteredBaseQuantity {
    try {
      return InventoryQuantityCodec.parse(quantityController.text, inputUnit);
    } on FormatException {
      return null;
    }
  }

  String get movementUnit {
    final base = enteredBaseQuantity;
    if (base == null || base % InventoryQuantityCodec.scale(item.unit) == 0) {
      return item.unit;
    }
    return switch (item.unit) {
      'kg' => 'g',
      'L' => 'ml',
      _ => item.unit,
    };
  }

  int get movementFactor =>
      InventoryQuantityCodec.scale(item.unit) ~/
      InventoryQuantityCodec.scale(movementUnit);

  int get availableQuantity => item.quantity * movementFactor;

  String get convertedText {
    final base = enteredBaseQuantity;
    if (base == null) return '';

    return InventoryQuantityCodec.format(base, item.unit);
  }

  bool touched = false, saving = false, refreshing = false;
  bool needsReload = false, completed = false, pending = false;
  String? fingerprint, idempotencyKey;

  bool get stockOut => widget.type == StockAdjustmentType.stockOut;
  String get title =>
      stockOut ? tr('Stock Out', 'Stok Keluar') : tr('Stock In', 'Stok Masuk');
  int? get quantity {
    final base = enteredBaseQuantity;
    if (base == null) return null;
    return base ~/ InventoryQuantityCodec.scale(movementUnit);
  }

  bool get verified =>
      widget.workspaceSession != null && item.id.trim().isNotEmpty;
  String? get quantityError {
    final value = quantity;
    if (item.quantity > maxSafeInteger ~/ movementFactor) {
      return tr(
        'Result exceeds the supported quantity range.',
        'Baki melebihi had kuantiti yang disokong.',
      );
    }
    if (value == null || value <= 0 || value > maxSafeInteger) {
      return tr(
        'Enter a whole number above 0.',
        'Masukkan kuantiti yang sah melebihi 0.',
      );
    }
    if (stockOut && value > availableQuantity) {
      return tr(
        'Quantity cannot exceed available stock.',
        'Kuantiti melebihi stok tersedia.',
      );
    }
    if (!stockOut && availableQuantity > maxSafeInteger - value) {
      return tr(
        'Result exceeds the supported quantity range.',
        'Baki melebihi had kuantiti yang disokong.',
      );
    }
    return null;
  }

  int? get preview {
    if (quantityError != null) return null;
    final value = quantity;
    if (value == null || value <= 0) return null;
    return stockOut ? availableQuantity - value : availableQuantity + value;
  }

  @override
  void initState() {
    super.initState();
    _boundPolicy = _policy;
    item = widget.item;
    inputUnit = item.unit;
  }

  @override
  void dispose() {
    quantityController.dispose();
    super.dispose();
  }

  String newKey() {
    final random = Random.secure();
    final nonce = List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    return 'stock-$nonce';
  }

  Future<void> submit() async {
    final adjuster = widget.adjuster;
    if (!_current ||
        widget.workspaceSession?.isActive == false ||
        adjuster == null) {
      return;
    }
    setState(() => touched = true);
    if (!verified) return message('A verified workspace item is required.');
    if (saving ||
        pending ||
        needsReload ||
        completed ||
        quantityError != null) {
      return;
    }
    final value = quantity;
    final reason = stockOut ? removalReason : '';
    if (value == null || value <= 0) return;
    if (reason.length > 200) {
      return message('Reason must be 200 characters or less.');
    }
    setState(() => saving = true);
    try {
      final draft = WorkspaceInventoryStockRequest(
        idempotencyKey: 'pending-idempotency-key',
        itemId: item.id,
        direction: stockOut ? StockDirection.stockOut : StockDirection.stockIn,
        quantity: value,
        movementUnit: movementUnit == item.unit ? null : movementUnit,
        expectedVersion: item.version,
        reason: reason,
      );
      if (fingerprint != draft.fingerprint || idempotencyKey == null) {
        fingerprint = draft.fingerprint;
        idempotencyKey = widget.idempotencyKeyFactory?.call() ?? newKey();
      }
      final request = WorkspaceInventoryStockRequest(
        idempotencyKey: idempotencyKey!,
        itemId: draft.itemId,
        direction: draft.direction,
        quantity: draft.quantity,
        movementUnit: draft.movementUnit,
        expectedVersion: draft.expectedVersion,
        reason: draft.reason,
      );
      await adjuster.adjustStock(request);
      if (!mounted || !_current) return;
      setState(() {
        saving = false;
        completed = true;
      });
      message('$title completed successfully.');
      Navigator.pop(context, true);
    } on WorkspaceInventoryStockException catch (error) {
      if (!mounted || !_current) return;
      final outcomeUnknown =
          error is InventoryHttpsStockException && error.outcomeUnknown;
      final operationPending =
          error is InventoryHttpsStockException &&
          error.transport.code == 'inventory-operation-pending';
      final reload =
          !outcomeUnknown &&
          !operationPending &&
          (error.failure == WorkspaceInventoryStockFailure.stale ||
              error.failure ==
                  WorkspaceInventoryStockFailure.insufficientStock);
      setState(() {
        saving = false;
        needsReload = reload;
        pending =
            (outcomeUnknown || operationPending) &&
            adjuster is HttpsWorkspaceInventory &&
            adjuster.isGuarded;
      });
      message(
        pending
            ? 'Confirmation pending. Check pending inventory changes from Inventory.'
            : outcomeUnknown
            ? 'Could not confirm the result. Review the original stock adjustment before submitting another.'
            : error is InventoryHttpsStockException &&
                  error.transport.code == 'resource-exhausted'
            ? 'The inventory service is busy. Try again later.'
            : failureMessage(error.failure),
      );
    } catch (_) {
      if (!mounted || !_current) return;
      setState(() => saving = false);
      message('Unable to start the stock adjustment. Please try again.');
    }
  }

  Future<void> reload() async {
    if (!mounted || !_current) return;
    final repository = widget.repository;
    if (repository == null || refreshing) return;
    setState(() => refreshing = true);
    try {
      final items = await repository.getItems();
      InventoryItem? latest;
      for (final candidate in items) {
        if (candidate.id == item.id) latest = candidate;
      }
      if (latest == null) return message('This item is no longer available.');
      if (!mounted || !_current) return;
      setState(() {
        item = latest!;
        if (!compatibleUnits.contains(inputUnit)) {
          inputUnit = item.unit;
        }
        needsReload = false;
        fingerprint = null;
        idempotencyKey = null;
      });
      message('Latest stock loaded. Review before submitting again.');
    } catch (_) {
      message('Unable to reload the latest item. Try again.');
    } finally {
      if (_current) setState(() => refreshing = false);
    }
  }

  String failureMessage(
    WorkspaceInventoryStockFailure failure,
  ) => switch (failure) {
    WorkspaceInventoryStockFailure.stale =>
      'Stock changed elsewhere. Reload the latest item before trying again.',
    WorkspaceInventoryStockFailure.insufficientStock =>
      'Available stock has changed. Reload the latest item.',
    WorkspaceInventoryStockFailure.unauthenticated => 'Please log in again.',
    WorkspaceInventoryStockFailure.permissionDenied =>
      'You no longer have permission to adjust this item.',
    WorkspaceInventoryStockFailure.notFound =>
      'This item is no longer available.',
    WorkspaceInventoryStockFailure.invalidInput ||
    WorkspaceInventoryStockFailure.outOfRange =>
      'Review the entered quantity and try again.',
    WorkspaceInventoryStockFailure.conflict =>
      'This request conflicts with an earlier submission.',
    WorkspaceInventoryStockFailure.unavailable =>
      'Stock adjustment is temporarily unavailable. Try again later.',
    WorkspaceInventoryStockFailure.internal =>
      'Stock adjustment failed. Try again.',
  };

  void message(String text) {
    if (!mounted || !_current) return;
    if (_current) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable:
        widget.workspaceSession ?? const AlwaysStoppedAnimation<bool>(true),
    builder: (context, _) => _buildContent(context),
  );

  Widget _buildContent(BuildContext context) {
    if (!_allowed) return const PilotAccessBlockedPage();
    final horizontal = MediaQuery.sizeOf(context).width < 370 ? 16.0 : 20.0;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          title,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.fromLTRB(
                horizontal,
                AppSpacing.sm,
                horizontal,
                AppSpacing.xl,
              ),
              children: [
                _ItemSummary(item: item, stockOut: stockOut),
                if (pending) ...[
                  const SizedBox(height: 12),
                  const Text(
                    'Confirmation pending. Reconnect and check Inventory before trying again.',
                  ),
                ],
                if (needsReload) ...[
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    key: const ValueKey('reload-latest-stock-item'),
                    onPressed: refreshing ? null : reload,
                    icon: refreshing
                        ? const SizedBox.square(
                            dimension: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.refresh_rounded),
                    label: const Text('Reload Latest Item'),
                  ),
                ],
                const SizedBox(height: AppSpacing.lg),
                const Divider(height: 1),
                const SizedBox(height: AppSpacing.lg),
                _Label(
                  stockOut
                      ? tr('Quantity to remove', 'Kuantiti untuk dikeluarkan')
                      : tr('Quantity to add', 'Kuantiti untuk ditambah'),
                ),
                const SizedBox(height: 8),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final field = TextField(
                      key: const ValueKey('stock-quantity-field'),
                      controller: quantityController,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w400,
                      ),
                      enabled: !saving && !pending && !completed,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) {
                        if (_current) setState(() => touched = true);
                      },
                      decoration:
                          (InputDecoration(
                            hintText: '0',
                            isDense: true,
                            errorText: touched ? quantityError : null,
                            errorMaxLines: 3,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 11,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(28),
                            ),
                          )).copyWith(
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(30),
                              borderSide: BorderSide(
                                color: Theme.of(
                                  context,
                                ).colorScheme.outlineVariant,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(30),
                              borderSide: BorderSide(
                                color: Theme.of(
                                  context,
                                ).colorScheme.outlineVariant,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(30),
                              borderSide: BorderSide(
                                color: Theme.of(context).colorScheme.primary,
                              ),
                            ),
                            errorBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(30),
                              borderSide: BorderSide(
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                            focusedErrorBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(30),
                              borderSide: BorderSide(
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                          ),
                    );

                    final units = Wrap(
                      spacing: 4,
                      children: [
                        for (final unit in compatibleUnits)
                          ChoiceChip(
                            label: Text(
                              unit,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w400,
                                color: Theme.of(context).colorScheme.onSurface,
                              ),
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 5),
                            labelPadding: const EdgeInsets.symmetric(
                              horizontal: 4,
                            ),
                            visualDensity: VisualDensity.compact,
                            side: BorderSide.none,
                            selectedColor:
                                Theme.of(context).brightness == Brightness.light
                                ? const Color(0xFFEFEFEF)
                                : Theme.of(
                                    context,
                                  ).colorScheme.surfaceContainerHigh,
                            backgroundColor: Theme.of(
                              context,
                            ).colorScheme.surface,
                            selected: inputUnit == unit,
                            showCheckmark: false,
                            onSelected: saving || pending || completed
                                ? null
                                : (_) {
                                    setState(() {
                                      inputUnit = unit;
                                      touched = quantityController.text
                                          .trim()
                                          .isNotEmpty;
                                    });
                                  },
                          ),
                      ],
                    );

                    if (constraints.maxWidth < 300 ||
                        MediaQuery.textScalerOf(context).scale(14) > 19) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [field, const SizedBox(height: 8), units],
                      );
                    }

                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: field),
                        const SizedBox(width: 8),
                        units,
                      ],
                    );
                  },
                ),
                if (enteredBaseQuantity != null && inputUnit != item.unit) ...[
                  const SizedBox(height: 8),
                  Text(
                    '${quantityController.text.trim()} $inputUnit'
                    ' = $convertedText ${item.unit}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(context).brightness == Brightness.light
                        ? const Color(0xFFF5F5F5)
                        : Theme.of(context).colorScheme.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      _BalanceRow(
                        label: tr('Current stock', 'Stok semasa'),
                        value: inventoryQuantityDisplay(
                          item.quantity,
                          item.unit,
                        ),
                      ),
                      const SizedBox(height: 10),
                      _BalanceRow(
                        label: title,
                        value: quantity == null
                            ? '—'
                            : '${stockOut ? '−' : '+'}'
                                  '${inventoryQuantityDisplay(quantity, movementUnit)}',
                        color: stockOut
                            ? Theme.of(context).colorScheme.primary
                            : AppColors.success,
                      ),
                      const SizedBox(height: 4),
                      const Divider(height: 1),
                      const SizedBox(height: 4),
                      _BalanceRow(
                        label: stockOut
                            ? tr('Remaining stock', 'Baki stok')
                            : tr('New stock balance', 'Baki stok baharu'),
                        value: preview == null
                            ? '— ${item.unit}'
                            : inventoryQuantityDisplay(preview, movementUnit),
                        emphasized: true,
                        valueKey: const ValueKey('stock-result-preview'),
                      ),
                    ],
                  ),
                ),
                if (stockOut && preview == 0) ...[
                  const SizedBox(height: 10),
                  Text(
                    tr(
                      'This item will remain in inventory as Out of Stock.',
                      'Item ini kekal dalam inventori sebagai Kehabisan Stok.',
                    ),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
                if (stockOut) ...[
                  const SizedBox(height: 14),
                  _Label(tr('Reason', 'Sebab')),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    key: const ValueKey('stock-reason-field'),
                    initialValue: removalReason,
                    isExpanded: true,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w400,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                    decoration:
                        (InputDecoration(
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(28),
                          ),
                        )).copyWith(
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(30),
                            borderSide: BorderSide(
                              color: Theme.of(
                                context,
                              ).colorScheme.outlineVariant,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(30),
                            borderSide: BorderSide(
                              color: Theme.of(
                                context,
                              ).colorScheme.outlineVariant,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(30),
                            borderSide: BorderSide(
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                          errorBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(30),
                            borderSide: BorderSide(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                          focusedErrorBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(30),
                            borderSide: BorderSide(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ),
                    items: [
                      for (final entry in {
                        'Food preparation': tr(
                          'Food preparation',
                          'Penyediaan makanan',
                        ),
                        'Expired': tr('Expired', 'Luput'),
                        'Damaged': tr('Damaged', 'Rosak'),
                        'Other': tr('Other', 'Lain-lain'),
                      }.entries)
                        DropdownMenuItem(
                          value: entry.key,
                          child: Text(entry.value),
                        ),
                    ],
                    onChanged: saving || pending || completed
                        ? null
                        : (value) {
                            if (value != null) {
                              setState(() => removalReason = value);
                            }
                          },
                  ),
                ],
                const SizedBox(height: 16),
                if (widget.adjuster == null) ...[
                  const Text('Stock adjustment is unavailable.'),
                  const SizedBox(height: 8),
                ],
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    key: const ValueKey('stock-confirm-button'),
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(48, 44),
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      disabledBackgroundColor: Theme.of(
                        context,
                      ).colorScheme.surfaceContainerHighest,
                      disabledForegroundColor: Theme.of(
                        context,
                      ).colorScheme.onSurfaceVariant,
                      textStyle: Theme.of(context).textTheme.labelLarge
                          ?.copyWith(fontSize: 14, fontWeight: FontWeight.w500),
                    ),
                    onPressed:
                        widget.workspaceSession?.isActive == false ||
                            widget.adjuster == null ||
                            saving ||
                            pending ||
                            needsReload ||
                            completed ||
                            (stockOut && item.quantity == 0) ||
                            quantityError != null ||
                            preview == null
                        ? null
                        : submit,
                    child: saving
                        ? const SizedBox.square(
                            dimension: 22,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                              semanticsLabel: 'Saving stock adjustment',
                            ),
                          )
                        : Text(
                            stockOut
                                ? tr('Confirm Stock Out', 'Sahkan Stok Keluar')
                                : tr('Confirm Stock In', 'Sahkan Stok Masuk'),
                          ),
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

class _ItemSummary extends StatelessWidget {
  final InventoryItem item;
  final bool stockOut;

  const _ItemSummary({required this.item, required this.stockOut});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final ms = Localizations.localeOf(context).languageCode == 'ms';
    final stockLabel = stockOut
        ? (ms ? 'Stok tersedia' : 'Available stock')
        : (ms ? 'Stok semasa' : 'Current stock');

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        InventoryDetailThumbnail(item: item, dimension: 56),

        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CatalogIngredientText(
                item,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                item.category,
                style: TextStyle(color: colors.onSurfaceVariant),
              ),
              const SizedBox(height: 4),
              Text(
                '$stockLabel: ${inventoryQuantityDisplay(item.quantity, item.unit)}',
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _BalanceRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? color;
  final bool emphasized;
  final Key? valueKey;

  const _BalanceRow({
    required this.label,
    required this.value,
    this.color,
    this.emphasized = false,
    this.valueKey,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    final style = Theme.of(
      context,
    ).textTheme.bodySmall?.copyWith(fontSize: 13, fontWeight: FontWeight.w400);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Text(
            label,
            style: style?.copyWith(
              color: emphasized ? colors.onSurface : colors.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Align(
            alignment: Alignment.centerRight,
            child: Text(
              value,
              key: valueKey,
              textAlign: TextAlign.end,
              style: style?.copyWith(color: color ?? colors.onSurface),
            ),
          ),
        ),
      ],
    );
  }
}

class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);
  @override
  Widget build(BuildContext context) =>
      Text(text, style: const TextStyle(fontWeight: FontWeight.w400));
}
