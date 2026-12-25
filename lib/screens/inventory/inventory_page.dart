import '../../services/secure_ai_service.dart';
import '../suggestions/workspace_recipe_details.dart';
import 'dart:async';
import '../suggestions/widgets_suggestions/discover_recipe_thumbnail.dart';
import '../../services/business_insights_service.dart';
import '../../repositories/workspace_activity_repository.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/animation/app_motion.dart';
import '../../core/theme/app_tokens.dart';
import '../../models/inventory_item.dart';
import '../../logic/inventory_quantity_codec.dart';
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
  final BusinessInsightsService? menuService;
  final WorkspaceMenuCoordinator? menuCoordinator;
  final WorkspaceInventoryTransport? menuCookNow;
  final SecureAiService? menuAi;
  final Listenable? menuCreated;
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
    this.menuService,
    this.menuCoordinator,
    this.menuCookNow,
    this.menuAi,
    this.menuCreated,
    this.showStandaloneAdd = true,
    this.reserveBottomNavigationInset = false,
  });

  static Future<bool> addAiSuggestion(
    BuildContext context, {
    required WorkspaceMenuCoordinator coordinator,
    required WorkspaceInventoryRepository repository,
    required SecureAiRecipe recipe,
    required bool Function() isCurrent,
  }) async {
    final workspace = coordinator.service.workspace;
    final revision = workspace.authorityRevision;
    bool current() =>
        context.mounted &&
        isCurrent() &&
        workspace.isActive &&
        workspace.isOwner &&
        workspace.authorityRevision == revision &&
        identical(repository.session, workspace);
    if (!current()) return false;
    final ms = Localizations.localeOf(context).languageCode == 'ms';
    try {
      final configuration = await _WorkspaceMenuEditor.open(
        context,
        menu: null,
        ingredients: repository.watchItems(),
        authority: workspace,
        isCurrent: current,
        suggestion: recipe,
      );
      if (configuration == null || !current()) return false;
      await coordinator.mutate(
        operation: 'create',
        configuration: configuration,
      );
      if (current() && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ms ? 'Menu disimpan.' : 'Menu saved.')),
        );
      }
      return true;
    } catch (_) {
      if (!current() || !context.mounted) return false;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ms
                ? 'Simpanan belum disahkan. Semak operasi tertunda.'
                : 'Menu save not confirmed. Check pending operation.',
          ),
        ),
      );
      return false;
    }
  }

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
      builder: (context, constraints) {
        final service = widget.menuService;

        if (widget.stockAction != null ||
            service == null ||
            !widget.workspaceSession.isActive ||
            !identical(service.workspace, widget.workspaceSession)) {
          return _buildContent(context, constraints.maxWidth);
        }

        final malay = Localizations.localeOf(context).languageCode == 'ms';
        final titleSpacing =
            math.max(
              0.0,
              (constraints.maxWidth - AppLayout.inventoryMaxWidth) / 2,
            ) +
            AppLayout.pageMargin(constraints.maxWidth);

        return DefaultTabController(
          key: ObjectKey(service),
          length: 2,
          child: SafeArea(
            bottom: false,
            child: Column(
              children: [
                AppBar(
                  primary: false,
                  automaticallyImplyLeading: false,
                  centerTitle: false,
                  elevation: 0,
                  titleSpacing: titleSpacing,
                  title: Text(
                    malay ? 'Inventori' : 'Inventory',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: AppLayout.inventoryMaxWidth,
                    ),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: AppLayout.pageMargin(constraints.maxWidth),
                      ),
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Theme.of(
                            context,
                          ).colorScheme.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: TabBar(
                          dividerColor: Colors.transparent,
                          indicatorSize: TabBarIndicatorSize.tab,
                          indicator: BoxDecoration(
                            color: Theme.of(
                              context,
                            ).colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(9),
                          ),
                          labelColor: Theme.of(
                            context,
                          ).colorScheme.onPrimaryContainer,
                          unselectedLabelColor: Theme.of(
                            context,
                          ).colorScheme.onSurfaceVariant,
                          tabs: [
                            Tab(text: malay ? 'Bahan' : 'Ingredients'),
                            const Tab(text: 'Menu'),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: TabBarView(
                    physics: const NeverScrollableScrollPhysics(),
                    children: [
                      _buildContent(
                        context,
                        constraints.maxWidth,
                        sharedHeader: true,
                      ),
                      _WorkspaceMenuContent(
                        key: ObjectKey(service),
                        service: service,
                        watchIngredients: _watchVerifiedItems,
                        ai: widget.menuAi,
                        registerIngredient: widget.inventoryCreator == null
                            ? null
                            : _goToAddItem,
                        menuCreated: widget.menuCreated,
                        cookNow: widget.menuCookNow,
                        coordinator:
                            identical(widget.menuCoordinator?.service, service)
                            ? widget.menuCoordinator
                            : null,
                        reserveBottomInset: widget.reserveBottomNavigationInset,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );

  Widget _buildContent(
    BuildContext context,
    double width, {
    bool sharedHeader = false,
  }) {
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
      appBar: sharedHeader && total == null
          ? null
          : AppBar(
              primary: !sharedHeader,
              toolbarHeight: sharedHeader ? 32 : kToolbarHeight,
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
                  : InventoryHeaderSummary(
                      totalItems: total,
                      visibleItems: visible!,
                      showTitle: !sharedHeader,
                    ),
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

class _WorkspaceMenuContent extends StatefulWidget {
  final BusinessInsightsService service;
  final WorkspaceMenuCoordinator? coordinator;
  final WorkspaceInventoryTransport? cookNow;
  final bool reserveBottomInset;
  final Stream<List<InventoryItem>> Function() watchIngredients;
  final SecureAiService? ai;
  final Future<void> Function()? registerIngredient;
  final Listenable? menuCreated;

  const _WorkspaceMenuContent({
    super.key,
    required this.service,
    this.coordinator,
    this.cookNow,
    required this.reserveBottomInset,
    required this.watchIngredients,
    this.ai,
    this.registerIngredient,
    this.menuCreated,
  });

  @override
  State<_WorkspaceMenuContent> createState() => _WorkspaceMenuContentState();
}

class _WorkspaceMenuContentState extends State<_WorkspaceMenuContent>
    with AutomaticKeepAliveClientMixin {
  final List<BusinessJson> _menus = [];
  BusinessJson? _cursor;

  bool _inactive = false;
  bool _loading = false;
  bool _failed = false;
  bool _loaded = false;
  bool _busy = false;

  int _request = 0;
  late int _revision;

  @override
  bool get wantKeepAlive => true;

  String _text(String en, String ms) =>
      Localizations.localeOf(context).languageCode == 'ms' ? ms : en;

  bool get _owner =>
      widget.service.workspace.isActive && widget.service.workspace.isOwner;

  bool get _manage => _owner && widget.coordinator != null;

  bool _current(int revision) =>
      mounted &&
      widget.service.workspace.isActive &&
      widget.service.workspace.authorityRevision == revision;

  @override
  void initState() {
    super.initState();
    _revision = widget.service.workspace.authorityRevision;
    widget.service.workspace.addListener(_authorityChanged);
    widget.menuCreated?.addListener(_menuCreated);
    _load(reset: true);
  }

  @override
  void dispose() {
    _request++;
    widget.service.workspace.removeListener(_authorityChanged);
    widget.menuCreated?.removeListener(_menuCreated);
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant _WorkspaceMenuContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.menuCreated != widget.menuCreated) {
      oldWidget.menuCreated?.removeListener(_menuCreated);
      widget.menuCreated?.addListener(_menuCreated);
    }
  }

  void _menuCreated() {
    if (!_inactive) unawaited(_load(reset: true, supersede: true));
  }

  void _authorityChanged() {
    final revision = widget.service.workspace.authorityRevision;

    if (revision == _revision && widget.service.workspace.isActive) {
      return;
    }

    _revision = revision;
    _request++;

    if (!mounted) return;

    setState(() {
      _inactive = false;
      _menus.clear();
      _cursor = null;
      _loading = false;
      _loaded = false;
      _failed = true;
    });
  }

  Future<void> _load({bool reset = false, bool supersede = false}) async {
    if ((_loading && !supersede) ||
        !widget.service.workspace.isActive ||
        (_inactive && !_owner)) {
      return;
    }

    final request = ++_request;
    final revision = widget.service.workspace.authorityRevision;
    final inactive = _inactive;

    setState(() {
      _loading = true;
      _failed = false;

      if (reset) {
        _menus.clear();
        _cursor = null;
        _loaded = false;
      }
    });

    try {
      final result = await widget.service.readWorkspaceMenus(
        cursor: reset ? null : _cursor,
        inactive: inactive,
      );

      if (!_current(revision) || request != _request || inactive != _inactive) {
        return;
      }

      final rows = (result['menus'] as List).map(businessObject).toList();

      final ids = _menus.map((m) => m['menuId']).toSet();

      for (final row in rows) {
        if (!ids.add(row['menuId'])) {
          throw StateError('Duplicate menu.');
        }
      }

      setState(() {
        _menus.addAll(rows);
        _cursor = result['nextCursor'] == null
            ? null
            : businessObject(result['nextCursor']);
        _loading = false;
        _loaded = true;
      });
    } catch (_) {
      if (!_current(revision) || request != _request) {
        return;
      }

      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  void _notice(String en, String ms) {
    if (!mounted) return;

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(_text(en, ms))));
  }

  Future<void> _switchMode(bool inactive) async {
    if (!_owner || _busy || _loading || _inactive == inactive) {
      return;
    }

    setState(() => _inactive = inactive);
    await _load(reset: true);
  }

  Future<void> _recover() async {
    final coordinator = widget.coordinator;

    if (!_manage || _busy || _loading || coordinator == null) {
      return;
    }

    final revision = widget.service.workspace.authorityRevision;
    setState(() => _busy = true);

    try {
      final result = await coordinator.recoverPending();

      if (!_current(revision)) return;

      if (result == null) {
        _notice('No pending Menu operation.', 'Tiada operasi Menu tertunda.');
      } else {
        _notice('Menu operation confirmed.', 'Operasi Menu disahkan.');
        await _load(reset: true);
      }
    } catch (_) {
      if (_current(revision)) {
        _notice(
          'Outcome not confirmed. Do not repeat the operation.',
          'Hasil belum disahkan. Jangan ulang operasi.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _edit([BusinessJson? menu]) async {
    final coordinator = widget.coordinator;

    if (!_manage || _busy || _loading || coordinator == null) {
      return;
    }

    final revision = widget.service.workspace.authorityRevision;
    setState(() => _busy = true);

    try {
      final stream = widget.watchIngredients();

      final configuration = await _WorkspaceMenuEditor.open(
        context,
        menu: menu,
        ingredients: stream,
        authority: widget.service.workspace,
        isCurrent: () => _current(revision) && _manage,
        ai: widget.ai,
        registerIngredient: widget.registerIngredient,
      );

      if (configuration == null || !_current(revision) || !_manage) {
        return;
      }

      await coordinator.mutate(
        operation: menu == null ? 'create' : 'update',
        configuration: configuration,
        menuId: menu?['menuId'] as String?,
        expectedVersion: menu?['version'] as int?,
      );

      if (!_current(revision)) return;

      _notice('Menu saved.', 'Menu disimpan.');
      await _load(reset: true);
    } catch (_) {
      if (_current(revision)) {
        _notice(
          'Menu save not confirmed. Check pending operation.',
          'Simpanan belum disahkan. Semak operasi tertunda.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _lifecycle(BusinessJson menu) async {
    final coordinator = widget.coordinator;

    if (!_manage || _busy || _loading || coordinator == null) {
      return;
    }

    final revision = widget.service.workspace.authorityRevision;
    final inactive = menu['state'] == 'archived';

    setState(() => _busy = true);

    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(
            inactive
                ? _text('Activate Menu?', 'Aktifkan Menu?')
                : _text('Deactivate Menu?', 'Nyahaktifkan Menu?'),
          ),
          content: Text(
            _text(
              'Inventory and sales history will be preserved.',
              'Inventori dan sejarah jualan dikekalkan.',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(_text('Cancel', 'Batal')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(_text('Confirm', 'Sahkan')),
            ),
          ],
        ),
      );

      if (confirmed != true || !_current(revision) || !_manage) {
        return;
      }

      await coordinator.mutate(
        operation: inactive ? 'restore' : 'archive',
        menuId: menu['menuId'] as String,
        expectedVersion: menu['version'] as int,
      );

      if (!_current(revision)) return;

      _notice('Menu updated.', 'Menu dikemas kini.');
      await _load(reset: true);
    } catch (_) {
      if (_current(revision)) {
        _notice(
          'Menu change not confirmed. Check pending operation.',
          'Perubahan belum disahkan. Semak operasi tertunda.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openPreparation(BusinessJson menu) async {
    if (_busy || _loading || menu['state'] != 'active') {
      return;
    }

    final workspace = widget.service.workspace;
    final service = widget.service;
    final transport = widget.cookNow;
    final revision = workspace.authorityRevision;

    if (!_current(revision) || !_menus.contains(menu)) {
      return;
    }

    final inventory = ValueNotifier<Map<String, InventoryItem>?>(null);
    final access = ValueNotifier<bool>(true);

    StreamSubscription<List<InventoryItem>>? subscription;

    var closed = false;
    var revoked = false;

    bool current() =>
        !closed &&
        !revoked &&
        mounted &&
        identical(widget.service, service) &&
        identical(widget.cookNow, transport) &&
        _current(revision) &&
        workspace.canReadCached &&
        _menus.contains(menu) &&
        menu['state'] == 'active';

    void authorityChanged() {
      if (!current()) {
        revoked = true;
        access.value = false;
        inventory.value = null;
      }
    }

    workspace.addListener(authorityChanged);

    try {
      subscription = widget.watchIngredients().listen(
        (items) {
          if (!current()) {
            authorityChanged();
            return;
          }

          final verified = <String, InventoryItem>{};

          for (final item in items) {
            if (item.isArchived) continue;

            if (verified.containsKey(item.id)) {
              inventory.value = null;
              return;
            }

            verified[item.id] = item;
          }

          inventory.value = Map.unmodifiable(verified);
        },
        onError: (Object error, StackTrace stack) {
          if (!closed) inventory.value = null;
        },
        onDone: () {
          if (!closed) inventory.value = null;
        },
      );

      if (!current()) return;

      final preparation = WorkspaceRecipeDetails.menuPreparation(
        registeredMenu: menu,
        inventory: inventory,
        access: access,
        isCurrent: current,
        cookNow: transport,
      );

      await showModalBottomSheet<void>(
        context: context,
        useSafeArea: true,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (sheetContext) {
          return ListenableBuilder(
            listenable: workspace,
            builder: (context, _) {
              if (!current()) {
                return Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Text(
                    _text(
                      'Menu preparation unavailable.',
                      'Penyediaan menu tidak tersedia.',
                    ),
                  ),
                );
              }

              return FractionallySizedBox(
                heightFactor: .88,
                child: preparation,
              );
            },
          );
        },
      );
    } catch (_) {
      if (mounted && current()) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _text(
                'Unable to open menu preparation.',
                'Penyediaan menu tidak dapat dibuka.',
              ),
            ),
          ),
        );
      }
    } finally {
      closed = true;
      workspace.removeListener(authorityChanged);
      await subscription?.cancel();
      inventory.dispose();
      access.dispose();
    }
  }

  Future<void> _showDetails(BusinessJson menu) async {
    if (_busy || _loading) return;

    final revision = widget.service.workspace.authorityRevision;

    final action = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => ListenableBuilder(
        listenable: widget.service.workspace,
        builder: (context, _) {
          if (!_current(revision) || !_menus.contains(menu)) {
            return Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Text(_text('Menu unavailable.', 'Menu tidak tersedia.')),
            );
          }

          final theme = Theme.of(context);

          return SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _WorkspaceMenuPhoto(
                      photoId: menu['photoId'] as String?,
                      size: 72,
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Text(
                        menu['menuName'] as String,
                        style: theme.textTheme.titleLarge,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  businessMoneyLabel(menu['sellingPriceSen'] as int),
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.md,
                  runSpacing: AppSpacing.sm,
                  children: [
                    Text(
                      '${menu['servingYield']} '
                      '${_text(menu['servingYield'] == 1 ? 'serving' : 'servings', 'hidangan')}',
                      style: theme.textTheme.bodySmall,
                    ),
                    Text(
                      '${(menu['ingredientRequirements'] as List).length} '
                      '${_text('linked ingredients', 'bahan dipautkan')}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
                if (menu['state'] == 'active') ...[
                  const SizedBox(height: AppSpacing.lg),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () => Navigator.pop(sheetContext, 'prepare'),
                      child: Text(
                        _text('Check Stock & Prepare', 'Semak Stok & Sediakan'),
                      ),
                    ),
                  ),
                ],
                if (_manage) ...[
                  const SizedBox(height: AppSpacing.lg),
                  if (menu['state'] == 'active')
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(sheetContext, 'edit'),
                        child: Text(_text('Edit Menu', 'Edit Menu')),
                      ),
                    ),
                  SizedBox(
                    width: double.infinity,
                    child: TextButton(
                      style: TextButton.styleFrom(
                        foregroundColor: menu['state'] == 'active'
                            ? theme.colorScheme.error
                            : theme.colorScheme.primary,
                      ),
                      onPressed: () => Navigator.pop(sheetContext, 'lifecycle'),
                      child: Text(
                        menu['state'] == 'archived'
                            ? _text('Activate', 'Aktifkan')
                            : _text('Deactivate', 'Nyahaktifkan'),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );

    if (!_current(revision) || !_menus.contains(menu)) return;

    if (action == 'prepare') {
      await _openPreparation(menu);
      return;
    }

    if (!_manage) return;

    if (action == 'edit') {
      await _edit(menu);
    } else if (action == 'lifecycle') {
      await _lifecycle(menu);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);

    return LayoutBuilder(
      builder: (context, constraints) => RefreshIndicator(
        onRefresh: () async {
          if (!_busy) await _load(reset: true);
        },
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppLayout.inventoryMaxWidth,
            ),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                AppLayout.pageMargin(constraints.maxWidth),
                AppSpacing.lg,
                AppLayout.pageMargin(constraints.maxWidth),
                widget.reserveBottomInset ? 112 : AppSpacing.lg,
              ),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _text('Workspace Menu', 'Menu Ruang Kerja'),
                        style: theme.textTheme.titleLarge,
                      ),
                    ),
                    if (_manage && !_inactive)
                      IconButton(
                        tooltip: _text('Add Menu', 'Tambah Menu'),
                        onPressed: _busy || _loading ? null : () => _edit(),
                        icon: const Icon(Icons.add_rounded),
                      ),
                    if (_manage)
                      PopupMenuButton<String>(
                        enabled: !_busy && !_loading,
                        onSelected: (_) => _recover(),
                        itemBuilder: (_) => [
                          PopupMenuItem(
                            value: 'recover',
                            child: Text(
                              _text(
                                'Check pending operation',
                                'Semak operasi tertunda',
                              ),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
                Text(
                  _text(
                    'Menus offered by your business',
                    'Menu yang ditawarkan oleh perniagaan anda',
                  ),
                  style: theme.textTheme.bodySmall,
                ),
                if (_owner) ...[
                  const SizedBox(height: AppSpacing.md),
                  Wrap(
                    spacing: AppSpacing.sm,
                    children: [
                      ChoiceChip(
                        label: Text(_text('Active', 'Aktif')),
                        selected: !_inactive,
                        showCheckmark: false,
                        selectedColor: theme.colorScheme.primaryContainer,
                        backgroundColor: theme.colorScheme.surfaceContainerLow,
                        labelStyle: TextStyle(
                          color: !_inactive
                              ? theme.colorScheme.onPrimaryContainer
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                        onSelected: _busy || _loading
                            ? null
                            : (_) => _switchMode(false),
                      ),
                      ChoiceChip(
                        label: Text(_text('Inactive', 'Tidak Aktif')),
                        selected: _inactive,
                        showCheckmark: false,
                        selectedColor: theme.colorScheme.primaryContainer,
                        backgroundColor: theme.colorScheme.surfaceContainerLow,
                        labelStyle: TextStyle(
                          color: _inactive
                              ? theme.colorScheme.onPrimaryContainer
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                        onSelected: _busy || _loading
                            ? null
                            : (_) => _switchMode(true),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                if (_loading || _busy) const LinearProgressIndicator(),
                if (_failed) ...[
                  Text(
                    _text(
                      'Unable to load menus.',
                      'Menu tidak dapat dimuatkan.',
                    ),
                  ),
                  TextButton(
                    onPressed: _busy ? null : () => _load(reset: true),
                    child: Text(_text('Retry', 'Cuba lagi')),
                  ),
                ],
                if (_loaded && !_loading && !_failed && _menus.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      children: [
                        Icon(
                          Icons.restaurant_menu_rounded,
                          color: theme.colorScheme.onSurfaceVariant,
                          size: 36,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          _inactive
                              ? _text(
                                  'No inactive menus.',
                                  'Tiada menu tidak aktif.',
                                )
                              : _text(
                                  'No registered menus yet.',
                                  'Belum ada menu berdaftar.',
                                ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                for (final menu in _menus)
                  Card(
                    child: ListTile(
                      leading: _WorkspaceMenuPhoto(
                        photoId: menu['photoId'] as String?,
                        size: 48,
                      ),
                      title: Text(
                        menu['menuName'] as String,
                        style: theme.textTheme.titleMedium,
                      ),
                      subtitle: Text(
                        '${businessMoneyLabel(menu['sellingPriceSen'] as int)}'
                        ' | ${menu['servingYield']} '
                        '${_text(menu['servingYield'] == 1 ? 'serving' : 'servings', 'hidangan')}',
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: _busy || _loading
                          ? null
                          : () => _showDetails(menu),
                    ),
                  ),
                if (_cursor != null)
                  TextButton(
                    onPressed: _busy || _loading ? null : () => _load(),
                    child: Text(_text('Load more', 'Muat lagi')),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WorkspaceMenuEditor extends StatefulWidget {
  final BusinessJson? menu;
  final Stream<List<InventoryItem>> ingredients;
  final WorkspaceSession authority;
  final bool Function() isCurrent;
  final SecureAiService? ai;
  final Future<void> Function()? registerIngredient;
  final SecureAiRecipe? suggestion;

  static Future<BusinessJson?> open(
    BuildContext context, {
    required BusinessJson? menu,
    required Stream<List<InventoryItem>> ingredients,
    required WorkspaceSession authority,
    required bool Function() isCurrent,
    SecureAiService? ai,
    Future<void> Function()? registerIngredient,
    SecureAiRecipe? suggestion,
  }) => showModalBottomSheet<BusinessJson>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _WorkspaceMenuEditor(
      menu: menu,
      ingredients: ingredients,
      authority: authority,
      isCurrent: isCurrent,
      ai: ai,
      registerIngredient: registerIngredient,
      suggestion: suggestion,
    ),
  );

  const _WorkspaceMenuEditor({
    required this.menu,
    required this.ingredients,
    required this.authority,
    required this.isCurrent,
    this.ai,
    this.registerIngredient,
    this.suggestion,
  });

  @override
  State<_WorkspaceMenuEditor> createState() => _WorkspaceMenuEditorState();
}

class _WorkspaceMenuEditorState extends State<_WorkspaceMenuEditor> {
  final _form = GlobalKey<FormState>();

  late final TextEditingController _name;
  late final TextEditingController _price;
  late final TextEditingController _yield;

  final Map<String, TextEditingController> _quantities = {};
  final Map<String, String> _units = {};

  String? _error;
  String? _photoId;
  bool _photoBusy = false;
  bool _photoChanged = false;
  Map<String, InventoryItem> _currentStock = const {};
  final _missing = <({String name, num quantity, String unit})>[];
  final _resolvedMissing = <String, String>{};
  bool _matchBusy = false;
  bool _ingredientsAutoFilled = false;
  bool _initialPhotoLookup = false;
  String? get _pendingName => widget.ai?.pendingMenuName(widget.authority);

  bool _compatibleUnits(String inventoryUnit, String proposedUnit) =>
      InventoryQuantityCodec.baseUnit(inventoryUnit) ==
      InventoryQuantityCodec.baseUnit(proposedUnit);

  bool _unresolved(Map<String, InventoryItem> stock) => _missing.any((row) {
    final id = _resolvedMissing[row.name];
    final item = stock[id];
    return item == null ||
        !_compatibleUnits(item.unit, row.unit) ||
        _units[id] != item.unit ||
        !_quantities.containsKey(id);
  });

  String _text(String en, String ms) =>
      Localizations.localeOf(context).languageCode == 'ms' ? ms : en;

  @override
  void initState() {
    super.initState();

    final menu = widget.menu;
    _photoId = menu?['photoId'] as String?;
    final price = menu?['sellingPriceSen'] as int? ?? 0;

    _name = TextEditingController(
      text: menu?['menuName'] as String? ?? widget.suggestion?.title ?? '',
    )..addListener(_nameChanged);
    final suggestion = widget.suggestion;
    if (suggestion != null) {
      // Cook Now treats generated requirements as one portion.
      for (final item in suggestion.ingredients) {
        _quantities[item.itemId] = TextEditingController(
          text: item.quantityLabel,
        );
        _units[item.itemId] = item.unit;
      }
      for (final item in suggestion.missingIngredients) {
        _missing.add((
          name: item.name,
          quantity: item.quantity,
          unit: item.unit,
        ));
      }
    }

    _price = TextEditingController(
      text: menu == null ? '' : (price / 100).toStringAsFixed(2),
    );

    _yield = TextEditingController(text: '${menu?['servingYield'] ?? 1}');

    for (final raw in menu?['ingredientRequirements'] as List? ?? []) {
      final item = businessObject(raw);
      final id = item['itemId'] as String;

      _quantities[id] = TextEditingController(text: item['quantity'] as String);

      _units[id] = item['unit'] as String;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    _yield.dispose();

    for (final controller in _quantities.values) {
      controller.dispose();
    }

    super.dispose();
  }

  String? _required(String? value) => value == null || value.trim().isEmpty
      ? _text('Required', 'Diperlukan')
      : null;

  bool _validQuantity(String value, String unit) {
    if (!const {'g', 'kg', 'ml', 'L', 'pcs'}.contains(unit) ||
        value.length > 32 ||
        !RegExp(r'^\d+(?:\.\d+)?$').hasMatch(value)) {
      return false;
    }

    final parts = value.split('.');
    final fraction = parts.length == 2
        ? parts.last.replaceFirst(RegExp(r'0+$'), '')
        : '';

    final precision = unit == 'kg' || unit == 'L' ? 3 : 0;

    if (fraction.length > precision) return false;

    final base =
        BigInt.parse(parts.first) * BigInt.from(precision == 3 ? 1000 : 1) +
        (fraction.isEmpty
            ? BigInt.zero
            : BigInt.parse(fraction.padRight(precision, '0')));

    return base > BigInt.zero &&
        base * BigInt.from(20) <= BigInt.from(9007199254740991);
  }

  Future<void> _choosePhoto() async {
    if (_photoBusy || !widget.isCurrent()) return;

    setState(() => _photoBusy = true);

    try {
      final assets = await DiscoverRecipePhotoCatalog.menuPhotoAssets();

      if (!mounted || !widget.isCurrent()) return;

      if (assets.isEmpty) {
        setState(() {
          _error = _text(
            'Photo catalog unavailable.',
            'Katalog gambar tidak tersedia.',
          );
        });
        return;
      }

      final ids = assets.keys.toList()..sort();

      final selected = await showModalBottomSheet<String>(
        context: context,
        useSafeArea: true,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (sheetContext) {
          var query = '';

          return StatefulBuilder(
            builder: (context, update) {
              final filtered = ids.where((id) {
                return id
                    .replaceAll('_', ' ')
                    .toLowerCase()
                    .contains(query.toLowerCase().trim());
              }).toList();

              return ListenableBuilder(
                listenable: widget.authority,
                builder: (context, _) {
                  if (!widget.isCurrent()) {
                    return Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Text(
                        _text('Menu unavailable.', 'Menu tidak tersedia.'),
                      ),
                    );
                  }

                  return SizedBox(
                    height: MediaQuery.sizeOf(context).height * .75,
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _text('Choose Photo', 'Pilih Gambar'),
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          TextField(
                            decoration: InputDecoration(
                              prefixIcon: const Icon(Icons.search),
                              hintText: _text('Search photos', 'Cari gambar'),
                            ),
                            onChanged: (value) {
                              update(() => query = value);
                            },
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Expanded(
                            child: filtered.isEmpty
                                ? Center(
                                    child: Text(
                                      _text(
                                        'No matching photos.',
                                        'Tiada gambar sepadan.',
                                      ),
                                    ),
                                  )
                                : GridView.builder(
                                    gridDelegate:
                                        const SliverGridDelegateWithMaxCrossAxisExtent(
                                          maxCrossAxisExtent: 150,
                                          mainAxisExtent: 144,
                                          crossAxisSpacing: AppSpacing.sm,
                                          mainAxisSpacing: AppSpacing.sm,
                                        ),
                                    itemCount: filtered.length,
                                    itemBuilder: (context, index) {
                                      final id = filtered[index];
                                      final name = id.replaceAll('_', ' ');

                                      return Card(
                                        clipBehavior: Clip.antiAlias,
                                        child: InkWell(
                                          onTap: () {
                                            if (widget.isCurrent()) {
                                              Navigator.pop(sheetContext, id);
                                            }
                                          },
                                          child: Column(
                                            children: [
                                              Expanded(
                                                child: SizedBox(
                                                  width: double.infinity,
                                                  child: Image.asset(
                                                    assets[id]!,
                                                    fit: BoxFit.cover,
                                                    errorBuilder: (_, _, _) =>
                                                        const Icon(
                                                          Icons.restaurant_menu,
                                                        ),
                                                  ),
                                                ),
                                              ),
                                              Padding(
                                                padding: const EdgeInsets.all(
                                                  AppSpacing.sm,
                                                ),
                                                child: Text(
                                                  name,
                                                  maxLines: 2,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  textAlign: TextAlign.center,
                                                  style: Theme.of(
                                                    context,
                                                  ).textTheme.bodySmall,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      );

      if (!mounted ||
          !widget.isCurrent() ||
          selected == null ||
          !assets.containsKey(selected)) {
        return;
      }

      final title = await DiscoverRecipePhotoCatalog.menuTitleForPhotoId(
        selected,
      );

      if (!mounted || !widget.isCurrent()) return;

      setState(() {
        _photoId = selected;
        _photoChanged = true;

        if (_name.text.trim().isEmpty && title != null) {
          _name.text = title;
        }

        _error = null;
      });
    } catch (_) {
      if (mounted && widget.isCurrent()) {
        setState(() {
          _error = _text(
            'Unable to open photo catalog.',
            'Katalog gambar tidak dapat dibuka.',
          );
        });
      }
    } finally {
      if (mounted) setState(() => _photoBusy = false);
    }
  }

  void _nameChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _autoFillIngredients() async {
    final ai = widget.ai;
    if (_matchBusy || _photoBusy || !widget.isCurrent() || ai == null) return;
    final draftName = _name.text.trim();
    final requestName = _pendingName ?? draftName;
    final originalMappings = Map.of(_resolvedMissing);
    final original = {
      for (final entry in _quantities.entries)
        entry.key: (entry.value.text, _units[entry.key]),
    };
    setState(() {
      _matchBusy = true;
      _error = null;
    });
    try {
      if (original.isNotEmpty || _missing.isNotEmpty) {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(
              _text('Replace draft ingredients?', 'Gantikan bahan dalam draf?'),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: Text(_text('Cancel', 'Batal')),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: Text(_text('Replace Ingredients', 'Gantikan Bahan')),
              ),
            ],
          ),
        );
        if (confirmed != true || !mounted || !widget.isCurrent()) return;
      }
      final suggestion = await ai.matchMenu(widget.authority, requestName);
      if (!mounted || !widget.isCurrent()) return;
      if (_name.text.trim() != draftName ||
          (draftName.isNotEmpty && draftName != requestName) ||
          originalMappings.length != _resolvedMissing.length ||
          originalMappings.entries.any(
            (entry) => _resolvedMissing[entry.key] != entry.value,
          ) ||
          original.length != _quantities.length ||
          original.entries.any(
            (entry) =>
                (_quantities[entry.key]?.text, _units[entry.key]) !=
                entry.value,
          )) {
        setState(
          () => _error = _text(
            'Match discarded because the draft changed.',
            'Padanan dibuang kerana draf telah berubah.',
          ),
        );
        return;
      }
      for (final item in suggestion.ingredients) {
        if (_currentStock[item.itemId]?.unit != item.unit ||
            !_validQuantity(item.quantityLabel, item.unit)) {
          throw const FormatException();
        }
      }
      final retired = _quantities.values.toList();
      if (draftName.isEmpty) _name.text = requestName;
      setState(() {
        _quantities.clear();
        _units.clear();
        _missing
          ..clear()
          ..addAll(suggestion.missingIngredients);
        _resolvedMissing.clear();
        _ingredientsAutoFilled = true;
        for (final item in suggestion.ingredients) {
          _quantities[item.itemId] = TextEditingController(
            text: item.quantityLabel,
          );
          _units[item.itemId] = item.unit;
        }
        _error = null;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        for (final controller in retired) {
          controller.dispose();
        }
      });
    } catch (error) {
      if (!mounted || !widget.isCurrent()) return;
      final reason = error is SecureAiTransportException ? error.reason : null;
      final unknown = _pendingName != null;
      setState(() {
        _error = unknown
            ? _text(
                'Ingredients for "$requestName" are pending. Use Recover Ingredients to continue.',
                'Bahan untuk "$requestName" masih tertunda. Gunakan Pulihkan Bahan untuk meneruskan.',
              )
            : reason == 'quota-exhausted'
            ? _text(
                'Workspace AI quota reached.',
                'Kuota AI ruang kerja dicapai.',
              )
            : reason == 'unavailable'
            ? _text(
                'The previous request ended. You can auto-fill again.',
                'Permintaan terdahulu telah tamat. Anda boleh mengisi bahan semula.',
              )
            : reason == 'insufficient-data'
            ? _text(
                'No eligible inventory for matching.',
                'Tiada inventori yang layak untuk padanan.',
              )
            : _text(
                'Unable to auto-fill ingredients. Try again.',
                'Bahan tidak dapat diisi secara automatik. Cuba lagi.',
              );
      });
    } finally {
      if (mounted) setState(() => _matchBusy = false);
    }
  }

  Future<void> _prefillPhoto(Map<String, InventoryItem> stock) async {
    final recipe = widget.suggestion!;
    if (recipe.ingredients.any(
      (item) => stock[item.itemId]?.unit != item.unit,
    )) {
      return;
    }
    final photo = await DiscoverRecipePhotoCatalog.matchMenuPhoto(
      recipe.title,
      [for (final item in recipe.ingredients) stock[item.itemId]!.name],
    );
    if (!mounted ||
        !widget.isCurrent() ||
        _photoChanged ||
        _name.text.trim() != recipe.title ||
        photo == null) {
      return;
    }
    setState(() => _photoId = photo);
  }

  Widget _photoSection(bool ready) {
    final theme = Theme.of(context);
    final enabled = !_photoBusy && !_matchBusy && widget.isCurrent();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _text('Menu Photo (Optional)', 'Gambar Menu (Pilihan)'),
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            _WorkspaceMenuPhoto(photoId: _photoId, size: 72),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                _photoId == null
                    ? _text('No Photo', 'Tiada Gambar')
                    : _text('Catalog Photo', 'Gambar Katalog'),
                style: theme.textTheme.bodyMedium,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            OutlinedButton(
              onPressed: enabled ? _choosePhoto : null,
              child: Text(
                _photoId == null
                    ? _text('Choose Photo', 'Pilih Gambar')
                    : _text('Replace Photo', 'Tukar Gambar'),
              ),
            ),
            TextButton(
              onPressed:
                  enabled &&
                      ready &&
                      widget.ai?.canMatchMenu(widget.authority) == true &&
                      (_pendingName != null || _name.text.trim().isNotEmpty)
                  ? _autoFillIngredients
                  : null,
              child: Text(
                _matchBusy
                    ? _text('Getting Ingredients...', 'Mendapatkan Bahan...')
                    : _pendingName == null
                    ? _text('Auto-Fill Ingredients', 'Isi Bahan Automatik')
                    : _text('Recover Ingredients', 'Pulihkan Bahan'),
              ),
            ),
            if (_photoId != null)
              TextButton(
                onPressed: enabled
                    ? () => setState(() {
                        _photoId = null;
                        _photoChanged = true;
                        _error = null;
                      })
                    : null,
                child: Text(_text('Remove', 'Buang')),
              ),
          ],
        ),
        if (_photoBusy || _matchBusy)
          const LinearProgressIndicator()
        else if (_ingredientsAutoFilled && _error == null)
          Text(
            _unresolved(_currentStock)
                ? _text(
                    'Review and resolve the missing ingredients.',
                    'Semak dan padankan bahan yang tiada.',
                  )
                : _text(
                    'Ingredients filled. Review before saving.',
                    'Bahan telah diisi. Semak sebelum menyimpan.',
                  ),
            style: theme.textTheme.bodySmall,
          ),
      ],
    );
  }

  Future<void> _save(Map<String, InventoryItem> stock) async {
    if (_matchBusy ||
        _unresolved(stock) ||
        !widget.isCurrent() ||
        !_form.currentState!.validate()) {
      return;
    }

    try {
      final name = _name.text.trim();
      final priceText = _price.text.trim();
      final servings = int.tryParse(_yield.text.trim());

      if (!RegExp(r'^\d{1,7}(?:\.\d{1,2})?$').hasMatch(priceText)) {
        throw const FormatException('Invalid price.');
      }

      final priceParts = priceText.split('.');
      final price =
          int.parse(priceParts.first) * 100 +
          (priceParts.length == 2
              ? int.parse(priceParts.last.padRight(2, '0'))
              : 0);

      if (name.isEmpty ||
          name.length > 120 ||
          servings == null ||
          servings < 1 ||
          servings > 20 ||
          price > 100000000 ||
          _quantities.isEmpty ||
          _quantities.length > 10) {
        throw const FormatException('Invalid configuration.');
      }

      final requirements = <BusinessJson>[];

      for (final entry in _quantities.entries) {
        final item = stock[entry.key];
        final unit = _units[entry.key];
        final quantity = entry.value.text.trim();

        if (item == null ||
            item.isArchived ||
            unit == null ||
            item.unit != unit ||
            !_validQuantity(quantity, unit)) {
          throw const FormatException('Invalid ingredient.');
        }

        requirements.add({
          'itemId': item.id,
          'unit': unit,
          'quantity': quantity,
        });
      }

      if (_photoBusy) return;

      if (widget.menu == null && !_photoChanged && _photoId == null) {
        setState(() => _photoBusy = true);

        String? matched;

        try {
          matched = await DiscoverRecipePhotoCatalog.matchMenuPhoto(name, [
            for (final row in requirements) stock[row['itemId']]!.name,
          ]);
        } finally {
          if (mounted) {
            setState(() => _photoBusy = false);
          }
        }

        if (!mounted || !widget.isCurrent()) return;

        // Do not commit a stale draft after asynchronous matching.
        if (_name.text.trim() != name ||
            _price.text.trim() != priceText ||
            int.tryParse(_yield.text.trim()) != servings ||
            _quantities.length != requirements.length ||
            requirements.any(
              (row) =>
                  _quantities[row['itemId']]?.text.trim() != row['quantity'] ||
                  _units[row['itemId']] != row['unit'],
            )) {
          return;
        }

        _photoId = matched;
      }

      if (!mounted ||
          !widget.isCurrent() ||
          _unresolved(_currentStock) ||
          requirements.any(
            (row) => _currentStock[row['itemId']]?.unit != row['unit'],
          )) {
        return;
      }

      Navigator.pop(context, <String, Object?>{
        'menuName': name,
        'sellingPriceSen': price,
        'servingYield': servings,
        'photoId': _photoId,
        'savedRecipeId': widget.menu?['savedRecipeId'],
        'ingredientRequirements': requirements,
      });
    } catch (_) {
      setState(() {
        _error = _text(
          'Check price, servings and ingredient quantities.',
          'Semak harga, hidangan dan kuantiti bahan.',
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ListenableBuilder(
      listenable: widget.authority,
      builder: (context, _) {
        if (!widget.isCurrent()) {
          return Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Text(_text('Menu unavailable.', 'Menu tidak tersedia.')),
          );
        }

        return StreamBuilder<List<InventoryItem>>(
          stream: widget.ingredients,
          builder: (context, snapshot) {
            final stock = <String, InventoryItem>{
              for (final item in snapshot.data ?? <InventoryItem>[])
                if (!item.isArchived) item.id: item,
            };

            final ready = snapshot.hasData && !snapshot.hasError;
            _currentStock = ready ? stock : const {};
            if (ready && widget.suggestion != null && !_initialPhotoLookup) {
              _initialPhotoLookup = true;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted && widget.isCurrent()) {
                  unawaited(_prefillPhoto(stock).catchError((Object _) {}));
                }
              });
            }

            return Center(
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppLayout.inventoryMaxWidth,
                ),
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.sm,
                    AppSpacing.lg,
                    AppSpacing.lg + MediaQuery.viewInsetsOf(context).bottom,
                  ),
                  child: Form(
                    key: _form,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.menu == null
                              ? _text('Add Menu', 'Tambah Menu')
                              : _text('Edit Menu', 'Edit Menu'),
                          style: theme.textTheme.titleLarge,
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        _photoSection(ready),
                        const SizedBox(height: AppSpacing.lg),
                        TextFormField(
                          controller: _name,
                          maxLength: 120,
                          validator: _required,
                          decoration: InputDecoration(
                            labelText: _text('Menu Name', 'Nama Menu'),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        TextFormField(
                          controller: _price,
                          validator: _required,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            labelText: _text(
                              'Selling Price (RM)',
                              'Harga Jualan (RM)',
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        TextFormField(
                          controller: _yield,
                          validator: _required,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: _text(
                              'Serving Yield (1-20)',
                              'Jumlah Hidangan (1-20)',
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        Text(
                          _text(
                            'Ingredients per serving',
                            'Bahan setiap hidangan',
                          ),
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        if (!ready)
                          Text(
                            snapshot.hasError
                                ? _text(
                                    'Inventory unavailable.',
                                    'Inventori tidak tersedia.',
                                  )
                                : _text(
                                    'Loading ingredients...',
                                    'Memuatkan bahan...',
                                  ),
                          ),
                        for (final row in _missing)
                          if (!stock.containsKey(_resolvedMissing[row.name]) ||
                              !_quantities.containsKey(
                                _resolvedMissing[row.name],
                              ))
                            DropdownButtonFormField<String>(
                              key: ValueKey(('missing', row.name)),
                              isExpanded: true,
                              decoration: InputDecoration(
                                labelText:
                                    '${_text('Missing', 'Tiada')}: ${row.name}',
                                helperText: [row.quantity, row.unit].join(' '),
                              ),
                              items: [
                                for (final item in stock.values)
                                  if (_compatibleUnits(item.unit, row.unit) &&
                                      !_quantities.containsKey(item.id))
                                    DropdownMenuItem(
                                      value: item.id,
                                      child: Text(
                                        item.name,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                              ],
                              onChanged:
                                  !ready ||
                                      _matchBusy ||
                                      _quantities.length >= 10
                                  ? null
                                  : (id) {
                                      if (id == null || !widget.isCurrent()) {
                                        return;
                                      }
                                      final item = stock[id];
                                      if (item == null ||
                                          !_compatibleUnits(
                                            item.unit,
                                            row.unit,
                                          )) {
                                        return;
                                      }
                                      final proposed = SecureAiIngredient(
                                        id,
                                        row.quantity.toDouble(),
                                        row.unit,
                                      );
                                      final base =
                                          InventoryQuantityCodec.recipeRequirementBase(
                                            proposed.quantityLabel,
                                            row.unit,
                                            20,
                                          ) ~/
                                          20;
                                      final quantity =
                                          base /
                                          InventoryQuantityCodec.scale(
                                            item.unit,
                                          );
                                      setState(() {
                                        _resolvedMissing[row.name] = id;
                                        _quantities[id] = TextEditingController(
                                          text: SecureAiIngredient(
                                            id,
                                            quantity,
                                            item.unit,
                                          ).quantityLabel,
                                        );
                                        _units[id] = item.unit;
                                      });
                                    },
                            ),
                        if (_unresolved(stock) &&
                            widget.registerIngredient != null)
                          TextButton(
                            onPressed:
                                ready && !_matchBusy && widget.isCurrent()
                                ? widget.registerIngredient
                                : null,
                            child: Text(
                              _text(
                                'Register Inventory Item',
                                'Daftar Item Inventori',
                              ),
                            ),
                          ),
                        for (final entry in _quantities.entries)
                          Padding(
                            key: ValueKey(entry.key),
                            padding: const EdgeInsets.only(
                              bottom: AppSpacing.md,
                            ),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        stock[entry.key]?.name ??
                                            _text(
                                              'Unavailable ingredient',
                                              'Bahan tidak tersedia',
                                            ),
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: _text('Remove', 'Buang'),
                                      onPressed: () {
                                        final removed = _quantities.remove(
                                          entry.key,
                                        );
                                        _units.remove(entry.key);
                                        setState(() {});

                                        WidgetsBinding.instance
                                            .addPostFrameCallback((_) {
                                              removed?.dispose();
                                            });
                                      },
                                      icon: const Icon(Icons.close_rounded),
                                    ),
                                  ],
                                ),
                                TextFormField(
                                  controller: entry.value,
                                  validator: _required,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  decoration: InputDecoration(
                                    labelText: _text('Quantity', 'Kuantiti'),
                                    suffixText: _units[entry.key],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        if (ready && _quantities.length < 10)
                          DropdownButtonFormField<String>(
                            key: ValueKey(_quantities.length),
                            isExpanded: true,
                            decoration: InputDecoration(
                              labelText: _text(
                                'Add Ingredient',
                                'Tambah Bahan',
                              ),
                            ),
                            items: [
                              for (final item in stock.values)
                                if (!_quantities.containsKey(item.id))
                                  DropdownMenuItem(
                                    value: item.id,
                                    child: Text(
                                      '${item.name} (${item.unit})',
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                            ],
                            onChanged: (id) {
                              if (id == null ||
                                  !widget.isCurrent() ||
                                  _quantities.containsKey(id) ||
                                  _quantities.length >= 10) {
                                return;
                              }

                              final item = stock[id];
                              if (item == null) return;

                              setState(() {
                                _quantities[id] = TextEditingController();
                                _units[id] = item.unit;
                              });
                            },
                          ),
                        if (_error != null) ...[
                          const SizedBox(height: AppSpacing.md),
                          Text(
                            _error!,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.error,
                            ),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.lg),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed:
                                ready &&
                                    !_photoBusy &&
                                    !_matchBusy &&
                                    !_unresolved(stock)
                                ? () => _save(stock)
                                : null,
                            child: Text(_text('Save Menu', 'Simpan Menu')),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _WorkspaceMenuPhoto extends StatefulWidget {
  final String? photoId;
  final double size;

  const _WorkspaceMenuPhoto({required this.photoId, required this.size});

  @override
  State<_WorkspaceMenuPhoto> createState() => _WorkspaceMenuPhotoState();
}

class _WorkspaceMenuPhotoState extends State<_WorkspaceMenuPhoto> {
  late Future<String?> _asset;

  Future<String?> _resolve() {
    final id = widget.photoId;

    return id == null
        ? Future<String?>.value()
        : DiscoverRecipePhotoCatalog.resolveMenuPhotoId(id);
  }

  @override
  void initState() {
    super.initState();
    _asset = _resolve();
  }

  @override
  void didUpdateWidget(covariant _WorkspaceMenuPhoto oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.photoId != widget.photoId) {
      _asset = _resolve();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final ms = Localizations.localeOf(context).languageCode == 'ms';

    Widget fallback() => Center(
      child: Icon(
        Icons.restaurant_menu_outlined,
        color: colors.onSurfaceVariant,
        size: 24,
      ),
    );

    return Container(
      width: widget.size,
      height: widget.size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: FutureBuilder<String?>(
        key: ValueKey(widget.photoId),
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
            semanticLabel: ms ? 'Gambar rujukan menu' : 'Menu reference photo',
            errorBuilder: (_, _, _) => fallback(),
          );
        },
      ),
    );
  }
}
