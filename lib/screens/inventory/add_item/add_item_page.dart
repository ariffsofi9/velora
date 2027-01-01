import '../../../logic/inventory_quantity_codec.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show appFlavor;
import '../../../services/android_pilot_policy.dart';
import '../../auth/workspace_gate.dart';
import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../../core/animation/app_motion.dart';

import '../../../services/workspace_inventory_create_service.dart';
import '../../../services/workspace_inventory_https_transport.dart'
    show HttpsWorkspaceInventory, InventoryHttpsCreateException;
import '../../../services/workspace_session.dart';

import 'widgets_add/add_item_date_box.dart';
import 'widgets_add/add_item_dropdown.dart';
import 'widgets_add/add_item_header.dart';
import 'widgets_add/add_item_save_button.dart';
import 'widgets_add/add_item_text_field.dart';

class AddItemPage extends StatefulWidget {
  final WorkspaceSession? workspaceSession;
  final WorkspaceInventoryCreator? creator;
  final String Function()? idempotencyKeyFactory;

  const AddItemPage({
    super.key,
    this.workspaceSession,
    this.creator,
    this.idempotencyKeyFactory,
  });

  @override
  State<AddItemPage> createState() => _AddItemPageState();
}

class _AddItemPageState extends State<AddItemPage> with WidgetsBindingObserver {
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
    if (!_loadedCatalog && _allowed) {
      _loadedCatalog = true;
      _loadCatalog(DefaultAssetBundle.of(context));
    }
  }

  Future<void> _loadCatalog(AssetBundle bundle) async {
    try {
      final catalog = await InventoryCatalog.load(bundle);
      if (_current) setState(() => _catalog = catalog);
    } catch (error) {
      debugPrint('Inventory catalog unavailable: $error');
    }
  }

  @override
  void didUpdateWidget(covariant AddItemPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.workspaceSession, widget.workspaceSession) ||
        !identical(oldWidget.creator, widget.creator)) {
      _policyBlocked = true;
      oldWidget.workspaceSession?.removeListener(_onAvailability);
    }
  }

  final itemNameController = TextEditingController();
  final quantityController = TextEditingController();

  final _nameFocus = FocusNode();
  InventoryCatalog? _catalog;
  InventoryCatalogItem? _recommendation;
  String? _categoryBeforeRecommendation;
  final _purchaseCost = GlobalKey<IngredientPurchaseCostFieldsState>();
  String? _unitBeforeRecommendation;
  bool _automaticCategory = false;
  bool _automaticUnit = false;
  bool _loadedCatalog = false;
  bool _suggestionsDismissed = false;
  bool _validateFields = false;

  String selectedCategory = 'Meat';
  String selectedUnit = 'kg';
  DateTime? selectedDate;
  bool isSaving = false;
  bool _confirmationPending = false;
  Timer? _confirmationTimer;
  int _confirmationAttempts = 0;
  bool _checkingConfirmation = false;
  bool get _editable =>
      widget.workspaceSession?.isActive != false &&
      !isSaving &&
      !_confirmationPending;
  String? _submissionFingerprint;
  String? _idempotencyKey;

  bool get _hasVerifiedWorkspace => widget.workspaceSession != null;

  @override
  void initState() {
    super.initState();
    _boundPolicy = _policy;
    _nameFocus.addListener(_onNameFocus);
    WidgetsBinding.instance.addObserver(this);
    widget.workspaceSession?.addListener(_onAvailability);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.workspaceSession?.removeListener(_onAvailability);
    _confirmationTimer?.cancel();
    _nameFocus.dispose();
    itemNameController.dispose();
    quantityController.dispose();
    super.dispose();
  }

  void _onAvailability() {
    if (!_current) return;
    setState(() {});
    if (widget.workspaceSession?.isActive == true) {
      _confirmationAttempts = 0;
      _scheduleConfirmation();
    } else {
      _confirmationTimer?.cancel();
      _confirmationTimer = null;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _onAvailability();
  }

  void _scheduleConfirmation() {
    final creator = widget.creator;
    final key = _idempotencyKey;
    if (!_current ||
        !_confirmationPending ||
        _checkingConfirmation ||
        _confirmationTimer?.isActive == true ||
        _confirmationAttempts >= 2 ||
        widget.workspaceSession?.isActive != true ||
        key == null ||
        creator is! HttpsWorkspaceInventory ||
        (!creator.automaticallyConfirms && !creator.isGuarded)) {
      return;
    }
    _confirmationTimer = Timer(
      Duration(seconds: 2 << _confirmationAttempts++),
      () async {
        if (!_current || widget.workspaceSession?.isActive != true) return;
        _checkingConfirmation = true;
        final result = await creator.confirmOperation(
          'create',
          key,
          allowGuardedObservation: creator.isGuarded,
        );
        _checkingConfirmation = false;
        if (!mounted) return;
        if (!_current || _idempotencyKey != key || !_confirmationPending) {
          return;
        }
        if (result != null && ModalRoute.of(context)?.isCurrent == true) {
          _showMessage('${itemNameController.text.trim()} added successfully');
          Navigator.pop(context, true);
        } else {
          _scheduleConfirmation();
        }
      },
    );
  }

  Future<void> _pickExpiryDate() async {
    if (!_current || !_editable) return;
    final today = DateUtils.dateOnly(DateTime.now());
    final last = DateTime(max(2035, today.year + 1), 12, 31);
    final selected = selectedDate;
    final pickedDate = await showDatePicker(
      context: context,
      firstDate: today,
      lastDate: last,
      initialDate:
          selected != null &&
              !selected.isBefore(today) &&
              !selected.isAfter(last)
          ? selected
          : today,
    );

    if (pickedDate != null && _current && _editable) {
      setState(() => selectedDate = pickedDate);
    }
  }

  Future<void> _saveItem() async {
    if (!_current || !_editable) return;
    if (!_hasVerifiedWorkspace) {
      _showMessage(
        'Adding items requires a verified workspace. Please sign in again.',
      );
      return;
    }
    final creator = widget.creator;
    if (creator == null) {
      _showMessage('Secure inventory updates are unavailable.');
      return;
    }

    final name = _name;
    final quantity = _quantity;
    if (_nameError != null || _quantityError != null || selectedDate == null) {
      setState(() => _validateFields = true);
      if (name.isEmpty ||
          quantityController.text.trim().isEmpty ||
          selectedDate == null) {
        _showMessage('Please fill item name, quantity and expiry date');
      }
      return;
    }

    Map<String, Object>? cost;
    try {
      cost = _purchaseCost.currentState?.draft(
        initialStockQuantity: quantityController.text,
      );
    } on FormatException {
      _showMessage(
        Localizations.localeOf(context).languageCode == 'ms'
            ? 'Masukkan kos dan kuantiti belian yang sah.'
            : 'Enter a valid purchase cost and quantity.',
      );
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => isSaving = true);
    try {
      final requestWithoutKey = WorkspaceInventoryCreateRequest(
        idempotencyKey: 'pending-idempotency-key',
        name: name,
        category: selectedCategory,
        quantity: quantity!,
        unit: _normalizedQuantity!.unit,
        expiryDate: selectedDate!,
        imageUrl: _catalog?.photoForName(name) ?? '',
        purchaseCost: cost,
      );
      final fingerprint = requestWithoutKey.fingerprint;
      if (_submissionFingerprint != fingerprint || _idempotencyKey == null) {
        _submissionFingerprint = fingerprint;
        _idempotencyKey =
            widget.idempotencyKeyFactory?.call() ?? _newIdempotencyKey();
      }
      final request = WorkspaceInventoryCreateRequest(
        idempotencyKey: _idempotencyKey!,
        name: requestWithoutKey.name,
        category: requestWithoutKey.category,
        quantity: requestWithoutKey.quantity,
        unit: requestWithoutKey.unit,
        expiryDate: requestWithoutKey.expiryDate,
        imageUrl: requestWithoutKey.imageUrl,
        purchaseCost: requestWithoutKey.purchaseCost,
      );

      await creator.createItem(request);
      if (!mounted || !_current) return;
      setState(() => isSaving = false);
      _showMessage('${request.name} added successfully');
      Navigator.pop(context, true);
    } on WorkspaceInventoryCreateException catch (error) {
      if (!mounted || !_current) return;
      final unknown =
          error is InventoryHttpsCreateException && error.outcomeUnknown;

      if (error is InventoryHttpsCreateException &&
          error.transport.code == 'inventory-operation-pending' &&
          creator is HttpsWorkspaceInventory &&
          creator.isGuarded) {
        final workspace = widget.workspaceSession;
        final authorityRevision = workspace?.authorityRevision;

        try {
          await creator.recoverPending(skipRecipeStockOut: true);
        } catch (_) {
          // Preserve the existing journal and its overlap protection.
        }

        if (!mounted ||
            !_current ||
            !identical(widget.workspaceSession, workspace) ||
            workspace?.authorityRevision != authorityRevision) {
          return;
        }

        setState(() => isSaving = false);
        _showMessage(
          'An earlier change was checked. Review Inventory before saving again.',
        );
        return;
      }
      setState(() {
        isSaving = false;
        _confirmationPending =
            unknown && creator is HttpsWorkspaceInventory && creator.isGuarded;
      });
      if (_confirmationPending) {
        _confirmationAttempts = 0;
        _scheduleConfirmation();
        return;
      }
      final denialStage =
          error is InventoryHttpsCreateException &&
              error.transport.code == 'permission-denied'
          ? switch (error.transport.reason) {
              'firestore-preflight' => 'workspace connection check',
              'firestore-membership' => 'workspace membership check',
              'firestore-transaction-read' => 'inventory transaction read',
              'firestore-transaction-commit' => 'inventory transaction commit',
              _ => null,
            }
          : null;
      _showMessage(
        error is InventoryHttpsCreateException &&
                error.transport.code == 'inventory-operation-pending'
            ? 'An earlier change is still pending. Reconnect and check Inventory before trying again.'
            : unknown
            ? 'Item creation could not be confirmed. Check your connection and inventory before another submission.'
            : error is InventoryHttpsCreateException &&
                  error.transport.code == 'resource-exhausted'
            ? 'The inventory service is busy. Try again later.'
            : denialStage != null
            ? 'Firestore denied the $denialStage. Your item was not added.'
            : _failureMessage(error.failure),
      );
    } catch (_) {
      if (!mounted || !_current) return;
      setState(() => isSaving = false);
      _showMessage('Unable to add the item. Check your connection and retry.');
    }
  }

  void _showMessage(String message) {
    if (!mounted || !_current) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  String _newIdempotencyKey() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    final encoded = bytes.map(
      (value) => value.toRadixString(16).padLeft(2, '0'),
    );
    return encoded.join();
  }

  String _failureMessage(
    WorkspaceInventoryCreateFailure failure,
  ) => switch (failure) {
    WorkspaceInventoryCreateFailure.invalidInput =>
      'Check the item details and try again.',
    WorkspaceInventoryCreateFailure.permissionDenied =>
      'You do not have permission to add an item to this workspace.',
    WorkspaceInventoryCreateFailure.unauthenticated =>
      'Your workspace access could not be verified. Please sign in again.',
    WorkspaceInventoryCreateFailure.conflict =>
      'This request conflicts with an earlier submission. Change the item and retry.',
    WorkspaceInventoryCreateFailure.unavailable =>
      'Unable to reach inventory services. Check your connection and retry.',
    WorkspaceInventoryCreateFailure.internal =>
      'Unable to add the item right now. Please retry.',
  };

  String get _name =>
      itemNameController.text.trim().replaceAll(RegExp(r'\s+'), ' ');

  ({int quantity, String unit})? get _normalizedQuantity {
    try {
      return InventoryQuantityCodec.normalizeNewQuantity(
        quantityController.text,
        selectedUnit,
      );
    } on FormatException {
      return null;
    }
  }

  int? get _quantity => _normalizedQuantity?.quantity;

  String? get _nameError {
    if (_name.isEmpty) return 'Enter an item name.';
    if (_name.length > 100 || RegExp(r'[\x00-\x1f\x7f-\x9f]').hasMatch(_name)) {
      return 'Enter a valid item name of up to 100 characters.';
    }
    return null;
  }

  String? get _quantityError {
    final text = quantityController.text.trim();
    if (text.isEmpty) return 'Enter a quantity.';
    if (_normalizedQuantity == null) {
      return 'Enter a valid quantity for the selected unit.';
    }
    final quantity = _quantity;
    if (quantity == null || quantity > 9007199254740991) {
      return 'Quantity exceeds the supported range.';
    }
    return null;
  }

  void _onNameFocus() {
    if (mounted) setState(() {});
  }

  void _clearCatalogDefaults(String name) {
    final recommendation = _recommendation;
    if (recommendation != null &&
        recommendation.name.trim().toLowerCase() != name.trim().toLowerCase()) {
      if (_automaticCategory) {
        selectedCategory = _categoryBeforeRecommendation ?? 'Meat';
      }
      if (_automaticUnit) {
        selectedUnit = _unitBeforeRecommendation ?? 'kg';
      }
      _automaticCategory = false;
      _automaticUnit = false;
      _recommendation = null;
    }
  }

  void _onItemNameChanged(String value) {
    if (!_current || !_editable) return;

    setState(() {
      _suggestionsDismissed = false;
      _clearCatalogDefaults(value);
    });
  }

  void _useCustomItemName() {
    if (!_current || !_editable) return;

    setState(() {
      _suggestionsDismissed = true;
      _clearCatalogDefaults(itemNameController.text);

      if (_automaticCategory) {
        selectedCategory = _categoryBeforeRecommendation ?? 'Meat';
      }
      if (_automaticUnit) {
        selectedUnit = _unitBeforeRecommendation ?? 'kg';
      }

      _automaticCategory = false;
      _automaticUnit = false;
      _recommendation = null;
    });

    _nameFocus.unfocus();
  }

  void _selectSuggestion(InventoryCatalogItem item) {
    if (!_current || !_editable) return;
    setState(() {
      itemNameController.value = TextEditingValue(
        text: item.name,
        selection: TextSelection.collapsed(offset: item.name.length),
      );
      _suggestionsDismissed = true;
      _recommendation = item;
      if (!_automaticCategory) {
        _categoryBeforeRecommendation = selectedCategory;
      }
      if (!_automaticUnit) {
        _unitBeforeRecommendation = selectedUnit;
      }
      selectedCategory = item.category;
      selectedUnit = item.unit;
      _automaticCategory = true;
      _automaticUnit = true;
    });
    _nameFocus.unfocus();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable:
        widget.workspaceSession ?? const AlwaysStoppedAnimation<bool>(true),
    builder: (context, _) => _buildContent(context),
  );

  Widget _buildContent(BuildContext context) {
    if (!_allowed) return const PilotAccessBlockedPage();
    final recommendations = _recommendation;
    final suggestedUnits = {
      if (recommendations != null) ...[
        recommendations.unit,
        ...recommendations.alternatives,
      ],
      ...InventoryCatalog.units,
    }.toList();
    final quantity = AddItemTextField(
      label: (Localizations.localeOf(context).languageCode == 'ms'
          ? 'Kuantiti *'
          : 'Quantity *'),
      controller: quantityController,
      hint: '0',
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      enabled: _editable,
      error: _validateFields ? _quantityError : null,
      onChanged: (_) {
        setState(() {});
      },
    );
    final unit = AddItemDropdown(
      label: (Localizations.localeOf(context).languageCode == 'ms'
          ? 'Unit *'
          : 'Unit *'),
      value: selectedUnit,
      items: suggestedUnits,
      onChanged: _editable
          ? (value) {
              if (_current && _editable) {
                setState(() {
                  selectedUnit = value;
                  _automaticUnit = false;
                });
              }
            }
          : null,
    );

    return InventoryItemForm(
      title: (Localizations.localeOf(context).languageCode == 'ms'
          ? 'Tambah Item'
          : 'Add Item'),
      children: [
        InventoryFormSection(
          title: (Localizations.localeOf(context).languageCode == 'ms'
              ? 'Butiran Item'
              : 'Item Details'),
          divider: false,
          children: [
            InventoryFormPhoto(
              reference: '',
              nameController: itemNameController,
              category: selectedCategory,
              enabled: _editable,
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AddItemTextField(
                  label: (Localizations.localeOf(context).languageCode == 'ms'
                      ? 'Nama item *'
                      : 'Item name *'),
                  controller: itemNameController,
                  hint: 'Enter item name',
                  enabled: _editable,
                  focusNode: _nameFocus,
                  error: _validateFields ? _nameError : null,
                  onChanged: _onItemNameChanged,
                ),
                _suggestions(context),
              ],
            ),
            AddItemDropdown(
              label: (Localizations.localeOf(context).languageCode == 'ms'
                  ? 'Kategori *'
                  : 'Category *'),
              value: selectedCategory,
              items: InventoryCatalog.categories,
              onChanged: _editable
                  ? (value) {
                      if (_current && _editable) {
                        setState(() {
                          selectedCategory = value;
                          _automaticCategory = false;
                        });
                      }
                    }
                  : null,
            ),
          ],
        ),
        InventoryFormSection(
          title: (Localizations.localeOf(context).languageCode == 'ms'
              ? 'Maklumat Stok'
              : 'Stock Information'),
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
                if (constraints.maxWidth / scale < 225) {
                  return Column(
                    children: [quantity, const SizedBox(height: 8), unit],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: quantity),
                    const SizedBox(width: 8),
                    Expanded(child: unit),
                  ],
                );
              },
            ),
            if (recommendations != null)
              InventoryFormNote(
                'Suggested units: ${[recommendations.unit, ...recommendations.alternatives].join(', ')}',
              ),
            if (widget.workspaceSession?.isOwner == true &&
                widget.workspaceSession?.isActive == true &&
                widget.creator is HttpsWorkspaceInventory)
              IngredientPurchaseCostFields(
                key: _purchaseCost,
                stockUnit: selectedUnit,
                initialStockQuantity: quantityController.text,
                enabled: _editable,
              ),
          ],
        ),
        InventoryFormSection(
          title: (Localizations.localeOf(context).languageCode == 'ms'
              ? 'Penyimpanan & Luput'
              : 'Storage & Expiry'),
          children: [
            AddItemDateBox(
              label: (Localizations.localeOf(context).languageCode == 'ms'
                  ? 'Tarikh simpan'
                  : 'Stored on'),
              date: DateTime.now(),
            ),
            AddItemDateBox(
              key: const ValueKey('add-expiry-date'),
              label: (Localizations.localeOf(context).languageCode == 'ms'
                  ? 'Tarikh luput *'
                  : 'Expiry date *'),
              date: selectedDate,
              error: _validateFields && selectedDate == null
                  ? 'Select an expiry date.'
                  : null,
              onTap: _editable ? _pickExpiryDate : null,
            ),
          ],
        ),
        if (_confirmationPending)
          const InventoryFormNote(
            'Confirmation pending. Reconnect and check Inventory before trying again.',
          ),
        AddItemSaveButton(
          isSaving: isSaving,
          enabled: _editable,
          onTap: _saveItem,
        ),
      ],
    );
  }

  Widget _suggestions(BuildContext context) {
    final matches = _editable && _nameFocus.hasFocus && !_suggestionsDismissed
        ? _catalog?.search(
                itemNameController.text,
                workspaceType: widget.workspaceSession?.businessType,
              ) ??
              const <InventoryCatalogItem>[]
        : const <InventoryCatalogItem>[];
    final theme = Theme.of(context);
    return AnimatedSize(
      alignment: Alignment.topCenter,
      duration: AppMotion.duration(context, AppMotion.selection),
      child: matches.isEmpty
          ? const SizedBox(width: double.infinity)
          : TextFieldTapRegion(
              child: Material(
                color: theme.colorScheme.surface,
                shape: RoundedRectangleBorder(
                  side: BorderSide(color: theme.colorScheme.outlineVariant),
                  borderRadius: BorderRadius.circular(8),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Padding(
                      padding: EdgeInsets.fromLTRB(12, 8, 12, 0),
                      child: InventoryFormNote('Suggested items'),
                    ),
                    for (final item in matches)
                      ListTile(
                        dense: true,
                        leading: SizedBox.square(
                          dimension: 30,
                          child: InventoryItemPhoto(
                            reference: item.photoReference,
                            fallback: Icon(
                              inventoryCategoryIcon(item.category),
                              size: 20,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ),
                        title: Text(
                          item.displayName(
                            Localizations.localeOf(context).languageCode,
                          ),
                        ),
                        subtitle: Text('${item.category} · ${item.unit}'),
                        trailing: const Icon(Icons.add, size: 18),
                        onTap: () => _selectSuggestion(item),
                      ),
                    TextButton.icon(
                      onPressed: _useCustomItemName,
                      icon: const Icon(Icons.add, size: 16),
                      label: Text(
                        Localizations.localeOf(context).languageCode == 'ms'
                            ? 'Gunakan nama item sendiri'
                            : 'Use custom item name',
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
