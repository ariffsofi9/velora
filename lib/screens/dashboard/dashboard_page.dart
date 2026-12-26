import '../../logic/inventory_expiry_policy.dart';
import '../../logic/inventory_business_date.dart';
import 'package:velora/logic/inventory_quantity_codec.dart';
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'dart:math' as math;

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
import '../suggestions/suggestions_page.dart';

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
  final VoidCallback? onMenuTap;
  final VoidCallback? onWorkspaceTap;
  final Listenable? menuChanges;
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
    this.onMenuTap,
    this.onWorkspaceTap,
    this.menuChanges,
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
  MaterialPageRoute<void>? _discoverRoute;
  MaterialPageRoute<void>? _businessRoute;
  Future<List<BusinessJson>>? _menus;
  Future<BusinessJson>? _previousMonth;
  Future<({SecureAiResult result, int requested})?>? _cached;
  String? _cacheLocale;
  bool _lastSevenDays = true;
  Future<BusinessJson>? _month;
  int? _businessRevision;
  String? _businessMonth;

  @override
  void dispose() {
    widget.workspaceSession.removeListener(_businessAuthorityChanged);
    widget.menuChanges?.removeListener(_refreshBusiness);
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _configure();
    widget.workspaceSession.addListener(_businessAuthorityChanged);
    widget.menuChanges?.addListener(_refreshBusiness);
    _configureBusiness();
  }

  @override
  void didUpdateWidget(covariant DashboardPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.workspaceSession, widget.workspaceSession)) {
      oldWidget.workspaceSession.removeListener(_businessAuthorityChanged);
      widget.workspaceSession.addListener(_businessAuthorityChanged);
    }
    if (!identical(oldWidget.workspaceSession, widget.workspaceSession) ||
        oldWidget.businessInsightsService != widget.businessInsightsService) {
      _configureBusiness();
    }
    if (oldWidget.menuChanges != widget.menuChanges) {
      oldWidget.menuChanges?.removeListener(_refreshBusiness);
      widget.menuChanges?.addListener(_refreshBusiness);
    }
    if (oldWidget.aiService != widget.aiService) _restoreCache();
    if (!identical(oldWidget.aiService, widget.aiService) ||
        oldWidget.businessInsightsService != widget.businessInsightsService ||
        oldWidget.businessSalesCoordinator != widget.businessSalesCoordinator ||
        !identical(oldWidget.cookNow, widget.cookNow) ||
        !identical(oldWidget.workspaceSession, widget.workspaceSession) ||
        !identical(
          oldWidget.savedRecipesRepository,
          widget.savedRecipesRepository,
        )) {
      final routes = [_discoverRoute, _businessRoute];
      _discoverRoute = null;
      _businessRoute = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        for (final route in routes) {
          if (route?.isActive == true) route!.navigator?.removeRoute(route);
        }
      });
    }
    if (!identical(oldWidget.workspaceSession, widget.workspaceSession) ||
        oldWidget.inventoryRepository != widget.inventoryRepository ||
        oldWidget.activityRepository != widget.activityRepository ||
        oldWidget.firestore != widget.firestore) {
      _configure();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final locale = Localizations.localeOf(context).languageCode == 'ms'
        ? 'ms'
        : 'en';
    if (locale == _cacheLocale) return;
    _cacheLocale = locale;
    _restoreCache();
  }

  void _restoreCache() {
    _cached = _cacheLocale == null
        ? null
        : widget.aiService?.restoreCached(
            widget.workspaceSession,
            locale: _cacheLocale,
          );
  }

  void _businessAuthorityChanged() {
    if (_businessRevision != widget.workspaceSession.authorityRevision) {
      setState(_configureBusiness);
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

  void _refreshBusiness() => setState(_configureBusiness);

  void _configureBusiness() {
    final service = _businessService;
    _businessRevision = widget.workspaceSession.authorityRevision;
    _menus = service == null ? null : _readMenus(service);
    _businessMonth = malaysiaBusinessDate(DateTime.now()).substring(0, 7);
    _month = service?.readMonth(_businessMonth!);
    _previousMonth = null;
    _readPreviousMonth();
    _restoreCache();
    // These reads may finish while verified inventory is still loading.
    unawaited(_menus?.then<void>((_) {}, onError: (Object _) {}));
    unawaited(_month?.then<void>((_) {}, onError: (Object _) {}));
  }

  DateTime get _today => DateTime.parse(malaysiaBusinessDate(DateTime.now()));

  bool get _periodCrossesMonth => _today.day < 7;

  void _readPreviousMonth() {
    final month = businessForecastPriorMonth(DateTime.now());
    if (month == null || _previousMonth != null) return;
    _previousMonth = _businessService?.readMonth(month);
    unawaited(_previousMonth?.then<void>((_) {}, onError: (Object _) {}));
  }

  void _openInsights(BusinessInsightsSection section) {
    final service = _businessService;
    if (service == null || _businessRoute?.isActive == true) return;
    final route = MaterialPageRoute<void>(
      builder: (_) => BusinessInsightsPage(
        service: service,
        coordinator: widget.businessSalesCoordinator,
        savedRecipes: widget.savedRecipesRepository,
        inventoryItems: _inventoryRepository.watchItems(),
        initialSection: section,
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
      _openSuggestions(context);
    } else if (widget.workspaceSession.isActive) {
      callback();
    }
  }

  String _label(String en, String ms) =>
      Localizations.localeOf(context).languageCode == 'ms' ? ms : en;

  Widget _section(Widget child, {Color? color}) => Card(
    key: const ValueKey('dashboard-ai-briefing'),
    margin: EdgeInsets.zero,
    color: color,
    elevation: 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
    ),
    child: Padding(padding: const EdgeInsets.all(AppSpacing.md), child: child),
  );

  Widget _heading(String title, {Widget? action}) => Row(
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
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final forecast = forecasts.firstOrNull;
    final days = forecast?.daily.values.toList();
    final semantics = days == null
        ? ''
        : days.map((value) => value.toStringAsFixed(1)).join(', ');
    final servings = days?.firstOrNull;
    final status = snapshot.hasError
        ? _label('Forecast unavailable.', 'Ramalan tidak tersedia.')
        : snapshot.connectionState == ConnectionState.waiting
        ? _label('Loading forecast...', 'Memuatkan ramalan...')
        : snapshot.hasData
        ? _label(
            'Insufficient sales data for a forecast.',
            'Data jualan tidak mencukupi untuk ramalan.',
          )
        : _label('Forecast unavailable.', 'Ramalan tidak tersedia.');
    return _section(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _heading(_label("Today's AI Briefing", 'Ringkasan AI Hari Ini')),
          const SizedBox(height: AppSpacing.sm),
          Text(
            _label('DEMAND FORECAST', 'RAMALAN PERMINTAAN'),
            style: theme.textTheme.labelSmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          if (forecast == null || servings == null)
            Text(status, style: theme.textTheme.bodyMedium)
          else ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    _label(
                      '${servings.toStringAsFixed(1)} servings',
                      '${servings.toStringAsFixed(1)} hidangan',
                    ),
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Semantics(
                  label: _label(
                    'Daily serving estimates: $semantics',
                    'Anggaran hidangan harian: $semantics',
                  ),
                  child: SizedBox(
                    width: 64,
                    height: 28,
                    child: CustomPaint(
                      painter: _DashboardChart(
                        days!,
                        colors.primary,
                        colors.outlineVariant,
                        trend: true,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            Text(
              _label('Estimated demand tomorrow', 'Anggaran permintaan esok'),
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              _label(
                'Review stock for ${forecast.menuName} before preparing.',
                'Semak stok ${forecast.menuName} sebelum menyediakan.',
              ),
              style: theme.textTheme.bodySmall,
            ),
          ],
          _action(
            _label('View Forecast', 'Lihat ramalan'),
            _businessService == null
                ? null
                : () => _openInsights(BusinessInsightsSection.forecast),
            arrow: true,
          ),
        ],
      ),
      color: theme.brightness == Brightness.light
          ? const Color(0xFFEDF5F5)
          : colors.surfaceContainer,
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
    return InkWell(
      onTap: tap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 54),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: colors.secondaryContainer,
                  borderRadius: BorderRadius.circular(AppRadius.card),
                ),
                child: Icon(icon, size: 17, color: colors.primary),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      type,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colors.primary,
                      ),
                    ),
                    if (name != null)
                      Text(name, style: theme.textTheme.titleSmall),
                    Text(description, style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
              if (tap != null)
                Icon(
                  Icons.chevron_right,
                  size: 17,
                  color: colors.onSurfaceVariant,
                ),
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
    SecureAiResult? cached,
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
    final explore = cached?.recipes.where((recipe) {
      try {
        final content = SavedRecipeContent.parse(recipe.toRecipeJson());
        return recipeStockOutPlan(content, stock, DateTime.now(), 1) != null;
      } on FormatException {
        return false;
      }
    }).firstOrNull;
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
                'Stock covers the batch. Qualified forecast unavailable.',
                'Stok mencukupi untuk kelompok ini. Ramalan layak tidak tersedia.',
              )
            : _label(
                'Prepare $preparation servings for $target. Forecast: ${tomorrow.toStringAsFixed(1)}. Stock capacity: $preparationCapacity servings.'
                    '${nearExpiryIngredient == null ? '' : ' Review $nearExpiryIngredient condition (near expiry).'}',
                'Sediakan $preparation hidangan untuk $target. Ramalan: ${tomorrow.toStringAsFixed(1)}. Kapasiti stok: $preparationCapacity hidangan.'
                    '${nearExpiryIngredient == null ? '' : ' Semak keadaan $nearExpiryIngredient (hampir luput).'}',
              ),
        widget.onMenuTap ?? widget.onInventoryTap,
      ),
      _recommendation(
        _label('PROMOTE', 'PROMOSI'),
        Icons.campaign_outlined,
        menuById[promotion?['menuId']]?['menuName'] as String?,
        promotion == null
            ? _label(
                'No sales-backed, batch-ready menu.',
                'Tiada menu sedia kelompok dengan bukti jualan.',
              )
            : _label(
                '${promotion['quantity']} net servings sold this month. Stock covers the batch.',
                '${promotion['quantity']} hidangan jualan bersih bulan ini. Stok mencukupi untuk kelompok.',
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
            : restock == null
            ? restockEvidence
            : '${_label('Stock threshold reminder.', 'Peringatan ambang stok.')} $restockEvidence',
        predictedRestock != null ? widget.onInventoryTap : _lowStockTap,
      ),
      _recommendation(
        _label('EXPLORE', 'TEROKA'),
        Icons.auto_awesome_outlined,
        explore?.title,
        explore == null
            ? _label(
                'Open Insights to explore recipes.',
                'Buka Analisis untuk meneroka resipi.',
              )
            : _label(
                'Cached recipe with stock for one serving.',
                'Resipi tersimpan dengan stok untuk satu hidangan.',
              ),
        _showInsights,
      ),
    ];
    return Column(
      key: const ValueKey('dashboard-recommendations'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading(
          _label('Recommended for You', 'Cadangan untuk anda'),
          action: _action(_label('View All', 'Lihat semua'), _showInsights),
        ),
        const SizedBox(height: AppSpacing.xs),
        LayoutBuilder(
          builder: (context, constraints) {
            final twoColumns =
                constraints.maxWidth >= 320 &&
                MediaQuery.textScalerOf(context).scale(14) <= 19;
            final width = twoColumns
                ? (constraints.maxWidth - AppSpacing.md) / 2
                : constraints.maxWidth;
            return Wrap(
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.sm,
              children: [
                for (final recommendation in recommendations)
                  SizedBox(width: width, child: recommendation),
              ],
            );
          },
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

  Widget _performance(
    AsyncSnapshot<BusinessJson> snapshot,
    AsyncSnapshot<BusinessJson> previous,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final sale = _sales(snapshot.data);
    final priorSale = _sales(previous.data);
    final days = <String, BusinessJson>{
      for (final row in _rows(priorSale?['daily']))
        if (row['date'] is String) row['date'] as String: row,
      for (final row in _rows(sale?['daily']))
        if (row['date'] is String) row['date'] as String: row,
    };
    final now = _today;
    final dates = [
      for (var i = _lastSevenDays ? 6 : now.day - 1; i >= 0; i--)
        now.subtract(Duration(days: i)).toIso8601String().substring(0, 10),
    ];
    final current =
        snapshot.connectionState != ConnectionState.waiting &&
        sale != null &&
        (!_lastSevenDays ||
            !_periodCrossesMonth ||
            previous.connectionState != ConnectionState.waiting &&
                priorSale != null);
    final daily = <BusinessJson>[
      if (current)
        for (final date in dates)
          if (days[date] case final row?)
            if (row['revenueSen'] is int) row,
    ];
    final aggregate = sale == null ? null : businessObject(sale['totals']);
    final int? revenue = !current
        ? null
        : !_lastSevenDays
        ? (aggregate?['revenueSen'] as int?)
        : daily.fold<int>(
            0,
            (total, row) => total + (row['revenueSen'] as int),
          );
    final int? profit = !current
        ? null
        : !_lastSevenDays
        ? (aggregate?['grossProfitSen'] as int?)
        : daily.isEmpty || daily.any((row) => row['grossProfitSen'] is! int)
        ? null
        : daily.fold<int>(
            0,
            (total, row) => total + (row['grossProfitSen'] as int),
          );
    final bars = <double?>[
      for (final date in dates)
        if (current && days[date]?['revenueSen'] is int)
          (days[date]!['revenueSen'] as int).toDouble()
        else
          null,
    ];
    final chartLabel = _label(
      'Recorded daily sales revenue',
      'Hasil jualan harian direkodkan',
    );
    final chartValues = [
      for (var i = 0; i < dates.length; i++)
        if (bars[i] case final value?)
          '${dates[i]} ${businessMoneyLabel(value.toInt())}',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading(
          _label('Business Overview', 'Ringkasan Perniagaan'),
          action: PopupMenuButton<bool>(
            tooltip: _label('Sales period', 'Tempoh jualan'),
            initialValue: _lastSevenDays,
            onSelected: (value) => setState(() {
              _lastSevenDays = value;
              if (value) _readPreviousMonth();
            }),
            itemBuilder: (_) => [
              PopupMenuItem(
                value: true,
                child: Text(_label('Last 7 days', '7 hari terakhir')),
              ),
              PopupMenuItem(
                value: false,
                child: Text(_label('This month', 'Bulan ini')),
              ),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _lastSevenDays
                        ? _label('Last 7 days', '7 hari terakhir')
                        : _label('This month', 'Bulan ini'),
                    style: theme.textTheme.labelSmall,
                  ),
                  const Icon(Icons.expand_more, size: 16),
                ],
              ),
            ),
          ),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _metric(_label('Sales revenue', 'Hasil jualan'), revenue),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _metric(
                _label('Estimated gross profit', 'Anggaran untung kasar'),
                profit,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        if (snapshot.connectionState == ConnectionState.waiting ||
            _lastSevenDays &&
                _periodCrossesMonth &&
                previous.connectionState == ConnectionState.waiting)
          Text(_label('Loading performance...', 'Memuatkan prestasi...'))
        else if (!current)
          Text(
            _label(
              'Sales records unavailable for this period.',
              'Rekod jualan tempoh ini tidak tersedia.',
            ),
          )
        else if (chartValues.isEmpty)
          Text(
            _label(
              'No recorded sales in this period.',
              'Tiada jualan direkodkan dalam tempoh ini.',
            ),
          )
        else ...[
          Semantics(
            key: const ValueKey('dashboard-sales-chart'),
            label: '$chartLabel. ${chartValues.join(', ')}',
            child: SizedBox(
              height: 112,
              child: CustomPaint(
                painter: _DashboardChart(
                  bars,
                  colors.primary,
                  colors.outlineVariant,
                  fill: theme.brightness == Brightness.light
                      ? const Color(0xFFD8EAEA)
                      : colors.secondaryContainer,
                ),
              ),
            ),
          ),
          if (_lastSevenDays)
            Row(
              children: [
                for (final date in dates)
                  Expanded(
                    child: Text(
                      MaterialLocalizations.of(
                        context,
                      ).narrowWeekdays[DateTime.parse(date).weekday % 7],
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelSmall,
                    ),
                  ),
              ],
            ),
        ],
        const SizedBox(height: AppSpacing.sm),
        const Divider(height: 1),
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
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: theme.textTheme.bodySmall),
        const SizedBox(height: AppSpacing.xs),
        Text(
          amount == null
              ? _label('Unavailable', 'Tidak tersedia')
              : businessMoneyLabel(amount),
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

  void _openSuggestions(BuildContext context) {
    if (_discoverRoute?.isActive == true) return;
    final session = widget.workspaceSession;
    if (!session.isActive ||
        !identical(_inventoryRepository.session, session)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            Localizations.localeOf(context).languageCode == 'ms'
                ? 'Akses ruang kerja tidak dapat disahkan.'
                : 'Workspace access could not be verified.',
          ),
        ),
      );
      return;
    }
    final navigator = Navigator.of(context);
    final inventory = _inventoryRepository;
    final savedRecipes = widget.savedRecipesRepository;
    final libraryNavigator = GlobalKey<NavigatorState>();
    final route = MaterialPageRoute<void>(
      builder: (_) => NavigatorPopHandler<void>(
        onPopWithResult: (_) => libraryNavigator.currentState?.maybePop(),
        child: Navigator(
          key: libraryNavigator,
          onGenerateRoute: (_) => _DiscoverRootRoute(
            builder: (_) => PopScope<void>(
              canPop: false,
              onPopInvokedWithResult: (didPop, _) {
                if (!didPop && navigator.mounted) navigator.pop();
              },
              child: SuggestionsPage.discover(
                aiService: widget.aiService,
                businessInsightsService: widget.businessInsightsService,
                businessSalesCoordinator: widget.businessSalesCoordinator,
                addToMenu: widget.addToMenu,
                cookNow: widget.cookNow,
                workspaceSession: session,
                repository: inventory,
                savedRecipesRepository: savedRecipes,
              ),
            ),
          ),
        ),
      ),
    );
    _discoverRoute = route;
    navigator.push<void>(route).whenComplete(() {
      if (identical(_discoverRoute, route)) _discoverRoute = null;
    });
  }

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
    return Scaffold(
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
                      _buildNotificationBell(),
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
            return FutureBuilder<List<BusinessJson>>(
              key: ObjectKey(_menus),
              future: businessCurrent ? _menus : null,
              builder: (context, menus) => FutureBuilder<BusinessJson>(
                key: ObjectKey(_month),
                future: businessCurrent ? _month : null,
                builder: (context, month) => FutureBuilder<BusinessJson>(
                  key: ObjectKey(_previousMonth),
                  future: businessCurrent ? _previousMonth : null,
                  builder: (context, previous) => FutureBuilder(
                    key: ObjectKey(_cached),
                    future: _cached,
                    builder: (context, cached) {
                      final forecasts = month.data == null
                          ? <BusinessDemandForecast>[]
                          : businessDemandForecasts(
                              month.data!,
                              previousMonth: previous.data,
                            );
                      return DashboardContent(
                        firstName:
                            user?.uid == widget.workspaceSession.uid &&
                                user?.emailVerified == true
                            ? user?.displayName
                            : null,
                        businessIdentity: widget.workspaceSession.businessName,
                        onWorkspaceTap: widget.onWorkspaceTap,
                        notificationBell: _buildNotificationBell(),
                        totalItems: items.length,
                        activeMenus: menus.data?.length.toString() ?? '\u2014',
                        lowStock: low,
                        onInventoryTap: widget.onInventoryTap,
                        onMenuTap: widget.onMenuTap ?? widget.onInventoryTap,
                        onLowStockTap: _lowStockTap,
                        briefing: _briefing(month, forecasts),
                        recommendations: _recommendations(
                          items,
                          menus.data ?? const [],
                          forecasts,
                          month.data,
                          cached.data?.result,
                        ),
                        businessPerformance: _performance(month, previous),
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
              ),
            );
          },
        ),
      ),
    );
  }
}

class _DashboardChart extends CustomPainter {
  final List<double?> values;
  final Color accent, grid;
  final Color? fill;
  final bool trend;

  _DashboardChart(
    this.values,
    this.accent,
    this.grid, {
    this.fill,
    this.trend = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty || size.isEmpty) return;
    final known = values.whereType<double>().toList();
    if (known.isEmpty) return;
    final max = math.max(known.reduce(math.max), 1.0);
    final paint = Paint()..color = accent;
    if (trend && values.length >= 2) {
      final path = Path();
      for (var i = 0; i < known.length; i++) {
        final x = i * size.width / (values.length - 1);
        final y = size.height - (known[i] / max) * (size.height - 4) - 2;
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(
        path,
        paint
          ..strokeWidth = 1.6
          ..style = PaintingStyle.stroke,
      );
      return;
    }
    final gridPaint = Paint()..color = grid;
    for (var i = 1; i <= 3; i++) {
      final y = i * size.height / 3;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
    final slot = size.width / values.length;
    final width = math.min(slot * .52, 26.0);
    final last = values.lastIndexWhere((value) => value != null);
    for (var i = 0; i < values.length; i++) {
      final value = values[i];
      if (value == null) continue;
      final height = value / max * (size.height - 4);
      final x = (i + .5) * slot - width / 2;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, size.height - height, width, height),
          const Radius.circular(2),
        ),
        paint..color = i == last ? accent : fill ?? accent,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DashboardChart oldDelegate) =>
      oldDelegate.values != values ||
      oldDelegate.accent != accent ||
      oldDelegate.grid != grid ||
      oldDelegate.fill != fill ||
      oldDelegate.trend != trend;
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

// The nested root still offers Back to the enclosing Dashboard route.
class _DiscoverRootRoute extends MaterialPageRoute<void> {
  _DiscoverRootRoute({required super.builder});
  @override
  bool get impliesAppBarDismissal => true;
}
