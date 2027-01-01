import '../../logic/inventory_expiry_policy.dart';
import '../../logic/inventory_business_date.dart';
import 'package:velora/logic/inventory_quantity_codec.dart';
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../widgets/auth/brand_intro.dart';

import '../../models/inventory_item.dart';
import '../../repositories/workspace_activity_repository.dart';
import '../../logic/low_stock_policy.dart';
import '../../logic/recipe_stock_preview.dart';
import '../../models/saved_recipe.dart';
import '../../repositories/workspace_inventory_repository.dart';
import '../../repositories/workspace_saved_recipe_repository.dart';
import '../../services/workspace_session.dart';
import '../../services/business_insights_service.dart';
import '../../services/secure_ai_service.dart';
import '../../services/workspace_inventory_https_transport.dart';
import '../../core/theme/app_tokens.dart';
import '../../widgets/loading_skeleton.dart';
import '../../widgets/dashboard/dashboard_content.dart';
import '../suggestions/business_insights_page.dart';
import '../../widgets/dashboard/inventory_health_card.dart';
import '../home/widgets_home/notification_bell.dart';
import '../notifications/notification_service.dart';
import '../home/widgets_home/recent_activity_card.dart';

class DashboardPage extends StatefulWidget {
  final SecureAiService? aiService;
  final BusinessInsightsService? businessInsightsService;
  final BusinessSalesCoordinator? businessSalesCoordinator;
  final Future<void> Function(BuildContext, SecureAiRecipe, bool Function())?
  addToMenu;
  final WorkspaceInventoryTransport? cookNow;
  final WorkspaceSession workspaceSession;
  final WorkspaceSavedRecipeRepository? savedRecipesRepository;
  final WorkspaceInventoryRepository? inventoryRepository;
  final FirebaseFirestore? firestore;
  final WorkspaceActivityRepository? activityRepository;
  final NotificationService? notifications;
  final VoidCallback? onCheckNotifications;
  final VoidCallback? onInsightsTap;
  final VoidCallback? onAccountTap;
  final VoidCallback? onMenuTap;
  final VoidCallback? onWorkspaceTap;
  final Listenable? menuChanges;
  final Listenable? menuRevision;
  final Listenable? salesRevision;
  final VoidCallback? onInventoryTap;
  final VoidCallback? onAlertTap;
  final ValueChanged<StockAttention>? onStockAlertTap;
  final VoidCallback? onActivityTap;

  const DashboardPage({
    super.key,
    required this.workspaceSession,
    this.aiService,
    this.businessInsightsService,
    this.businessSalesCoordinator,
    this.addToMenu,
    this.cookNow,
    this.savedRecipesRepository,
    this.inventoryRepository,
    this.firestore,
    this.activityRepository,
    this.notifications,
    this.onCheckNotifications,
    this.onInsightsTap,
    this.onAccountTap,
    this.onMenuTap,
    this.onWorkspaceTap,
    this.menuChanges,
    this.menuRevision,
    this.salesRevision,
    this.onInventoryTap,
    this.onAlertTap,
    this.onStockAlertTap,
    this.onActivityTap,
  });

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  late WorkspaceInventoryRepository _inventoryRepository;
  late Stream<List<InventoryItem>> _inventoryStream;
  int _activityRefreshRevision = 0;
  List<InventoryItem>? _lastActivityInventory;

  late WorkspaceActivityRepository _activityRepository;
  MaterialPageRoute<void>? _businessRoute;
  Future<List<BusinessJson>>? _menus;
  Future<BusinessJson>? _previousMonth;
  Future<BusinessJson>? _month;
  int? _businessRevision;
  String? _businessMonth;
  DateTime? _selectedReportingMonth;
  Future<BusinessJson>? _historicalReport;

  @override
  void dispose() {
    widget.workspaceSession.removeListener(_businessAuthorityChanged);
    widget.workspaceSession.reportingMonth.removeListener(_reportingMonthChanged);
    widget.menuChanges?.removeListener(_refreshBusiness);
    widget.menuRevision?.removeListener(_refreshMenuRevision);
    widget.salesRevision?.removeListener(_refreshSalesRevision);
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _configure();
    widget.workspaceSession.addListener(_businessAuthorityChanged);
    widget.workspaceSession.reportingMonth.addListener(_reportingMonthChanged);
    widget.menuChanges?.addListener(_refreshBusiness);
    widget.menuRevision?.addListener(_refreshMenuRevision);
    widget.salesRevision?.addListener(_refreshSalesRevision);
    _configureBusiness(shareInitial: true);
  }

