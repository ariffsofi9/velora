import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/animation/app_motion.dart';
import '../../core/theme/app_tokens.dart';
import '../../models/inventory_item.dart';
import '../../repositories/workspace_inventory_repository.dart';
import '../../repositories/workspace_inventory_movement_repository.dart';
import '../../services/mutation_recovery_service.dart';
import '../../services/workspace_session.dart';
import '../../services/workspace_inventory_create_service.dart';
import '../../services/workspace_inventory_https_transport.dart';
import '../../services/workspace_inventory_update_service.dart';
import '../../services/workspace_inventory_stock_service.dart';
import '../../services/workspace_inventory_lifecycle_service.dart';
import '../../widgets/loading_skeleton.dart';
import 'add_item/add_item_page.dart';
import 'archived_items_page.dart';
import 'item_details_page.dart';
import 'stock/stock_history_page.dart';
import 'stock/stock_adjustment_page.dart';
import 'utils_inventory/inventory_sort_helper.dart';
import 'widgets_inventory/inventory_card.dart';
import 'widgets_inventory/inventory_empty_state.dart';
import 'widgets_inventory/inventory_filter_chips.dart';
import 'widgets_inventory/inventory_header_summary.dart';
import 'widgets_inventory/inventory_list_controls.dart';
import 'widgets_inventory/inventory_search_bar.dart';

class InventoryPage extends StatefulWidget {
  final WorkspaceSession workspaceSession;
  final WorkspaceInventoryRepository? repository;
  final WorkspaceInventoryCreator? inventoryCreator;
  final String? mutationsUnavailableMessage;
  final WorkspaceInventoryUpdater? inventoryUpdater;
  final WorkspaceInventoryStockAdjuster? stockAdjuster;
  final StockAdjustmentType? stockAction;
  final WorkspaceInventoryMovementReader? movementReader;
  final WorkspaceInventoryLifecycleManager? lifecycleManager;
  final bool showStandaloneAdd;

  const InventoryPage({
    super.key,
    required this.workspaceSession,
    this.repository,
    this.inventoryCreator,
    this.mutationsUnavailableMessage,
    this.inventoryUpdater,
    this.stockAdjuster,
    this.stockAction,
    this.movementReader,
    this.lifecycleManager,
    this.showStandaloneAdd = true,
  });

  /// Used by the opt-in WorkspaceGate handoff with a synthetic read repository.
  factory InventoryPage.offlineRest({
    Key? key,
    required WorkspaceSession workspaceSession,
    required WorkspaceInventoryRepository repository,
    required HttpsWorkspaceInventory transport,
  }) {
    final mutations =
        workspaceSession.isActive &&
            transport.endpoint == Uri.https('inventory.offline.invalid') &&
            identical(repository.session, workspaceSession) &&
            identical(transport.currentSession()?.workspace, workspaceSession)
        ? transport
        : null;
    return InventoryPage(
      key: key,
      workspaceSession: workspaceSession,
      repository: repository,
      inventoryCreator: mutations,
      inventoryUpdater: mutations,
      stockAdjuster: mutations,
      lifecycleManager: mutations,
    );
  }

  @override
  State<InventoryPage> createState() => _InventoryPageState();
}

class _InventoryPageState extends State<InventoryPage> {
  final TextEditingController _searchController = TextEditingController();
  late WorkspaceInventoryRepository _repository;
  late Stream<List<InventoryItem>> _itemsStream;
  _InventoryRecovery? _recovery;
  Route<(String, InventorySortOption)>? _filterRoute;

  String _searchQuery = '';
  String _selectedFilter = 'All Items';
  String _selectedCategory = InventorySortHelper.allCategories;
  InventorySortOption _selectedSort = InventorySortOption.expiry;

  @override
  void initState() {
    super.initState();
    _configureRepository();
    _itemsStream = _watchVerifiedItems();
  }

