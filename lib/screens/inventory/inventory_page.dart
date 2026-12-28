import '../../services/secure_ai_service.dart';
import '../suggestions/workspace_recipe_details.dart';
import 'dart:async';
import '../suggestions/widgets_suggestions/discover_recipe_thumbnail.dart';
import '../../services/business_insights_service.dart';
import '../../repositories/workspace_activity_repository.dart';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart'
    show compute, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show MethodChannel, PlatformException;

import '../../core/animation/app_motion.dart';
import '../../core/theme/app_tokens.dart';
import '../../models/inventory_item.dart';
import '../../models/saved_recipe.dart';
import '../../logic/recipe_stock_preview.dart';
import '../../logic/dataset_preview.dart';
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
  final DatasetImportCoordinator? datasetImport;
  final WorkspaceInventoryTransport? menuCookNow;
  final SecureAiService? menuAi;
  final Listenable? menuCreated;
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
    this.datasetImport,
    this.menuCookNow,
    this.menuAi,
    this.menuCreated,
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
        final titleSpacing =
            math.max(
              0.0,
              (constraints.maxWidth - AppLayout.inventoryMaxWidth) / 2,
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
                        if (widget.datasetImport case final coordinator?)
                          ListenableBuilder(
                            listenable: coordinator,
                            builder: (context, _) {
                              if (!coordinator.hasSession) {
                                return const SizedBox.shrink();
                              }
                              final committed =
                                  coordinator.progress?.rows.values
                                      .where(
                                        (row) =>
                                            row.state ==
                                            DatasetRowState.committed,
                                      )
                                      .length ??
                                  0;
                              final total = coordinator.progress?.rows.length;
                              final label = malay
                                  ? 'Import dataset'
                                  : 'Dataset import';
                              return TextButton(
                                onPressed: () => showDialog<void>(
                                  context: context,
                                  barrierDismissible: false,
                                  builder: (_) => _DatasetRunDialog(
                                    coordinator: coordinator,
                                  ),
                                ),
                                child: Text(
                                  total == null
                                      ? label
                                      : '$label ($committed/$total)',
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
                    datasetImport: widget.datasetImport,
                    refreshInventory: _retry,
                    readDatasetInventory:
                        _repository.readItemsForDatasetPreview,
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
                    cookNow: widget.menuCookNow,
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
  final DatasetImportCoordinator? datasetImport;
  final VoidCallback refreshInventory;
  final WorkspaceMenuCoordinator? coordinator;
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
  final Future<List<InventoryItem>> Function() readDatasetInventory;
  final Future<Map<String, IngredientPurchaseCost>> Function(Iterable<String>)
  readPurchaseCosts;
  final SecureAiService? ai;
  final Future<void> Function()? registerIngredient;
  final Listenable? menuCreated;

  const _WorkspaceMenuContent({
    super.key,
    required this.service,
    this.coordinator,
    this.cookNow,
    required this.reserveBottomInset,
    required this.controller,
    required this.layout,
    required this.stock,
    required this.watchIngredients,
    required this.readDatasetInventory,
    required this.datasetImport,
    required this.refreshInventory,
    required this.readPurchaseCosts,
    this.ai,
    this.registerIngredient,
    this.menuCreated,
  });

  @override
  State<_WorkspaceMenuContent> createState() => _WorkspaceMenuContentState();
}

class _WorkspaceMenuContentState extends State<_WorkspaceMenuContent> {
  final List<BusinessJson> _menus = [];
  final _confirmedMenus = ValueNotifier<List<BusinessJson>>(const []);
  final _search = TextEditingController();
  BusinessJson? _cursor;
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

  bool _containsConfirmedMenu(BusinessJson menu) =>
      _confirmedMenus.value.any(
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
    widget.controller.addListener(_tabChanged);
    _tabChanged();
  }

  @override
  void dispose() {
    _request++;
    _search.dispose();
    widget.service.workspace.removeListener(_authorityChanged);
    widget.menuCreated?.removeListener(_menuCreated);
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

  void _tabChanged() {
    if (_started ||
        widget.controller.index != 1 ||
        !widget.service.workspace.isActive) {
      return;
    }
    _started = true;
    unawaited(_load(reset: true));
  }

  void _menuCreated() {
    if (_started && !_inactive) {
      unawaited(_load(reset: true, supersede: true));
    }
  }

  void _authorityChanged() {
    final revision = widget.service.workspace.authorityRevision;

    if (revision == _revision && widget.service.workspace.isActive) {
      _tabChanged();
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
      _cursor = null;
      _loading = false;
      _loaded = false;
      _failed = true;
    });
    _confirmedMenus.value = const [];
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
      _confirmedMenus.value = List.unmodifiable(_menus);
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
        ai: widget.ai,
        registerIngredient: widget.registerIngredient,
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
      await _load(reset: true, supersede: true);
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
  ) {
    final servings = menu['servingYield'] as int;
    final now = DateTime.now();
    return [
      for (final raw in menu['ingredientRequirements'] as List)
        () {
          final row = businessObject(raw);
          var status = RecipeAvailability.unsupported;
          try {
            final ingredient = SavedRecipeContent.menuPreparation(
              menu['menuName'] as String,
              [raw],
            ).ingredients.single;
            status = checkRecipeStock(
              ingredient,
              stock,
              now,
              portions: servings,
              allowUnitNormalization: true,
            ).status;
          } on FormatException {
            // Incomplete data stays visible as an unsupported requirement.
          }
          return _MenuIngredientView(
            stock?[row['itemId']],
            '${row['quantity']} ${row['unit']}',
            status,
          );
        }(),
    ];
  }

  Future<void> _showDetails(BusinessJson menu) async {
    if (_busy || _loading) return;

    final revision = widget.service.workspace.authorityRevision;
    final catalog = InventoryCatalog.load(DefaultAssetBundle.of(context));
    final costs = _owner
        ? widget.readPurchaseCosts(
            (menu['ingredientRequirements'] as List).map(
              (row) => businessObject(row)['itemId'] as String,
            ),
          )
        : null;

    costs?.ignore();
    final stock = ValueNotifier(widget.stock);
    _detailsStock = stock;
    final workspace = widget.service.workspace;
    bool isCurrent() =>
        _current(revision) &&
        identical(widget.service.workspace, workspace) &&
        _containsConfirmedMenu(menu);
    final route = MaterialPageRoute<String>(
      builder: (context) => ListenableBuilder(
        listenable: Listenable.merge([workspace, stock, _confirmedMenus]),
        builder: (context, _) {
          final current = isCurrent();
          return _WorkspaceMenuDetails(
            menu: current ? menu : null,
            catalog: catalog,
            ingredients: current
                ? _menuIngredients(menu, stock.value)
                : const [],
            hasStock: current && stock.value != null,
            owner: current && _owner,
            costs: costs,
            manage: current && _manage,
          );
        },
      ),
    );
    final action = await Navigator.of(context).push(route);
    _detailsStock = null;
    // The route remains subscribed to the snapshot during its exit transition.
    unawaited(route.completed.then((_) => stock.dispose()));

    if (!isCurrent()) return;

    if (action == 'prepare') {
      for (final row in _menus) {
        if (row['menuId'] == menu['menuId']) {
          await _openPreparation(row);
          break;
        }
      }
      return;
    }

    if (!_manage) return;

    if (action == 'edit') {
      await _edit(menu);
    } else if (action == 'lifecycle') {
      await _lifecycle(menu);
    }
  }

  bool get _canPreviewDataset =>
      _owner && !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<void> _showDatasetRun(
    DatasetImportCoordinator coordinator,
    Future<DatasetImportResult?> Function() start,
  ) async {
    final revision = widget.service.workspace.authorityRevision;
    final operation = start();
    final results = await Future.wait([
      operation,
      showDialog<DatasetImportResult?>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _DatasetRunDialog(coordinator: coordinator),
      ),
    ]);
    final result = results.first;
    if (result?.rows.values.any(
              (row) => row.state == DatasetRowState.committed,
            ) ==
            true &&
        _current(revision) &&
        identical(widget.datasetImport, coordinator)) {
      widget.refreshInventory();
      await _load(reset: true, supersede: true);
    }
  }

  Future<void> _recoverDataset() async {
    final coordinator = widget.datasetImport;
    if (!_canPreviewDataset ||
        _datasetOpening ||
        widget.datasetImport?.hasSession == true ||
        coordinator == null) {
      return;
    }
    final revision = widget.service.workspace.authorityRevision;
    bool current() =>
        _current(revision) &&
        _owner &&
        identical(widget.datasetImport, coordinator);
    setState(() => _datasetOpening = true);
    try {
      final saved = await coordinator.savedImports();
      if (!mounted || !current()) return;
      if (saved.isEmpty) {
        _notice('No saved imports.', 'Tiada import tersimpan.');
        return;
      }
      final selection = await showDialog<String>(
        context: context,
        builder: (dialogContext) => ListenableBuilder(
          listenable: widget.service.workspace,
          builder: (_, _) => SimpleDialog(
            title: Text(_text('Import History', 'Sejarah Import')),
            children: [
              if (current())
                for (final id in saved)
                  SimpleDialogOption(
                    onPressed: () => Navigator.pop(dialogContext, id),
                    child: Text(
                      '${_text('Import', 'Import')} ${id.substring(0, 12)}',
                    ),
                  ),
              SimpleDialogOption(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text(_text('Close', 'Tutup')),
              ),
            ],
          ),
        ),
      );
      if (selection != null && current()) {
        await _showDatasetRun(
          coordinator,
          () => coordinator.startRecovery(selection),
        );
      }
    } catch (_) {
      if (current()) {
        _notice(
          'Saved imports unavailable.',
          'Import tersimpan tidak tersedia.',
        );
      }
    } finally {
      if (mounted) setState(() => _datasetOpening = false);
    }
  }

  Future<void> _downloadDataset() async {
    if (!_canPreviewDataset || _datasetOpening) return;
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
              ? 'Dataset saved. The full snapshot exceeds import row limits and is available for reporting and verification.'
              : 'Dataset saved. $reporting reporting-only records. Workbook re-import verifies existing records.',
          exceedsAdmission
              ? 'Dataset disimpan. Snapshot lengkap melebihi had baris import dan tersedia untuk laporan dan pengesahan.'
              : 'Dataset disimpan. $reporting rekod untuk laporan sahaja. Import semula buku kerja mengesahkan rekod sedia ada.',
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

  Future<void> _previewDataset() async {
    if (!_canPreviewDataset ||
        _datasetOpening ||
        widget.datasetImport?.hasSession == true) {
      return;
    }
    final service = widget.service;
    final workspace = service.workspace;
    final revision = workspace.authorityRevision;
    final bundle = DefaultAssetBundle.of(context);
    bool current() =>
        _current(revision) && _owner && identical(widget.service, service);
    setState(() => _datasetOpening = true);
    try {
      final selection = await const MethodChannel(
        'velora/dataset_preview',
      ).invokeMapMethod<String, Object?>('openDataset');
      if (selection == null || !mounted || !current()) return;
      final bytes = selection['bytes'];
      final xlsx = selection['xlsx'];
      if (bytes is! Uint8List ||
          xlsx is! bool ||
          xlsx != DatasetWorkbook.hasZipSignature(bytes)) {
        throw const FormatException('xlsx');
      }
      final workbook = xlsx
          ? await compute(DatasetWorkbook.decode, bytes)
          : null;
      if (!mounted || !current()) return;
      if (workbook?.exportScope case final scope?) {
        if (scope.cafeId != workspace.cafeId) {
          _notice(
            'This export belongs to another workspace.',
            'Eksport ini milik ruang kerja lain.',
          );
          return;
        }
        final sheets = await service.readDatasetExport(
          start: scope.start,
          end: scope.end,
        );
        if (!mounted || !current()) return;
        final latest = await compute(DatasetWorkbook.encodeExport, (
          cafeId: workspace.cafeId,
          start: scope.start,
          end: scope.end,
          sheets: sheets,
        ));
        final verified = await compute(DatasetWorkbook.decode, latest);
        if (!mounted || !current()) return;
        final counts = workbook!.compareExport(verified);
        await showDialog<void>(
          context: context,
          builder: (dialog) => AlertDialog(
            title: Text(_text('Dataset verification', 'Pengesahan dataset')),
            content: Text(
              _text(
                'Skip: ${counts.skip}\nReview: ${counts.review}\nKeep: ${counts.keep}\nReporting only: ${counts.reporting}',
                'Langkau: ${counts.skip}\nSemak: ${counts.review}\nKekal: ${counts.keep}\nLaporan sahaja: ${counts.reporting}',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog),
                child: Text(_text('Close', 'Tutup')),
              ),
            ],
          ),
        );
        return;
      }
      final historical =
          workbook?.hasSales ?? DatasetPreview.isHistoricalCsv(bytes);
      final hasCatalog =
          workbook != null &&
          (workbook.sheets.containsKey('Ingredients') ||
              workbook.sheets.containsKey('Menus'));
      if (historical && widget.datasetImport == null) {
        _notice(
          'Historical sales import is unavailable.',
          'Import jualan sejarah tidak tersedia.',
        );
        return;
      }
      HistoricalImportPeriod? period;
      var namespace = "";
      if (historical || hasCatalog) {
        var source = '', start = '', end = '';
        period = await showDialog<HistoricalImportPeriod>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(
              hasCatalog
                  ? _text('Dataset source', 'Sumber dataset')
                  : _text('Historical sales period', 'Tempoh jualan sejarah'),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (hasCatalog)
                    TextField(
                      decoration: InputDecoration(
                        labelText: _text(
                          'Catalog source identifier',
                          'Pengecam sumber katalog',
                        ),
                        helperText: _text(
                          'Reuse this identifier for later revisions.',
                          'Guna semula pengecam ini untuk semakan akan datang.',
                        ),
                      ),
                      onChanged: (value) => namespace = value.trim(),
                    ),
                  if (historical) ...[
                    Text(
                      _text(
                        'Use the same source identifier for every file from this source. Dates are inclusive. Current inventory is unchanged.',
                        'Gunakan pengecam sumber yang sama bagi semua fail daripada sumber ini. Kedua-dua tarikh disertakan. Inventori semasa tidak berubah.',
                      ),
                    ),
                    TextField(
                      decoration: InputDecoration(
                        labelText: _text(
                          'Source identifier',
                          'Pengecam sumber',
                        ),
                      ),
                      onChanged: (value) => source = value.trim(),
                    ),
                    TextField(
                      decoration: InputDecoration(
                        labelText: _text(
                          'Start (YYYY-MM-DD)',
                          'Mula (YYYY-MM-DD)',
                        ),
                      ),
                      onChanged: (value) => start = value.trim(),
                    ),
                    TextField(
                      decoration: InputDecoration(
                        labelText: _text(
                          'End (YYYY-MM-DD)',
                          'Akhir (YYYY-MM-DD)',
                        ),
                      ),
                      onChanged: (value) => end = value.trim(),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text(_text('Cancel', 'Batal')),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, (
                  source: source,
                  start: start,
                  end: end,
                )),
                child: Text(_text('Continue', 'Teruskan')),
              ),
            ],
          ),
        );
        if (period == null || !current()) return;
        if (!historical) period = null;
        if (!hasCatalog && workbook != null) namespace = period!.source;
      }
      final inventory = historical && !hasCatalog
          ? const <InventoryItem>[]
          : await widget.readDatasetInventory();
      if (!current()) return;
      final menus = <({String name, int priceSen, String? priceBasis})>[];
      final saleMenus = <({String id, String name})>[];
      for (final inactive in [false, true]) {
        BusinessJson? cursor;
        final seen = <String>{};
        final cursors = <String>{};
        do {
          final page = await service.readWorkspaceMenus(
            cursor: cursor,
            inactive: inactive,
          );
          if (!current()) return;
          for (final raw in page['menus'] as List) {
            final menu = businessObject(raw);
            if (!seen.add(menu['menuId'] as String) || seen.length > 1000) {
              throw const FormatException('workspace');
            }
            if (menu['configuration'] == 'registered') {
              saleMenus.add((
                id: menu['menuId'] as String,
                name: menu['menuName'] as String,
              ));
            }
            menus.add((
              name: menu['menuName'] as String,
              priceSen: menu['sellingPriceSen'] as int,
              priceBasis: menu['sellingPriceBasis'] as String?,
            ));
          }
          final next = page['nextCursor'];
          cursor = next == null ? null : businessObject(next);
          if (cursor != null &&
              (!cursors.add(cursor['menuId'] as String) ||
                  cursors.length > 100)) {
            throw const FormatException('workspace');
          }
        } while (cursor != null);
      }
      final catalog = historical && !hasCatalog
          ? null
          : await InventoryCatalog.load(bundle);
      if (!current()) return;
      final preview = workbook != null
          ? DatasetPreview.readWorkbook(
              workbook,
              namespace: namespace,
              period: period,
              inventory: inventory,
              menus: saleMenus,
            )
          : period == null
          ? DatasetPreview.read(
              bytes,
              inventory: inventory,
              menus: menus,
              catalog: catalog,
            )
          : DatasetPreview.readHistoricalSales(
              bytes,
              period: period,
              menus: saleMenus,
            );
      if (!mounted || !current()) return;
      final coordinator = widget.datasetImport;
      DatasetRegistrationPlan? plan;
      ConfirmableDatasetImport? bound;
      Map<int, String> blockers = const {};
      var oversized = false;
      try {
        plan = await preview.registrationPlan().withCatalogMenuPhotos(
          DiscoverRecipePhotoCatalog.matchMenuPhoto,
          matchIngredient: catalog?.photoForName,
        );
        if (!mounted || !current()) return;
        if (coordinator != null &&
            (plan.newIngredients.isNotEmpty ||
                plan.newMenus.isNotEmpty ||
                plan.historicalSales.isNotEmpty)) {
          bound = workbook == null
              ? coordinator.bind(plan)
              : await coordinator.preflightMixed(
                  plan,
                  period: period,
                  historicalSales: plan.historicalSales,
                );
        }
      } on DatasetPlanException catch (error) {
        blockers = error.rows;
      } on BusinessInsightsFailure catch (error) {
        oversized = error.code == 'too-large';
      }
      if (!mounted || !current()) return;
      final decisions = bound?.admissionDecisions ?? const <int, String>{};
      final requiresReview = decisions.containsValue('review');
      final review = await showDialog<bool>(
        context: context,
        builder: (context) => ListenableBuilder(
          listenable: workspace,
          builder: (context, _) => _DatasetPreviewDialog(
            preview: current() ? preview : null,
            plan: plan,
            blockers: blockers,
            oversized: oversized,
            canRegister: current() && bound != null && !requiresReview,
            decisions: decisions,
          ),
        ),
      );
      if (!mounted ||
          review != true ||
          !current() ||
          coordinator == null ||
          bound == null ||
          !identical(widget.datasetImport, coordinator)) {
        return;
      }
      final confirmedPlan = bound;
      final counts = plan!;
      final confirmedPeriod = period;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => ListenableBuilder(
          listenable: workspace,
          builder: (_, _) => AlertDialog(
            title: Text(
              _text('Confirm dataset import', 'Sahkan import dataset'),
            ),
            content: Text(
              workbook != null
                  ? _text(
                      'Import the reviewed workbook? Rows commit separately. Omitted records are kept, and historical sales do not deduct stock.',
                      'Import buku kerja yang disemak? Baris disimpan berasingan. Rekod yang tidak disertakan dikekalkan dan jualan sejarah tidak menolak stok.',
                    )
                  : confirmedPeriod != null
                  ? _text(
                      'Reserve ${confirmedPeriod.start} through ${confirmedPeriod.end} for ${confirmedPeriod.source} and import ${counts.historicalSales.length} sales? Rows commit separately. Current inventory is unchanged.',
                      'Tempah ${confirmedPeriod.start} hingga ${confirmedPeriod.end} untuk ${confirmedPeriod.source} dan import ${counts.historicalSales.length} jualan? Baris disimpan berasingan. Inventori semasa tidak berubah.',
                    )
                  : _text(
                      'Register ${counts.newIngredients.length} new ingredients and ${counts.newMenus.length} new menus? Each row commits separately. Committed rows remain if other rows fail.',
                      'Daftar ${counts.newIngredients.length} bahan baharu dan ${counts.newMenus.length} menu baharu? Setiap baris disimpan secara berasingan. Baris yang disimpan kekal jika baris lain gagal.',
                    ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text(_text('Cancel', 'Batal')),
              ),
              FilledButton(
                onPressed: current()
                    ? () => Navigator.pop(dialogContext, true)
                    : null,
                child: Text(_text('Register', 'Daftar')),
              ),
            ],
          ),
        ),
      );
      bool canRun() =>
          current() && identical(widget.datasetImport, coordinator);
      if (confirmed == true && canRun()) {
        await _showDatasetRun(
          coordinator,
          () => coordinator.startRegistration(confirmedPlan),
        );
      }
    } on PlatformException catch (error) {
      if (current()) {
        if (error.code == 'type') {
          _notice(
            'Choose a CSV or XLSX document.',
            'Pilih dokumen CSV atau XLSX.',
          );
        } else if (error.code == 'size') {
          _notice(
            'The file is too large. CSV limit: 256 KiB. XLSX limit: 1 MiB.',
            'Fail terlalu besar. Had CSV: 256 KiB. Had XLSX: 1 MiB.',
          );
        } else {
          _notice(
            'The document could not be opened.',
            'Dokumen tidak dapat dibuka.',
          );
        }
      }
    } on FormatException catch (error) {
      if (current()) {
        final message = switch (error.message) {
          'size' => (
            'Choose a nonempty CSV up to 256 KiB.',
            'Pilih CSV sehingga 256 KiB yang tidak kosong.',
          ),
          'headers' => (
            'Use distinct recognized CSV column headings.',
            'Gunakan tajuk lajur CSV dikenali yang unik.',
          ),
          'rows' => (
            'The CSV can contain at most 500 data rows.',
            'CSV boleh mengandungi maksimum 500 baris data.',
          ),
          'columns' => (
            'Use the same column count on every row, up to 24.',
            'Gunakan bilangan lajur yang sama pada setiap baris, sehingga 24.',
          ),
          'xlsx' => (
            'Choose a supported XLSX workbook with valid values and references.',
            'Pilih buku kerja XLSX yang disokong dengan nilai dan rujukan yang sah.',
          ),
          'workspace' => (
            'The workspace menu list could not be checked completely.',
            'Senarai menu ruang kerja tidak dapat disemak sepenuhnya.',
          ),
          _ => (
            'Check the CSV encoding and quoted values.',
            'Semak pengekodan CSV dan nilai berpetikan.',
          ),
        };
        _notice(message.$1, message.$2);
      }
    } catch (_) {
      if (current()) {
        _notice('The preview is unavailable.', 'Pratonton tidak tersedia.');
      }
    } finally {
      if (mounted) setState(() => _datasetOpening = false);
    }
  }

  (int, String) _groupFor(Object? categoryId) => switch (categoryId) {
    'beverage' => (1, _text('Beverage', 'Minuman')),
    'food' => (2, _text('Food', 'Makanan')),
    _ => (3, _text('Unclassified', 'Tiada kategori')),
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
      final group = _groupFor(menu['categoryId']);
      final name = (menu['menuName'] as String).toLowerCase();
      if (!name.contains(query) &&
          !group.$2.toLowerCase().contains(query) &&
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
                            if (_canPreviewDataset)
                              PopupMenuItem(
                                value: 'dataset',
                                enabled: !_datasetOpening,
                                child: Text(
                                  _text('Import Dataset', 'Import Set Data'),
                                ),
                              ),
                            if (_canPreviewDataset)
                              PopupMenuItem(
                                value: 'dataset-download',
                                enabled: !_datasetOpening,
                                child: Text(
                                  _text(
                                    'Download Dataset',
                                    'Muat Turun Dataset',
                                  ),
                                ),
                              ),
                            if (_canPreviewDataset &&
                                widget.datasetImport != null)
                              PopupMenuItem(
                                value: 'dataset-recover',
                                enabled: !_datasetOpening,
                                child: Text(
                                  _text('Import History', 'Sejarah Import'),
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

                        if (value == 'dataset') {
                          unawaited(_previewDataset());
                        } else if (value == 'dataset-download') {
                          unawaited(_downloadDataset());
                        } else if (value == 'dataset-recover') {
                          unawaited(_recoverDataset());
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
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AppLayout.inventoryMaxWidth,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_loading || _busy) const LinearProgressIndicator(),
                    if (!widget.service.workspace.isActive)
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
                        onPressed: _busy ? null : () => _load(reset: true),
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
                  grouped: grouped,
                  stock: widget.stock,
                  inactive: _inactive,
                  query: _search.text.trim().toLowerCase(),
                  hasMore: _cursor != null,
                  unavailable: _failed,
                  loading: _loading || !_loaded,
                  bottomInset: widget.reserveBottomInset ? 104 : AppSpacing.lg,
                  open: _busy || _loading ? null : _showDetails,
                  refresh: () async {
                    if (!_busy) await _load(reset: true);
                  },
                  loadMore: _cursor == null || _busy || _loading ? null : _load,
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

class _DatasetPreviewDialog extends StatelessWidget {
  const _DatasetPreviewDialog({
    required this.preview,
    required this.plan,
    required this.blockers,
    required this.oversized,
    required this.canRegister,
    this.decisions = const {},
  });

  final DatasetRegistrationPlan? plan;
  final Map<int, String> blockers;
  final bool oversized, canRegister;
  final Map<int, String> decisions;

  final DatasetPreview? preview;

  @override
  Widget build(BuildContext context) {
    final ms = Localizations.localeOf(context).languageCode == 'ms';
    String t(String en, String my) => ms ? my : en;
    String field(ImportField value) => switch (value) {
      ImportField.type => t('Record type', 'Jenis rekod'),
      ImportField.ingredient => t('Ingredient name', 'Nama bahan'),
      ImportField.menu => t('Menu name', 'Nama menu'),
      ImportField.name => t('Name', 'Nama'),
      ImportField.ingredientCategory => t(
        'Ingredient category',
        'Kategori bahan',
      ),
      ImportField.menuCategory => t('Menu category', 'Kategori menu'),
      ImportField.category => t('Category', 'Kategori'),
      ImportField.quantity => t('Stock quantity', 'Kuantiti stok'),
      ImportField.unit => t('Stock unit', 'Unit stok'),
      ImportField.expiry => t('Expiry date', 'Tarikh luput'),
      ImportField.cost => t('Purchase cost', 'Kos belian'),
      ImportField.purchaseQuantity => t('Purchase quantity', 'Kuantiti belian'),
      ImportField.purchaseUnit => t('Purchase unit', 'Unit belian'),
      ImportField.requirements => t(
        'Ingredient requirements',
        'Keperluan bahan',
      ),
      ImportField.yield => t('Serving yield', 'Jumlah hidangan'),
      ImportField.price => t('Selling price', 'Harga jualan'),
      ImportField.priceBasis => t('Price basis', 'Asas harga'),
      ImportField.sourceTransaction => t(
        'Source transaction ID',
        'ID transaksi sumber',
      ),
      ImportField.businessDate => t('Business date', 'Tarikh perniagaan'),
      ImportField.menuId => t('Menu ID', 'ID menu'),
      ImportField.revenue => t('Revenue', 'Hasil jualan'),
    };
    String issue(ImportIssue value) => switch (value) {
      ImportIssue.missing => t('Missing information', 'Maklumat tidak lengkap'),
      ImportIssue.invalid => t(
        'Invalid value or relationship',
        'Nilai atau hubungan tidak sah',
      ),
      ImportIssue.duplicate => t(
        'Duplicate dataset record',
        'Rekod dataset pendua',
      ),
      ImportIssue.conflict => t('Conflicting values', 'Nilai bercanggah'),
      ImportIssue.ambiguous => t(
        'Ambiguous record or ingredient',
        'Rekod atau bahan tidak jelas',
      ),
      ImportIssue.incompatible => t('Incompatible units', 'Unit tidak sepadan'),
      ImportIssue.unresolved => t(
        'Unresolved ingredient',
        'Bahan belum dipadankan',
      ),
      ImportIssue.unconfirmed => t(
        'Needs Owner confirmation',
        'Perlu pengesahan Pemilik',
      ),
      ImportIssue.unsafe => t(
        'Spreadsheet expression blocked',
        'Ungkapan hamparan disekat',
      ),
    };
    final data = preview;
    return AlertDialog(
      title: Text(t('Dataset preview', 'Pratonton dataset')),
      content: data == null
          ? Text(t('Workspace access changed.', 'Akses ruang kerja berubah.'))
          : SizedBox(
              width: 560,
              height: MediaQuery.sizeOf(context).height * .55,
              child: ListView.builder(
                itemCount: data.rows.length + 1,
                itemBuilder: (context, index) {
                  if (index == 0) {
                    int count(bool Function(ImportPreviewRow) match) =>
                        data.rows.where(match).length;
                    final metrics = [
                      if (data.rows.any((row) => row.kind == ImportKind.sale))
                        (
                          t('Historical sales', 'Jualan sejarah'),
                          plan?.historicalSales.length ?? 0,
                        ),
                      (
                        t('New ingredients', 'Bahan baharu'),
                        plan?.newIngredients.length ?? 0,
                      ),
                      (
                        t('New menus', 'Menu baharu'),
                        plan?.newMenus.length ?? 0,
                      ),
                      (t('Blocked rows', 'Baris disekat'), blockers.length),
                      (
                        t(
                          'Optional costs unavailable',
                          'Kos pilihan tidak tersedia',
                        ),
                        count(
                          (row) =>
                              row.kind == ImportKind.ingredient &&
                              row.purchaseRate == null,
                        ),
                      ),

                      (t('Rows', 'Baris'), data.rows.length),
                      (
                        t('Valid ingredients', 'Bahan sah'),
                        count(
                          (row) =>
                              row.kind == ImportKind.ingredient && row.valid,
                        ),
                      ),
                      (
                        t('Valid menus', 'Menu sah'),
                        count(
                          (row) => row.kind == ImportKind.menu && row.valid,
                        ),
                      ),
                      (
                        t('Existing matches', 'Padanan sedia ada'),
                        count((row) => row.existing),
                      ),
                      (
                        t('Duplicate rows', 'Baris pendua'),
                        count(
                          (row) => row.issues.contains(ImportIssue.duplicate),
                        ),
                      ),
                      (
                        t('Missing information', 'Maklumat tidak lengkap'),
                        count(
                          (row) => row.issues.contains(ImportIssue.missing),
                        ),
                      ),
                      (
                        t('Invalid records', 'Rekod tidak sah'),
                        count((row) => !row.valid),
                      ),
                      (
                        t('Owner review', 'Semakan Pemilik'),
                        count((row) => row.review),
                      ),
                    ];
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (decisions.isNotEmpty)
                          Text(
                            t(
                              'Omitted records are kept.',
                              'Rekod yang tidak disertakan dikekalkan.',
                            ),
                          ),
                        Text(
                          oversized
                              ? t(
                                  'Registration exceeds 64 KiB. Prepare smaller CSV files and keep new ingredients with their dependent menus.',
                                  'Pendaftaran melebihi 64 KiB. Sediakan fail CSV lebih kecil dan kekalkan bahan baharu bersama menu yang bergantung padanya.',
                                )
                              : canRegister
                              ? t(
                                  'Review the rows before confirming registration.',
                                  'Semak baris sebelum mengesahkan pendaftaran.',
                                )
                              : t(
                                  'Read-only preview. No records will be imported.',
                                  'Pratonton baca sahaja. Tiada rekod akan diimport.',
                                ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Wrap(
                          spacing: AppSpacing.md,
                          runSpacing: AppSpacing.xs,
                          children: [
                            for (final (label, value) in metrics)
                              Text('$label: $value'),
                          ],
                        ),
                        ExpansionTile(
                          tilePadding: EdgeInsets.zero,
                          title: Text(t('Detected columns', 'Lajur dikesan')),
                          children: [
                            for (var i = 0; i < data.headers.length; i++)
                              ListTile(
                                dense: true,
                                title: Text(
                                  data.headers[i],
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: Text(switch (data.mapping[i]) {
                                  final mapped? => field(mapped),
                                  null => t('Unmapped', 'Tidak dipetakan'),
                                }),
                              ),
                          ],
                        ),
                      ],
                    );
                  }
                  final row = data.rows[index - 1];
                  final names =
                      [
                            ImportField.ingredient,
                            ImportField.menu,
                            ImportField.name,
                            ImportField.menuId,
                            ImportField.sourceTransaction,
                          ]
                          .map((key) => row.values[key])
                          .nonNulls
                          .where((name) => name.isNotEmpty);
                  final name = names.firstOrNull ?? t('Unnamed', 'Tanpa nama');
                  final line = t('Row', 'Baris');
                  final status = [
                    if (row.existing) t('Existing match', 'Padanan sedia ada'),
                    ...row.issues.map(issue),
                    if (blockers.containsKey(row.number) && !row.review)
                      t('Registration blocked', 'Pendaftaran disekat'),
                    if (!row.review && !blockers.containsKey(row.number))
                      switch (decisions[row.number]) {
                        'add' => t('Add', 'Tambah'),
                        'skip' => t('Skip', 'Langkau'),
                        'review' => t('Owner review', 'Semakan Pemilik'),
                        _ => t('Valid', 'Sah'),
                      },
                  ].join(' ? ');
                  return ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: Text(
                      '$line ${row.number} ? $name',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(status),
                    children: [
                      if (row.kind == ImportKind.menu)
                        ListTile(
                          dense: true,
                          title: Text(
                            t('Preview category', 'Kategori pratonton'),
                          ),
                          subtitle: Text(switch (row.menuCategoryId) {
                            'food' => t('Food', 'Makanan'),
                            'beverage' => t('Beverage', 'Minuman'),
                            _ => t('Unclassified', 'Tiada kategori'),
                          }),
                        ),
                      if (row.kind == ImportKind.menu && row.priceSen != null)
                        ListTile(
                          dense: true,
                          title: Text(businessMoneyLabel(row.priceSen!)),
                          subtitle: Text(
                            row.confirmedPerServing
                                ? t('Per serving', 'Setiap hidangan')
                                : t(
                                    'Price basis unspecified',
                                    'Asas harga belum ditetapkan',
                                  ),
                          ),
                        ),
                      if (row.kind == ImportKind.ingredient &&
                          row.purchaseRate == null)
                        ListTile(
                          dense: true,
                          title: Text(t('Purchase cost', 'Kos belian')),
                          subtitle: Text(t('Unavailable', 'Tidak tersedia')),
                        ),
                      for (final entry in row.values.entries)
                        if (entry.value.isNotEmpty)
                          ListTile(
                            dense: true,
                            title: Text(field(entry.key)),
                            subtitle: Text(entry.value),
                          ),
                    ],
                  );
                },
              ),
            ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t('Close', 'Tutup')),
        ),
        if (canRegister)
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(t('Review registration', 'Semak pendaftaran')),
          ),
      ],
    );
  }
}

class _DatasetRunDialog extends StatelessWidget {
  const _DatasetRunDialog({required this.coordinator});

  final DatasetImportCoordinator coordinator;

  @override
  Widget build(BuildContext context) {
    final ms = Localizations.localeOf(context).languageCode == 'ms';
    String t(String en, String my) => ms ? my : en;
    return ListenableBuilder(
      listenable: Listenable.merge([
        coordinator,
        coordinator.service.workspace,
      ]),
      builder: (context, _) {
        final result = coordinator.progress;
        final running = coordinator.running;
        final failure = coordinator.error;
        final conflict =
            failure is BusinessInsightsFailure &&
                const {
                  'historical-period-conflict',
                  'historical-transaction-conflict',
                }.contains(failure.code)
            ? failure.code
            : null;
        final committed =
            result?.rows.values
                .where((row) => row.state == DatasetRowState.committed)
                .length ??
            0;
        return PopScope(
          canPop: !running,
          child: AlertDialog(
            title: Text(t('Dataset import', 'Import dataset')),
            content: SizedBox(
              width: 460,
              height: MediaQuery.sizeOf(context).height * .45,
              child: ListView(
                children: [
                  if (running) const LinearProgressIndicator(),
                  if (!coordinator.hasSession)
                    Text(
                      t(
                        'Workspace access changed.',
                        'Akses ruang kerja berubah.',
                      ),
                    )
                  else if (conflict == 'historical-transaction-conflict')
                    Text(
                      t(
                        'The source transaction already has different recorded values.',
                        'Transaksi sumber sudah mempunyai nilai rekod yang berbeza.',
                      ),
                    )
                  else if (conflict != null)
                    Text(
                      t(
                        'Existing sales or another reservation protect this period.',
                        'Jualan sedia ada atau tempahan lain melindungi tempoh ini.',
                      ),
                    )
                  else if (coordinator.cancelled)
                    Text(t('Import cancelled', 'Import dibatalkan'))
                  else if (failure != null)
                    Text(
                      t(
                        'Import check interrupted. Open Import History for receipts.',
                        'Semakan import terhenti. Buka Sejarah Import untuk resit.',
                      ),
                    )
                  else if (result?.completed == true)
                    Text(t('Import complete', 'Import selesai'))
                  else if (!running && result?.partiallyCompleted == true)
                    Text(
                      t(
                        'Import partially complete',
                        'Import selesai sebahagian',
                      ),
                    ),
                  if (result != null) ...[
                    Text(
                      t(
                        '$committed of ${result.rows.length} rows committed',
                        '$committed daripada ${result.rows.length} baris disimpan',
                      ),
                    ),
                    for (final entry in result.rows.entries)
                      ListTile(
                        dense: true,
                        title: Text('${t('Row', 'Baris')} ${entry.key}'),
                        subtitle: Text(switch (entry.value.state) {
                          DatasetRowState.committed =>
                            result.observedRows.contains(entry.key)
                                ? t(
                                    'Commit verified by receipt',
                                    'Simpanan disahkan melalui resit',
                                  )
                                : t('Committed', 'Disimpan'),
                          DatasetRowState.pending => t('Pending', 'Menunggu'),
                          DatasetRowState.definitivelyRejected => t(
                            'Rejected',
                            'Ditolak',
                          ),
                          DatasetRowState.blockedDependency => t(
                            'Waiting for ingredient receipt',
                            'Menunggu resit bahan',
                          ),
                          DatasetRowState.outcomeUnknown => t(
                            'Outcome unknown',
                            'Hasil belum diketahui',
                          ),
                        }),
                      ),
                  ],
                ],
              ),
            ),
            actions: [
              if (running) ...[
                if (coordinator.canCancel)
                  TextButton(
                    onPressed: () async {
                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (confirmation) => AlertDialog(
                          title: Text(t('Cancel import?', 'Batalkan import?')),
                          content: Text(
                            t(
                              'Committed rows are kept. Open Import History for uncertain outcomes.',
                              'Baris yang disimpan dikekalkan. Buka Sejarah Import untuk hasil yang belum diketahui.',
                            ),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () =>
                                  Navigator.pop(confirmation, false),
                              child: Text(
                                t('Keep importing', 'Teruskan import'),
                              ),
                            ),
                            FilledButton(
                              onPressed: () =>
                                  Navigator.pop(confirmation, true),
                              child: Text(
                                t('Cancel Import', 'Batalkan Import'),
                              ),
                            ),
                          ],
                        ),
                      );
                      if (confirmed == true && context.mounted) {
                        coordinator.requestCancel();
                      }
                    },
                    child: Text(t('Cancel Import', 'Batalkan Import')),
                  ),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(t('Hide', 'Sembunyi')),
                ),
              ] else
                TextButton(
                  onPressed: () {
                    coordinator.acknowledge();
                    Navigator.pop(context);
                  },
                  child: Text(t('Close', 'Tutup')),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _WorkspaceMenuCatalog extends StatefulWidget {
  final Map<(int, String), List<BusinessJson>> grouped;
  final Map<String, InventoryItem>? stock;
  final bool inactive, hasMore, unavailable, loading;
  final double bottomInset;
  final String query;
  final ValueChanged<BusinessJson>? open;
  final Future<void> Function() refresh;
  final VoidCallback? loadMore;

  const _WorkspaceMenuCatalog({
    super.key,
    required this.grouped,
    required this.stock,
    required this.inactive,
    required this.hasMore,
    required this.unavailable,
    required this.loading,
    required this.bottomInset,
    required this.query,
    required this.open,
    required this.refresh,
    required this.loadMore,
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
    _scroll.addListener(_syncCategory);
  }

  @override
  void didUpdateWidget(covariant _WorkspaceMenuCatalog oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.query == oldWidget.query || !_scroll.hasClients) return;
    if (oldWidget.query.isEmpty) _unfilteredOffset = _scroll.offset;
    final offset = widget.query.isEmpty ? _unfilteredOffset : 0.0;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scroll.hasClients) {
        _scroll.jumpTo(offset.clamp(0.0, _catalogScrollExtent));
      }
    });
  }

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
                photoId: menu['photoId'] as String?,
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
        if (groups.isEmpty && !widget.loading && !widget.unavailable) {
          rows.add((
            112 * scale,
            Center(
              child: Text(
                widget.query.isNotEmpty
                    ? widget.hasMore
                          ? _text(
                              'No matches in loaded menus.',
                              'Tiada padanan dalam menu dimuatkan.',
                            )
                          : _text('No matching menus.', 'Tiada menu sepadan.')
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
        if (widget.hasMore) {
          rows.add((
            56.0,
            TextButton(
              onPressed: widget.loadMore,
              child: Text(_text('Load more', 'Muat lagi')),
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
                                    group.$1 == 1
                                        ? inventoryCategoryIcon(group.$2)
                                        : Icons.restaurant_menu,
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
    required this.menu,
    required this.catalog,
    required this.ingredients,
    required this.hasStock,
    required this.owner,
    required this.manage,
    required this.costs,
  });

  final BusinessJson? menu;
  final Future<InventoryCatalog> catalog;
  final List<_MenuIngredientView> ingredients;
  final bool hasStock;
  final bool owner;
  final bool manage;
  final Future<Map<String, IngredientPurchaseCost>>? costs;

  @override
  State<_WorkspaceMenuDetails> createState() => _WorkspaceMenuDetailsState();
}

class _WorkspaceMenuDetailsState extends State<_WorkspaceMenuDetails> {
  final _viewportKey = GlobalKey();
  final _titleKey = GlobalKey();
  bool _showStickyTitle = false;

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

    void select(String action) => Navigator.pop(context, action);

    return Scaffold(
      key: const ValueKey('workspace-menu-details'),
      backgroundColor: colors.surface,
      appBar: AppBar(
        toolbarHeight: 48,
        leading: const BackButton(),
        actionsPadding: const EdgeInsetsDirectional.only(end: AppSpacing.sm),
        centerTitle: true,
        title: _showStickyTitle && name != null
            ? Text(
                name,
                key: const ValueKey('menu-details-sticky-title'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium,
              )
            : null,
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
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 600),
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
    final price = Text(
      businessMoneyLabel(menu['sellingPriceSen'] as int),
      style: theme.textTheme.titleMedium,
    );

    return Material(
      key: const ValueKey('menu-details-footer'),
      color: theme.colorScheme.surface,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Divider(height: 1),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                    vertical: AppSpacing.sm,
                  ),
                  child: LayoutBuilder(
                    builder: (context, bounds) {
                      if (prepare == null) {
                        return Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: price,
                        );
                      }
                      final button = FilledButton(
                        onPressed: prepare,
                        child: Text(
                          _text(
                            'Check Stock & Prepare',
                            'Semak Stok & Sediakan',
                          ),
                          textAlign: TextAlign.center,
                        ),
                      );
                      final textScale =
                          MediaQuery.textScalerOf(context).scale(14) / 14;
                      if (bounds.maxWidth < 280 * textScale) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            price,
                            const SizedBox(height: AppSpacing.xs),
                            button,
                          ],
                        );
                      }
                      return Row(
                        children: [
                          Expanded(child: price),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(flex: 2, child: button),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _content(BusinessJson menu, String name, bool active) {
    final text = Theme.of(context).textTheme;
    final servings = menu['servingYield'] as int;
    final ready = widget.ingredients.every(
      (ingredient) => ingredient.status == RecipeAvailability.available,
    );
    final readiness = !active
        ? _text('Inactive', 'Tidak aktif')
        : !widget.hasStock
        ? _text('Stock unavailable', 'Stok tidak tersedia')
        : ready
        ? _text('Batch ready', 'Kelompok sedia')
        : _text('Check stock', 'Semak stok');
    final unavailable = _text('Unavailable', 'Tidak tersedia');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: ClipOval(
            child: _WorkspaceMenuPhoto(
              photoId: menu['photoId'] as String?,
              size: 136,
              circular: true,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          name,
          key: _titleKey,
          textAlign: TextAlign.center,
          style: text.titleLarge,
        ),
        const SizedBox(height: AppSpacing.lg),
        const Divider(height: 1),
        const SizedBox(height: AppSpacing.md),
        Text(
          _text('Ingredients per serving', 'Bahan setiap hidangan'),
          style: text.titleMedium,
        ),
        const SizedBox(height: AppSpacing.md),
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
              runSpacing: AppSpacing.md,
              children: [
                for (final row in widget.ingredients)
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
        const SizedBox(height: AppSpacing.md),
        const Divider(height: 1),
        const SizedBox(height: AppSpacing.sm),
        _line(
          _text('Serving yield', 'Hasil hidangan'),
          '$servings ${_text(servings == 1 ? 'serving' : 'servings', 'hidangan')}',
        ),
        _line(
          _text('Batch readiness', 'Kesediaan kelompok'),
          readiness,
          key: const ValueKey('menu-details-readiness'),
        ),
        _line(
          _text('Selling price basis', 'Asas harga jualan'),
          menu['sellingPriceBasis'] == 'per_serving'
              ? _text('Per serving', 'Setiap hidangan')
              : _text('Unspecified', 'Belum ditetapkan'),
        ),
        if (widget.owner) ...[
          const SizedBox(height: AppSpacing.sm),
          const Divider(height: 1),
          const SizedBox(height: AppSpacing.md),
          Text(_text('Menu costing', 'Kos Menu'), style: text.titleMedium),
          const SizedBox(height: AppSpacing.xs),
          _costEstimates(menu, servings, unavailable),
        ],
      ],
    );
  }

  Widget _costEstimates(BusinessJson menu, int servings, String unavailable) {
    return FutureBuilder<Map<String, IngredientPurchaseCost>>(
      future: widget.costs,
      builder: (context, snapshot) {
        final rates = snapshot.data ?? const {};
        final requirements = menu['ingredientRequirements'] as List;
        final units = {
          for (final ingredient in widget.ingredients)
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
        final profit = price == null || cost == null
            ? null
            : price - cost.perServingSen;
        final batchProfit = revenue == null || cost == null
            ? null
            : revenue - cost.batchSen;
        final margin = price == null || price == 0 || profit == null
            ? null
            : menuGrossMarginLabel(profit, price);
        String money(int? value) =>
            value == null ? unavailable : businessMoneyLabel(value);
        return Column(
          children: [
            _line(
              _text('Ingredient cost per serving', 'Kos bahan setiap hidangan'),
              money(cost?.perServingSen),
            ),
            _line(
              _text('Batch ingredient cost', 'Kos bahan kelompok'),
              money(cost?.batchSen),
            ),
            _line(
              _text('Estimated batch revenue', 'Anggaran hasil kelompok'),
              money(revenue),
            ),
            _line(
              _text(
                'Est. gross profit per serving',
                'Anggaran untung kasar setiap hidangan',
              ),
              money(profit),
            ),
            _line(
              _text(
                'Est. batch gross profit',
                'Anggaran untung kasar kelompok',
              ),
              money(batchProfit),
            ),
            _line(
              _text('Profit margin', 'Margin untung'),
              margin ?? unavailable,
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

  const _MenuIngredientView(this.item, this.quantity, this.status);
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
      label: '$name, ${view.quantity}, $label',
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 66,
            height: 66,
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
                    size: 26,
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

class _MenuCostAvailability extends StatelessWidget {
  const _MenuCostAvailability();

  @override
  Widget build(BuildContext context) {
    final ms = Localizations.localeOf(context).languageCode == 'ms';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              ms ? 'Kos Menu' : 'Menu costing',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              ms
                  ? 'Semak anggaran kos dan margin dalam Butiran Menu selepas disimpan.'
                  : 'Review current cost and margin estimates in Menu Details after saving.',
            ),
          ],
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
  final Listenable? menuChanges;
  final SecureAiService? ai;
  final Future<void> Function()? registerIngredient;
  final SecureAiRecipe? suggestion;

  final Future<BusinessJson> Function(BusinessJson) submit;

  static Future<bool?> open(
    BuildContext context, {
    required BusinessJson? menu,
    required Future<BusinessJson> Function(BusinessJson) submit,
    required Stream<List<InventoryItem>> ingredients,
    required WorkspaceSession authority,
    required bool Function() isCurrent,
    Listenable? menuChanges,
    SecureAiService? ai,
    Future<void> Function()? registerIngredient,
    SecureAiRecipe? suggestion,
  }) => showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    enableDrag: false,
    showDragHandle: true,
    builder: (_) => _WorkspaceMenuEditor(
      submit: submit,
      menu: menu,
      ingredients: ingredients,
      authority: authority,
      isCurrent: isCurrent,
      menuChanges: menuChanges,
      ai: ai,
      registerIngredient: registerIngredient,
      suggestion: suggestion,
    ),
  );

  const _WorkspaceMenuEditor({
    required this.menu,
    required this.submit,
    required this.ingredients,
    required this.authority,
    required this.isCurrent,
    this.menuChanges,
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
  String? _categoryId;
  bool _categoryEdited = false;
  bool _pricePerServing = false;

  final Map<String, TextEditingController> _quantities = {};
  final Map<String, String> _units = {};

  String? _error;
  String? _photoId;
  bool _photoBusy = false;
  bool _saving = false;
  bool _photoChanged = false;
  Map<String, InventoryItem> _currentStock = const {};
  final _missing = <({String name, num quantity, String unit})>[];
  final _resolvedMissing = <String, String>{};
  final _excludedIds = <String>{};
  final _excludedMissing = <String>{};
  bool _matchBusy = false;
  bool _ingredientsAutoFilled = false;
  bool _initialPhotoLookup = false;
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
    _photoId = menu?['photoId'] as String?;
    _categoryId = menu?['categoryId'] as String?;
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
                listenable: Listenable.merge([
                  widget.authority,
                  widget.menuChanges,
                ]),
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
        _saving ||
        _name.text.trim() != recipe.title ||
        photo == null) {
      return;
    }
    setState(() => _photoId = photo);
  }

  Widget _photoSection() {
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
        if (_photoBusy) const LinearProgressIndicator(),
      ],
    );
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

  Future<void> _save(Map<String, InventoryItem> stock) async {
    if (_saving ||
        _matchBusy ||
        _photoBusy ||
        _unresolved(stock) ||
        !widget.isCurrent() ||
        !_form.currentState!.validate()) {
      return;
    }

    if (_quantities.keys.every(_excludedIds.contains)) {
      setState(
        () => _error = _text(
          'Add at least one ingredient.',
          'Tambah sekurang-kurangnya satu bahan.',
        ),
      );
      return;
    }

    final requirements = <BusinessJson>[];
    for (final entry in _quantities.entries) {
      if (_excludedIds.contains(entry.key)) continue;
      final item = stock[entry.key];
      final unit = _units[entry.key]!;
      if (item == null || !_compatibleUnits(item.unit, unit)) {
        setState(
          () => _error = _text(
            'Replace any unavailable ingredient before saving.',
            'Gantikan bahan yang tidak tersedia sebelum menyimpan.',
          ),
        );
        return;
      }
      requirements.add({
        'itemId': item.id,
        'unit': unit,
        'quantity': entry.value.text.trim(),
      });
    }

    final configuration = <String, Object?>{
      'menuName': _name.text.trim(),
      'sellingPriceSen': businessMoneySen(_price.text),
      if (_categoryEdited || _categoryId != null) 'categoryId': _categoryId,
      if (_pricePerServing) 'sellingPriceBasis': 'per_serving',
      'servingYield': int.parse(_yield.text.trim()),
      'photoId': _photoId,
      'savedRecipeId': widget.menu?['savedRecipeId'],
      'ingredientRequirements': requirements,
    };

    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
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

    return ListenableBuilder(
      listenable: Listenable.merge([widget.authority, widget.menuChanges]),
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

            final editor = Center(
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
                        _photoSection(),
                        const SizedBox(height: AppSpacing.lg),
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
                          initialValue: _categoryId ?? '',
                          decoration: InputDecoration(
                            labelText: _text('Menu category', 'Kategori menu'),
                          ),
                          items: [
                            DropdownMenuItem(
                              value: '',
                              child: Text(
                                _text('Unclassified', 'Tiada kategori'),
                              ),
                            ),
                            DropdownMenuItem(
                              value: 'food',
                              child: Text(_text('Food', 'Makanan')),
                            ),
                            DropdownMenuItem(
                              value: 'beverage',
                              child: Text(_text('Beverage', 'Minuman')),
                            ),
                          ],
                          onChanged: _saving
                              ? null
                              : (value) => setState(() {
                                  _categoryEdited = true;
                                  _categoryId = value == '' ? null : value;
                                }),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        TextFormField(
                          controller: _price,
                          validator: (value) {
                            try {
                              businessMoneySen(value ?? '');
                              return null;
                            } on FormatException {
                              return _text(
                                'Enter a price with up to two decimal places.',
                                'Masukkan harga hingga dua tempat perpuluhan.',
                              );
                            }
                          },
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            labelText: _text(
                              'Selling Price (RM)',
                              'Harga Jualan (RM)',
                            ),
                            helperText: _pricePerServing
                                ? _text('Per serving', 'Setiap hidangan')
                                : null,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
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
                        TextFormField(
                          controller: _yield,
                          onChanged: (_) => setState(() {}),
                          validator: (value) {
                            final yield = int.tryParse(value?.trim() ?? '');
                            return yield != null && yield >= 1 && yield <= 20
                                ? null
                                : _text(
                                    'Enter 1 to 20 servings.',
                                    'Masukkan 1 hingga 20 hidangan.',
                                  );
                          },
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
                                    _selectionCheckbox(
                                      selected: !_excludedIds.contains(
                                        entry.key,
                                      ),
                                      label:
                                          stock[entry.key]?.name ??
                                          _text('Ingredient', 'Bahan'),
                                      toggle: () => _toggleSelection(
                                        _excludedIds,
                                        entry.key,
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: _text('Remove', 'Buang'),
                                      onPressed: () {
                                        final removed = _quantities.remove(
                                          entry.key,
                                        );
                                        _units.remove(entry.key);
                                        _excludedIds.remove(entry.key);
                                        _resolvedMissing.removeWhere(
                                          (_, id) => id == entry.key,
                                        );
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
                                  enabled: !_excludedIds.contains(entry.key),
                                  onChanged: (_) => setState(() {}),
                                  validator: (value) =>
                                      _validQuantity(
                                        value?.trim() ?? '',
                                        _units[entry.key]!,
                                      )
                                      ? null
                                      : _text(
                                          'Enter a positive quantity valid for this unit.',
                                          'Masukkan kuantiti positif yang sah untuk unit ini.',
                                        ),
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  decoration: InputDecoration(
                                    labelText: _text('Quantity', 'Kuantiti'),
                                    suffixText: _units[entry.key],
                                    helperText: _draftAvailability(
                                      entry.key,
                                      ready ? stock : null,
                                    ),
                                    helperMaxLines: 2,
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
                        const SizedBox(height: AppSpacing.md),
                        const _MenuCostAvailability(),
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
                                    !_saving &&
                                    !_photoBusy &&
                                    !_matchBusy &&
                                    !_unresolved(stock)
                                ? () => _save(stock)
                                : null,
                            child: Text(
                              _saving
                                  ? _text('Saving Menu...', 'Menyimpan Menu...')
                                  : _text('Save Menu', 'Simpan Menu'),
                            ),
                          ),
                        ),
                        if (_saving) const LinearProgressIndicator(),
                      ],
                    ),
                  ),
                ),
              ),
            );
            return PopScope(
              canPop: !_saving,
              child: AbsorbPointer(absorbing: _saving, child: editor),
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
  final bool circular;

  const _WorkspaceMenuPhoto({
    required this.photoId,
    required this.size,
    this.circular = false,
  });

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
        borderRadius: BorderRadius.circular(
          widget.circular ? widget.size / 2 : AppRadius.card,
        ),
        border: widget.circular
            ? null
            : Border.all(color: colors.outlineVariant),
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
