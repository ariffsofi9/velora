import 'package:velora/logic/inventory_quantity_display.dart';
import '../../logic/inventory_quantity_codec.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show appFlavor;
import '../../services/android_pilot_policy.dart';
import '../auth/workspace_gate.dart';
import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../models/inventory_item.dart';
import '../../repositories/workspace_inventory_repository.dart';
import '../../services/workspace_inventory_https_transport.dart'
    show HttpsWorkspaceInventory, InventoryHttpsUpdateException;
import '../../services/workspace_inventory_update_service.dart';
import '../../services/workspace_session.dart';
import 'add_item/widgets_add/add_item_save_button.dart';
import 'add_item/widgets_add/add_item_date_box.dart';
import 'add_item/widgets_add/add_item_dropdown.dart';
import 'add_item/widgets_add/add_item_header.dart';
import 'add_item/widgets_add/add_item_text_field.dart';

class EditItemPage extends StatefulWidget {
  final InventoryItem item;
  final WorkspaceSession? workspaceSession;
  final WorkspaceInventoryUpdater? updater;
  final WorkspaceInventoryRepository? repository;
  final String Function()? idempotencyKeyFactory;

  const EditItemPage({
    super.key,
    required this.item,
    this.workspaceSession,
    this.updater,
    this.repository,
    this.idempotencyKeyFactory,
  });

  @override
  State<EditItemPage> createState() => _EditItemPageState();
}

