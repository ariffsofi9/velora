import 'package:velora/core/layout/app_responsive.dart';
import '../../services/secure_ai_service.dart';
import '../suggestions/workspace_recipe_details.dart';
import 'dart:async';
import '../settings/widgets_settings/profile_photo_picker.dart';
import '../../services/business_insights_service.dart';
import '../../repositories/workspace_activity_repository.dart';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart'
    show compute, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show MethodChannel;

import '../../core/animation/app_motion.dart';
import '../../core/theme/app_tokens.dart';
import '../../models/inventory_item.dart';
import '../../models/saved_recipe.dart';
import '../../logic/recipe_stock_preview.dart';
import '../../logic/dataset_workbook.dart';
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
import 'add_item/widgets_add/add_item_header.dart';
import 'add_item/widgets_add/add_item_text_field.dart'
    show inventoryCategoryIcon, InventoryCatalog, InventoryItemPhoto;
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
  final BusinessSalesCoordinator? menuSales;
  final WorkspaceInventoryTransport? menuCookNow;
  final SecureAiService? menuAi;
  final Listenable? menuCreated;
  final Listenable? menuRevision;
  final ValueNotifier<int>? menuJump;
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
    this.menuSales,
    this.menuCookNow,
    this.menuAi,
    this.menuCreated,
    this.menuRevision,
    this.menuJump,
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
      final saved = await _WorkspaceMenuEditor.open(
        context,
        menu: null,
        submit: (configuration) => coordinator.mutate(
          operation: 'create',
          configuration: configuration,
        ),
        ingredients: repository.watchItems(),
        authority: workspace,
        isCurrent: current,
        suggestion: recipe,
        readPurchaseCosts: repository.readPurchaseCosts,
      );
      if (!current() || saved == null) return false;
      if (!saved) throw const BusinessInsightsFailure('receipt-unresolved');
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

  int _lastMenuJump = 0;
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
      _lastMenuJump = widget.menuJump?.value ?? 0;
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
    bool showAdd = false,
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
    if (showAdd) {
      return Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: controls),
            _catalogAddButton(
              context,
              _goToAddItem,
              'inventory-add-ingredient',
            ),
          ],
        ),
      );
    }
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
            !widget.workspaceSession.canReadCached ||
            !identical(service.workspace, widget.workspaceSession)) {
          return _buildContent(context, constraints.maxWidth);
        }

        final malay = Localizations.localeOf(context).languageCode == 'ms';
        final catalogWidth = AppResponsive.isLandscape(context)
            ? constraints.maxWidth
            : AppLayout.inventoryMaxWidth;
        final titleSpacing =
            math.max(
              0.0,
              (constraints.maxWidth - catalogWidth) / 2,
            ) +
            AppLayout.pageMargin(constraints.maxWidth);

        final theme = Theme.of(context);
        final colors = theme.colorScheme;
        final inventoryLabel = malay ? 'Inventori' : 'Inventory';

        final catalogTabs = TabBar(
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          dividerColor: Colors.transparent,
          labelPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          onTap: (_) => FocusManager.instance.primaryFocus?.unfocus(),
          tabs: [
            Tab(text: malay ? 'Bahan' : 'Ingredients'),
            const Tab(text: 'Menu'),
          ],
        );

        return Material(
          color: colors.surface,
          child: DefaultTabController(
            key: ObjectKey(service),
            length: 2,
            child: SafeArea(
              bottom: false,
              child: StreamBuilder<List<InventoryItem>>(
                key: ObjectKey(widget.workspaceSession),
                stream: _itemsStream,
                builder: (context, stock) {
                  final tabs = DefaultTabController.of(context);
                  return _WorkspaceMenuContent(
                    key: ObjectKey(service),
                    controller: tabs,
                    layout: (actions, catalog, menuSearch, menuCount) => Column(
                      children: [
                        ListenableBuilder(
                          listenable: Listenable.merge([tabs, widget.menuJump]),
                          builder: (context, _) {
                            final request = widget.menuJump?.value ?? 0;
                            if (request != _lastMenuJump) {
                              _lastMenuJump = request;
                              WidgetsBinding.instance.addPostFrameCallback((_) {
                                if (context.mounted &&
                                    widget.workspaceSession.isActive) {
                                  tabs.animateTo(1);
                                }
                              });
                            }
                            final menu = tabs.index == 1;
                            final items = _hasVerifiedContext && !stock.hasError
                                ? stock.data
                                : null;
                            return Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: titleSpacing,
                              ),
                              child: Column(
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: AppSpacing.sm,
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          flex: 2,
                                          child: Text(
                                            inventoryLabel,
                                            style: theme.textTheme.titleLarge
                                                ?.copyWith(
                                                  fontSize: 18,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                          ),
                                        ),
                                        if (!menu && items != null) ...[
                                          const SizedBox(width: AppSpacing.sm),
                                          Flexible(
                                            child: Align(
                                              alignment: AlignmentDirectional
                                                  .centerEnd,
                                              child: IntrinsicWidth(
                                                child: InventoryHeaderSummary(
                                                  totalItems: items.length,
                                                  visibleItems:
                                                      _applySearchFilterSort(
                                                        items,
                                                      ).length,
                                                  showTitle: false,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                        if (menuCount != null && menu) ...[
                                          const SizedBox(width: AppSpacing.sm),
                                          Flexible(
                                            child: Align(
                                              alignment: AlignmentDirectional
                                                  .centerEnd,
                                              child: Text(
                                                menuCount,
                                                key: const ValueKey(
                                                  'menu-title-count',
                                                ),
                                                textAlign: TextAlign.end,
                                                style: theme.textTheme.bodySmall
                                                    ?.copyWith(
                                                      fontSize: 12,
                                                      color: colors
                                                          .onSurfaceVariant,
                                                    ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  KeyedSubtree(
                                    key: ValueKey(menu),
                                    child: menu
                                        ? menuSearch
                                        : InventorySearchBar(
                                            compact: true,
                                            workspaceCatalog: true,
                                            controller: _searchController,
                                            onChanged: (value) => setState(
                                              () => _searchQuery = value,
                                            ),
                                          ),
                                  ),
                                  const SizedBox(height: AppSpacing.xs),
                                  Row(
                                    children: [
                                      Expanded(child: catalogTabs),
                                      if (menu) ...actions,
                                    ],
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                        Expanded(
                          child: TabBarView(
                            physics: const NeverScrollableScrollPhysics(),
                            children: [
                              _buildContent(
                                context,
                                constraints.maxWidth,
                                sharedHeader: true,
                                sharedStock: stock,
                              ),
                              catalog,
                            ],
                          ),
                        ),
                      ],
                    ),
                    service: service,
                    watchIngredients: _watchVerifiedItems,
                    refreshInventory: _retry,
                    readPurchaseCosts: _repository.readPurchaseCosts,
                    stock:
                        !_hasVerifiedContext || stock.hasError || !stock.hasData
                        ? null
                        : {
                            for (final item in stock.data!)
                              if (!item.isArchived) item.id: item,
                          },
                    ai: widget.menuAi,
                    registerIngredient: widget.inventoryCreator == null
                        ? null
                        : _goToAddItem,
                    menuCreated: widget.menuCreated,
                    menuRevision: widget.menuRevision,
                    cookNow: widget.menuCookNow,
                    sales: identical(widget.menuSales?.service, service)
                        ? widget.menuSales
                        : null,
                    coordinator:
                        identical(widget.menuCoordinator?.service, service)
                        ? widget.menuCoordinator
                        : null,
                    reserveBottomInset: widget.reserveBottomNavigationInset,
                  );
                },
              ),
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
    AsyncSnapshot<List<InventoryItem>>? sharedStock,
  }) {
    final horizontalPadding = AppLayout.pageMargin(width);
    final catalogWidth = AppResponsive.isLandscape(context) && width.isFinite
        ? width
        : AppLayout.inventoryMaxWidth;
    final titleSpacing =
        math.max(0.0, (width - catalogWidth) / 2) +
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
      appBar: sharedHeader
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
      floatingActionButton: !widget.showStandaloneAdd || sharedHeader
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

    Widget render(
      BuildContext context,
      AsyncSnapshot<List<InventoryItem>> snapshot,
    ) {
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
            maxWidth: catalogWidth,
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
          constraints: BoxConstraints(maxWidth: catalogWidth),
          child: CustomScrollView(
            key: PageStorageKey((widget.workspaceSession, widget.stockAction)),
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPadding,
                    isStockSelection
                        ? AppSpacing.xs
                        : sharedHeader
                        ? AppSpacing.xs
                        : AppSpacing.xl,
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
                      if (!sharedHeader)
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
                          showAdd:
                              sharedHeader &&
                              widget.showStandaloneAdd &&
                              widget.workspaceSession.isActive,
                        ),
                    ],
                  ),
                ),
              ),
              if (items.isEmpty)
                SliverToBoxAdapter(
                  child: InventoryEmptyState(
                    onAdd: !isStockSelection && widget.workspaceSession.isActive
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
                    widget.showStandaloneAdd && !sharedHeader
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
                  fadeDuration: AppMotion.duration(context, AppMotion.progress),
                  notificationPredicate: (notification) =>
                      defaultScrollNotificationPredicate(notification) &&
                      notification.metrics.axis == Axis.vertical,
                  child: list,
                ),
              ),
        total: items.length,
        visible: visibleItems.length,
      );
    }

    if (sharedStock != null) return render(context, sharedStock);
    return StreamBuilder<List<InventoryItem>>(
      key: ObjectKey(_itemsStream),
      stream: _itemsStream,
      builder: render,
    );
  }
}

Widget _catalogAddButton(
  BuildContext context,
  VoidCallback? onPressed,
  String key,
) {
  final malay = Localizations.localeOf(context).languageCode == 'ms';
  return FilledButton(
    key: ValueKey(key),
    onPressed: onPressed,
    style: FilledButton.styleFrom(
      minimumSize: const Size(48, 36),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      tapTargetSize: MaterialTapTargetSize.padded,
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.add_rounded, size: AppIconSize.compact),
        const SizedBox(width: AppSpacing.xs),
        Text(malay ? 'Tambah' : 'Add'),
      ],
    ),
  );
}

class _WorkspaceMenuContent extends StatefulWidget {
  final BusinessInsightsService service;
  final VoidCallback refreshInventory;
  final WorkspaceMenuCoordinator? coordinator;
  final BusinessSalesCoordinator? sales;
  final WorkspaceInventoryTransport? cookNow;
  final bool reserveBottomInset;
  final TabController controller;
  final Widget Function(
    List<Widget> actions,
    Widget catalog,
    Widget search,
    String? count,
  )
  layout;
  final Map<String, InventoryItem>? stock;
  final Stream<List<InventoryItem>> Function() watchIngredients;
  final Future<Map<String, IngredientPurchaseCost>> Function(Iterable<String>)
  readPurchaseCosts;
  final SecureAiService? ai;
  final Future<void> Function()? registerIngredient;
  final Listenable? menuCreated;
  final Listenable? menuRevision;

  const _WorkspaceMenuContent({
    super.key,
    required this.service,
    this.coordinator,
    this.sales,
    this.cookNow,
    required this.reserveBottomInset,
    required this.controller,
    required this.layout,
    required this.stock,
    required this.watchIngredients,
    required this.refreshInventory,
    required this.readPurchaseCosts,
    this.ai,
    this.registerIngredient,
    this.menuCreated,
    this.menuRevision,
  });

  @override
  State<_WorkspaceMenuContent> createState() => _WorkspaceMenuContentState();
}

class _WorkspaceMenuContentState extends State<_WorkspaceMenuContent> {
  final List<BusinessJson> _menus = [];
  final _confirmedMenus = ValueNotifier<List<BusinessJson>>(const []);
  final _search = TextEditingController();
  ValueNotifier<Map<String, InventoryItem>?>? _detailsStock;
  bool _datasetOpening = false;
  bool _menuOptionsOpening = false;

  bool _inactive = false;
  bool _started = false;
  bool _loading = false;
  bool _failed = false;
  bool _loaded = false;
  bool _busy = false;

  int _request = 0;
  late int _revision;

  String _text(String en, String ms) =>
      Localizations.localeOf(context).languageCode == 'ms' ? ms : en;

  bool get _owner =>
      widget.service.workspace.isActive && widget.service.workspace.isOwner;

  bool get _manage => _owner && widget.coordinator != null;

  bool _current(int revision) =>
      mounted &&
      widget.service.workspace.isActive &&
      widget.service.workspace.authorityRevision == revision;

  bool _containsConfirmedMenu(BusinessJson menu) => _confirmedMenus.value.any(
    (row) =>
        row['menuId'] == menu['menuId'] &&
        row['version'] == menu['version'] &&
        row['state'] == menu['state'],
  );

  @override
  void initState() {
    super.initState();
    _revision = widget.service.workspace.authorityRevision;
    widget.service.workspace.addListener(_authorityChanged);
    widget.menuCreated?.addListener(_menuCreated);
    widget.menuRevision?.addListener(_menuRevisionChanged);
    widget.controller.addListener(_tabChanged);
    _tabChanged();
  }

  @override
  void dispose() {
    _request++;
    _search.dispose();
    widget.service.workspace.removeListener(_authorityChanged);
    widget.menuCreated?.removeListener(_menuCreated);
    widget.menuRevision?.removeListener(_menuRevisionChanged);
    widget.controller.removeListener(_tabChanged);
    _confirmedMenus.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant _WorkspaceMenuContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    final detailsStock = _detailsStock;
    if (detailsStock != null && !identical(oldWidget.stock, widget.stock)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && identical(detailsStock, _detailsStock)) {
          detailsStock.value = widget.stock;
        }
      });
    }
    if (oldWidget.menuRevision != widget.menuRevision) {
      oldWidget.menuRevision?.removeListener(_menuRevisionChanged);
      widget.menuRevision?.addListener(_menuRevisionChanged);
    }
    if (oldWidget.menuCreated != widget.menuCreated) {
      oldWidget.menuCreated?.removeListener(_menuCreated);
      widget.menuCreated?.addListener(_menuCreated);
    }
    if (!identical(oldWidget.coordinator, widget.coordinator)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _confirmedMenus.value = List.of(_confirmedMenus.value);
      });
    }
  }

  bool _menuRevisionDirty = false;
  bool _refreshingMenuRevision = false;

  void _menuRevisionChanged() {
    _menuRevisionDirty = true;
    _tabChanged();
  }

  void _tabChanged() {
    if (_started && _menuRevisionDirty && !_refreshingMenuRevision &&
        !_loading && widget.controller.index == 1 &&
        widget.service.workspace.isActive) {
      _menuRevisionDirty = false;
      _refreshingMenuRevision = true;
      unawaited(_load(silent: _loaded).whenComplete(() {
        _refreshingMenuRevision = false;
        if (mounted && _menuRevisionDirty) _tabChanged();
      }));
    }
    if (_started ||
        widget.controller.index != 1 ||
        !widget.service.workspace.isActive) {
      return;
    }
    _started = true;
    unawaited(_load());
  }

  void _menuCreated() {
    if (_started && !_inactive) {
      unawaited(_load(supersede: true));
    }
  }

  void _authorityChanged() {
    final revision = widget.service.workspace.authorityRevision;

    if (revision == _revision) {
      if (widget.service.workspace.isActive) {
        _tabChanged();
      } else if (mounted) {
        setState(() {});
      }
      return;
    }

    _revision = revision;
    _request++;

    if (!mounted) return;

    setState(() {
      _started = false;
      _inactive = false;
      _menus.clear();
      _search.clear();
      _loading = false;
      _loaded = false;
      _failed = true;
    });
    _confirmedMenus.value = const [];
  }

  Future<void> _load({bool supersede = false, bool silent = false}) async {
    if ((_loading && !supersede) ||
        !widget.service.workspace.isActive ||
        (_inactive && !_owner)) {
      return;
    }

    final request = ++_request;
    final revision = widget.service.workspace.authorityRevision;
    final inactive = _inactive;

    if (!silent) {
      setState(() {
        _loading = true;
        _failed = false;
        _menus.clear();
        _loaded = false;
      });
    }

    try {
      final menus = <BusinessJson>[];
      final ids = <Object?>{};
      BusinessJson? cursor;
      do {
        final result = await widget.service.readWorkspaceMenus(
          cursor: cursor,
          inactive: inactive,
        );

        if (!_current(revision) || request != _request || inactive != _inactive) {
          return;
        }

        for (final raw in result['menus'] as List) {
          final row = businessObject(raw);
          if (!ids.add(row['menuId'])) {
            throw StateError('Duplicate menu.');
          }
          menus.add(row);
        }
        cursor = result['nextCursor'] == null
            ? null
            : businessObject(result['nextCursor']);
      } while (cursor != null);

      setState(() {
        _menus
          ..clear()
          ..addAll(menus);
        _loading = false;
        _loaded = true;
      });
      _confirmedMenus.value = List.unmodifiable(_menus);
    } catch (_) {
      if (!_current(revision) || request != _request) {
        return;
      }

      setState(() {
        _loading = false;
        if (!silent) _failed = true;
      });
    } finally {
      if (mounted && request == _request && _menuRevisionDirty) _tabChanged();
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
    await _load();
  }

  Future<bool> _menuRecoveryVisible() async {
    final coordinator = widget.coordinator;
    if (!_manage || coordinator == null) return false;

    final revision = widget.service.workspace.authorityRevision;

    try {
      final pending = await coordinator.journal.pending();

      if (!mounted ||
          !_current(revision) ||
          !_manage ||
          !identical(widget.coordinator, coordinator)) {
        return true;
      }

      return pending != null;
    } catch (_) {
      // Unknown journal state must not hide recovery access.
      return true;
    }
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
        await _load();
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
    final workspace = widget.service.workspace;

    if (!_manage ||
        _busy ||
        coordinator == null ||
        (menu != null && !_containsConfirmedMenu(menu))) {
      return;
    }

    final revision = workspace.authorityRevision;
    bool current() =>
        _current(revision) &&
        identical(widget.service.workspace, workspace) &&
        identical(widget.coordinator, coordinator) &&
        _manage &&
        (menu == null || _containsConfirmedMenu(menu));
    setState(() => _busy = true);

    var photoChanged = false;
    try {
      final stream = widget.watchIngredients();

      final saved = await _WorkspaceMenuEditor.open(
        context,
        menu: menu,
        submit: (configuration) => coordinator.mutate(
          operation: menu == null ? 'create' : 'update',
          configuration: configuration,
          menuId: menu?['menuId'] as String?,
          expectedVersion: menu?['version'] as int?,
        ),
        ingredients: stream,
        authority: workspace,
        isCurrent: current,
        menuChanges: _confirmedMenus,
        photoCoordinator: coordinator,
        onPhotoChanged: () => photoChanged = true,
        ai: widget.ai,
        registerIngredient: widget.registerIngredient,
        readPurchaseCosts: widget.readPurchaseCosts,
      );

      if (!_current(revision) || saved == null) return;
      if (!saved) {
        _notice(
          'Menu save not confirmed. Check pending operation.',
          'Simpanan belum disahkan. Semak operasi tertunda.',
        );
        return;
      }

      _notice('Menu saved.', 'Menu disimpan.');
      photoChanged = false;
      await _load(supersede: true);
    } catch (_) {
      if (_current(revision)) {
        _notice(
          'Menu save not confirmed. Check pending operation.',
          'Simpanan belum disahkan. Semak operasi tertunda.',
        );
      }
    } finally {
      if (photoChanged && _current(revision)) {
        await _load(supersede: true);
      }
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
      await _load();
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

  Future<void> _openPreparation(BusinessJson menu, int portions) async {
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
        selectedPortions: portions,
        inventory: inventory,
        access: access,
        isCurrent: current,
        cookNow: transport,
        menuPhoto: menu['hasCustomPhoto'] == true
            ? () => widget.service.readMenuPhoto(
                menu['menuId'] as String,
                menu['photoVersion'] as int,
              )
            : null,
        readPreparationCosts: workspace.isOwner
            ? widget.readPurchaseCosts
            : null,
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

  List<_MenuIngredientView> _menuIngredients(
    BusinessJson menu,
    Map<String, InventoryItem>? stock,
    int portions,
  ) {
    final now = DateTime.now();
    return [
      for (final raw in menu['ingredientRequirements'] as List)
        () {
          final row = businessObject(raw);
          var status = RecipeAvailability.unsupported;
          String? requiredQuantity;
          try {
            final ingredient = SavedRecipeContent.menuPreparation(
              menu['menuName'] as String,
              [raw],
            ).ingredients.single;
            final checked = checkRecipeStock(
              ingredient,
              stock,
              now,
              portions: portions,
              allowUnitNormalization: true,
            );
            status = checked.status;
            requiredQuantity = checked.required;
          } on FormatException {
            // Incomplete data stays visible as an unsupported requirement.
          }
          return _MenuIngredientView(
            stock?[row['itemId']],
            '${row['quantity']} ${row['unit']}',
            status,
            requiredQuantity,
          );
        }(),
    ];
  }

  Future<void> _reviewSale(
    BusinessJson menu,
    int portions,
    ValueNotifier<Map<String, InventoryItem>?> stock,
    bool Function() current,
    Future<Map<String, IngredientPurchaseCost>>? costs,
  ) async {
    final sales = widget.sales;
    if (sales == null ||
        !current() ||
        menu['sellingPriceBasis'] != 'per_serving') {
      return;
    }
    final workspace = sales.service.workspace;
    final recipe = SavedRecipeContent.menuPreparation(
      menu['menuName'] as String,
      menu['ingredientRequirements'] as List,
    );
    bool? prepare;
    var busy = false;
    var uncertain = false;
    String? error;
    final result = await showModalBottomSheet<(BusinessJson, bool)>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      isDismissible: false,
      enableDrag: false,
      builder: (sheet) => StatefulBuilder(
        builder: (context, update) => ListenableBuilder(
          listenable: Listenable.merge([workspace, stock, _confirmedMenus]),
          builder: (context, _) {
            final allowed = current() && identical(widget.sales, sales);
            final rows = allowed
                ? _menuIngredients(menu, stock.value, portions)
                : const <_MenuIngredientView>[];
            final canPrepare = widget.cookNow?.canPrepareAndSell == true;
            final plan = allowed && prepare == true && !uncertain
                ? recipeStockOutPlan(
                    recipe,
                    stock.value,
                    DateTime.now(),
                    portions,
                  )
                : null;

            Future<void> confirm() async {
              final selected = prepare;
              if (!allowed ||
                  !current() ||
                  busy ||
                  selected == null ||
                  (selected && !uncertain && (!canPrepare || plan == null))) {
                return;
              }
              update(() {
                busy = true;
                error = null;
              });
              try {
                final receipt = uncertain
                    ? await sales.recoverPending(
                        registered: (
                          menuId: menu['menuId'] as String,
                          quantity: portions,
                          prepare: selected,
                        ),
                      )
                    : await sales.recordRegistered(
                        menu: menu,
                        quantity: portions,
                        ingredients: selected ? plan!.ingredients : null,
                      );
                if (!sheet.mounted) return;
                if (receipt != null && current()) {
                  Navigator.pop(sheet, (receipt, selected));
                  return;
                }
                update(() {
                  busy = false;
                  uncertain = true;
                  error = _text(
                    'Sale is unconfirmed.',
                    'Jualan belum disahkan.',
                  );
                });
              } on BusinessInsightsFailure catch (failure) {
                if (!sheet.mounted) return;
                update(() {
                  busy = false;
                  uncertain = uncertain || failure.outcomeUnknown;
                  error = uncertain
                      ? _text(
                          'Sale is unconfirmed. Check its original receipt.',
                          'Jualan belum disahkan. Semak resit asal.',
                        )
                      : _text(
                          'Unable to record the sale. Check stock and try again.',
                          'Jualan tidak dapat direkodkan. Semak stok dan cuba lagi.',
                        );
                });
              } catch (_) {
                if (!sheet.mounted) return;
                update(() {
                  busy = false;
                  uncertain = true;
                  error = _text(
                    'Sale is unconfirmed. Check its original receipt.',
                    'Jualan belum disahkan. Semak resit asal.',
                  );
                });
              }
            }

            return PopScope(
              canPop: !busy,
              child: SafeArea(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              _text('Sell Menu', 'Jual Menu'),
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                          ),
                          if (!busy)
                            CloseButton(onPressed: () => Navigator.pop(sheet)),
                        ],
                      ),
                      if (allowed) ...[
                        Center(
                          child: _WorkspaceMenuPhoto(
                            service: sales.service,
                            menuId: menu['menuId'] as String,
                            photoVersion: menu['hasCustomPhoto'] == true
                                ? menu['photoVersion'] as int
                                : null,
                            size: 64,
                            circular: true,
                          ),
                        ),
                        Text(menu['menuName'] as String),
                        Text(
                          _text(
                            '$portions servings ? ${businessMoneyLabel(menu['sellingPriceSen'] as int)} per serving',
                            '$portions hidangan ? ${businessMoneyLabel(menu['sellingPriceSen'] as int)} setiap hidangan',
                          ),
                        ),
                        Text(
                          _text(
                            'Total sales: ${businessMoneyLabel((menu['sellingPriceSen'] as int) * portions)}',
                            'Jumlah jualan: ${businessMoneyLabel((menu['sellingPriceSen'] as int) * portions)}',
                          ),
                        ),
                        RadioGroup<bool>(
                          groupValue: prepare,
                          onChanged: (value) {
                            if (!busy && !uncertain) {
                              update(() => prepare = value);
                            }
                          },
                          child: Column(
                            children: [
                              RadioListTile<bool>(
                                value: false,
                                enabled: !busy && !uncertain,
                                dense: true,
                                title: Text(
                                  _text('Already prepared', 'Sudah disediakan'),
                                ),
                                subtitle: Text(
                                  _text(
                                    'Record sales only.',
                                    'Rekod jualan sahaja.',
                                  ),
                                ),
                              ),
                              RadioListTile<bool>(
                                value: true,
                                enabled: canPrepare && !busy && !uncertain,
                                dense: true,
                                title: Text(
                                  _text('Prepare & sell', 'Sedia & jual'),
                                ),
                                subtitle: Text(
                                  _text(
                                    'Record sales and deduct ingredients.',
                                    'Rekod jualan dan tolak stok bahan.',
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (prepare == false)
                          Text(
                            _text(
                              'No additional ingredients will be deducted.',
                              'Tiada potongan stok bahan tambahan.',
                            ),
                          ),
                        if (prepare == true) ...[
                          Text(
                            plan != null
                                ? _text('Stock ready', 'Stok sedia')
                                : _text(
                                    'Check ingredient stock',
                                    'Semak stok bahan',
                                  ),
                          ),
                          for (final row in rows)
                            Text(
                              '${row.item?.name ?? _text('Unavailable ingredient', 'Bahan tidak tersedia')}: ${row.requiredQuantity ?? row.quantity}',
                            ),
                        ],
                        if (prepare == true &&
                            workspace.isOwner &&
                            costs != null)
                          FutureBuilder<Map<String, IngredientPurchaseCost>>(
                            future: costs,
                            builder: (context, snapshot) {
                              final estimate = estimateMenuIngredientCost(
                                requirements: recipe.ingredients.map(
                                  (row) => (
                                    itemId: row.itemId,
                                    quantity: row.quantity.toString(),
                                    unit: row.unit,
                                    stockUnit: stock.value?[row.itemId]?.unit,
                                  ),
                                ),
                                rates: snapshot.data ?? const {},
                                yield: portions,
                              );
                              final cost = estimate == null
                                  ? null
                                  : estimate.perServingSen * portions;
                              final profit = cost == null
                                  ? null
                                  : (menu['sellingPriceSen'] as int) *
                                            portions -
                                        cost;
                              final costText = cost == null
                                  ? '?'
                                  : businessMoneyLabel(cost);
                              final profitText = profit == null
                                  ? '?'
                                  : businessMoneyLabel(profit);
                              return Text(
                                _text(
                                  'Estimated sale cost: $costText ? Estimated gross profit: $profitText',
                                  'Anggaran kos jualan: $costText ? Anggaran untung kasar: $profitText',
                                ),
                              );
                            },
                          ),
                        if (error != null) Text(error!),
                        FilledButton(
                          onPressed:
                              !busy &&
                                  prepare != null &&
                                  (uncertain ||
                                      prepare == false ||
                                      (canPrepare && plan != null))
                              ? confirm
                              : null,
                          child: Text(
                            uncertain
                                ? _text(
                                    'Check sale receipt',
                                    'Semak resit jualan',
                                  )
                                : _text('Confirm Sale', 'Sahkan Jualan'),
                          ),
                        ),
                      ] else
                        Text(
                          workspace.isVerifyingAuthority
                              ? _text('Verifying workspace…', 'Mengesahkan ruang kerja…')
                              : _text('Menu unavailable.', 'Menu tidak tersedia.'),
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
    if (!current() || result == null) return;
    final (receipt, prepared) = result;
    final name = receipt['menuName'];
    final quantity = receipt['quantity'];
    final amount = businessMoneyLabel(receipt['revenueSen'] as int);
    _notice(
      'Sale Successful. $name ? $quantity ? $amount. ${prepared ? 'Sale recorded and inventory updated.' : 'Sale recorded successfully.'}',
      'Jualan Berjaya. $name ? $quantity ? $amount. ${prepared ? 'Jualan direkodkan dan stok dikemas kini.' : 'Jualan berjaya direkodkan.'}',
    );
  }

  Future<void> _showDetails(BusinessJson menu) async {
    if (_busy || _loading) return;

    final revision = widget.service.workspace.authorityRevision;
    final catalog = InventoryCatalog.load(DefaultAssetBundle.of(context));
    Future<Map<String, IngredientPurchaseCost>>? costs;
    BusinessJson? costMenu;
    BusinessJson? shown;
    final stock = ValueNotifier(widget.stock);
    _detailsStock = stock;
    final workspace = widget.service.workspace;
    bool isCurrent() =>
        _current(revision) &&
        identical(widget.service.workspace, workspace) &&
        shown != null && _containsConfirmedMenu(shown!);
    final route = MaterialPageRoute<(String, int)>(
      builder: (context) => ListenableBuilder(
        listenable: Listenable.merge([workspace, stock, _confirmedMenus]),
        builder: (context, _) {
          final allowed = _current(revision) && identical(widget.service.workspace, workspace);
          shown = allowed
              ? _confirmedMenus.value.where((row) => row['menuId'] == menu['menuId']).firstOrNull
              : null;
          final latest = shown;
          final current = latest != null;
          if (current && _owner && !identical(costMenu, latest)) {
            costMenu = latest;
            costs = widget.readPurchaseCosts(
              (latest['ingredientRequirements'] as List).map(
                (row) => businessObject(row)['itemId'] as String,
              ),
            );
            costs?.ignore();
          }
          return _WorkspaceMenuDetails(
            menu: latest,
            service: widget.service,
            catalog: catalog,
            ingredients: (portions) => current
                ? _menuIngredients(latest, stock.value, portions)
                : const [],
            hasStock: current && stock.value != null,
            owner: current && _owner,
            costs: current && _owner ? costs : null,
            sell:
                current &&
                    widget.sales != null &&
                    latest['state'] == 'active' &&
                    latest['sellingPriceBasis'] == 'per_serving'
                ? (portions) =>
                      _reviewSale(latest, portions, stock,
                        () => isCurrent() && identical(shown, latest), costs)
                : null,
            manage: current && _manage,
          );
        },
      ),
    );
    final selection = await Navigator.of(context).push(route);
    final action = selection?.$1;
    _detailsStock = null;
    // The route remains subscribed to the snapshot during its exit transition.
    unawaited(route.completed.then((_) => stock.dispose()));

    if (!isCurrent()) return;

    if (action == 'prepare') {
      for (final row in _menus) {
        if (row['menuId'] == menu['menuId']) {
          await _openPreparation(row, selection!.$2);
          break;
        }
      }
      return;
    }

    if (!_manage) return;

    if (action == 'edit') {
      await _edit(shown!);
    } else if (action == 'lifecycle') {
      await _lifecycle(shown!);
    }
  }

  bool get _canDownloadDataset =>
      _owner && !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<void> _downloadDataset() async {
    if (!_canDownloadDataset || _datasetOpening) return;
    final service = widget.service;
    final workspace = service.workspace;
    final revision = workspace.authorityRevision;
    bool current() =>
        _current(revision) && _owner && identical(widget.service, service);
    String date(DateTime value) => value.toIso8601String().substring(0, 10);
    setState(() => _datasetOpening = true);
    try {
      final choice = await showDialog<int>(
        context: context,
        builder: (dialog) => SimpleDialog(
          title: Text(_text('Sales date range', 'Julat tarikh jualan')),
          children: [
            for (final (index, label) in [
              _text('All Time', 'Sepanjang Masa'),
              _text('This Month', 'Bulan Ini'),
              _text('Last Month', 'Bulan Lalu'),
              _text('Custom', 'Tersuai'),
            ].indexed)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(dialog, index),
                child: Text(label),
              ),
          ],
        ),
      );
      if (choice == null || !mounted || !current()) return;
      final instant = DateTime.now();
      final today = DateTime.parse(malaysiaBusinessDate(instant));
      final month = datasetExportMonth(instant, previous: choice == 2);
      var start = choice == 0 ? '0001-01-01' : month.start;
      var end = month.end;
      if (choice == 3) {
        final range = await showDateRangePicker(
          context: context,
          firstDate: DateTime(1),
          lastDate: DateTime(today.year, today.month, today.day),
          currentDate: DateTime(today.year, today.month, today.day),
        );
        if (range == null || !mounted || !current()) return;
        start = date(range.start);
        end = date(range.end);
      }
      final sheets = await service.readDatasetExport(start: start, end: end);
      if (!mounted || !current()) return;
      final bytes = await compute(DatasetWorkbook.encodeExport, (
        cafeId: workspace.cafeId,
        start: start,
        end: end,
        sheets: sheets,
      ));
      if (!mounted || !current()) return;
      var label = (workspace.businessName ?? workspace.cafeId)
          .replaceAll(RegExp(r'[^A-Za-z0-9]+'), '-')
          .replaceAll(RegExp(r'^-+|-+$'), '');
      if (label.isEmpty) label = 'VELORA';
      if (label.length > 55) label = label.substring(0, 55);
      final saved = await const MethodChannel('velora/dataset_preview')
          .invokeMethod<bool>('saveDataset', {
            'name': '$label-$start-$end.xlsx',
            'bytes': bytes,
          });
      if (saved == true && mounted && current()) {
        final reporting = sheets.values
            .expand((rows) => rows)
            .where((row) => row['direct import'] == 'reporting-only')
            .length;
        final catalog = sheets['Ingredients']!.length + sheets['Menus']!.length;
        final sales = sheets['Sales History']!.length;
        final exceedsAdmission =
            catalog > 120 ||
            sales > 445 ||
            catalog + sales > 565 ||
            sheets['Menu Ingredients']!.length > 228;
        _notice(
          exceedsAdmission
              ? 'Dataset saved. The complete snapshot is available for reporting and verification.'
              : 'Dataset saved. $reporting reporting-only records.',
          exceedsAdmission
              ? 'Dataset disimpan. Snapshot lengkap tersedia untuk laporan dan pengesahan.'
              : 'Dataset disimpan. $reporting rekod untuk laporan sahaja.',
        );
      }
    } on FormatException catch (error) {
      if (mounted && current()) {
        if (error.message == 'export-size') {
          _notice(
            'The complete dataset exceeds the workbook limit.',
            'Dataset lengkap melebihi had buku kerja.',
          );
        } else {
          _notice(
            'The complete workbook could not be verified.',
            'Buku kerja lengkap tidak dapat disahkan.',
          );
        }
      }
    } catch (_) {
      if (mounted && current()) {
        _notice(
          'The dataset could not be saved.',
          'Dataset tidak dapat disimpan.',
        );
      }
    } finally {
      if (mounted) setState(() => _datasetOpening = false);
    }
  }

  (int, String) _storedGroupFor(BusinessJson menu) {
    final id = menu['classificationId'];
    final label = workspaceMenuClassifications[id];
    if (label != null) {
      return (
        workspaceMenuClassifications.keys.toList().indexOf(id as String),
        label,
      );
    }
    return switch (menu['categoryId']) {
      'beverage' => (18, 'Beverage'),
      'food' => (19, 'Food'),
      final String custom when custom.trim().isNotEmpty => (20, custom),
      _ => (21, 'Unclassified'),
    };
  }

  (int, String) _groupFor(BusinessJson menu) =>
      switch (menu['classificationId']) {
        'coffee_series' => (0, _text('Coffee', 'Kopi')),
        'tea_series' ||
        'matcha_series' => (1, _text('Tea & Matcha', 'Teh & Matcha')),
        'chocolate_series' ||
        'other_beverages' => (3, _text('Other Drinks', 'Minuman Lain')),
        'breakfast' ||
        'sandwiches_burgers' ||
        'pasta_noodles' => (5, _text('Meals', 'Hidangan')),
        'bakery_pastries' => (13, _text('Bakery', 'Bakeri')),
        final String custom
            when !workspaceMenuClassifications.containsKey(custom) &&
                custom.trim().isNotEmpty =>
          (20, custom),
        _ => _storedGroupFor(menu),
      };

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final query = _search.text.trim().toLowerCase();
    final grouped = <(int, String), List<BusinessJson>>{};
    for (final menu in _menus) {
      final requirements = menu['ingredientRequirements'] as List<Object?>;
      final linked = [
        for (final row in requirements)
          ?widget.stock?[businessObject(row)['itemId']],
      ];
      final categories = linked.map((item) => item.category).toSet();
      final group = _groupFor(menu);
      final name = (menu['menuName'] as String).toLowerCase();
      if (!name.contains(query) &&
          !group.$2.toLowerCase().contains(query) &&
          !_storedGroupFor(menu).$2.toLowerCase().contains(query) &&
          !categories.any((value) => value.toLowerCase().contains(query))) {
        continue;
      }
      grouped.putIfAbsent(group, () => []).add(menu);
    }
    final count = grouped.values.fold(0, (total, rows) => total + rows.length);
    return widget.layout(
      [
        if (_manage && !_inactive)
          _catalogAddButton(context, _busy ? null : () => _edit(), 'menu-add'),
        if (_owner)
          Builder(
            builder: (buttonContext) => IconButton(
              key: const ValueKey('menu-catalog-options'),
              tooltip: _text('Menu options', 'Pilihan menu'),
              color: colors.onSurfaceVariant,
              icon: const Icon(Icons.more_vert),
              onPressed: _busy || _loading
                  ? null
                  : () async {
                      if (_menuOptionsOpening) return;
                      _menuOptionsOpening = true;
                      try {
                        final workspace = widget.service.workspace;
                        final coordinator = widget.coordinator;
                        final revision = workspace.authorityRevision;

                        bool current() =>
                            mounted &&
                            buttonContext.mounted &&
                            _current(revision) &&
                            _owner &&
                            identical(widget.service.workspace, workspace) &&
                            identical(widget.coordinator, coordinator);

                        final menuOverlay = Navigator.of(buttonContext).overlay;
                        if (menuOverlay == null) return;
                        final recoveryVisible = await _menuRecoveryVisible();

                        if (!buttonContext.mounted) return;
                        if (!current() || _busy || _loading) return;

                        final button = buttonContext.findRenderObject();
                        if (!menuOverlay.mounted) return;
                        final overlay = menuOverlay.context.findRenderObject();

                        if (button is! RenderBox ||
                            overlay is! RenderBox ||
                            !button.attached ||
                            !overlay.attached) {
                          return;
                        }

                        final position = RelativeRect.fromRect(
                          Rect.fromPoints(
                            button.localToGlobal(
                              Offset.zero,
                              ancestor: overlay,
                            ),
                            button.localToGlobal(
                              button.size.bottomRight(Offset.zero),
                              ancestor: overlay,
                            ),
                          ),
                          Offset.zero & overlay.size,
                        );

                        final value = await showMenu<String>(
                          context: buttonContext,
                          position: position,
                          items: <PopupMenuEntry<String>>[
                            if (_inactive)
                              CheckedPopupMenuItem(
                                value: 'active',
                                checked: !_inactive,
                                child: Text(
                                  _text('Active Menus', 'Menu Aktif'),
                                ),
                              ),
                            CheckedPopupMenuItem(
                              value: 'inactive',
                              checked: _inactive,
                              child: Text(
                                _text('Archived Menus', 'Menu Diarkibkan'),
                              ),
                            ),
                            if (_canDownloadDataset)
                              PopupMenuItem(
                                value: 'dataset-download',
                                enabled: !_datasetOpening,
                                child: ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: const Icon(null),
                                  title: Text(
                                    _text(
                                      'Download Dataset',
                                      'Muat Turun Dataset',
                                    ),
                                  ),
                                ),
                              ),
                            if (_manage && recoveryVisible)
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
                        );

                        if (value == null || !current() || _busy || _loading) {
                          return;
                        }

                        if (value == 'dataset-download') {
                          unawaited(_downloadDataset());
                        } else if (value == 'recover') {
                          unawaited(_recover());
                        } else {
                          unawaited(_switchMode(value == 'inactive'));
                        }
                      } finally {
                        _menuOptionsOpening = false;
                      }
                    },
            ),
          ),
      ],
      Center(
        child: AdaptivePageWidth(
          portraitMaxWidth: AppLayout.inventoryMaxWidth,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_loading || _busy || widget.service.workspace.isVerifyingAuthority)
                      const LinearProgressIndicator(),
                    if (widget.service.workspace.isVerifyingAuthority)
                      Text(_text('Verifying workspace…', 'Mengesahkan ruang kerja…'))
                    else if (!widget.service.workspace.isActive)
                      Text(
                        _text(
                          'Verified online workspace required.',
                          'Ruang kerja dalam talian yang disahkan diperlukan.',
                        ),
                      )
                    else if (_failed) ...[
                      Text(
                        _text(
                          'Unable to load menus.',
                          'Menu tidak dapat dimuatkan.',
                        ),
                      ),
                      TextButton(
                        onPressed: _busy ? null : () => _load(),
                        child: Text(_text('Retry', 'Cuba lagi')),
                      ),
                    ],
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: _WorkspaceMenuCatalog(
                  key: ValueKey((_revision, _inactive)),
                  service: widget.service,
                  grouped: grouped,
                  stock: widget.stock,
                  inactive: _inactive,
                  query: _search.text.trim().toLowerCase(),
                  unavailable: _failed,
                  loading: _loading || !_loaded,
                  bottomInset: widget.reserveBottomInset ? 104 : AppSpacing.lg,
                  open: _busy || _loading ? null : _showDetails,
                  refresh: () async {
                    if (!_busy) await _load();
                  },
                ),
              ),
            ],
          ),
        ),
      ),
      InventorySearchBar(
        compact: true,
        menu: true,
        workspaceCatalog: true,
        controller: _search,
        onChanged: (_) => setState(() {}),
      ),
      !_loaded || _failed
          ? null
          : _text('$count ${count == 1 ? 'menu' : 'menus'}', '$count menu'),
    );
  }
}

class _WorkspaceMenuCatalog extends StatefulWidget {
  final BusinessInsightsService service;
  final Map<(int, String), List<BusinessJson>> grouped;
  final Map<String, InventoryItem>? stock;
  final bool inactive, unavailable, loading;
  final double bottomInset;
  final String query;
  final ValueChanged<BusinessJson>? open;
  final Future<void> Function() refresh;

  const _WorkspaceMenuCatalog({
    super.key,
    required this.service,
    required this.grouped,
    required this.stock,
    required this.inactive,
    required this.unavailable,
    required this.loading,
    required this.bottomInset,
    required this.query,
    required this.open,
    required this.refresh,
  });

  @override
  State<_WorkspaceMenuCatalog> createState() => _WorkspaceMenuCatalogState();
}

class _WorkspaceMenuCatalogState extends State<_WorkspaceMenuCatalog>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  final _scroll = ScrollController();
  final _active = ValueNotifier<(int, String)?>(null);
  final _starts = <(int, String), double>{};
  final _rail = ScrollController();
  double _railExtent = 64;
  double _unfilteredOffset = 0;
  double _catalogScrollExtent = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void didUpdateWidget(covariant _WorkspaceMenuCatalog oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_scroll.hasClients) return;
    if (widget.query == oldWidget.query) {
      // New rows can extend a category above the viewport.
      final group = _active.value;
      final start = _starts[group];
      if (widget.query.isEmpty &&
          group != null &&
          start != null &&
          widget.grouped.containsKey(group) &&
          oldWidget.grouped.isNotEmpty &&
          widget.grouped.values.fold<int>(0, (n, rows) => n + rows.length) >
              oldWidget.grouped.values.fold<int>(
                0,
                (n, rows) => n + rows.length,
              )) {
        final offset = _scroll.offset - start;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final next = _starts[group];
          if (mounted && _scroll.hasClients && next != null && next != start) {
            _scroll.jumpTo((next + offset).clamp(0.0, _catalogScrollExtent));
          }
        });
      }
      return;
    }
    if (oldWidget.query.isEmpty) _unfilteredOffset = _scroll.offset;
    final offset = widget.query.isEmpty ? _unfilteredOffset : 0.0;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scroll.hasClients) {
        _scroll.jumpTo(offset.clamp(0.0, _catalogScrollExtent));
      }
    });
  }

  void _onScroll() => _syncCategory();

  @override
  void dispose() {
    _scroll.dispose();
    _rail.dispose();
    _active.dispose();
    super.dispose();
  }

  void _syncCategory() {
    if (!_scroll.hasClients || _starts.isEmpty) return;
    var visible = _starts.keys.first;
    for (final entry in _starts.entries) {
      if (entry.value > _scroll.offset + 2) break;
      visible = entry.key;
    }
    if (visible == _active.value) return;
    _active.value = visible;
    if (_rail.hasClients) {
      final index = _starts.keys.toList().indexOf(visible);
      final start = index * _railExtent;
      final end = start + _railExtent;
      final position = _rail.position;
      final viewportEnd = position.pixels + position.viewportDimension;
      if (start < position.pixels) {
        _rail.jumpTo(start.clamp(0.0, position.maxScrollExtent));
      } else if (end > viewportEnd) {
        _rail.jumpTo(
          (end - position.viewportDimension).clamp(
            0.0,
            position.maxScrollExtent,
          ),
        );
      }
    }
  }

  String _text(String en, String ms) =>
      Localizations.localeOf(context).languageCode == 'ms' ? ms : en;

  ({String label, bool shortage})? _availability(
    BusinessJson menu,
    DateTime now,
  ) {
    if (widget.inactive) return null;
    final unavailable = (
      label: _text('Stock unavailable', 'Stok tidak tersedia'),
      shortage: false,
    );
    final stock = widget.stock;
    if (stock == null) return unavailable;

    try {
      final recipe = SavedRecipeContent.menuPreparation(
        menu['menuName'] as String,
        menu['ingredientRequirements'] as List<Object?>,
      );
      final issues = previewRecipeAvailability(recipe, stock, now).issues;
      if (issues.any(
        (issue) =>
            issue == RecipeAvailability.missing ||
            issue == RecipeAvailability.expired ||
            issue == RecipeAvailability.insufficient,
      )) {
        return (label: _text('Out of stock', 'Kehabisan stok'), shortage: true);
      }
      return issues.isEmpty ? null : unavailable;
    } on FormatException {
      return unavailable;
    }
  }

  Widget _tile(
    BusinessJson menu,
    double photoSize,
    ({String label, bool shortage})? availability, {
    required TextStyle? nameStyle,
    required TextStyle? priceStyle,
    required TextStyle? statusStyle,
  }) {
    return InkWell(
      key: ValueKey(('menu-item', menu['menuId'] as String)),
      borderRadius: BorderRadius.circular(AppRadius.card),
      onTap: widget.open == null ? null : () => widget.open!(menu),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
        child: Column(
          children: [
            ClipOval(
              child: _WorkspaceMenuPhoto(
                key: ObjectKey(menu),
                service: widget.service,
                menuId: menu['menuId'] as String,
                photoVersion: menu['hasCustomPhoto'] == true
                    ? menu['photoVersion'] as int
                    : null,
                size: photoSize,
                circular: true,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              menu['menuName'] as String,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: nameStyle,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              businessMoneyLabel(menu['sellingPriceSen'] as int),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: priceStyle,
            ),
            if (availability != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                availability.label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: availability.shortage
                    ? statusStyle?.copyWith(
                        color: Theme.of(context).colorScheme.error,
                      )
                    : statusStyle,
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final grouped = widget.grouped;
    final groups = grouped.keys.toList()
      ..sort((a, b) {
        final byKind = a.$1.compareTo(b.$1);
        return byKind == 0 ? a.$2.compareTo(b.$2) : byKind;
      });

    return LayoutBuilder(
      builder: (context, bounds) {
        final showRail = groups.isNotEmpty;
        final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final railWidth = !showRail
            ? 0.0
            : bounds.maxWidth >= 600
            ? 108.0
            : 76.0;
        _railExtent = math.max(64.0, 32 + 33 * scale);
        final contentWidth = bounds.maxWidth - railWidth - 2 * AppSpacing.sm;
        final tileWidth = math.max(116.0, 118.0 * scale);
        final columns =
            ((contentWidth + AppSpacing.sm) / (tileWidth + AppSpacing.sm))
                .floor()
                .clamp(1, 2);
        final cellWidth =
            (contentWidth - (columns - 1) * AppSpacing.sm) / columns;
        final photoSize = math.max(
          0.0,
          math.min(
            bounds.maxWidth >= 600 ? 101.0 : 94.0,
            cellWidth - AppSpacing.md,
          ),
        );
        final scaler = MediaQuery.textScalerOf(context);
        final direction = Directionality.of(context);
        final text = theme.textTheme;
        final nameStyle = text.titleMedium?.copyWith(height: 1.25);
        final priceStyle = text.bodyMedium?.copyWith(
          height: 1.25,
          fontWeight: FontWeight.w600,
        );
        final statusStyle = text.labelSmall?.copyWith(
          height: 1.25,
          color: colors.onSurfaceVariant,
        );
        final now = DateTime.now();

        double labelHeight(String label, TextStyle? style, int maxLines) {
          final painter = TextPainter(
            text: TextSpan(text: label, style: style),
            textDirection: direction,
            textScaler: scaler,
            maxLines: maxLines,
            ellipsis: '?',
          )..layout(maxWidth: cellWidth - 2 * AppSpacing.xs);
          final height = painter.height;
          painter.dispose();
          return height.ceilToDouble();
        }

        final headerHeight = math.max(40.0, 35 * scale);
        final rows = <(double, Widget)>[];
        _starts.clear();
        var offset = 0.0;
        for (final group in groups) {
          _starts[group] = offset;
          final tiles = grouped[group]!;
          rows.add((
            headerHeight,
            Row(
              children: [
                SizedBox(
                  width: 3,
                  height: 18,
                  child: ColoredBox(color: colors.primary),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    group.$2,
                    key: ValueKey(('menu-heading', group.$2)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: colors.primary,
                    ),
                  ),
                ),
              ],
            ),
          ));
          offset += headerHeight;
          for (var i = 0; i < tiles.length; i += columns) {
            final row = tiles.skip(i).take(columns).toList();
            final statuses = [for (final tile in row) _availability(tile, now)];
            double extent = 0;
            for (var c = 0; c < row.length; c++) {
              final tile = row[c];
              final status = statuses[c];
              final name = tile['menuName'] as String;
              final price = businessMoneyLabel(tile['sellingPriceSen'] as int);
              extent = math.max(
                extent,
                photoSize +
                    2 * AppSpacing.sm +
                    AppSpacing.xs +
                    labelHeight(name, nameStyle, 2) +
                    labelHeight(price, priceStyle, 1) +
                    (status == null
                        ? 0
                        : AppSpacing.xs +
                              labelHeight(status.label, statusStyle, 2)),
              );
            }
            rows.add((
              extent,
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var c = 0; c < columns; c++) ...[
                      if (c != 0) const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: i + c < tiles.length
                            ? _tile(
                                tiles[i + c],
                                photoSize,
                                statuses[c],
                                nameStyle: nameStyle,
                                priceStyle: priceStyle,
                                statusStyle: statusStyle,
                              )
                            : const SizedBox(),
                      ),
                    ],
                  ],
                ),
              ),
            ));
            offset += extent;
          }
        }
        final lastStart = _starts.values.lastOrNull ?? 0;
        final trailing = math.max(
          widget.bottomInset,
          bounds.maxHeight - (offset - lastStart),
        );
        if (groups.isEmpty &&
            !widget.loading &&
            !widget.unavailable) {
          rows.add((
            112 * scale,
            Center(
              child: Text(
                widget.query.isNotEmpty
                    ? _text('No matching menus.', 'Tiada menu sepadan.')
                    : widget.inactive
                    ? _text('No inactive menus.', 'Tiada menu tidak aktif.')
                    : _text(
                        'No registered menus yet.',
                        'Belum ada menu berdaftar.',
                      ),
                textAlign: TextAlign.center,
              ),
            ),
          ));
        }
        final bottomPadding = groups.isEmpty ? widget.bottomInset : trailing;
        // The lazy list can initially estimate a shorter scroll extent.
        // Restore against the known row sizes so clearing search keeps position.
        _catalogScrollExtent = math.max(
          0.0,
          rows.fold<double>(bottomPadding, (extent, row) => extent + row.$1) -
              bounds.maxHeight,
        );
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _syncCategory();
        });

        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showRail) ...[
              SizedBox(
                width: railWidth,
                child: ValueListenableBuilder(
                  valueListenable: _active,
                  builder: (context, selected, _) => ListView(
                    primary: false,
                    controller: _rail,
                    itemExtent: _railExtent,
                    padding: EdgeInsets.only(bottom: widget.bottomInset),
                    children: [
                      for (final group in groups)
                        Semantics(
                          selected: group == (selected ?? groups.first),
                          button: true,
                          child: InkWell(
                            key: ValueKey(('menu-category', group.$2)),
                            onTap: () {
                              final target = _starts[group];
                              if (target == null || !_scroll.hasClients) return;
                              if (MediaQuery.disableAnimationsOf(context)) {
                                _scroll.jumpTo(target);
                              } else {
                                unawaited(
                                  _scroll.animateTo(
                                    target,
                                    duration: const Duration(milliseconds: 250),
                                    curve: Curves.easeOutCubic,
                                  ),
                                );
                              }
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 2,
                                vertical: AppSpacing.xs,
                              ),
                              decoration: BoxDecoration(
                                color: group == (selected ?? groups.first)
                                    ? colors.primaryContainer
                                    : null,
                                border: BorderDirectional(
                                  start: BorderSide(
                                    width: 3,
                                    color: group == (selected ?? groups.first)
                                        ? colors.primary
                                        : Colors.transparent,
                                  ),
                                ),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    switch (group.$1) {
                                      0 || 1 => Icons.local_cafe_outlined,
                                      3 => Icons.local_drink_outlined,
                                      13 => Icons.bakery_dining_outlined,
                                      _ => Icons.restaurant_menu,
                                    },
                                    size: 20,
                                    color: group == (selected ?? groups.first)
                                        ? colors.primary
                                        : colors.onSurfaceVariant,
                                  ),
                                  const SizedBox(height: AppSpacing.xs),
                                  Text(
                                    group.$2,
                                    textAlign: TextAlign.center,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      letterSpacing: 0,
                                      fontWeight:
                                          group == (selected ?? groups.first)
                                          ? FontWeight.w600
                                          : FontWeight.w400,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const VerticalDivider(width: 1),
            ],
            Expanded(
              child: RefreshIndicator(
                onRefresh: widget.refresh,
                child: ListView.builder(
                  key: const ValueKey('workspace-menu-grid'),
                  controller: _scroll,
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(
                    AppSpacing.sm,
                    0,
                    AppSpacing.sm,
                    bottomPadding,
                  ),
                  itemExtentBuilder: (i, _) =>
                      i < rows.length ? rows[i].$1 : null,
                  itemCount: rows.length,
                  itemBuilder: (context, i) => rows[i].$2,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _WorkspaceMenuDetails extends StatefulWidget {
  const _WorkspaceMenuDetails({
    required this.service,
    required this.menu,
    required this.catalog,
    required this.ingredients,
    required this.hasStock,
    required this.owner,
    required this.manage,
    required this.costs,
    required this.sell,
  });

  final BusinessInsightsService service;
  final BusinessJson? menu;
  final Future<InventoryCatalog> catalog;
  final List<_MenuIngredientView> Function(int) ingredients;
  final bool hasStock;
  final bool owner;
  final bool manage;
  final ValueChanged<int>? sell;
  final Future<Map<String, IngredientPurchaseCost>>? costs;

  @override
  State<_WorkspaceMenuDetails> createState() => _WorkspaceMenuDetailsState();
}

class _WorkspaceMenuDetailsState extends State<_WorkspaceMenuDetails> {
  final _viewportKey = GlobalKey();
  final _titleKey = GlobalKey();
  bool _showStickyTitle = false;
  bool _showAllIngredients = false;
  late int _portions = widget.menu!['servingYield'] as int;

  String _text(String en, String ms) =>
      Localizations.localeOf(context).languageCode == 'ms' ? ms : en;

  void _measureTitle() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final title = _titleKey.currentContext?.findRenderObject() as RenderBox?;
      final viewport =
          _viewportKey.currentContext?.findRenderObject() as RenderBox?;
      final show =
          title != null &&
          viewport != null &&
          title.localToGlobal(Offset(0, title.size.height)).dy <=
              viewport.localToGlobal(Offset.zero).dy;
      if (_showStickyTitle != show) {
        setState(() => _showStickyTitle = show);
      }
    });
  }

  Widget _line(String label, String value, {Key? key}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(label, style: Theme.of(context).textTheme.bodyMedium),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            value,
            key: key,
            textAlign: TextAlign.end,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final menu = widget.menu;
    final name = menu?['menuName'] as String?;
    final active = menu?['state'] == 'active';

    void select(String action) => Navigator.pop(context, (action, _portions));

    return Scaffold(
      key: const ValueKey('workspace-menu-details'),
      backgroundColor: colors.surface,
      appBar: AppBar(
        toolbarHeight: 48,
        leading: const BackButton(),
        actionsPadding: const EdgeInsetsDirectional.only(end: AppSpacing.sm),
        centerTitle: false,
        title: _showStickyTitle && name != null
            ? Text(
                name,
                key: const ValueKey('menu-details-sticky-title'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium,
              )
            : Text(_text('Menu Details', 'Butiran Menu')),
        actions: [
          if (widget.manage)
            MenuAnchor(
              style: MenuStyle(
                alignment: AlignmentDirectional.bottomEnd,
                backgroundColor: WidgetStatePropertyAll(colors.surface),
                elevation: const WidgetStatePropertyAll(2),
                shape: WidgetStatePropertyAll(
                  RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.control),
                    side: BorderSide(color: colors.outlineVariant),
                  ),
                ),
              ),
              menuChildren: [
                if (active)
                  MenuItemButton(
                    onPressed: () => select('edit'),
                    child: Text(_text('Edit Menu', 'Edit Menu')),
                  ),
                MenuItemButton(
                  onPressed: () => select('lifecycle'),
                  child: Text(
                    active
                        ? _text('Deactivate', 'Nyahaktifkan')
                        : _text('Activate', 'Aktifkan'),
                  ),
                ),
              ],
              builder: (context, controller, _) => IconButton(
                key: const ValueKey('menu-details-management'),
                tooltip: _text('Manage Menu', 'Urus Menu'),
                onPressed: () {
                  if (controller.isOpen) {
                    controller.close();
                  } else {
                    controller.open();
                  }
                },
                icon: const Icon(Icons.more_vert),
              ),
            ),
        ],
      ),
      body: menu == null
          ? Center(
              child: Text(_text('Menu unavailable.', 'Menu tidak tersedia.')),
            )
          : SafeArea(
              bottom: false,
              child: NotificationListener<ScrollMetricsNotification>(
                onNotification: (_) {
                  _measureTitle();
                  return false;
                },
                child: NotificationListener<ScrollNotification>(
                  onNotification: (notice) {
                    if (notice is ScrollUpdateNotification) _measureTitle();
                    return false;
                  },
                  child: SingleChildScrollView(
                    key: _viewportKey,
                    child: Center(
                      child: AdaptivePageWidth(
                        portraitMaxWidth: 600,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.lg,
                            AppSpacing.sm,
                            AppSpacing.lg,
                            AppSpacing.lg,
                          ),
                          child: _content(menu, name!, active),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
      bottomNavigationBar: menu == null
          ? null
          : _footer(menu, active ? () => select('prepare') : null),
    );
  }

  Widget _footer(BusinessJson menu, VoidCallback? prepare) {
    final theme = Theme.of(context);
    if (prepare == null) return const SizedBox.shrink();
    final colors = theme.colorScheme;
    final actionStyle = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size(0, 48)),
      fixedSize: MediaQuery.textScalerOf(context).scale(14) <= 16.8
          ? const WidgetStatePropertyAll(Size(double.infinity, 48))
          : null,
      visualDensity: VisualDensity.standard,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      side: WidgetStatePropertyAll(BorderSide(color: colors.primary)),
      textStyle: WidgetStatePropertyAll(theme.textTheme.labelLarge),
      elevation: const WidgetStatePropertyAll(0),
    );
    final revenue = menu['sellingPriceBasis'] == 'per_serving'
        ? (menu['sellingPriceSen'] as int) * _portions
        : null;
    return Material(
      key: const ValueKey('menu-details-footer'),
      color: theme.colorScheme.surface,
      child: SafeArea(
        top: false,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: theme.colorScheme.outlineVariant),
            ),
          ),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.xs,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          _text(
                            'Estimated batch revenue: ${revenue == null ? '?' : businessMoneyLabel(revenue)}',
                            'Anggaran hasil kelompok: ${revenue == null ? '?' : businessMoneyLabel(revenue)}',
                          ),
                          style: theme.textTheme.bodySmall,
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: _text(
                                'Decrease servings',
                                'Kurangkan hidangan',
                              ),
                              onPressed: _portions > 1
                                  ? () => setState(() => _portions--)
                                  : null,
                              iconSize: 20,
                              constraints: const BoxConstraints(
                                minWidth: 48,
                                minHeight: 48,
                              ),
                              icon: const Icon(Icons.remove),
                            ),
                            Flexible(child: Text(_servingsLabel(_portions))),
                            IconButton(
                              tooltip: _text(
                                'Increase servings',
                                'Tambah hidangan',
                              ),
                              onPressed: _portions < 20
                                  ? () => setState(() => _portions++)
                                  : null,
                              iconSize: 20,
                              constraints: const BoxConstraints(
                                minWidth: 48,
                                minHeight: 48,
                              ),
                              icon: const Icon(Icons.add),
                            ),
                          ],
                        ),
                      ],
                    ),
                    if (widget.sell == null)
                      FilledButton(
                        style: actionStyle.copyWith(
                          backgroundColor: WidgetStatePropertyAll(
                            colors.primary,
                          ),
                          foregroundColor: WidgetStatePropertyAll(
                            colors.onPrimary,
                          ),
                        ),
                        onPressed: prepare,
                        child: Text(
                          _text(
                            'Check Stock & Prepare',
                            'Semak Stok & Sediakan',
                          ),
                          textAlign: TextAlign.center,
                        ),
                      )
                    else
                      Table(
                        defaultVerticalAlignment:
                            TableCellVerticalAlignment.intrinsicHeight,
                        columnWidths: const {1: FixedColumnWidth(8)},
                        children: [
                          TableRow(
                            children: [
                              OutlinedButton(
                                style: actionStyle.copyWith(
                                  foregroundColor: WidgetStatePropertyAll(
                                    colors.primary,
                                  ),
                                  backgroundColor: WidgetStatePropertyAll(
                                    colors.surface,
                                  ),
                                ),
                                onPressed: prepare,
                                child: Text(
                                  _text('Prepare Menu', 'Sediakan Menu'),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                              const SizedBox(width: 8),
                              FilledButton(
                                style: actionStyle.copyWith(
                                  backgroundColor: WidgetStatePropertyAll(
                                    colors.primary,
                                  ),
                                  foregroundColor: WidgetStatePropertyAll(
                                    colors.onPrimary,
                                  ),
                                ),
                                onPressed: () => widget.sell!(_portions),
                                child: Text(
                                  _text('Sell Menu', 'Jual Menu'),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _servingsLabel(int count) =>
      '$count ${_text(count == 1 ? 'serving' : 'servings', 'hidangan')}';

  Widget _content(BusinessJson menu, String name, bool active) {
    final text = Theme.of(context).textTheme;
    final servings = menu['servingYield'] as int;
    final ingredients = widget.ingredients(_portions);
    final priceBasis = menu['sellingPriceBasis'] == 'per_serving'
        ? _text('Per serving', 'Setiap hidangan')
        : _text('Unspecified basis', 'Asas belum ditetapkan');
    final ready = ingredients.every(
      (ingredient) => ingredient.status == RecipeAvailability.available,
    );
    final readiness = !active
        ? _text('Inactive', 'Tidak aktif')
        : !widget.hasStock
        ? _text('Stock unavailable', 'Stok tidak tersedia')
        : ready
        ? _text('Batch ready', 'Kelompok sedia')
        : _text('Check stock', 'Semak stok');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: ClipRRect(
            key: const ValueKey('menu-details-photo'),
            borderRadius: BorderRadius.circular(12),
            child: _WorkspaceMenuPhoto(
              service: widget.service,
              menuId: menu['menuId'] as String,
              photoVersion: menu['hasCustomPhoto'] == true
                  ? menu['photoVersion'] as int
                  : null,
              size: 72,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          name,
          key: _titleKey,
          textAlign: TextAlign.center,
          style: text.titleLarge,
        ),
        if (workspaceMenuClassifications[menu['classificationId']] ??
                (switch (menu['categoryId']) {
                  'food' => _text('Food', 'Makanan'),
                  'beverage' => _text('Beverage', 'Minuman'),
                  _ => null,
                })
            case final category?)
          Text(category, textAlign: TextAlign.center, style: text.bodySmall),
        Text(
          '${businessMoneyLabel(menu['sellingPriceSen'] as int)} / $priceBasis',
          textAlign: TextAlign.center,
          style: text.titleMedium?.copyWith(
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        const Divider(height: 1, thickness: 1),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            Expanded(
              child: Text(
                _text('Ingredients per serving', 'Bahan setiap hidangan'),
                style: text.titleMedium,
              ),
            ),
            if (ingredients.length > 3)
              Flexible(
                child: TextButton(
                  onPressed: () => setState(
                    () => _showAllIngredients = !_showAllIngredients,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          _showAllIngredients
                              ? _text('Show fewer', 'Tunjukkan kurang')
                              : _text(
                                  'View all ingredients',
                                  'Lihat semua bahan',
                                ),
                        ),
                      ),
                      Icon(
                        _showAllIngredients
                            ? Icons.expand_less
                            : Icons.chevron_right,
                        size: 16,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        LayoutBuilder(
          builder: (context, bounds) {
            const gap = AppSpacing.sm;
            final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
            final minWidth = 88 * math.max(1.0, scale);
            final columns = ((bounds.maxWidth + gap) / (minWidth + gap))
                .floor()
                .clamp(1, 3);
            final width = (bounds.maxWidth - (columns - 1) * gap) / columns;
            return Wrap(
              key: const ValueKey('menu-details-ingredients'),
              spacing: gap,
              runSpacing: AppSpacing.sm,
              children: [
                for (final row
                    in _showAllIngredients ? ingredients : ingredients.take(3))
                  SizedBox(
                    width: width.floorToDouble(),
                    child: _MenuIngredientTile(
                      view: row,
                      catalog: widget.catalog,
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: AppSpacing.xs),
        const Divider(height: 1, thickness: 1),
        const SizedBox(height: AppSpacing.sm),
        Text(_text('Menu Overview', 'Ringkasan Menu'), style: text.titleMedium),
        const SizedBox(height: AppSpacing.xs),
        DecoratedBox(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            child: Column(
              children: [
                _line(
                  _text('Serving yield', 'Hasil hidangan'),
                  _servingsLabel(servings),
                ),
                _line(
                  _text('Selected preparation', 'Penyediaan dipilih'),
                  _servingsLabel(_portions),
                ),
                _line(
                  _text('Batch readiness', 'Kesediaan kelompok'),
                  readiness,
                  key: const ValueKey('menu-details-readiness'),
                ),
              ],
            ),
          ),
        ),
        if (widget.owner) _costEstimates(menu, _portions, ingredients),
      ],
    );
  }

  Widget _costEstimates(
    BusinessJson menu,
    int servings,
    List<_MenuIngredientView> ingredients,
  ) {
    return FutureBuilder<Map<String, IngredientPurchaseCost>>(
      future: widget.costs,
      builder: (context, snapshot) {
        final rates = snapshot.data ?? const {};
        final requirements = menu['ingredientRequirements'] as List;
        final units = {
          for (final ingredient in ingredients)
            if (ingredient.item case final item?) item.id: item.unit,
        };
        final cost = estimateMenuIngredientCost(
          requirements: requirements.map((raw) {
            final row = businessObject(raw);
            final id = row['itemId'] as String;
            return (
              itemId: id,
              unit: row['unit'] as String,
              quantity: row['quantity'] as String,
              stockUnit: units[id],
            );
          }),
          rates: rates,
          yield: servings,
        );
        final price = menu['sellingPriceBasis'] == 'per_serving'
            ? menu['sellingPriceSen'] as int
            : null;
        final revenue = price == null ? null : price * servings;
        final profit = revenue == null || cost == null
            ? null
            : revenue - cost.batchSen;
        final margin = revenue == null || profit == null
            ? null
            : menuGrossMarginLabel(profit, revenue);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Divider(height: 16, thickness: 1),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                Text(
                  _text('Menu costing', 'Kos Menu'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(
                  _text(
                    'For ${_servingsLabel(servings)}',
                    'Untuk ${_servingsLabel(servings)}',
                  ),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            DecoratedBox(
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Table(
                  defaultVerticalAlignment: TableCellVerticalAlignment.bottom,
                  children: [
                    TableRow(
                      children: [
                        for (final label in [
                          _text('Ingredient Cost', 'Kos Bahan'),
                          _text('Estimated Profit', 'Anggaran Untung'),
                          _text('Estimated Margin', 'Anggaran Margin'),
                        ])
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Text(
                              label,
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                      ],
                    ),
                    TableRow(
                      children: [
                        for (final value in [
                          cost == null
                              ? '?'
                              : businessMoneyLabel(cost.batchSen),
                          profit == null ? '?' : businessMoneyLabel(profit),
                          margin ?? '?',
                        ])
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Text(
                              value,
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.labelLarge,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            if (cost == null &&
                snapshot.connectionState != ConnectionState.waiting)
              Text(
                _text(
                  'Complete ingredient purchase information in Edit Item to view menu costing.',
                  'Lengkapkan maklumat pembelian bahan dalam Edit Item untuk melihat kos menu.',
                ),
              ),
          ],
        );
      },
    );
  }
}

class _MenuIngredientView {
  final InventoryItem? item;
  final String quantity;
  final RecipeAvailability status;

  final String? requiredQuantity;

  const _MenuIngredientView(
    this.item,
    this.quantity,
    this.status,
    this.requiredQuantity,
  );
}

class _MenuIngredientTile extends StatelessWidget {
  final _MenuIngredientView view;
  final Future<InventoryCatalog> catalog;

  const _MenuIngredientTile({required this.view, required this.catalog});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    ms(String en, String my) =>
        Localizations.localeOf(context).languageCode == 'ms' ? my : en;
    final item = view.item;
    final ok = view.status == RecipeAvailability.available;
    final label = switch (view.status) {
      RecipeAvailability.available => ms('Available', 'Tersedia'),
      RecipeAvailability.insufficient => ms('Low stock', 'Stok tidak cukup'),
      RecipeAvailability.missing => ms('Unavailable', 'Tidak tersedia'),
      RecipeAvailability.expired => ms('Expired', 'Telah luput'),
      RecipeAvailability.unsupported => ms('Check unit', 'Semak unit'),
      RecipeAvailability.unknown => ms('Unverified', 'Belum disahkan'),
    };
    final name =
        item?.name ?? ms('Unavailable ingredient', 'Bahan tidak tersedia');
    return Semantics(
      label: [
        name,
        view.quantity,
        if (view.requiredQuantity case final requiredQuantity?)
          ms('Required: $requiredQuantity', 'Perlu: $requiredQuantity'),
        label,
      ].join(', '),
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 40,
            height: 40,
            child: FutureBuilder<InventoryCatalog>(
              future: catalog,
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
                  fallback: Icon(
                    inventoryCategoryIcon(item?.category ?? ''),
                    size: 19,
                    color: colors.onSurfaceVariant,
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            name,
            textAlign: TextAlign.center,
            style: theme.textTheme.labelLarge,
          ),
          Text(
            view.quantity,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
          if (view.requiredQuantity case final requiredQuantity?)
            Text(
              ms('Required: $requiredQuantity', 'Perlu: $requiredQuantity'),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
          Text(
            label,
            textAlign: TextAlign.center,
            style: theme.textTheme.labelSmall?.copyWith(
              color: ok ? colors.primary : colors.error,
            ),
          ),
        ],
      ),
    );
  }
}

class _WorkspaceMenuEditor extends StatefulWidget {
  final BusinessJson? menu;
  final Stream<List<InventoryItem>> ingredients;
  final WorkspaceSession authority;
  final bool Function() isCurrent;
  final Listenable? menuChanges;
  final WorkspaceMenuCoordinator? photoCoordinator;
  final VoidCallback? onPhotoChanged;
  final SecureAiService? ai;
  final Future<void> Function()? registerIngredient;
  final SecureAiRecipe? suggestion;
  final Future<Map<String, IngredientPurchaseCost>> Function(Iterable<String>)?
  readPurchaseCosts;

  final Future<BusinessJson> Function(BusinessJson) submit;

  static Future<bool?> open(
    BuildContext context, {
    required BusinessJson? menu,
    required Future<BusinessJson> Function(BusinessJson) submit,
    required Stream<List<InventoryItem>> ingredients,
    required WorkspaceSession authority,
    required bool Function() isCurrent,
    Listenable? menuChanges,
    WorkspaceMenuCoordinator? photoCoordinator,
    VoidCallback? onPhotoChanged,
    SecureAiService? ai,
    Future<void> Function()? registerIngredient,
    SecureAiRecipe? suggestion,
    Future<Map<String, IngredientPurchaseCost>> Function(Iterable<String>)?
    readPurchaseCosts,
  }) => Navigator.of(context).push<bool>(
    MaterialPageRoute(
      builder: (_) => _WorkspaceMenuEditor(
        submit: submit,
        menu: menu,
        ingredients: ingredients,
        authority: authority,
        isCurrent: isCurrent,
        menuChanges: menuChanges,
        photoCoordinator: photoCoordinator,
        onPhotoChanged: onPhotoChanged,
        ai: ai,
        registerIngredient: registerIngredient,
        suggestion: suggestion,
        readPurchaseCosts: readPurchaseCosts,
      ),
    ),
  );

  const _WorkspaceMenuEditor({
    required this.menu,
    required this.submit,
    required this.ingredients,
    required this.authority,
    required this.isCurrent,
    this.menuChanges,
    this.photoCoordinator,
    this.onPhotoChanged,
    this.ai,
    this.registerIngredient,
    this.suggestion,
    this.readPurchaseCosts,
  });

  @override
  State<_WorkspaceMenuEditor> createState() => _WorkspaceMenuEditorState();
}

class _WorkspaceMenuEditorState extends State<_WorkspaceMenuEditor> {
  final _form = GlobalKey<FormState>();

  late final TextEditingController _name;
  late final TextEditingController _price;
  late final TextEditingController _yield;
  String? _categoryId;
  String? _classificationId;
  bool _categoryEdited = false;
  bool _pricePerServing = false;

  final Map<String, TextEditingController> _quantities = {};
  final Map<String, String> _units = {};

  String? _error;
  bool _saving = false;
  bool _photoBusy = false;
  bool _photoReady = false;
  bool _photoPending = false;
  bool _hasPhoto = false;
  int _photoVersion = 0;
  String? _photoMessage;
  Map<String, InventoryItem> _currentStock = const {};
  final _missing = <({String name, num quantity, String unit})>[];
  final _resolvedMissing = <String, String>{};
  final _excludedIds = <String>{};
  final _excludedMissing = <String>{};
  bool _matchBusy = false;
  bool _ingredientsAutoFilled = false;
  bool _addingIngredient = false;
  String _ingredientQuery = '';
  final _costRequests = <String, Future<IngredientPurchaseCost?>>{};
  List<String> _costSelection = const [];
  Future<List<(String, IngredientPurchaseCost?)>>? _draftRates;
  String? get _pendingName => widget.ai?.pendingMenuName(widget.authority);

  bool _compatibleUnits(String inventoryUnit, String proposedUnit) =>
      InventoryQuantityCodec.baseUnit(inventoryUnit) ==
      InventoryQuantityCodec.baseUnit(proposedUnit);

  bool _missingNeedsLink(
    ({String name, num quantity, String unit}) row,
    Map<String, InventoryItem> stock,
  ) {
    final id = _resolvedMissing[row.name];
    final item = stock[id];
    return item == null ||
        !_compatibleUnits(item.unit, row.unit) ||
        !_quantities.containsKey(id);
  }

  bool _unresolved(Map<String, InventoryItem> stock) => _missing.any(
    (row) =>
        !_excludedMissing.contains(row.name) && _missingNeedsLink(row, stock),
  );

  bool _canLinkMissing(String name, String unit, InventoryItem item) {
    if (!_compatibleUnits(item.unit, unit) ||
        _excludedIds.contains(item.id) ||
        _resolvedMissing.entries.any(
          (entry) => entry.key != name && entry.value == item.id,
        )) {
      return false;
    }
    final draftUnit = _units[item.id];
    return draftUnit == null
        ? _quantities.length < 10
        : _compatibleUnits(item.unit, draftUnit);
  }

  String _text(String en, String ms) =>
      Localizations.localeOf(context).languageCode == 'ms' ? ms : en;

  @override
  void initState() {
    super.initState();

    final menu = widget.menu;
    _hasPhoto = menu?['hasCustomPhoto'] == true;
    _photoVersion = menu?['photoVersion'] as int? ?? 0;
    if (menu != null && widget.photoCoordinator != null) {
      unawaited(_loadPhotoStatus());
    }
    _categoryId = menu?['categoryId'] as String?;
    _classificationId = menu?['classificationId'] as String?;
    _pricePerServing =
        menu == null || menu['sellingPriceBasis'] == 'per_serving';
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
      text: menu == null ? '' : businessMoneyLabel(price).substring(3),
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
    try {
      InventoryQuantityCodec.recipeRequirementBase(value, unit, 20);
      return true;
    } on FormatException {
      return false;
    }
  }

  void _nameChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _autoFillIngredients() async {
    final ai = widget.ai;
    if (_matchBusy || !widget.isCurrent() || ai == null) return;
    final draftName = _name.text.trim();
    final requestName = _pendingName ?? draftName;
    if (draftName.isNotEmpty && draftName != requestName) {
      setState(
        () => _error = _text(
          'Ingredients are still pending for "$requestName". Use that menu name.',
          'Bahan untuk "$requestName" masih tertunda. Gunakan nama menu itu.',
        ),
      );
      return;
    }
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
        if (!_validQuantity(item.quantityLabel, item.unit)) {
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
        _excludedIds.clear();
        _excludedMissing.clear();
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
                'Ingredients are still pending. Check your connection and try again later.',
                'Bahan masih tertunda. Semak sambungan anda dan cuba lagi kemudian.',
              )
            : reason == 'quota-exhausted'
            ? _text(
                'Workspace AI quota reached.',
                'Kuota AI ruang kerja dicapai.',
              )
            : reason == 'unavailable'
            ? _text(
                'The previous match ended. You can try again.',
                'Padanan terdahulu telah tamat. Anda boleh cuba semula.',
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

  Widget _photoSection() {
    final theme = Theme.of(context);
    final service = widget.photoCoordinator?.service;
    final menuId = widget.menu?['menuId'] as String?;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _text('Menu Photo', 'Gambar Menu'),
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            _WorkspaceMenuPhoto(
              key: ValueKey((menuId, _photoVersion)),
              service: service,
              menuId: menuId,
              photoVersion: _hasPhoto ? _photoVersion : null,
              size: 48,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: menuId == null
                  ? Text(
                      _text(
                        'Save the Menu first to add a photo.',
                        'Simpan Menu dahulu untuk menambah gambar.',
                      ),
                    )
                  : Wrap(
                      children: [
                        if (_photoPending)
                          TextButton(
                            onPressed: _photoBusy || _saving
                                ? null
                                : () => _changePhoto(reconcile: true),
                            child: Text(
                              _text(
                                'Check photo status',
                                'Semak status gambar',
                              ),
                            ),
                          )
                        else ...[
                          TextButton(
                            onPressed: _photoReady && !_photoBusy && !_saving
                                ? () => _changePhoto()
                                : null,
                            child: Text(
                              _hasPhoto
                                  ? _text('Replace photo', 'Gantikan gambar')
                                  : _text('Add photo', 'Tambah gambar'),
                            ),
                          ),
                          if (_hasPhoto)
                            TextButton(
                              onPressed: _photoReady && !_photoBusy && !_saving
                                  ? () => _changePhoto(remove: true)
                                  : null,
                              child: Text(
                                _text('Remove photo', 'Buang gambar'),
                              ),
                            ),
                        ],
                      ],
                    ),
            ),
          ],
        ),
        if (_photoBusy) const LinearProgressIndicator(),
        if (_photoMessage case final message?)
          Text(message, style: theme.textTheme.bodySmall),
      ],
    );
  }

  Future<void> _loadPhotoStatus() async {
    try {
      final pending = await widget.photoCoordinator!.hasPendingPhoto();
      if (!mounted || !widget.isCurrent()) return;
      setState(() {
        _photoPending = pending;
        _photoReady = true;
      });
    } catch (_) {
      if (!mounted || !widget.isCurrent()) return;
      setState(
        () => _photoMessage = _text(
          'Photo status unavailable. Reopen this Menu to try again.',
          'Status gambar tidak tersedia. Buka semula Menu ini untuk mencuba lagi.',
        ),
      );
    }
  }

  Future<void> _changePhoto({
    bool remove = false,
    bool reconcile = false,
  }) async {
    final coordinator = widget.photoCoordinator;
    final menu = widget.menu;
    if (_photoBusy ||
        _saving ||
        !_photoReady ||
        coordinator == null ||
        menu == null ||
        !widget.isCurrent()) {
      return;
    }
    setState(() {
      _photoBusy = true;
      _photoMessage = null;
    });
    try {
      final thumbnail = remove || reconcile
          ? null
          : await pickProfilePhoto(menuThumbnail: true);
      if (!mounted ||
          !widget.isCurrent() ||
          (!remove && !reconcile && thumbnail == null)) {
        return;
      }
      final receipt = reconcile
          ? await coordinator.reconcilePhoto()
          : await coordinator.mutatePhoto(
              menuId: menu['menuId'] as String,
              expectedVersion: menu['version'] as int,
              photoVersion: _photoVersion,
              thumbnail: thumbnail,
            );
      if (!mounted || !widget.isCurrent()) return;
      final committed = receipt?['status'] == 'committed';
      if (committed) widget.onPhotoChanged?.call();
      setState(() {
        if (committed && receipt!['menuId'] == menu['menuId']) {
          _photoVersion = receipt['photoVersion'] as int;
          _hasPhoto = receipt['hasCustomPhoto'] as bool;
        }
        _photoPending = false;
        _photoMessage = committed
            ? _text('Photo change confirmed.', 'Perubahan gambar disahkan.')
            : _text(
                'No photo change was saved.',
                'Tiada perubahan gambar disimpan.',
              );
      });
    } catch (error) {
      var pending = true;
      try {
        pending = await coordinator.hasPendingPhoto();
      } catch (_) {
        // An unreadable journal cannot establish that another write is safe.
      }
      if (!mounted || !widget.isCurrent()) return;
      final stale =
          error is BusinessInsightsFailure &&
          error.code == 'failed-precondition';
      if (stale) widget.onPhotoChanged?.call();
      setState(() {
        _photoPending = pending;
        _photoReady = !stale;
        _photoMessage = pending
            ? _text(
                'Photo outcome is pending. Check photo status.',
                'Keputusan gambar belum diketahui. Semak status gambar.',
              )
            : stale
            ? _text(
                'Menu or photo changed. Reopen this Menu.',
                'Menu atau gambar telah berubah. Buka semula Menu ini.',
              )
            : _text(
                'Photo could not be changed. Try again.',
                'Gambar tidak dapat diubah. Cuba lagi.',
              );
      });
    } finally {
      if (mounted) setState(() => _photoBusy = false);
    }
  }

  Widget _matchSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextButton(
          onPressed:
              !_matchBusy &&
                  widget.ai?.canMatchMenu(widget.authority) == true &&
                  (_pendingName != null || _name.text.trim().isNotEmpty)
              ? _autoFillIngredients
              : null,
          child: Text(
            _matchBusy
                ? _text('Finding ingredients...', 'Mencari bahan...')
                : _text('Find Match', 'Cari Padanan'),
          ),
        ),
        if (_matchBusy)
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
            style: Theme.of(context).textTheme.bodySmall,
          ),
      ],
    );
  }

  void _toggleSelection(Set<String> excluded, String key) {
    setState(() {
      if (!excluded.remove(key)) excluded.add(key);
    });
  }

  Widget _selectionCheckbox({
    required bool selected,
    required String label,
    required VoidCallback toggle,
  }) => Tooltip(
    message: '${_text('Include ingredient', 'Sertakan bahan')}: $label',
    child: Checkbox(
      value: selected,
      onChanged: _saving || _matchBusy || !widget.isCurrent()
          ? null
          : (_) => toggle(),
    ),
  );

  String? _draftAvailability(String id, Map<String, InventoryItem>? stock) {
    if (_excludedIds.contains(id)) return _text('Deselected', 'Tidak dipilih');
    final quantity = num.tryParse(_quantities[id]!.text.trim());
    final yieldCount = int.tryParse(_yield.text.trim());
    final unit = _units[id]!;
    if (quantity == null ||
        quantity > 1000000 ||
        yieldCount == null ||
        !_validQuantity(_quantities[id]!.text.trim(), unit)) {
      return null;
    }
    final SavedRecipeIngredient ingredient;
    try {
      ingredient = SavedRecipeIngredient.parse({
        'itemId': id,
        'quantity': quantity,
        'unit': unit,
      });
    } on FormatException {
      return _text('Stock unavailable', 'Stok tidak tersedia');
    }
    final row = checkRecipeStock(
      ingredient,
      stock,
      DateTime.now(),
      portions: yieldCount,
      allowUnitNormalization: true,
    );
    return switch (row.status) {
      RecipeAvailability.available => _text('Available', 'Tersedia'),
      RecipeAvailability.missing => _text(
        'Missing inventory record',
        'Rekod inventori tiada',
      ),
      RecipeAvailability.insufficient => _text(
        'Restock ${row.shortage} for this batch',
        'Tambah stok ${row.shortage} untuk kelompok ini',
      ),
      RecipeAvailability.expired => _text('Stock expired', 'Stok tamat tempoh'),
      _ => _text('Stock unavailable', 'Stok tidak tersedia'),
    };
  }

  void _removeIngredients(Iterable<String> ids, {bool all = false}) {
    final removed = <TextEditingController>[];
    setState(() {
      for (final id in ids.toList()) {
        if (_quantities.remove(id) case final controller?) {
          removed.add(controller);
        }
        _units.remove(id);
        _excludedIds.remove(id);
        _resolvedMissing.removeWhere((_, linked) => linked == id);
      }
      if (all) {
        _missing.clear();
        _excludedMissing.clear();
        _addingIngredient = false;
        _ingredientQuery = '';
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final controller in removed) {
        controller.dispose();
      }
    });
  }

  Future<void> _clearIngredients() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_text('Clear all ingredients?', 'Buang semua bahan?')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(_text('Cancel', 'Batal')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(_text('Clear All', 'Buang Semua')),
          ),
        ],
      ),
    );
    if (confirmed == true &&
        mounted &&
        widget.isCurrent() &&
        !_saving &&
        !_matchBusy) {
      _removeIngredients(_quantities.keys, all: true);
    }
  }

  Widget _ingredientPicker(Map<String, InventoryItem> stock) {
    return Row(
      children: [
        Expanded(
          child: Autocomplete<InventoryItem>(
            displayStringForOption: (item) => item.name,
            optionsBuilder: (value) {
              final query = value.text.trim().toLowerCase();
              if (query.isEmpty) return const Iterable<InventoryItem>.empty();
              return stock.values
                  .where(
                    (item) =>
                        !_quantities.containsKey(item.id) &&
                        item.name.toLowerCase().contains(query),
                  )
                  .take(20);
            },
            fieldViewBuilder: (context, controller, focusNode, submit) =>
                TextFormField(
                  controller: controller,
                  focusNode: focusNode,
                  autofocus: true,
                  onChanged: (value) =>
                      setState(() => _ingredientQuery = value),
                  onFieldSubmitted: (_) => submit(),
                  decoration: InputDecoration(
                    labelText: _text('Search ingredients', 'Cari bahan'),
                    isDense: true,
                  ),
                ),
            onSelected: (option) {
              final item = _currentStock[option.id];
              if (!widget.isCurrent() ||
                  _saving ||
                  _matchBusy ||
                  item == null ||
                  _quantities.containsKey(option.id) ||
                  _quantities.length >= 10) {
                return;
              }
              setState(() {
                _quantities[item.id] = TextEditingController();
                _units[item.id] = item.unit;
                _ingredientQuery = '';
                _addingIngredient = false;
              });
            },
          ),
        ),
        IconButton(
          tooltip: _text('Discard ingredient search', 'Buang carian bahan'),
          onPressed: () => setState(() {
            _ingredientQuery = '';
            _addingIngredient = false;
          }),
          icon: const Icon(Icons.close),
        ),
      ],
    );
  }

  Widget _draftCosting(Map<String, InventoryItem> stock) {
    final read = widget.readPurchaseCosts;
    if (!widget.authority.isActive ||
        !widget.authority.isOwner ||
        read == null) {
      return const SizedBox.shrink();
    }
    final selected = _quantities.keys
        .where((id) => !_excludedIds.contains(id))
        .toList();
    final missingRates = selected
        .where((id) => stock.containsKey(id) && !_costRequests.containsKey(id))
        .toList();
    if (missingRates.isNotEmpty) {
      final batch = Future(() async {
        if (!mounted || !widget.isCurrent() || !widget.authority.isOwner) {
          return const <String, IngredientPurchaseCost>{};
        }
        try {
          return await read(missingRates);
        } catch (_) {
          return const <String, IngredientPurchaseCost>{};
        }
      });
      for (final id in missingRates) {
        _costRequests[id] = batch.then((rates) => rates[id]);
      }
    }
    final quantity = int.tryParse(_yield.text.trim()) ?? 0;
    final price = _priceError(_price.text) == null && _pricePerServing
        ? businessMoneySen(_price.text)
        : null;
    if (missingRates.isNotEmpty ||
        selected.length != _costSelection.length ||
        !selected.every(_costSelection.contains)) {
      _costSelection = selected;
      _draftRates = Future.wait(
        selected.map((id) async => (id, await _costRequests[id])),
      );
    }
    return FutureBuilder(
      future: _draftRates,
      builder: (context, snapshot) {
        final rates = {
          for (final row
              in snapshot.data ?? const <(String, IngredientPurchaseCost?)>[])
            row.$1: ?row.$2,
        };
        final cost = _ingredientQuery.trim().isNotEmpty || _unresolved(stock)
            ? null
            : estimateMenuIngredientCost(
                requirements: selected.map(
                  (id) => (
                    itemId: id,
                    quantity: _quantities[id]!.text.trim(),
                    unit: _units[id]!,
                    stockUnit: stock[id]?.unit,
                  ),
                ),
                rates: rates,
                yield: quantity,
              );
        final revenue = price == null ? null : price * quantity;
        final profit = revenue == null || cost == null
            ? null
            : revenue - cost.batchSen;
        final margin = profit == null || revenue == null
            ? null
            : menuGrossMarginLabel(profit, revenue);
        final text = Theme.of(context).textTheme;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(_text('Menu Costing', 'Kos Menu'), style: text.titleMedium),
            const SizedBox(height: 4),
            Table(
              defaultVerticalAlignment: TableCellVerticalAlignment.bottom,
              children: [
                TableRow(
                  children: [
                    for (final label in [
                      _text('Ingredient Cost', 'Kos Bahan'),
                      _text('Est. Profit', 'Anggaran Untung'),
                      _text('Est. Margin', 'Anggaran Margin'),
                    ])
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Text(
                          label,
                          textAlign: TextAlign.center,
                          style: text.bodySmall,
                        ),
                      ),
                  ],
                ),
                TableRow(
                  children: [
                    for (final value in [
                      cost == null ? '—' : businessMoneyLabel(cost.batchSen),
                      profit == null ? '—' : businessMoneyLabel(profit),
                      margin ?? '—',
                    ])
                      Text(
                        value,
                        textAlign: TextAlign.center,
                        style: text.labelLarge,
                      ),
                  ],
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  String? _priceError(String? value) {
    try {
      businessMoneySen(value ?? '');
      return null;
    } on FormatException {
      return _text(
        'Enter a price with up to two decimal places.',
        'Masukkan harga hingga dua tempat perpuluhan.',
      );
    }
  }

  String? _yieldError(String? value) {
    final yield = int.tryParse(value?.trim() ?? '');
    return yield != null && yield >= 1 && yield <= 20
        ? null
        : _text('Enter 1 to 20 servings.', 'Masukkan 1 hingga 20 hidangan.');
  }

  String? _saveDisabledReason(bool ready, Map<String, InventoryItem> stock) {
    if (_saving) return _text('Saving Menu...', 'Menyimpan Menu...');
    if (_photoBusy) {
      return _text(
        'Photo operation in progress.',
        'Operasi gambar sedang berjalan.',
      );
    }
    if (_matchBusy) return _text('Finding ingredients...', 'Mencari bahan...');
    if (!ready) {
      return _text(
        'Ingredient inventory must be available to save.',
        'Inventori bahan mesti tersedia untuk menyimpan.',
      );
    }
    if (_ingredientQuery.trim().isNotEmpty || _unresolved(stock)) {
      return _text(
        'Resolve or exclude missing ingredients before saving.',
        'Padankan atau kecualikan bahan yang tiada sebelum menyimpan.',
      );
    }
    if (_required(_name.text) != null) {
      return _text('Enter a menu name.', 'Masukkan nama menu.');
    }
    final fieldError = _priceError(_price.text) ?? _yieldError(_yield.text);
    if (fieldError != null) return fieldError;
    final selected = _quantities.entries.where(
      (row) => !_excludedIds.contains(row.key),
    );
    if (selected.isEmpty) {
      return _text(
        'Add at least one ingredient.',
        'Tambah sekurang-kurangnya satu bahan.',
      );
    }
    if (selected.length > 10) {
      return _text(
        'Use no more than 10 ingredients.',
        'Gunakan tidak lebih daripada 10 bahan.',
      );
    }
    for (final row in selected) {
      final item = stock[row.key];
      final unit = _units[row.key]!;
      if (item == null || !_compatibleUnits(item.unit, unit)) {
        return _text(
          'Replace any unavailable ingredient before saving.',
          'Gantikan bahan yang tidak tersedia sebelum menyimpan.',
        );
      }
      if (!_validQuantity(row.value.text.trim(), unit)) {
        return _text(
          'Enter a positive quantity valid for this unit.',
          'Masukkan kuantiti positif yang sah untuk unit ini.',
        );
      }
    }
    return null;
  }

  Future<void> _save(bool ready, Map<String, InventoryItem> stock) async {
    if (!widget.isCurrent() ||
        _saveDisabledReason(ready, stock) != null ||
        !_form.currentState!.validate()) {
      return;
    }

    final requirements = <BusinessJson>[];
    for (final entry in _quantities.entries) {
      if (_excludedIds.contains(entry.key)) continue;
      requirements.add({
        'itemId': entry.key,
        'unit': _units[entry.key]!,
        'quantity': entry.value.text.trim(),
      });
    }

    final configuration = <String, Object?>{
      'menuName': _name.text.trim(),
      'sellingPriceSen': businessMoneySen(_price.text),
      if (_categoryEdited || _categoryId != null) 'categoryId': _categoryId,
      if (_categoryEdited) 'classificationId': _classificationId,
      if (_pricePerServing) 'sellingPriceBasis': 'per_serving',
      'servingYield': int.parse(_yield.text.trim()),
      'savedRecipeId': widget.menu?['savedRecipeId'],
      'ingredientRequirements': requirements,
    };

    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (!mounted || !widget.isCurrent()) return;
      await widget.submit(configuration);
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        Navigator.pop(context, true);
      }
    } catch (error) {
      if (!mounted || !widget.isCurrent()) return;
      if (error is BusinessInsightsFailure && error.outcomeUnknown) {
        // Leave the draft through the existing pending-operation entry point.
        if (ModalRoute.of(context)?.isCurrent == true) {
          Navigator.pop(context, false);
        }
        return;
      }
      setState(
        () => _error = _text(
          'Menu could not be saved. Check the draft and try again.',
          'Menu tidak dapat disimpan. Semak draf dan cuba lagi.',
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final title = widget.menu == null
        ? _text('Add Menu', 'Tambah Menu')
        : _text('Edit Menu', 'Edit Menu');

    return ListenableBuilder(
      listenable: Listenable.merge([widget.authority, widget.menuChanges]),
      builder: (context, _) {
        if (!widget.isCurrent()) {
          return Scaffold(
            body: SafeArea(
              child: Column(
                children: [
                  AddItemHeader(title: title),
                  Text(_text('Menu unavailable.', 'Menu tidak tersedia.')),
                ],
              ),
            ),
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
            final saveDisabledReason = _saveDisabledReason(ready, stock);
            final editor = Center(
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppLayout.inventoryMaxWidth,
                ),
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.xs,
                    AppSpacing.lg,
                    AppSpacing.lg,
                  ),
                  child: Form(
                    key: _form,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _photoSection(),
                        const SizedBox(height: AppSpacing.sm),
                        TextFormField(
                          controller: _name,
                          maxLength: 120,
                          validator: _required,
                          decoration: InputDecoration(
                            labelText: _text('Menu Name', 'Nama Menu'),
                          ),
                        ),
                        _matchSection(),
                        const SizedBox(height: AppSpacing.md),
                        DropdownButtonFormField<String>(
                          key: const ValueKey('workspace-menu-category-field'),
                          initialValue: _classificationId ?? _categoryId ?? '',
                          decoration: InputDecoration(
                            labelText: _text('Menu category', 'Kategori menu'),
                          ),
                          items: [
                            const DropdownMenuItem(
                              value: '',
                              child: Text('Unclassified'),
                            ),
                            for (final entry
                                in workspaceMenuClassifications.entries)
                              DropdownMenuItem(
                                value: entry.key,
                                child: Text(entry.value),
                              ),
                            DropdownMenuItem(
                              value: 'food',
                              child: Text('Food'),
                            ),
                            DropdownMenuItem(
                              value: 'beverage',
                              child: Text('Beverage'),
                            ),
                          ],
                          onChanged: _saving
                              ? null
                              : (value) => setState(() {
                                  _categoryEdited = true;
                                  final broad =
                                      workspaceMenuClassificationCategory(
                                        value,
                                      );
                                  _classificationId = broad == null
                                      ? null
                                      : value;
                                  _categoryId =
                                      broad ?? (value == '' ? null : value);
                                }),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _price,
                                validator: _priceError,
                                onChanged: (_) => setState(() {}),
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                decoration: InputDecoration(
                                  labelText: _text(
                                    'Selling Price (RM)',
                                    'Harga Jualan (RM)',
                                  ),
                                  isDense: true,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextFormField(
                                controller: _yield,
                                onChanged: (_) => setState(() {}),
                                validator: _yieldError,
                                keyboardType: TextInputType.number,
                                decoration: InputDecoration(
                                  labelText: _text(
                                    'Serving Yield',
                                    'Jumlah Hidangan',
                                  ),
                                  isDense: true,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (widget.menu != null &&
                            widget.menu?['sellingPriceBasis'] != 'per_serving')
                          CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              _text(
                                'Confirm this price is per serving',
                                'Sahkan harga ini untuk setiap hidangan',
                              ),
                            ),
                            value: _pricePerServing,
                            onChanged: _saving
                                ? null
                                : (value) => setState(
                                    () => _pricePerServing = value == true,
                                  ),
                          ),
                        const SizedBox(height: AppSpacing.lg),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                _text(
                                  'Ingredients per serving',
                                  'Bahan setiap hidangan',
                                ),
                                style: theme.textTheme.titleMedium,
                              ),
                            ),
                            TextButton(
                              onPressed:
                                  ready &&
                                      !_matchBusy &&
                                      !_addingIngredient &&
                                      _quantities.length < 10
                                  ? () =>
                                        setState(() => _addingIngredient = true)
                                  : null,
                              child: Text(_text('+ Add', '+ Tambah')),
                            ),
                            IconButton(
                              tooltip: _text('Clear All', 'Buang Semua'),
                              onPressed:
                                  !_matchBusy &&
                                      (_quantities.isNotEmpty ||
                                          _missing.isNotEmpty ||
                                          _addingIngredient)
                                  ? _clearIngredients
                                  : null,
                              icon: const Icon(Icons.delete_outline),
                            ),
                          ],
                        ),
                        if (_addingIngredient) _ingredientPicker(stock),
                        const SizedBox(height: AppSpacing.xs),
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
                          if (_missingNeedsLink(row, stock))
                            DropdownButtonFormField<String>(
                              key: ValueKey(('missing', row.name)),
                              isExpanded: true,
                              decoration: InputDecoration(
                                prefixIcon: _selectionCheckbox(
                                  selected: !_excludedMissing.contains(
                                    row.name,
                                  ),
                                  label: row.name,
                                  toggle: () => _toggleSelection(
                                    _excludedMissing,
                                    row.name,
                                  ),
                                ),
                                labelText:
                                    '${_text('Missing', 'Tiada')}: ${row.name}',
                                helperText: [row.quantity, row.unit].join(' '),
                              ),
                              items: [
                                for (final item in stock.values)
                                  if (_canLinkMissing(row.name, row.unit, item))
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
                                      _excludedMissing.contains(row.name)
                                  ? null
                                  : (id) {
                                      if (id == null || !widget.isCurrent()) {
                                        return;
                                      }
                                      final item = stock[id];
                                      if (item == null ||
                                          !_canLinkMissing(
                                            row.name,
                                            row.unit,
                                            item,
                                          )) {
                                        return;
                                      }
                                      if (_quantities.containsKey(id)) {
                                        setState(() {
                                          _resolvedMissing[row.name] = id;
                                        });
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

                                      setState(() {
                                        _resolvedMissing[row.name] = id;
                                        _quantities[id] = TextEditingController(
                                          text: InventoryQuantityCodec.format(
                                            base,
                                            item.unit,
                                          ),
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
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Row(
                              children: [
                                _selectionCheckbox(
                                  selected: !_excludedIds.contains(entry.key),
                                  label:
                                      stock[entry.key]?.name ??
                                      _text('Ingredient', 'Bahan'),
                                  toggle: () =>
                                      _toggleSelection(_excludedIds, entry.key),
                                ),
                                Expanded(
                                  flex: 3,
                                  child: Text(
                                    stock[entry.key]?.name ??
                                        _text(
                                          'Unavailable ingredient',
                                          'Bahan tidak tersedia',
                                        ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  flex: 2,
                                  child: TextFormField(
                                    controller: entry.value,
                                    enabled: !_excludedIds.contains(entry.key),
                                    onChanged: (_) => setState(() {}),
                                    validator: (value) =>
                                        _excludedIds.contains(entry.key) ||
                                            _validQuantity(
                                              value?.trim() ?? '',
                                              _units[entry.key]!,
                                            )
                                        ? null
                                        : _text(
                                            'Invalid quantity',
                                            'Kuantiti tidak sah',
                                          ),
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    decoration: InputDecoration(
                                      labelText: _text('Quantity', 'Kuantiti'),
                                      isDense: true,
                                      helperText: _draftAvailability(
                                        entry.key,
                                        ready ? stock : null,
                                      ),
                                      helperMaxLines: 2,
                                    ),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsetsDirectional.only(
                                    start: 6,
                                  ),
                                  child: Text(
                                    _units[entry.key]!,
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ),
                                IconButton(
                                  tooltip: _text('Remove', 'Buang'),
                                  onPressed: _matchBusy
                                      ? null
                                      : () => _removeIngredients([entry.key]),
                                  icon: const Icon(Icons.close_rounded),
                                ),
                              ],
                            ),
                          ),
                        const SizedBox(height: AppSpacing.sm),
                        _draftCosting(ready ? stock : const {}),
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
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 48),
                              fixedSize:
                                  MediaQuery.textScalerOf(context).scale(14) <=
                                      16.8
                                  ? const Size(double.infinity, 48)
                                  : null,
                              visualDensity: VisualDensity.standard,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: saveDisabledReason == null
                                ? () => _save(ready, stock)
                                : null,
                            child: Text(
                              _saving
                                  ? _text('Saving Menu...', 'Menyimpan Menu...')
                                  : widget.menu == null
                                  ? _text('Save Menu', 'Simpan Menu')
                                  : _text('Save Changes', 'Simpan Perubahan'),
                            ),
                          ),
                        ),
                        if (saveDisabledReason != null && !_saving)
                          Text(
                            saveDisabledReason,
                            style: theme.textTheme.bodySmall,
                          ),
                        if (_saving) const LinearProgressIndicator(),
                      ],
                    ),
                  ),
                ),
              ),
            );
            return PopScope(
              canPop: !_saving && !_photoBusy,
              child: Scaffold(
                body: SafeArea(
                  child: Column(
                    children: [
                      ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: AppLayout.inventoryMaxWidth,
                        ),
                        child: AddItemHeader(title: title),
                      ),
                      Expanded(
                        child: AbsorbPointer(absorbing: _saving, child: editor),
                      ),
                    ],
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
  final BusinessInsightsService? service;
  final String? menuId;
  final int? photoVersion;
  final double size;
  final bool circular;

  const _WorkspaceMenuPhoto({
    super.key,
    this.service,
    this.menuId,
    this.photoVersion,
    required this.size,
    this.circular = false,
  });

  @override
  State<_WorkspaceMenuPhoto> createState() => _WorkspaceMenuPhotoState();
}

class _WorkspaceMenuPhotoState extends State<_WorkspaceMenuPhoto> {
  Uint8List? _bytes;
  int _request = 0;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant _WorkspaceMenuPhoto oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.service != widget.service ||
        oldWidget.menuId != widget.menuId ||
        oldWidget.photoVersion != widget.photoVersion) {
      _load();
    }
  }

  void _clear() {
    if (_bytes case final bytes?) unawaited(MemoryImage(bytes).evict());
    _bytes = null;
  }

  void _load() {
    final request = ++_request;
    final service = widget.service;
    final menuId = widget.menuId;
    final version = widget.photoVersion;
    _clear();
    _loading = service != null && menuId != null && version != null;
    if (service == null || menuId == null || version == null) return;
    final revision = service.workspace.authorityRevision;
    unawaited(() async {
      Uint8List? bytes;
      try {
        bytes = await service.readMenuPhoto(menuId, version);
        service.requireCurrent();
      } catch (_) {
        bytes = null;
      }
      if (!mounted ||
          request != _request ||
          revision != service.workspace.authorityRevision) {
        return;
      }
      setState(() {
        _bytes = bytes;
        _loading = false;
      });
    }());
  }

  @override
  void dispose() {
    _clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final placeholder = Center(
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
        borderRadius: BorderRadius.circular(
          widget.circular ? widget.size / 2 : AppRadius.card,
        ),
        border: widget.circular
            ? null
            : Border.all(color: colors.outlineVariant),
      ),
      child: _bytes != null
          ? Image.memory(
              _bytes!,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => placeholder,
            )
          : _loading
          ? Center(
              child: SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  semanticsLabel:
                      Localizations.localeOf(context).languageCode == 'ms'
                      ? 'Memuatkan gambar Menu'
                      : 'Loading Menu photo',
                ),
              ),
            )
          : placeholder,
    );
  }
}
