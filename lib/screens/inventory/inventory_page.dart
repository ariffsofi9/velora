import '../../repositories/workspace_activity_repository.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/animation/app_motion.dart';
import '../../core/theme/app_tokens.dart';
import '../../models/inventory_item.dart';
import '../../repositories/workspace_inventory_repository.dart';
import '../../repositories/workspace_inventory_movement_repository.dart';
import '../../services/workspace_session.dart';
import '../../services/workspace_inventory_create_service.dart';
import '../../services/workspace_inventory_https_transport.dart';
import '../../services/workspace_inventory_update_service.dart';
import '../../services/workspace_inventory_stock_service.dart';
import '../../services/workspace_inventory_lifecycle_service.dart';
import '../../widgets/loading_skeleton.dart';
import 'add_item/add_item_page.dart';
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
  final WorkspaceActivityReader? activityReader;
  final WorkspaceInventoryLifecycleManager? lifecycleManager;
  final bool showStandaloneAdd;
  final bool reserveBottomNavigationInset;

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
    this.activityReader,
    this.lifecycleManager,
    this.showStandaloneAdd = true,
    this.reserveBottomNavigationInset = false,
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

  Widget _listMenu(
    BuildContext context, {
    required String label,
    required String selection,
    required bool active,
    required List<Widget> choices,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final radius = BorderRadius.circular(8);
    final foreground = active ? colors.primary : colors.onSurfaceVariant;
    var pressed = false;

    return MenuAnchor(
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(colors.surface),
        elevation: const WidgetStatePropertyAll(0),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(color: colors.outlineVariant),
          ),
        ),
      ),
      menuChildren: choices,
      builder: (context, controller, _) => StatefulBuilder(
        builder: (context, setPressedState) => Semantics(
          value: selection,
          child: InkWell(
            borderRadius: radius,
            splashFactory: NoSplash.splashFactory,
            highlightColor: Colors.transparent,
            splashColor: Colors.transparent,
            onHighlightChanged: (value) {
              if (pressed != value) {
                setPressedState(() => pressed = value);
              }
            },
            onTap: () {
              if (!_hasVerifiedContext) return;
              if (controller.isOpen) {
                controller.close();
              } else {
                FocusScope.of(context).unfocus();
                controller.open();
              }
            },
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              child: Align(
                alignment: Alignment.topCenter,
                widthFactor: 1,
                heightFactor: 1,
                child: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 32),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: pressed
                          ? Color.alphaBlend(
                              colors.onSurface.withValues(alpha: .08),
                              active
                                  ? colors.primary.withValues(alpha: .08)
                                  : colors.surface,
                            )
                          : active
                          ? colors.primary.withValues(alpha: .08)
                          : colors.surface,
                      borderRadius: radius,
                      border: Border.all(
                        color: active ? colors.primary : colors.outlineVariant,
                        width: .8,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            label,
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: foreground,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 14,
                          color: foreground,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _compactListControls(
    BuildContext context,
    List<String> categories, {
    required bool hasVisibleItems,
  }) {
    final ms = Localizations.localeOf(context).languageCode == 'ms';
    String statusLabel(String status) => !ms
        ? status
        : switch (status) {
            'All Items' => 'Semua item',
            'Low Stock' => 'Stok rendah',
            'Near Expiry' => 'Hampir luput',
            'Out of Stock' => 'Kehabisan stok',
            'Expired' => 'Luput',
            _ => status,
          };
    String sortLabel(InventorySortOption sort) => ms
        ? switch (sort) {
            InventorySortOption.name => 'Nama A–Z',
            InventorySortOption.quantity => 'Kuantiti rendah ke tinggi',
            InventorySortOption.expiry => 'Tarikh luput terdekat',
          }
        : sort.label;

    final hasCategory = _selectedCategory != InventorySortHelper.allCategories;
    final filterCaption = ms ? 'Penapis' : 'Filters';
    final sortCaption = ms ? 'Susun mengikut' : 'Sort by';
    final controls = Wrap(
      spacing: AppSpacing.sm,
      children: [
        _listMenu(
          context,
          label: filterCaption,
          selection: hasCategory
              ? '${statusLabel(_selectedFilter)}, $_selectedCategory'
              : statusLabel(_selectedFilter),
          active: _selectedFilter != 'All Items' || hasCategory,
          choices: [
            for (final status in InventoryFilterChips.filters)
              MenuItemButton(
                trailingIcon: status == _selectedFilter
                    ? const Icon(Icons.check, size: 16)
                    : null,
                onPressed: () {
                  if (_hasVerifiedContext) {
                    setState(() => _selectedFilter = status);
                  }
                },
                child: Text(statusLabel(status)),
              ),
            MenuItemButton(
              onPressed: () => _openFilters(categories),
              child: Text(ms ? 'Kategori dan susunan' : 'Category and sort'),
            ),
          ],
        ),
        _listMenu(
          context,
          label: sortCaption,
          selection: sortLabel(_selectedSort),
          active: _selectedSort != InventorySortOption.expiry,
          choices: [
            for (final sort in InventorySortOption.values)
              MenuItemButton(
                trailingIcon: sort == _selectedSort
                    ? const Icon(Icons.check, size: 16)
                    : null,
                onPressed: () {
                  if (_hasVerifiedContext) {
                    setState(() => _selectedSort = sort);
                  }
                },
                child: Text(sortLabel(sort)),
              ),
          ],
        ),
      ],
    );
    if (!hasVisibleItems) return controls;
    return LayoutBuilder(
      builder: (context, constraints) {
        const labelChromeWidth = 10.0 + 10 + 4 + 14;
        Size labelSize(String label) {
          final painter =
              TextPainter(
                text: TextSpan(
                  text: label,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                textScaler: MediaQuery.textScalerOf(context),
                textDirection: Directionality.of(context),
                locale: Localizations.localeOf(context),
              )..layout(
                maxWidth: math.max(
                  0.0,
                  constraints.maxWidth - labelChromeWidth,
                ),
              );
          final size = painter.size;
          painter.dispose();
          return size;
        }

        final filter = labelSize(filterCaption);
        final sort = labelSize(sortCaption);
        final combinedWidth =
            math.max(48, filter.width + labelChromeWidth) +
            AppSpacing.sm +
            math.max(48, sort.width + labelChromeWidth);
        final lastRowLabelHeight = combinedWidth <= constraints.maxWidth
            ? math.max(filter.height, sort.height)
            : sort.height;
        final buttonHeight = math.max(32.0, lastRowLabelHeight);
        // The accessible target can already extend below the painted button.
        final touchClearance = math.max(0.0, 48 - 6 - buttonHeight);
        return Padding(
          padding: EdgeInsets.only(bottom: AppSpacing.md - touchClearance),
          child: controls,
        );
      },
    );
  }

  Future<void> _openFilters(List<String> categories) async {
    if (!_hasVerifiedContext || _filterRoute != null) return;
    FocusScope.of(context).unfocus();
    final repository = _repository;
    final ms = Localizations.localeOf(context).languageCode == 'ms';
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
                        ms ? 'Tapis inventori' : 'Filter inventory',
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
                  child: Text(ms ? 'Guna penapis' : 'Apply filters'),
                ),
                TextButton(
                  onPressed: () => update(() {
                    category = InventorySortHelper.allCategories;
                    sort = InventorySortOption.expiry;
                  }),
                  child: Text(
                    ms
                        ? 'Tetapkan semula kategori dan susunan'
                        : 'Reset category and sort',
                  ),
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
                activityReader: widget.activityReader,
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
          activityReader: widget.activityReader,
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
    final horizontalPadding = AppLayout.pageMargin(width);
    final titleSpacing =
        math.max(0.0, (width - AppLayout.inventoryMaxWidth) / 2) +
        horizontalPadding;
    final isStockSelection = widget.stockAction != null;
    final colors = Theme.of(context).colorScheme;
    final filterTarget = Size.square(isStockSelection ? 36 : 48);

    Widget filterIcon(IconData icon) => isStockSelection
        ? Icon(icon)
        : Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              border: Border.all(color: colors.outlineVariant, width: .8),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon),
          );

    Widget scaffold(Widget body, {int? total, int? visible}) => Scaffold(
      appBar: AppBar(
        elevation: 0,
        centerTitle: false,
        automaticallyImplyLeading: isStockSelection,
        titleSpacing: isStockSelection ? AppSpacing.sm : titleSpacing,
        actionsPadding: EdgeInsetsDirectional.only(end: titleSpacing),
        title: total == null || isStockSelection
            ? Text(
                switch (widget.stockAction) {
                  StockAdjustmentType.stockIn => 'Stock In',
                  StockAdjustmentType.stockOut => 'Stock Out',
                  null => 'Inventory',
                },
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              )
            : InventoryHeaderSummary(totalItems: total, visibleItems: visible!),
      ),
      body: body,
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

    return StreamBuilder<List<InventoryItem>>(
      key: ObjectKey(_itemsStream),
      stream: _itemsStream,
      builder: (context, snapshot) {
        if (!_hasVerifiedContext || snapshot.hasError) {
          return scaffold(
            Center(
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
            ),
          );
        }

        if (!snapshot.hasData) {
          return scaffold(
            LoadingRowsView(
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
            ),
          );
        }

        final items = snapshot.data!;
        final categories = InventorySortHelper.categories(items);
        if (!categories.contains(_selectedCategory)) {
          _selectedCategory = InventorySortHelper.allCategories;
        }
        final visibleItems = _applySearchFilterSort(items);

        final list = Center(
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
                      isStockSelection ? AppSpacing.xs : AppSpacing.xl,
                      horizontalPadding,
                      isStockSelection || visibleItems.isEmpty
                          ? AppSpacing.md
                          : 0,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (isStockSelection) ...[
                          const Text('Select an inventory item.'),
                          const SizedBox(height: AppSpacing.sm),
                        ],
                        Row(
                          children: [
                            Expanded(
                              child: InventorySearchBar(
                                compact: !isStockSelection,
                                controller: _searchController,
                                onChanged: (value) {
                                  setState(() => _searchQuery = value);
                                },
                              ),
                            ),
                            if (isStockSelection) ...[
                              const SizedBox(width: AppSpacing.sm),
                              IconButton.outlined(
                                style: IconButton.styleFrom(
                                  minimumSize: filterTarget,
                                  maximumSize: filterTarget,
                                  fixedSize: filterTarget,
                                  padding: EdgeInsets.zero,
                                  iconSize: 17,
                                  visualDensity: VisualDensity.standard,
                                  tapTargetSize: MaterialTapTargetSize.padded,
                                  foregroundColor: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                                  side: isStockSelection
                                      ? BorderSide(
                                          color: colors.outlineVariant,
                                          width: .8,
                                        )
                                      : BorderSide.none,
                                  backgroundColor: isStockSelection
                                      ? null
                                      : Colors.transparent,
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
                                icon: filterIcon(Icons.tune_outlined),
                                selectedIcon: filterIcon(Icons.filter_alt),
                              ),
                            ],
                          ],
                        ),
                        if (isStockSelection) ...[
                          const SizedBox(height: AppSpacing.sm),
                          InventoryFilterChips(
                            selectedFilter: _selectedFilter,
                            onSelected: (value) {
                              setState(() => _selectedFilter = value);
                            },
                          ),
                        ] else
                          _compactListControls(
                            context,
                            categories,
                            hasVisibleItems: visibleItems.isNotEmpty,
                          ),
                      ],
                    ),
                  ),
                ),
                if (items.isEmpty)
                  SliverToBoxAdapter(
                    child: InventoryEmptyState(
                      onAdd:
                          !isStockSelection && widget.workspaceSession.isActive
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
                      isStockSelection ? AppSpacing.xs : 0,
                      horizontalPadding,
                      widget.showStandaloneAdd
                          ? 110 // Clearance for the standalone FAB.
                          : AppSpacing.xl +
                                (widget.reserveBottomNavigationInset
                                    ? MediaQuery.paddingOf(context).bottom
                                    : 0),
                    ),
                    sliver: SliverList.builder(
                      itemCount: visibleItems.length,
                      itemBuilder: (context, index) {
                        final item = visibleItems[index];
                        return InventoryCard(
                          item: item,
                          listPresentation: !isStockSelection,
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
        return scaffold(
          isStockSelection
              ? list
              : ScrollConfiguration(
                  behavior: ScrollConfiguration.of(
                    context,
                  ).copyWith(scrollbars: false),
                  child: RawScrollbar(
                    thickness: 2,
                    radius: const Radius.circular(1),
                    thumbColor: colors.onSurfaceVariant.withValues(alpha: .35),
                    interactive: false,
                    scrollbarOrientation: ScrollbarOrientation.right,
                    fadeDuration: AppMotion.duration(
                      context,
                      AppMotion.progress,
                    ),
                    notificationPredicate: (notification) =>
                        defaultScrollNotificationPredicate(notification) &&
                        notification.metrics.axis == Axis.vertical,
                    child: list,
                  ),
                ),
          total: items.length,
          visible: visibleItems.length,
        );
      },
    );
  }
}