class _EditItemPageState extends State<EditItemPage>
    with WidgetsBindingObserver {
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
  void didUpdateWidget(covariant EditItemPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.workspaceSession, widget.workspaceSession) ||
        !identical(oldWidget.updater, widget.updater) ||
        !identical(oldWidget.repository, widget.repository) ||
        !identical(oldWidget.item, widget.item)) {
      _policyBlocked = true;
      _confirmationTimer?.cancel();
      oldWidget.workspaceSession?.removeListener(_onAvailability);
    }
  }

  static const _customCategory = 'Custom category…';

  final _purchaseCost = GlobalKey<IngredientPurchaseCostFieldsState>();
  Future<IngredientPurchaseCost?>? _initialCost;
  late final TextEditingController _nameController;
  late String _category;
  late String _photoReference;
  WorkspaceInventoryRepository? _repository;
  late InventoryItem _item;
  late DateTime _expiryDate;
  bool _isSaving = false;
  bool _isRefreshing = false;
  bool _hasConflict = false;
  bool _confirmationPending = false;
  bool _ownConfirmationPending = false;
  Timer? _confirmationTimer;
  int _confirmationAttempts = 0;
  bool _checkingConfirmation = false;
  bool _foreground = true;
  bool _wasActive = false;
  bool get _editable =>
      widget.workspaceSession?.isActive != false &&
      !_isSaving &&
      !_isRefreshing &&
      !_hasConflict &&
      !_confirmationPending;
  String? _submissionFingerprint;
  String? _idempotencyKey;

  bool get _hasVerifiedContext =>
      widget.workspaceSession != null && _item.id.trim().isNotEmpty;

  bool get _requiresPurchaseCost =>
      widget.workspaceSession?.isOwner == true &&
      widget.updater is HttpsWorkspaceInventory;

  @override
  void initState() {
    super.initState();
    _wasActive = widget.workspaceSession?.isActive == true;
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _foreground = lifecycle == null || lifecycle == AppLifecycleState.resumed;
    WidgetsBinding.instance.addObserver(this);
    widget.workspaceSession?.addListener(_onAvailability);
    final repository = widget.repository;
    final workspace = widget.workspaceSession;
    if (_requiresPurchaseCost &&
        workspace?.isActive == true &&
        repository != null &&
        identical(repository.session, workspace)) {
      _initialCost = repository
          .readPurchaseCosts([widget.item.id])
          .then((rates) => rates[widget.item.id]);
      _initialCost?.ignore();
    }
    _boundPolicy = _policy;
    _item = widget.item;
    _nameController = TextEditingController();
    _repository = widget.repository;
    _loadForm(_item);
  }

  @override
  void dispose() {
    _confirmationTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    widget.workspaceSession?.removeListener(_onAvailability);
    _nameController.dispose();
    super.dispose();
  }

  void _onAvailability() {
    if (!_current) return;

    final active = widget.workspaceSession?.isActive == true;
    final becameActive = active && !_wasActive;
    _wasActive = active;

    setState(() {});

    if (!active) {
      _confirmationTimer?.cancel();
      _confirmationTimer = null;
      return;
    }

    if (becameActive) {
      _confirmationAttempts = 0;
    }

    _scheduleConfirmation();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final wasForeground = _foreground;
    _foreground = state == AppLifecycleState.resumed;

    if (!_foreground) {
      _confirmationTimer?.cancel();
      _confirmationTimer = null;
      return;
    }

    if (!_current) return;

    if (!wasForeground) {
      _confirmationAttempts = 0;
    }

    _onAvailability();
  }

  void _scheduleConfirmation() {
    final updater = widget.updater;
    final workspace = widget.workspaceSession;
    final key = _idempotencyKey;

    if (!_current ||
        !_foreground ||
        !_confirmationPending ||
        !_ownConfirmationPending ||
        _checkingConfirmation ||
        _confirmationTimer?.isActive == true ||
        _confirmationAttempts >= 2 ||
        workspace?.isActive != true ||
        key == null ||
        updater is! HttpsWorkspaceInventory ||
        !updater.isGuarded) {
      return;
    }

    final delay = Duration(seconds: 2 << _confirmationAttempts++);

    _confirmationTimer = Timer(delay, () async {
      _confirmationTimer = null;

      if (!_current ||
          !_foreground ||
          !_confirmationPending ||
          !_ownConfirmationPending ||
          workspace?.isActive != true ||
          !identical(widget.workspaceSession, workspace) ||
          !identical(widget.updater, updater) ||
          _idempotencyKey != key) {
        return;
      }

      final authorityRevision = workspace!.authorityRevision;

      _checkingConfirmation = true;

      try {
        final result = await updater.confirmOperation(
          'update',
          key,
          allowGuardedObservation: true,
        );

        if (!mounted) return;

        if (!_current ||
            !_foreground ||
            !_confirmationPending ||
            !_ownConfirmationPending ||
            !workspace.isActive ||
            workspace.authorityRevision != authorityRevision ||
            !identical(widget.workspaceSession, workspace) ||
            !identical(widget.updater, updater) ||
            _idempotencyKey != key) {
          return;
        }

        final updated = result?['updated'];
        final itemId = result?['itemId'];

        if (updated is bool &&
            itemId == _item.id &&
            ModalRoute.of(context)?.isCurrent == true) {
          setState(() {
            _confirmationPending = false;
            _ownConfirmationPending = false;
          });

          _showMessage(
            updated ? 'Item updated successfully' : 'No changes were needed.',
          );

          Navigator.pop(context, true);
          return;
        }
      } catch (_) {
        // Preserve the durable hold if observation is unavailable.
      } finally {
        _checkingConfirmation = false;
        if (mounted) {
          _scheduleConfirmation();
        }
      }
    });
  }

  void _loadForm(InventoryItem item) {
    _item = item;
    _nameController.text = item.name;
    _category = item.category;
    _photoReference = item.imageUrl;
    _expiryDate = item.expiryDate;
    _submissionFingerprint = null;
    _idempotencyKey = null;
  }

  Future<void> _pickExpiryDate() async {
    if (!_current || !_editable) return;
    final first = DateTime(2020);
    final last = DateTime(2035);
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: _expiryDate,
      firstDate: _expiryDate.isBefore(first) ? _expiryDate : first,
      lastDate: _expiryDate.isAfter(last) ? _expiryDate : last,
    );
    if (pickedDate != null && _current && _editable) {
      setState(() => _expiryDate = pickedDate);
    }
  }

  Future<void> _saveItem() async {
    if (!_current || !_editable) return;
    if (!_hasVerifiedContext) {
      _showMessage('Editing requires a verified workspace and inventory item.');
      return;
    }
    final updater = widget.updater;
    if (updater == null) {
      _showMessage('Secure inventory updates are unavailable.');
      return;
    }

    final whitespace = RegExp(r'\s+');
    final controls = RegExp(r'[\x00-\x1f\x7f-\x9f]');
    final name = _nameController.text.trim().replaceAll(whitespace, ' ');
    final category = _category.trim().replaceAll(whitespace, ' ');
    final imageUrl = _photoReference.trim().replaceAll(whitespace, ' ');
    if (name.isEmpty || category.isEmpty) {
      _showMessage('Item name and category are required.');
      return;
    }
    if (name.length > 100 ||
        category.length > 60 ||
        controls.hasMatch(name) ||
        controls.hasMatch(category)) {
      _showMessage(
        'Use a valid item name of up to 100 characters and a category of up to 60 characters.',
      );
      return;
    }
    if (!InventoryCatalog.units.contains(_item.unit)) {
      _showMessage('Select a supported inventory unit.');
      return;
    }
    if (imageUrl.isNotEmpty) {
      final uri = Uri.tryParse(imageUrl);
      if (imageUrl.length > 2048 ||
          controls.hasMatch(imageUrl) ||
          uri == null ||
          uri.scheme != 'https' ||
          uri.host.isEmpty ||
          uri.userInfo.isNotEmpty) {
        _showMessage('Image URL must be empty or use HTTPS.');
        return;
      }
    }

    Map<String, Object>? cost;
    try {
      final fields = _purchaseCost.currentState;
      if (_requiresPurchaseCost && fields == null) {
        throw const FormatException('Purchase information unavailable.');
      }
      cost = fields?.draft();
    } on FormatException {
      _showMessage(
        Localizations.localeOf(context).languageCode == 'ms'
            ? 'Masukkan kos dan kuantiti belian yang sah.'
            : 'Enter a valid purchase cost and quantity.',
      );
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _isSaving = true);
    try {
      final draft = WorkspaceInventoryUpdateRequest(
        idempotencyKey: 'pending-idempotency-key',
        itemId: _item.id,
        expectedVersion: _item.version,
        name: name,
        category: category,
        unit: _item.unit,
        expiryDate: _expiryDate,
        imageUrl: imageUrl,
        purchaseCost: cost,
      );
      if (_submissionFingerprint != draft.fingerprint ||
          _idempotencyKey == null) {
        _submissionFingerprint = draft.fingerprint;
        _idempotencyKey =
            widget.idempotencyKeyFactory?.call() ?? _newIdempotencyKey();
      }
      final request = WorkspaceInventoryUpdateRequest(
        idempotencyKey: _idempotencyKey!,
        itemId: draft.itemId,
        expectedVersion: draft.expectedVersion,
        name: draft.name,
        category: draft.category,
        unit: draft.unit,
        expiryDate: draft.expiryDate,
        imageUrl: draft.imageUrl,
        purchaseCost: draft.purchaseCost,
      );

      final result = await updater.updateItem(request);
      if (!mounted || !_current) return;
      setState(() => _isSaving = false);
      _showMessage(
        result.updated
            ? 'Item updated successfully'
            : 'No changes were needed.',
      );
      Navigator.pop(context, true);
    } on WorkspaceInventoryUpdateException catch (error) {
      if (!mounted || !_current) return;
      final outcomeUnknown =
          error is InventoryHttpsUpdateException && error.outcomeUnknown;

      if (error is InventoryHttpsUpdateException &&
          error.transport.code == 'inventory-operation-pending' &&
          updater is HttpsWorkspaceInventory &&
          updater.isGuarded) {
        final workspace = widget.workspaceSession;
        final authorityRevision = workspace?.authorityRevision;

        try {
          await updater.recoverPending(skipRecipeStockOut: true);
        } catch (_) {
          // Preserve the existing journal and its overlap protection.
        }

        if (!mounted ||
            !_current ||
            !identical(widget.workspaceSession, workspace) ||
            workspace?.authorityRevision != authorityRevision) {
          return;
        }

        setState(() {
          _isSaving = false;
          _confirmationPending = false;
          _ownConfirmationPending = false;
        });

        _showMessage(
          'An earlier change was checked. Review Inventory before saving again.',
        );
        return;
      }
      setState(() {
        _isSaving = false;
        _confirmationPending =
            (outcomeUnknown ||
                (error is InventoryHttpsUpdateException &&
                    error.transport.code == 'inventory-operation-pending')) &&
            updater is HttpsWorkspaceInventory &&
            updater.isGuarded;
        _hasConflict =
            !outcomeUnknown &&
            error.failure == WorkspaceInventoryUpdateFailure.stale;
      });
      if (_confirmationPending) {
        _ownConfirmationPending =
            outcomeUnknown &&
            error.transport.code != 'inventory-operation-pending';
        _confirmationAttempts = 0;
        _scheduleConfirmation();
        return;
      }
      _showMessage(
        outcomeUnknown
            ? 'The item update could not be confirmed. Check inventory before another submission.'
            : error is InventoryHttpsUpdateException &&
                  error.transport.code == 'resource-exhausted'
            ? 'The inventory service is busy. Try again later.'
            : _failureMessage(error.failure),
      );
    } catch (_) {
      if (!mounted || !_current) return;
      setState(() => _isSaving = false);
      _showMessage(
        'Unable to update the item. Check your connection and retry.',
      );
    }
  }

  Future<void> _reloadItem() async {
    if (!_current || !_hasConflict || _isRefreshing) return;
    final repository =
        _repository ??
        (widget.workspaceSession == null
            ? null
            : WorkspaceInventoryRepository(session: widget.workspaceSession!));
    if (repository == null ||
        !identical(repository.session, widget.workspaceSession)) {
      return;
    }
    setState(() => _isRefreshing = true);
    try {
      final items = await repository.getItems();
      InventoryItem? refreshed;
      for (final item in items) {
        if (item.id == _item.id) {
          refreshed = item;
          break;
        }
      }
      if (!mounted || !_current) return;
      if (refreshed == null) {
        _showMessage('This inventory item no longer exists.');
        return;
      }
      setState(() {
        _loadForm(refreshed!);
        _hasConflict = false;
      });
    } catch (_) {
      if (_current) _showMessage('Unable to reload this inventory item.');
    } finally {
      if (_current) setState(() => _isRefreshing = false);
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
    return List<int>.generate(
      16,
      (_) => random.nextInt(256),
    ).map((value) => value.toRadixString(16).padLeft(2, '0')).join();
  }

  String _failureMessage(
    WorkspaceInventoryUpdateFailure failure,
  ) => switch (failure) {
    WorkspaceInventoryUpdateFailure.invalidInput =>
      'Check the item details and try again.',
    WorkspaceInventoryUpdateFailure.permissionDenied =>
      'You do not have permission to edit this item.',
    WorkspaceInventoryUpdateFailure.unauthenticated =>
      'Your workspace access could not be verified. Please sign in again.',
    WorkspaceInventoryUpdateFailure.notFound =>
      'This inventory item no longer exists.',
    WorkspaceInventoryUpdateFailure.conflict =>
      'This request conflicts with an earlier submission.',
    WorkspaceInventoryUpdateFailure.stale =>
      'This item changed elsewhere. Reload the latest item before editing again.',
    WorkspaceInventoryUpdateFailure.unavailable =>
      'Unable to reach inventory services. Check your connection and retry.',
    WorkspaceInventoryUpdateFailure.internal =>
      'Unable to update the item right now. Please retry.',
  };

  Future<void> _changeCategory(String category) async {
    if (!_current || !_editable) return;
    if (category != _customCategory) {
      setState(() => _category = category);
      return;
    }

    final form = GlobalKey<FormState>();
    final ms = Localizations.localeOf(context).languageCode == 'ms';
    String? value;
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        title: Text(ms ? 'Kategori tersuai' : 'Custom category'),
        content: Form(
          key: form,
          child: TextFormField(
            initialValue: InventoryCatalog.categories.contains(_category)
                ? ''
                : _category,
            decoration: InputDecoration(
              labelText: ms ? 'Nama kategori' : 'Category name',
            ),
            textCapitalization: TextCapitalization.sentences,
            validator: (input) {
              final name = input?.trim().replaceAll(RegExp(r'\s+'), ' ') ?? '';
              if (name.isEmpty ||
                  name.length > 60 ||
                  RegExp(r'[\x00-\x1f\x7f-\x9f]').hasMatch(name) ||
                  name == _customCategory) {
                return ms
                    ? 'Masukkan nama kategori sehingga 60 aksara.'
                    : 'Enter a category name of up to 60 characters.';
              }
              return null;
            },
            onSaved: (input) =>
                value = input?.trim().replaceAll(RegExp(r'\s+'), ' '),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(ms ? 'Batal' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final state = form.currentState!;
              if (!state.validate()) return;
              state.save();
              Navigator.pop(dialogContext, value);
            },
            child: Text(ms ? 'Guna kategori' : 'Use category'),
          ),
        ],
      ),
    );
    if (result != null && _current && _editable) {
      setState(() => _category = result);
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
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return InventoryItemForm(
      title: Localizations.localeOf(context).languageCode == 'ms'
          ? 'Sunting Item'
          : 'Edit Item',
      children: [
        InventoryFormSection(
          title: (Localizations.localeOf(context).languageCode == 'ms'
              ? 'Butiran Item'
              : 'Item Details'),
          divider: false,
          children: [
            InventoryFormPhoto(
              reference: _photoReference,
              nameController: _nameController,
              category: _category,
              enabled: _editable,
              onChanged: (value) {
                if (_current && _editable) {
                  setState(() => _photoReference = value);
                }
              },
            ),
            AddItemTextField(
              label: (Localizations.localeOf(context).languageCode == 'ms'
                  ? 'Nama item'
                  : 'Item name'),
              controller: _nameController,
              hint: 'Enter item name',
              enabled: _editable,
            ),
            AddItemDropdown(
              label: (Localizations.localeOf(context).languageCode == 'ms'
                  ? 'Kategori'
                  : 'Category'),
              value: _category,
              items: {
                ...InventoryCatalog.categories,
                _category,
                _customCategory,
              }.toList(),
              onChanged: _editable ? _changeCategory : null,
            ),
          ],
        ),
        InventoryFormSection(
          title: (Localizations.localeOf(context).languageCode == 'ms'
              ? 'Maklumat Stok'
              : 'Stock Information'),
          children: [
            Container(
              key: const ValueKey('edit-current-stock'),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colors.surfaceContainer,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const InventoryFormNote('Current stock'),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          inventoryQuantityDisplay(
                            _item.quantity,
                            _item.unit,
                            compact: true,
                          ),
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.lock_outline,
                        size: 16,
                        color: colors.onSurfaceVariant,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  const InventoryFormNote(
                    'Use Stock In or Stock Out to adjust quantity.',
                  ),
                ],
              ),
            ),
            if (_initialCost != null &&
                widget.workspaceSession?.isActive == true &&
                widget.workspaceSession?.isOwner == true)
              IngredientPurchaseCostFields(
                key: _purchaseCost,
                stockUnit: _item.unit,
                enabled: _editable,
                initial: _initialCost,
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
              date: _item.createdAt,
            ),
            AddItemDateBox(
              key: const ValueKey('edit-expiry-date'),
              label: (Localizations.localeOf(context).languageCode == 'ms'
                  ? 'Tarikh luput'
                  : 'Expiry date'),
              date: _expiryDate,
              onTap: _editable ? _pickExpiryDate : null,
            ),
          ],
        ),
        if (_confirmationPending)
          const InventoryFormNote(
            'Confirmation pending. Reconnect and check Inventory before trying again.',
          ),
        if (_hasConflict)
          Container(
            padding: const EdgeInsets.all(14),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: colors.errorContainer,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: [
                Text(
                  'This item changed elsewhere. Your edits were not saved.',
                  style: TextStyle(color: colors.onErrorContainer),
                ),
                TextButton.icon(
                  key: const ValueKey('reload-latest-item'),
                  onPressed: _isRefreshing ? null : _reloadItem,
                  icon: _isRefreshing
                      ? const SizedBox.square(
                          dimension: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh_rounded),
                  label: const Text('Reload Latest Item'),
                ),
              ],
            ),
          ),
        AddItemSaveButton(
          label: (Localizations.localeOf(context).languageCode == 'ms'
              ? 'Simpan Perubahan'
              : 'Save Changes'),
          isSaving: _isSaving,
          enabled: _editable,
          onTap: _saveItem,
        ),
      ],
    );
  }
}