  @override
  void didUpdateWidget(covariant InventoryPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.workspaceSession.canReadCached) _dismissFilters();
    if (_recovery case final recovery? when !_isRecoveryCurrent(recovery)) {
      _clearRecovery();
    }
    if (!identical(oldWidget.workspaceSession, widget.workspaceSession) ||
        !identical(oldWidget.repository, widget.repository)) {
      _dismissFilters();
      _configureRepository();
      _itemsStream = _watchVerifiedItems();
      _searchController.clear();
      _searchQuery = '';
      _selectedFilter = 'All Items';
      _selectedCategory = InventorySortHelper.allCategories;
      _selectedSort = InventorySortOption.expiry;
    }
  }

  void _configureRepository() {
    _repository =
        widget.repository ??
        WorkspaceInventoryRepository(session: widget.workspaceSession);
  }

  bool get _hasVerifiedContext =>
      widget.workspaceSession.canReadCached &&
      identical(_repository.session, widget.workspaceSession);

  HttpsWorkspaceInventory? get _guardedInventory {
    if (!_hasVerifiedContext) return null;
    for (final adapter in [
      widget.stockAdjuster,
      widget.inventoryCreator,
      widget.inventoryUpdater,
      widget.lifecycleManager,
    ].whereType<HttpsWorkspaceInventory>()) {
      if (adapter.isGuarded &&
          identical(
            adapter.currentSession()?.workspace,
            widget.workspaceSession,
          )) {
        return adapter;
      }
    }
    return null;
  }

  bool _isRecoveryCurrent(_InventoryRecovery recovery) =>
      mounted &&
      identical(_recovery, recovery) &&
      identical(_guardedInventory, recovery.transport) &&
      recovery.session.matches(recovery.transport.currentSession());

  void _clearRecovery() {
    final recovery = _recovery;
    _recovery = null;
    unawaited(recovery?.changes?.cancel());
  }

  Future<void> _openRecovery() async {
    final transport = _guardedInventory;
    final session = transport?.currentSession();
    if (transport == null || session == null || _recovery != null) return;
    final recovery = _InventoryRecovery(transport, session);
    setState(() => _recovery = recovery);
    void revoke() {
      if (mounted && identical(_recovery, recovery)) setState(_clearRecovery);
    }

    recovery.changes = transport.sessionChanges.listen(
      (current) {
        if (!session.matches(current)) revoke();
      },
      onError: (Object _) => revoke(),
      onDone: revoke,
    );
    await _loadPending(recovery, dismissWhenEmpty: true);
  }

  Future<void> _loadPending(
    _InventoryRecovery recovery, {
    bool dismissWhenEmpty = false,
  }) async {
    if (!_isRecoveryCurrent(recovery) || recovery.busy) return;
    setState(() {
      recovery.busy = true;
      recovery.message = 'Checking pending inventory changes…';
    });
    try {
      final pending = await recovery.transport.pendingInventory();
      if (!_isRecoveryCurrent(recovery)) return;
      if (dismissWhenEmpty && pending.isEmpty) {
        if (!mounted) return;
        setState(_clearRecovery);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No pending inventory changes.')),
        );
        return;
      }
      setState(() {
        recovery.pending = pending;
        recovery.message = pending.isEmpty
            ? 'No pending inventory changes are available for this session.'
            : 'Pending inventory changes are unresolved.';
      });
    } catch (_) {
      if (!_isRecoveryCurrent(recovery)) return;
      setState(() {
        recovery.pending = const [];
        recovery.message = 'Could not check pending inventory changes.';
      });
    } finally {
      if (_isRecoveryCurrent(recovery)) {
        setState(() => recovery.busy = false);
      }
    }
  }

  Future<void> _observePending(
    _InventoryRecovery recovery,
    PendingMutationOperation pending,
  ) async {
    if (!_isRecoveryCurrent(recovery) || recovery.busy) return;
    setState(() {
      recovery.busy = true;
      recovery.message = 'Reconciling the original inventory change…';
    });
    try {
      final result = await recovery.transport.reconcile(pending);
      if (!_isRecoveryCurrent(recovery)) return;
      setState(() {
        if (result.committed) {
          recovery.pending = recovery.pending
              .where((record) => !identical(record, pending))
              .toList();
          recovery.message = 'The original inventory change was confirmed.';
          _itemsStream = _watchVerifiedItems();
        } else {
          recovery.message =
              'The original inventory change is still unresolved.';
        }
      });
    } catch (_) {
      if (!_isRecoveryCurrent(recovery)) return;
      setState(() {
        recovery.message =
            'Could not confirm the inventory change. Check pending changes again.';
      });
    } finally {
      if (_isRecoveryCurrent(recovery)) {
        setState(() => recovery.busy = false);
      }
    }
  }

  Widget _recoverySheet(BuildContext context, _InventoryRecovery recovery) {
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .45,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                const Expanded(child: Text('Inventory recovery')),
                TextButton(
                  key: const ValueKey('inventory-recovery-close'),
                  onPressed: recovery.busy
                      ? null
                      : () => setState(_clearRecovery),
                  child: const Text('Close'),
                ),
              ],
            ),
            Semantics(liveRegion: true, child: Text(recovery.message)),
            for (final pending in recovery.pending)
              ListTile(
                title: Text(switch (pending.operation) {
                  'create' => 'Add item',
                  'update' => 'Edit item',
                  'adjust-stock' =>
                    pending.request['direction'] == 'in'
                        ? 'Stock In'
                        : 'Stock Out',
                  'lifecycle' =>
                    pending.request['action'] == 'archive'
                        ? 'Archive item'
                        : 'Restore item',
                  _ => 'Inventory change',
                }),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (pending.request[pending.operation == 'create'
                            ? 'name'
                            : 'itemId']
                        case final String itemId)
                      Text(itemId),
                    TextButton(
                      onPressed: recovery.busy
                          ? null
                          : () => _observePending(recovery, pending),
                      child: const Text('Check outcome'),
                    ),
                  ],
                ),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: recovery.busy ? null : () => _loadPending(recovery),
                child: const Text('Reload pending changes'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Stream<List<InventoryItem>> _watchVerifiedItems() => _hasVerifiedContext
      ? _repository.watchItems()
      : Stream.error(StateError('Workspace access could not be verified.'));

  bool _requireVerifiedContext() {
    if (_hasVerifiedContext) return true;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Workspace access could not be verified.')),
    );
    return false;
  }

  void _showMutationsUnavailable() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          widget.mutationsUnavailableMessage ??
              'Inventory changes are unavailable until secure workspace updates are enabled.',
        ),
      ),
    );
  }

  @override
  void dispose() {
    _dismissFilters();
    _clearRecovery();
    _searchController.dispose();
    super.dispose();
  }

  List<InventoryItem> _applySearchFilterSort(List<InventoryItem> items) {
    return InventorySortHelper.apply(
      items: items,
      query: _searchQuery,
      category: _selectedCategory,
      statusFilter: _selectedFilter,
      sort: _selectedSort,
    );
  }

  void _retry() {
    setState(() => _itemsStream = _watchVerifiedItems());
  }

  void _clearListControls() {
    _searchController.clear();
    setState(() {
      _searchQuery = '';
      _selectedFilter = 'All Items';
      _selectedCategory = InventorySortHelper.allCategories;
      _selectedSort = InventorySortOption.expiry;
    });
  }

  void _dismissFilters() {
    final route = _filterRoute;
    _filterRoute = null;
    if (route != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (route.isActive) route.navigator?.removeRoute(route);
      });
    }
  }

  Future<void> _openFilters(List<String> categories) async {
    if (!_hasVerifiedContext || _filterRoute != null) return;
    FocusScope.of(context).unfocus();
    final repository = _repository;
    var category = _selectedCategory;
    var sort = _selectedSort;
    final navigator = Navigator.of(context);
    final route = ModalBottomSheetRoute<(String, InventorySortOption)>(
      capturedThemes: InheritedTheme.capture(
        from: context,
        to: navigator.context,
      ),
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 520),
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      sheetAnimationStyle: AppMotion.reduced(context)
          ? AnimationStyle.noAnimation
          : null,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, update) => SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Filter inventory',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    const CloseButton(),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                InventoryListControls(
                  key: ValueKey((category, sort)),
                  categories: categories,
                  selectedCategory: category,
                  selectedSort: sort,
                  onCategoryChanged: (value) => update(() => category = value),
                  onSortChanged: (value) => update(() => sort = value),
                ),
                const SizedBox(height: AppSpacing.lg),
                FilledButton(
                  onPressed: () =>
                      Navigator.pop(sheetContext, (category, sort)),
                  child: const Text('Apply filters'),
                ),
                TextButton(
                  onPressed: () => update(() {
                    category = InventorySortHelper.allCategories;
                    sort = InventorySortOption.expiry;
                  }),
                  child: const Text('Reset category and sort'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    _filterRoute = route;
    final selection = await navigator.push(route);
    if (!identical(_filterRoute, route)) return;
    _filterRoute = null;
    if (!mounted ||
        !_hasVerifiedContext ||
        !identical(repository, _repository) ||
        selection == null) {
      return;
    }
    setState(() {
      _selectedCategory = selection.$1;
      _selectedSort = selection.$2;
    });
  }

  Future<void> _goToAddItem() async {
    if (!widget.workspaceSession.isActive || !_requireVerifiedContext()) return;
    final creator = widget.inventoryCreator;
    if (creator == null) {
      _showMutationsUnavailable();
      return;
    }
    final workspace = widget.workspaceSession;
    final confirmed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            AddItemPage(workspaceSession: workspace, creator: creator),
      ),
    );
    if (confirmed == true &&
        mounted &&
        _hasVerifiedContext &&
        identical(workspace, widget.workspaceSession) &&
        identical(creator, widget.inventoryCreator)) {
      _retry();
    }
  }

  Future<void> _openItem(InventoryItem item) async {
    if (!_requireVerifiedContext()) return;
    final workspace = widget.workspaceSession;
    final repository = _repository;
    final direction = widget.stockAction;
    final adjuster = widget.stockAdjuster;
    if (direction != null &&
        (!workspace.isActive || adjuster == null || item.id.trim().isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Stock adjustments require an active workspace and a verified item.',
          ),
        ),
      );
      return;
    }
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => direction != null
            ? StockAdjustmentPage(
                item: item,
                type: direction,
                workspaceSession: workspace,
                repository: repository,
                adjuster: adjuster,
              )
            : ItemDetailsPage(
                item: item,
                workspaceSession: workspace,
                repository: repository,
                updater: widget.inventoryUpdater,
                stockAdjuster: adjuster,
                movementReader: widget.movementReader,
                lifecycleManager: widget.lifecycleManager,
              ),
      ),
    );
    if (changed == true &&
        mounted &&
        _hasVerifiedContext &&
        identical(workspace, widget.workspaceSession) &&
        identical(repository, _repository)) {
      _retry();
    }
  }

  void _goToArchivedItems() {
    if (!_requireVerifiedContext()) return;
    final workspace = widget.workspaceSession;
    final repository = _repository;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ArchivedItemsPage(
          workspaceSession: workspace,
          repository: repository,
          lifecycleManager: widget.lifecycleManager,
          movementReader: widget.movementReader,
          onRefresh: () {
            if (mounted &&
                _hasVerifiedContext &&
                identical(widget.workspaceSession, workspace) &&
                identical(_repository, repository)) {
              _retry();
            }
          },
        ),
      ),
    );
  }

  void _goToStockHistory(InventoryItem item) {
    if (!_requireVerifiedContext()) return;
    final workspace = widget.workspaceSession;
    final reader = widget.movementReader;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => StockHistoryPage(
          item: item,
          workspaceSession: workspace,
          movementReader: reader,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.workspaceSession,
    builder: (context, _) => LayoutBuilder(
      builder: (context, constraints) =>
          _buildContent(context, constraints.maxWidth),
    ),
  );

  Widget _buildContent(BuildContext context, double width) {
    final isSmallPhone = width < 370;
    final horizontalPadding = AppLayout.pageMargin(width);
    final titleSpacing =
        math.max(0.0, (width - AppLayout.inventoryMaxWidth) / 2) +
        horizontalPadding;
    final recovery = _recovery;
    final isStockSelection = widget.stockAction != null;

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surface,
        elevation: 0,
        centerTitle: false,
        automaticallyImplyLeading: isStockSelection,
        titleSpacing: isStockSelection ? AppSpacing.sm : titleSpacing,
        actionsPadding: EdgeInsetsDirectional.only(end: titleSpacing),
        title: Text(
          switch (widget.stockAction) {
            StockAdjustmentType.stockIn => 'Stock In',
            StockAdjustmentType.stockOut => 'Stock Out',
            null => 'Inventory',
          },
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontSize: isSmallPhone ? 20 : 22,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          if (_guardedInventory != null)
            IconButton(
              key: const ValueKey('inventory-recovery-open'),
              onPressed: recovery == null ? _openRecovery : null,
              tooltip: 'Inventory recovery',
              icon: const Icon(Icons.history_rounded),
            ),
          if (!isStockSelection)
            IconButton(
              key: const ValueKey('open-archived-items'),
              onPressed: _goToArchivedItems,
              tooltip: 'Archived Items',
              icon: const Icon(Icons.archive_outlined),
            ),
        ],
      ),
      body: StreamBuilder<List<InventoryItem>>(
        key: ObjectKey(_itemsStream),
        stream: _itemsStream,
        builder: (context, snapshot) {
          if (!_hasVerifiedContext || snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  key: const ValueKey('inventory-read-error'),
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.cloud_off_rounded,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      size: 42,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Inventory could not be loaded.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Check your connection and try again.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: _hasVerifiedContext ? _retry : null,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            );
          }

          if (!snapshot.hasData) {
            return LoadingRowsView(
              key: const ValueKey('inventory-loading'),
              label: 'Loading inventory',
              maxWidth: AppLayout.inventoryMaxWidth,
              padding: EdgeInsets.symmetric(
                horizontal: horizontalPadding,
                vertical: AppSpacing.lg,
              ),
              header: const Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SkeletonBlock(height: 48),
                  SizedBox(height: AppSpacing.md),
                  SkeletonBlock(height: 36),
                  SizedBox(height: AppSpacing.md),
                ],
              ),
            );
          }

          final items = snapshot.data!;
          final categories = InventorySortHelper.categories(items);
          if (!categories.contains(_selectedCategory)) {
            _selectedCategory = InventorySortHelper.allCategories;
          }
          final visibleItems = _applySearchFilterSort(items);

          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppLayout.inventoryMaxWidth,
              ),
              child: CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        horizontalPadding,
                        AppSpacing.xs,
                        horizontalPadding,
                        AppSpacing.md,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (isStockSelection)
                            const Text('Select an inventory item.')
                          else
                            InventoryHeaderSummary(
                              totalItems: items.length,
                              visibleItems: visibleItems.length,
                              isSmallPhone: isSmallPhone,
                            ),
                          const SizedBox(height: AppSpacing.sm),
                          Row(
                            children: [
                              Expanded(
                                child: InventorySearchBar(
                                  controller: _searchController,
                                  onChanged: (value) {
                                    setState(() => _searchQuery = value);
                                  },
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              IconButton.outlined(
                                style: IconButton.styleFrom(
                                  minimumSize: const Size(36, 36),
                                  maximumSize: const Size(36, 36),
                                  fixedSize: const Size(36, 36),
                                  padding: EdgeInsets.zero,
                                  iconSize: 17,
                                  visualDensity: VisualDensity.standard,
                                  tapTargetSize: MaterialTapTargetSize.padded,
                                  foregroundColor: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                                  side: BorderSide(
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.outlineVariant,
                                    width: .8,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                tooltip: 'Filter inventory',
                                isSelected:
                                    _selectedCategory !=
                                        InventorySortHelper.allCategories ||
                                    _selectedSort != InventorySortOption.expiry,
                                onPressed: () => _openFilters(categories),
                                icon: const Icon(Icons.tune_outlined),
                                selectedIcon: const Icon(Icons.filter_alt),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          InventoryFilterChips(
                            selectedFilter: _selectedFilter,
                            onSelected: (value) {
                              setState(() => _selectedFilter = value);
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (items.isEmpty)
                    SliverToBoxAdapter(
                      child: InventoryEmptyState(
                        onAdd:
                            !isStockSelection &&
                                widget.workspaceSession.isActive
                            ? _goToAddItem
                            : null,
                      ),
                    )
                  else if (visibleItems.isEmpty)
                    SliverToBoxAdapter(
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            key: const ValueKey('inventory-no-matches'),
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.search_off_outlined,
                                size: AppIconSize.standard,
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              Text(
                                'No matching items found.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextButton(
                                onPressed: _clearListControls,
                                child: const Text('Clear filters'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        horizontalPadding,
                        AppSpacing.xs,
                        horizontalPadding,
                        widget.showStandaloneAdd || recovery != null
                            ? 110 // Clearance for the standalone FAB or recovery sheet.
                            : AppSpacing.xl,
                      ),
                      sliver: SliverList.builder(
                        itemCount: visibleItems.length,
                        itemBuilder: (context, index) {
                          final item = visibleItems[index];
                          return InventoryCard(
                            item: item,
                            onTap: () => _openItem(item),
                            onHistory: isStockSelection
                                ? null
                                : () => _goToStockHistory(item),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
      bottomSheet: recovery != null && _isRecoveryCurrent(recovery)
          ? _recoverySheet(context, recovery)
          : null,
      floatingActionButton: !widget.showStandaloneAdd
          ? null
          : FloatingActionButton(
              onPressed: widget.workspaceSession.isActive ? _goToAddItem : null,
              backgroundColor: Theme.of(context).colorScheme.primary,
              foregroundColor: Theme.of(context).colorScheme.onPrimary,
              elevation: 4,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Icon(Icons.add_rounded, size: 30),
            ),
    );
  }
}

class _InventoryRecovery {
  final HttpsWorkspaceInventory transport;
  final InventoryHttpsSession session;
  StreamSubscription<InventoryHttpsSession?>? changes;
  List<PendingMutationOperation> pending = const [];
  String message = '';
  bool busy = false;

  _InventoryRecovery(this.transport, this.session);
}