  @override
  void didUpdateWidget(covariant DashboardPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.workspaceSession, widget.workspaceSession)) {
      _selectedReportingMonth = null;
      oldWidget.workspaceSession.removeListener(_businessAuthorityChanged);
      oldWidget.workspaceSession.reportingMonth.removeListener(_reportingMonthChanged);
      widget.workspaceSession.addListener(_businessAuthorityChanged);
    widget.workspaceSession.reportingMonth.addListener(_reportingMonthChanged);
    }
    if (!identical(oldWidget.workspaceSession, widget.workspaceSession) ||
        oldWidget.businessInsightsService != widget.businessInsightsService) {
      _configureBusiness();
    }
    if (oldWidget.salesRevision != widget.salesRevision) {
      oldWidget.salesRevision?.removeListener(_refreshSalesRevision);
      widget.salesRevision?.addListener(_refreshSalesRevision);
    }
    if (oldWidget.menuRevision != widget.menuRevision) {
      oldWidget.menuRevision?.removeListener(_refreshMenuRevision);
      widget.menuRevision?.addListener(_refreshMenuRevision);
    }
    if (oldWidget.menuChanges != widget.menuChanges) {
      oldWidget.menuChanges?.removeListener(_refreshBusiness);
      widget.menuChanges?.addListener(_refreshBusiness);
    }
    if (!identical(oldWidget.aiService, widget.aiService) ||
        oldWidget.businessInsightsService != widget.businessInsightsService ||
        oldWidget.businessSalesCoordinator != widget.businessSalesCoordinator ||
        !identical(oldWidget.cookNow, widget.cookNow) ||
        !identical(oldWidget.workspaceSession, widget.workspaceSession) ||
        !identical(
          oldWidget.savedRecipesRepository,
          widget.savedRecipesRepository,
        )) {
      final route = _businessRoute;
      _businessRoute = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (route?.isActive == true) route!.navigator?.removeRoute(route);
      });
    }
    if (!identical(oldWidget.workspaceSession, widget.workspaceSession) ||
        oldWidget.inventoryRepository != widget.inventoryRepository ||
        oldWidget.activityRepository != widget.activityRepository ||
        oldWidget.firestore != widget.firestore) {
      _configure();
    }
  }

  void _businessAuthorityChanged() {
    if (_businessRevision != widget.workspaceSession.authorityRevision) {
      setState(_configureBusiness);
    } else {
      // Verification can finish without advancing the authority revision.
      setState(() {});
    }
  }

  BusinessInsightsService? get _businessService {
    final service = widget.businessInsightsService;
    final workspace = widget.workspaceSession;
    return workspace.isActive && identical(service?.workspace, workspace)
        ? service
        : null;
  }

  Future<List<BusinessJson>> _readMenus(BusinessInsightsService service) async {
    final workspace = service.workspace;
    final revision = workspace.authorityRevision;
    final menus = <String, BusinessJson>{};
    BusinessJson? cursor;
    do {
      if (_businessService != service ||
          workspace.authorityRevision != revision) {
        throw const BusinessInsightsFailure('stale-session');
      }
      final page = await service.readWorkspaceMenus(cursor: cursor);
      for (final raw in page['menus'] as List) {
        final menu = businessObject(raw);
        final id = menu['menuId'] as String;
        if (menus.containsKey(id)) {
          throw const FormatException('Duplicate menu.');
        }
        menus[id] = menu;
      }
      cursor = page['nextCursor'] == null
          ? null
          : businessObject(page['nextCursor']);
    } while (cursor != null);
    return menus.values.toList(growable: false);
  }

  bool _refreshingBusiness = false;
  bool _businessDirty = false;
  bool _menuDirty = false;

  void _refreshMenuRevision() {
    _menuDirty = true;
    unawaited(_refreshRevisionData());
  }

  void _refreshBusiness() {
    _menuDirty = true;
    _refreshSalesRevision();
  }

  void _refreshSalesRevision() {
    _businessDirty = true;
    unawaited(_refreshRevisionData());
  }

  Future<void> _refreshRevisionData() async {
    final service = _businessService;
    if (!mounted || _refreshingBusiness || service == null ||
        !service.workspace.isActive || (!_businessDirty && !_menuDirty)) {
      return;
    }
    final refreshSales = _businessDirty;
    final refreshMenus = _menuDirty;
    _businessDirty = _menuDirty = false;
    _refreshingBusiness = true;
    final authority = service.workspace.authorityRevision;
    final month = malaysiaBusinessDate(DateTime.now()).substring(0, 7);
    final selected = _selectedReportingMonth?.toIso8601String().substring(0, 7);
    final prior = businessForecastPriorMonth(DateTime.now());
    bool current() => mounted && identical(service, _businessService) &&
        service.workspace.isActive && service.workspace.authorityRevision == authority;
    try {
      final months = {month, prior, selected}.whereType<String>();
      final pending = <Future<void>>[];
      if (refreshMenus) {
        pending.add(_readMenus(service).then((menus) {
          if (current()) setState(() => _menus = Future.value(menus));
        }));
      }
      if (refreshSales) {
        for (final key in months) {
          pending.add(service.readMonth(key, shareInitial: true).then((data) {
            if (!current()) return;
            setState(() {
              _businessMonth = month;
              if (key == month) _month = Future.value(data);
              if (key == prior) _previousMonth = Future.value(data);
              if (key != month && key == _selectedReportingMonth?.toIso8601String().substring(0, 7)) {
                _historicalReport = Future.value(data);
              }
            });
          }));
        }
        if (current()) setState(() => _activityRefreshRevision++);
      }
      await Future.wait(pending);
    } catch (_) {
      // Preserve the last authorized data on refresh failure.
    } finally {
      _refreshingBusiness = false;
      if (mounted && (_businessDirty || _menuDirty)) {
        unawaited(_refreshRevisionData());
      }
    }
  }

  void _configureBusiness({bool shareInitial = false}) {
    final service = _businessService;
    _businessRevision = widget.workspaceSession.authorityRevision;
    _menus = service == null ? null : _readMenus(service);
    _businessMonth = malaysiaBusinessDate(DateTime.now()).substring(0, 7);
    _month = service?.readMonth(_businessMonth!, shareInitial: shareInitial);
    _selectedReportingMonth = widget.workspaceSession.reportingMonth.value;
    _reloadHistoricalReport();
    _previousMonth = null;
    _readPreviousMonth();
    // These reads may finish while verified inventory is still loading.
    unawaited(_menus?.then<void>((_) {}, onError: (Object _) {}));
    unawaited(_month?.then<void>((_) {}, onError: (Object _) {}));
  }

  DateTime get _today => DateTime.parse(malaysiaBusinessDate(DateTime.now()));

  void _readPreviousMonth() {
    final month = businessForecastPriorMonth(DateTime.now());
    if (month == null || _previousMonth != null) return;
    _previousMonth = _businessService?.readMonth(month);
    unawaited(_previousMonth?.then<void>((_) {}, onError: (Object _) {}));
  }

  void _reportingMonthChanged() {
    if (!mounted || _businessService == null) return;
    setState(() {
      _selectedReportingMonth = widget.workspaceSession.reportingMonth.value;
      _reloadHistoricalReport();
    });
  }

  void _reloadHistoricalReport() {
    final key = _selectedReportingMonth?.toIso8601String().substring(0, 7);
    _historicalReport = key == null || key == _businessMonth
        ? null
        : _businessService?.readMonth(key, shareInitial: true);
    unawaited(_historicalReport?.then<void>((_) {}, onError: (Object _) {}));
  }

  Future<void> _selectReportingMonth() async {
    final session = widget.workspaceSession;
    final revision = session.authorityRevision;
    final today = _today;
    final current = DateTime(today.year, today.month);
    final selected = await showDatePicker(
      context: context,
      initialDate: _selectedReportingMonth ?? current,
      firstDate: DateTime(1),
      lastDate: today,
      initialDatePickerMode: DatePickerMode.year,
    );
    if (selected == null ||
        !mounted ||
        !identical(session, widget.workspaceSession) ||
        session.authorityRevision != revision ||
        _businessService == null) {
      return;
    }
    final month = DateTime(selected.year, selected.month);
    if (month == (_selectedReportingMonth ?? current)) return;
    session.reportingMonth.value = month == current ? null : month;
  }

  void _openInsights([BusinessInsightsSection? section]) {
    final service = _businessService;
    if (service == null || _businessRoute?.isActive == true) return;
    final route = MaterialPageRoute<void>(
      builder: (_) => BusinessInsightsPage(
        service: service,
        coordinator: widget.businessSalesCoordinator,
        savedRecipes: widget.savedRecipesRepository,
        inventoryItems: _inventoryRepository.watchItems(),
        initialSection: section,
        initialReportingMonth: section == BusinessInsightsSection.salesHistory
            ? _selectedReportingMonth
            : null,
        mainDestination: section == null,
        quotaService: widget.aiService,
      ),
    );
    _businessRoute = route;
    unawaited(
      Navigator.of(context).push(route).whenComplete(() {
        if (identical(_businessRoute, route)) _businessRoute = null;
      }),
    );
  }

  void _showInsights() {
    final callback = widget.onInsightsTap;
    if (callback == null) {
      if (!widget.workspaceSession.isActive || !_hasVerifiedInventory) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _label(
                'Workspace access could not be verified.',
                'Akses ruang kerja tidak dapat disahkan.',
              ),
            ),
          ),
        );
        return;
      }
      _openInsights();
    } else if (widget.workspaceSession.isActive) {
      callback();
    }
  }

  String _label(String en, String ms) =>
      Localizations.localeOf(context).languageCode == 'ms' ? ms : en;

  Widget _heading(
    String title, {
    Widget? action,
    CrossAxisAlignment alignment = CrossAxisAlignment.center,
  }) => Row(
    crossAxisAlignment: alignment,
    children: [
      Expanded(
        child: Semantics(
          header: true,
          child: Text(title, style: Theme.of(context).textTheme.titleMedium),
        ),
      ),
      ?action,
    ],
  );

  Widget _action(String label, VoidCallback? tap, {bool arrow = false}) =>
      TextButton.icon(
        iconAlignment: IconAlignment.end,
        icon: arrow ? const Icon(Icons.chevron_right, size: 16) : null,
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 4),
        ),
        onPressed: tap,
        label: Text(label),
      );

  Widget _briefing(
    AsyncSnapshot<BusinessJson> snapshot,
    List<BusinessDemandForecast> forecasts,
    List<BusinessJson> activeMenus,
  ) {
    final ids = activeMenus.map((menu) => menu['menuId']).toSet();
    final tomorrow = _today.add(const Duration(days: 1));
    final target = tomorrow.toIso8601String().substring(0, 10);
    final previews = forecasts
        .where(
          (item) =>
              ids.contains(item.menuId) && item.daily[target]?.isFinite == true,
        )
        .take(3)
        .toList(growable: false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading(_label("Tomorrow's Demand", 'Permintaan Esok')),
        const SizedBox(height: AppSpacing.sm),
        if (previews.isNotEmpty) ...[
          Text(MaterialLocalizations.of(context).formatMediumDate(tomorrow)),
          for (final (index, forecast) in previews.indexed) ...[
            if (index > 0) const Divider(height: 1, thickness: 1),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          forecast.menuName,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          _label(
                            '≈ ${forecast.daily[target]!.round()} servings',
                            '≈ ${forecast.daily[target]!.round()} hidangan',
                          ),
                          textAlign: TextAlign.end,
                        ),
                      ),
                    ],
                  ),
                  if (forecast.observations > 0) ...[
                    const SizedBox(height: 4),
                    Text(
                      _label(
                        'Based on ${forecast.observations} recorded sales days.',
                        'Berdasarkan ${forecast.observations} hari jualan yang direkodkan.',
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ] else
          Text(
            snapshot.connectionState == ConnectionState.waiting
                ? _label('Loading forecast...', 'Memuatkan ramalan...')
                : snapshot.hasData && !snapshot.hasError
                ? _label(
                    'Insufficient sales data for a forecast.',
                    'Data jualan tidak mencukupi untuk ramalan.',
                  )
                : _label('Forecast unavailable.', 'Ramalan tidak tersedia.'),
          ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: _action(
            _label('View Forecast', 'Lihat ramalan'),
            _businessService == null
                ? null
                : () => _openInsights(BusinessInsightsSection.forecast),
            arrow: true,
          ),
        ),
      ],
    );
  }

  Widget _recommendation(
    String type,
    IconData icon,
    String? name,
    String description,
    VoidCallback? tap,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      key: ValueKey(('dashboard-recommendation', type)),
      color: colors.surface,
      shape: DashboardContent.cardOutline(theme, radius: AppRadius.card),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.card),
        onTap: tap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 17, color: colors.primary),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      type,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colors.primary,
                      ),
                    ),
                  ),
                  if (tap != null) const Icon(Icons.chevron_right, size: 16),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              if (name != null) ...[
                Text(name, style: theme.textTheme.titleSmall),
                const SizedBox(height: AppSpacing.xs),
              ],
              Text(description, style: theme.textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );
  }

  List<BusinessJson> _rows(Object? source) => source is List
      ? source.map(businessObject).toList(growable: false)
      : const [];

  Widget _recommendations(
    List<InventoryItem> items,
    List<BusinessJson> menus,
    List<BusinessDemandForecast> forecasts,
    BusinessJson? analytics,
  ) {
    final stock = {for (final item in items) item.id: item};
    final now = DateTime.now();
    final targetDate = DateTime.parse(
      '${malaysiaBusinessDate(now)}T00:00:00Z',
    ).add(const Duration(days: 1));
    final target = targetDate.toIso8601String().substring(0, 10);
    final forecastByMenu = {
      for (final projection in forecasts) projection.menuId: projection,
    };
    final menuById = {for (final menu in menus) menu['menuId']: menu};
    final prioritized = [
      for (final forecast in forecasts) ?menuById[forecast.menuId],
      for (final menu in menus)
        if (!forecastByMenu.containsKey(menu['menuId'])) menu,
    ];
    BusinessJson? prepare;
    int? preparationCapacity;
    String? nearExpiryIngredient;
    final readyToday = <Object?>{};
    for (final menu in prioritized) {
      try {
        final recipe = SavedRecipeContent.menuPreparation(
          menu['menuName'] as String,
          menu['ingredientRequirements'] as List,
        );
        final batchYield = menu['servingYield'] as int;
        if (recipeStockOutPlan(recipe, stock, now, batchYield) != null) {
          readyToday.add(menu['menuId']);
        }
        final projection = forecastByMenu[menu['menuId']];
        final demand = projection?.daily[target];
        if (projection != null &&
            (demand == null || !demand.isFinite || demand <= 0)) {
          continue;
        }
        final stockDate = projection == null ? now : targetDate;
        if (recipeStockOutPlan(recipe, stock, stockDate, batchYield) == null) {
          continue;
        }
        final capacity = recipeServingCapacity(recipe, stock, stockDate);
        if (capacity == null) continue;
        final nearExpiry = projection == null
            ? null
            : recipe.ingredients
                  .map((ingredient) => stock[ingredient.itemId]!)
                  .where((item) {
                    final days = InventoryBusinessDate.daysUntil(
                      item.expiryDate,
                      now,
                    );
                    return days >= 0 &&
                        days <= InventoryExpiryPolicy.nearExpiryDays;
                  })
                  .firstOrNull
                  ?.name;
        if (prepare != null) {
          final selected = forecastByMenu[prepare['menuId']];
          if (projection == null ||
              (selected != null &&
                  comparePreparationEvidence(
                        projection,
                        selected,
                        target,
                        aNearExpiry: nearExpiry != null,
                        bNearExpiry: nearExpiryIngredient != null,
                      ) >=
                      0)) {
            continue;
          }
        }
        preparationCapacity = capacity;
        nearExpiryIngredient = nearExpiry;
        prepare = menu;
      } on FormatException {
        // Older menu records can be unsuitable for preparation.
      }
    }
    final tomorrow = forecastByMenu[prepare?['menuId']]?.daily[target];
    final preparation = recommendedPreparationServings(
      tomorrow?.toDouble(),
      preparationCapacity,
    );
    final sales = _sales(analytics);
    final promotion = _rows(sales?['bestSelling'])
        .where(
          (row) =>
              readyToday.contains(row['menuId']) &&
              (row['quantity'] as num? ?? 0) > 0,
        )
        .firstOrNull;
    final restockPlans = <({SavedRecipeContent recipe, double demand})>[];
    final restockMenuIds = <Object?>{};
    var validRestockForecast = true;
    var missingLink = false;

    try {
      for (final forecast in forecasts) {
        final menu = menuById[forecast.menuId];
        if (menu == null) continue;

        final demand = forecast.daily[target];

        if (demand == null ||
            !demand.isFinite ||
            demand < 0 ||
            !restockMenuIds.add(forecast.menuId) ||
            menus.where((m) => m['menuId'] == forecast.menuId).length != 1) {
          validRestockForecast = false;
          break;
        }

        final name = menu['menuName'];
        final requirements = menu['ingredientRequirements'];

        if (name is! String || requirements is! List) {
          validRestockForecast = false;
          break;
        }

        final recipe = SavedRecipeContent.menuPreparation(name, requirements);
        if (demand > 0 &&
            recipe.ingredients.any((row) => !stock.containsKey(row.itemId))) {
          missingLink = true;
          validRestockForecast = false;
          break;
        }
        restockPlans.add((recipe: recipe, demand: demand));
      }
    } on FormatException {
      validRestockForecast = false;
    }

    final shortages = validRestockForecast && restockPlans.isNotEmpty
        ? forecastRestockShortages(restockPlans, stock, targetDate)
        : null;
    final predictedRestock = shortages?.firstOrNull;
    final restockEvidence = analytics != null && sales == null
        ? _label('Sales coverage incomplete.', 'Liputan jualan tidak lengkap.')
        : missingLink
        ? _label('Missing ingredient link.', 'Pautan bahan tiada.')
        : !validRestockForecast ||
              (restockPlans.isNotEmpty && shortages == null)
        ? _label(
            'Forecast or usable stock unavailable.',
            'Ramalan atau stok boleh guna tidak tersedia.',
          )
        : restockPlans.isEmpty
        ? _label(
            'Insufficient qualified demand history.',
            'Sejarah permintaan layak tidak mencukupi.',
          )
        : _label(
            'No forecast shortage.',
            'Tiada kekurangan berdasarkan ramalan.',
          );

    final restock =
        items
            .where(
              (item) =>
                  LowStockPolicy.attention(item) == StockAttention.outOfStock,
            )
            .firstOrNull ??
        items
            .where(
              (item) =>
                  LowStockPolicy.attention(item) == StockAttention.lowStock,
            )
            .firstOrNull;
    final recommendations = <Widget>[
      _recommendation(
        _label('PREPARE', 'SEDIAKAN'),
        Icons.soup_kitchen_outlined,
        prepare?['menuName'] as String?,
        prepare == null
            ? _label(
                'No batch-ready menu found.',
                'Tiada menu dengan stok mencukupi.',
              )
            : tomorrow == null || preparation == null
            ? _label(
                'Batch ready. Forecast unavailable.',
                'Kelompok sedia. Ramalan tiada.',
              )
            : _label(
                'Prepare $preparation servings tomorrow.'
                    '${nearExpiryIngredient == null ? '' : ' Check $nearExpiryIngredient (near expiry).'}',
                'Sediakan $preparation hidangan esok.'
                    '${nearExpiryIngredient == null ? '' : ' Semak $nearExpiryIngredient (hampir luput).'}',
              ),
        widget.onMenuTap ?? widget.onInventoryTap,
      ),
      _recommendation(
        _label('PROMOTE', 'PROMOSI'),
        Icons.campaign_outlined,
        menuById[promotion?['menuId']]?['menuName'] as String?,
        promotion == null
            ? _label(
                'No sales-backed, ready menu.',
                'Tiada menu sedia dengan bukti jualan.',
              )
            : _label(
                '${promotion['quantity']} net servings sold this month.',
                '${promotion['quantity']} hidangan jualan bersih bulan ini.',
              ),
        _showInsights,
      ),
      _recommendation(
        _label('RESTOCK', 'TAMBAH STOK'),
        Icons.inventory_2_outlined,
        predictedRestock?.item.name ?? restock?.name,
        predictedRestock != null
            ? _label(
                "Restock ${InventoryQuantityCodec.format(predictedRestock.shortageBase, predictedRestock.item.unit)} ${predictedRestock.item.unit} for $target forecast demand.",
                'Tambah ${InventoryQuantityCodec.format(predictedRestock.shortageBase, predictedRestock.item.unit)} ${predictedRestock.item.unit} untuk ramalan $target.',
              )
            : restock == null || analytics != null && sales == null
            ? restockEvidence
            : _label('Stock threshold reminder.', 'Peringatan ambang stok.'),
        predictedRestock != null ? widget.onInventoryTap : _lowStockTap,
      ),
      _recommendation(
        _label('INSIGHTS', 'ANALISIS'),
        Icons.insights_outlined,
        _label('Business Insights', 'Analisis Perniagaan'),
        _label('Sales, forecasts and advice.', 'Jualan, ramalan dan panduan.'),
        _showInsights,
      ),
    ];
    return Column(
      key: const ValueKey('dashboard-recommendations'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading(
          _label('Recommended for You', 'Cadangan untuk anda'),
          alignment: CrossAxisAlignment.start,
          action: _action(_label('View All', 'Lihat semua'), _showInsights),
        ),
        const SizedBox(height: AppSpacing.sm),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var column = 0; column < 2; column++) ...[
                if (column > 0) const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: recommendations[column]),
                      const SizedBox(height: AppSpacing.sm),
                      Expanded(child: recommendations[column + 2]),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  VoidCallback? get _lowStockTap => widget.onStockAlertTap == null
      ? widget.onAlertTap
      : () => widget.onStockAlertTap!(StockAttention.lowStock);

  BusinessJson? _sales(BusinessJson? result) {
    if (result == null ||
        businessObject(result['coverage'])['salesComplete'] != true) {
      return null;
    }
    return businessObject(result['sales']);
  }

  Widget _performance(AsyncSnapshot<BusinessJson> snapshot) {
    final now = _selectedReportingMonth ?? _today;
    final sales = _sales(snapshot.data);
    final totals = sales == null ? null : businessObject(sales['totals']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: [
            Text(
              _label('Business Overview', 'Ringkasan Perniagaan'),
              maxLines: 1,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            TextButton(
              onPressed: _businessService == null
                  ? null
                  : _selectReportingMonth,
              child: Text(
                MaterialLocalizations.of(context).formatMonthYear(now),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        IntrinsicHeight(
          child: Row(
            children: [
              Expanded(
                child: _metric(
                  _label('Total Sales', 'Jumlah jualan'),
                  totals?['revenueSen'] as int?,
                ),
              ),
              if (widget.workspaceSession.isOwner) ...[
                const VerticalDivider(width: AppSpacing.lg),
                Expanded(
                  child: _metric(
                    _label('Estimated gross profit', 'Anggaran untung kasar'),
                    totals?['grossProfitSen'] as int?,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 2),
        if (snapshot.connectionState == ConnectionState.waiting)
          Text(_label('Loading performance...', 'Memuatkan prestasi...'))
        else if (sales == null)
          Text(
            _label(
              'Sales records unavailable for this period.',
              'Rekod jualan tempoh ini tidak tersedia.',
            ),
          )
        else
          BusinessRevenueChart(
            key: const ValueKey('dashboard-sales-chart'),
            rows: weeklySalesRows(now, _rows(sales['daily'])),
            ms: _label('en', 'ms') == 'ms',
            weekly: true,
            salesAxis: true,
            compactSalesPlot: true,
            compact: true,
            framed: false,
          ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: _action(
            _label('View Sales History', 'Lihat sejarah jualan'),
            _businessService == null
                ? null
                : () => _openInsights(BusinessInsightsSection.salesHistory),
            arrow: true,
          ),
        ),
      ],
    );
  }

  Widget _metric(String label, int? amount) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          label,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 2),
        Text(
          amount == null ? '-' : businessMoneyLabel(amount),
          textAlign: TextAlign.center,
          style: theme.textTheme.titleSmall?.copyWith(
            color: theme.colorScheme.primary,
          ),
        ),
      ],
    );
  }

  void _configure() {
    _lastActivityInventory = null;
    _activityRefreshRevision++;
    _activityRepository =
        widget.activityRepository ??
        WorkspaceActivityRepository(
          session: widget.workspaceSession,
          dataSource: FirestoreWorkspaceActivityDataSource(
            firestore: widget.firestore,
          ),
        );
    _inventoryRepository =
        widget.inventoryRepository ??
        WorkspaceInventoryRepository(session: widget.workspaceSession);
    _inventoryStream = _hasVerifiedInventory
        ? _inventoryRepository.watchItems().map((items) {
            if (!identical(_lastActivityInventory, items)) {
              _lastActivityInventory = items;
              _activityRefreshRevision++;
            }
            return items;
          })
        : const Stream.empty();
  }

  bool get _hasVerifiedInventory =>
      widget.workspaceSession.canReadCached &&
      identical(_inventoryRepository.session, widget.workspaceSession);

  Widget _buildNotificationBell() {
    final service = widget.notifications;
    if (service == null ||
        !identical(service.session, widget.workspaceSession)) {
      return NotificationBell(onTap: widget.onAlertTap, compact: true);
    }
    return ListenableBuilder(
      listenable: Listenable.merge([service, widget.workspaceSession]),
      builder: (context, _) => NotificationBell(
        onTap: widget.onAlertTap,
        compact: true,
        unreadCount: _hasVerifiedInventory ? service.unreadCount : 0,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.firestore == null
        ? FirebaseAuth.instance.currentUser
        : null;
    final verifiedUser =
        user?.uid == widget.workspaceSession.uid && user?.emailVerified == true
        ? user
        : null;
    const darkTheme = Brightness.dark;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: AppSpacing.minTouchTarget,
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        systemOverlayStyle: SystemUiOverlayStyle.light.copyWith(
          statusBarColor: AppColors.primary,
        ),
        title: Theme(
          data: Theme.of(context).copyWith(brightness: darkTheme),
          child: const Row(
            children: [
              VeloraBrandSymbol(size: 28, useSplashPalette: true),
              SizedBox(width: AppSpacing.sm),
              VeloraWordmark(height: 16),
            ],
          ),
        ),
        actions: [
          Theme(
            data: Theme.of(
              context,
            ).copyWith(colorScheme: const ColorScheme.dark()),
            child: _buildNotificationBell(),
          ),
          if (widget.onAccountTap != null)
            IconButton(
              tooltip: _label('Account', 'Akaun'),
              onPressed: widget.onAccountTap,
              icon: CircleAvatar(
                radius: 14,
                foregroundImage: verifiedUser?.photoURL?.isNotEmpty == true
                    ? NetworkImage(verifiedUser!.photoURL!)
                    : null,
                child: const Icon(Icons.person_outline, size: 17),
              ),
            ),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: StreamBuilder<List<InventoryItem>>(
          key: ObjectKey(_inventoryStream),
          stream: _inventoryStream,
          builder: (context, snapshot) {
            if (!_hasVerifiedInventory || snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const InventoryHealthCard(unavailable: true),
                      if (_hasVerifiedInventory)
                        _action(
                          _label('Retry', 'Cuba lagi'),
                          () => setState(_configure),
                        ),
                    ],
                  ),
                ),
              );
            }
            if (!snapshot.hasData) return const _DashboardSkeleton();
            final items = snapshot.data!;
            final low = items
                .where(
                  (item) =>
                      LowStockPolicy.attention(item) == StockAttention.lowStock,
                )
                .length;
            final user = widget.firestore == null
                ? FirebaseAuth.instance.currentUser
                : null;
            final businessCurrent =
                _businessService != null &&
                _businessRevision == widget.workspaceSession.authorityRevision;
            final episode = (widget.workspaceSession, widget.workspaceSession.authorityRevision, _businessService);
            return FutureBuilder<List<BusinessJson>>(
              key: ValueKey(episode),
              future: businessCurrent ? _menus : null,
              builder: (context, menus) => FutureBuilder<BusinessJson>(
                key: ValueKey(episode),
                future: businessCurrent ? _month : null,
                builder: (context, month) => FutureBuilder<BusinessJson>(
                  key: ValueKey(episode),
                  future: businessCurrent ? _previousMonth : null,
                  builder: (context, previous) {
                    final forecasts = month.data == null
                        ? <BusinessDemandForecast>[]
                        : businessDemandForecasts(
                            month.data!,
                            previousMonth: previous.data,
                            useObservedOperatingDays: true,
                          );
                    return DashboardContent(
                      firstName:
                          user?.uid == widget.workspaceSession.uid &&
                              user?.emailVerified == true
                          ? user?.displayName
                          : null,
                      businessIdentity: widget.workspaceSession.businessName,
                      onWorkspaceTap: widget.onWorkspaceTap,
                      notificationBell: const SizedBox.shrink(),
                      totalItems: items.length,
                      activeMenus: menus.data?.length.toString() ?? '\u2014',
                      lowStock: low,
                      onInventoryTap: widget.onInventoryTap,
                      onMenuTap: widget.onMenuTap ?? widget.onInventoryTap,
                      onLowStockTap: _lowStockTap,
                      briefing: _briefing(
                        month,
                        forecasts,
                        menus.data ?? const [],
                      ),
                      recommendations: _recommendations(
                        items,
                        menus.data ?? const [],
                        forecasts,
                        month.data,
                      ),
                      businessPerformance: _selectedReportingMonth == null
                          ? _performance(month)
                          : FutureBuilder<BusinessJson>(
                              future: businessCurrent
                                  ? _historicalReport
                                  : null,
                              builder: (context, report) =>
                                  _performance(report),
                            ),
                      recentActivity: RecentActivityCard(
                        workspaceSession: widget.workspaceSession,
                        activityRepository: _activityRepository,
                        refreshRevision: _activityRefreshRevision,
                        previewLimit: 3,
                        dashboardDensity: true,
                        onViewAll: widget.onActivityTap,
                      ),
                    );
                  },
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _DashboardSkeleton extends StatelessWidget {
  const _DashboardSkeleton();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final scale = MediaQuery.textScalerOf(context).scale(14);
      final split =
          constraints.maxWidth >= AppLayout.dashboardSplitWidth && scale <= 19;
      final gutter = AppLayout.pageMargin(constraints.maxWidth);
      const activity = SkeletonRows(count: 3, leadingSize: 28, rowHeight: 56);
      final summary = LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 345 && scale <= 19 ? 4 : 2;
          final tileWidth =
              (constraints.maxWidth - (columns - 1) * AppSpacing.sm) / columns;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SkeletonBlock(height: 60),
              const SizedBox(height: AppSpacing.md),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (var index = 0; index < 4; index++)
                    SkeletonBlock(width: tileWidth, height: 60),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              const SkeletonBlock(height: 60),
              const SizedBox(height: AppSpacing.lg),
              const Align(
                alignment: AlignmentDirectional.centerStart,
                child: SkeletonBlock(width: 112, height: 18),
              ),
              const SizedBox(height: AppSpacing.sm),
              const SkeletonBlock(height: 64),
            ],
          );
        },
      );
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AppLayout.dashboardMaxWidth,
          ),
          child: LoadingSkeleton(
            key: const ValueKey('dashboard-loading'),
            label: Localizations.localeOf(context).languageCode == 'ms'
                ? 'Memuatkan papan pemuka'
                : 'Loading dashboard',
            child: ListView(
              padding: EdgeInsets.symmetric(
                horizontal: gutter,
                vertical: AppSpacing.lg,
              ),
              children: [
                const Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: SkeletonBlock(width: 180, height: 36),
                ),
                const SizedBox(height: AppSpacing.lg),
                if (split)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 3, child: summary),
                      const SizedBox(width: AppSpacing.lg),
                      const Expanded(flex: 2, child: activity),
                    ],
                  )
                else ...[
                  summary,
                  const SizedBox(height: AppSpacing.lg),
                  activity,
                ],
              ],
            ),
          ),
        ),
      );
    },
  );
}
