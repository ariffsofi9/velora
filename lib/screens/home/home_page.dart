import '../../services/business_insights_service.dart';
import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../repositories/firestore_inventory_mutations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show appFlavor;
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'widgets_home/bottom_bar.dart';
import '../../logic/low_stock_policy.dart';
import '../../services/android_pilot_policy.dart';
import '../../services/mutation_recovery_service.dart';
import '../../services/real_workspace_origin.dart';
import '../../services/real_inventory_journal.dart'
    if (dart.library.js_interop) '../../services/real_inventory_journal_web.dart';
import '../../services/workspace_inventory_firebase_token_provider.dart';
import '../../services/workspace_inventory_https_transport.dart';
import '../../services/workspace_session.dart';
import '../../services/secure_ai_https_transport.dart';
import '../../services/secure_ai_service.dart';
import '../../services/saved_recipe_https.dart';
import '../../repositories/workspace_activity_repository.dart';
import '../../repositories/workspace_inventory_repository.dart';
import '../../repositories/workspace_saved_recipe_repository.dart';

import '../dashboard/dashboard_page.dart';
import '../inventory/inventory_page.dart';
import '../inventory/stock/stock_adjustment_page.dart';
import '../suggestions/suggestions_page.dart';
import '../settings/settings_page.dart';
import '../notifications/notifications_page.dart';
import '../notifications/notification_service.dart';
import '../../models/inventory_item.dart';
import '../activity/activity_page.dart';
import '../auth/workspace_gate.dart';
import '../inventory/add_item/add_item_page.dart';

/// Explicit offline composition. The handler receives only synthetic requests.
/// An HTTP client, live origin and authentication provider cannot be supplied.
final class OfflineInventoryRest {
  static const projectId = 'velora-spark-test';

  final InventoryHttpsSession session;
  final Future<String?> Function(InventoryHttpsSession) refreshSyntheticBearer;
  final DateTime Function() now;
  final Future<http.Response> Function(http.Request) respond;
  final MutationRecoveryJournal? journal;

  const OfflineInventoryRest({
    required this.session,
    required this.refreshSyntheticBearer,
    this.now = DateTime.now,
    required this.respond,
    this.journal,
  });

  bool _matches(WorkspaceSession workspace) =>
      identical(session.workspace, workspace) &&
      workspace.isActive &&
      workspace.uid.isNotEmpty &&
      session.uid == workspace.uid &&
      session.projectId == projectId &&
      session.emailVerified &&
      session.revision >= 0;

  Future<String?> _refresh(InventoryHttpsSession captured) async {
    if (!session.matches(captured) || !_matches(captured.workspace)) {
      return null;
    }
    try {
      final token = await refreshSyntheticBearer(captured);
      if (!_matches(captured.workspace) ||
          token == null ||
          token.length > 8192) {
        return null;
      }
      final parts = token.split('.');
      if (parts.length != 3 ||
          !parts.every((part) => RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(part))) {
        return null;
      }
      // Local binding only. The canonical backend verifies the signature,
      // account freshness and transactional membership.
      final claims = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      );
      if (claims is! Map<String, dynamic> ||
          claims['sub'] != captured.uid ||
          claims['aud'] != captured.projectId ||
          claims['iss'] !=
              'https://securetoken.google.com/${captured.projectId}' ||
          claims['email_verified'] != true ||
          claims['exp'] is! int ||
          (claims['exp'] as int) <= now().millisecondsSinceEpoch ~/ 1000) {
        return null;
      }
      return token;
    } catch (_) {
      return null;
    }
  }
}

class HomePage extends StatefulWidget {
  final WorkspaceSession workspaceSession;
  final WorkspaceSavedRecipeRepository? savedRecipesRepository;
  final OfflineInventoryRest? offlineInventoryRest;

  const HomePage({
    super.key,
    required this.workspaceSession,
    this.savedRecipesRepository,
    this.offlineInventoryRest,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  int _selectedIndex = 0;
  final _visitedTabs = <int>{0};

  late List<Widget> _pages;
  late WorkspaceInventoryRepository _inventoryRepository;
  late WorkspaceActivityRepository _activityRepository;
  final _inventorySessionChanges =
      StreamController<InventoryHttpsSession?>.broadcast(sync: true);
  HttpsWorkspaceInventory? _inventoryMutations;
  HttpsWorkspaceInventory? _realInventory;
  WorkspaceInventoryTransport? _cookNow;
  String? _inventoryUnavailableMessage;
  http.Client? _realInventoryClient;
  SecureAiService? _recipeService;
  WorkspaceSavedRecipeRepository? _realSavedRecipes;

  static const _businessInsightsEnabled = bool.fromEnvironment(
    'VELORA_BUSINESS_INSIGHTS_ENABLED',
    defaultValue: false,
  );

  BusinessInsightsService? _businessInsightsService;
  BusinessSalesCoordinator? _businessSalesCoordinator;
  WorkspaceMenuCoordinator? _workspaceMenuCoordinator;
  final _menuCreated = ValueNotifier(0);
  int _realInventoryRevision = 0;
  AndroidPilotPolicy? _policy;
  WorkspaceSession? _recoverySession;
  NotificationService? _notifications;
  StreamSubscription<List<InventoryItem>>? _notificationSubscription;
  int _notificationRevision = 0;
  bool _notificationsForeground = true;
  late final _buildPolicy = AndroidPilotPolicy.fromBuildConfiguration(
    isWeb: kIsWeb,
    platform: defaultTargetPlatform,
    androidFlavor: appFlavor,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.workspaceSession.addListener(_watchNotifications);
    _configureRepositories();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final policy =
        context
            .dependOnInheritedWidgetOfExactType<AndroidPilotAuthScope>()
            ?.dependencies
            .policy ??
        _buildPolicy;
    if (!identical(_policy, policy)) {
      _policy = policy;
      _configureInventoryMutations();
      _configureNotifications();
      _configurePages();
    }
  }

  @override
  void didUpdateWidget(covariant HomePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final sessionChanged = !identical(
      oldWidget.workspaceSession,
      widget.workspaceSession,
    );
    final transportChanged = !identical(
      oldWidget.offlineInventoryRest,
      widget.offlineInventoryRest,
    );
    if (sessionChanged) {
      oldWidget.workspaceSession.removeListener(_watchNotifications);
      widget.workspaceSession.addListener(_watchNotifications);
      _configureRepositories();
      _visitedTabs
        ..clear()
        ..add(_selectedIndex);
    }
    if (sessionChanged || transportChanged) {
      _configureInventoryMutations();
      _configureNotifications();
    }
    if (sessionChanged ||
        transportChanged ||
        !identical(
          oldWidget.savedRecipesRepository,
          widget.savedRecipesRepository,
        )) {
      _configurePages();
    }
  }

  void _configureInventoryMutations() {
    _invalidateInventoryMutations();
    _inventoryUnavailableMessage = null;
    final config = widget.offlineInventoryRest;
    final workspace = widget.workspaceSession;
    final policy = _policy;
    if (policy == null ||
        policy.state != AndroidPilotState.normal ||
        _buildPolicy.state != AndroidPilotState.normal) {
      _inventoryUnavailableMessage =
          'Inventory changes are unavailable in this app configuration.';
      return;
    }
    if (config == null) {
      _configureRealInventory(workspace, policy);
      return;
    }
    if (!config._matches(workspace)) return;
    late final HttpsWorkspaceInventory adapter;
    adapter = HttpsWorkspaceInventory(
      pilotPolicy: policy,
      endpoint: Uri.https('inventory.offline.invalid'),
      projectId: OfflineInventoryRest.projectId,
      endpointProjectId: OfflineInventoryRest.projectId,
      client: MockClient(config.respond),
      currentSession: () =>
          identical(_inventoryMutations, adapter) && config._matches(workspace)
          ? config.session
          : null,
      sessionChanges: _inventorySessionChanges.stream,
      idToken: config._refresh,
      journal: config.journal,
    );
    _inventoryMutations = adapter;
  }

  void _configureRealInventory(
    WorkspaceSession workspace,
    AndroidPilotPolicy policy,
  ) {
    const project = HttpsWorkspaceInventory.realProject;
    // Keep the explicit false build for rollback and historical REST recovery.
    const direct = bool.fromEnvironment(
      'VELORA_FIRESTORE_INVENTORY',
      defaultValue: true,
    );
    final restOrigin =
        !kIsWeb || isApprovedWorkspaceBrowserOrigin(Uri.base.origin);
    final recipeFrontend = workspaceRecipeFrontend(
      isWeb: kIsWeb,
      origin: kIsWeb ? Uri.base.origin : '',
    );
    if (!direct && !restOrigin) {
      _inventoryUnavailableMessage =
          'Open Velora on its approved web address or use the REAL Android app to change inventory.';
      return;
    }
    final FirebaseAuth auth;
    try {
      auth = FirebaseAuth.instance;
    } catch (_) {
      _inventoryUnavailableMessage =
          'Inventory changes require the configured REAL app and a verified session.';
      return;
    }
    if (auth.app.options.projectId != project) {
      _inventoryUnavailableMessage =
          'Inventory changes are unavailable for this Firebase project.';
      return;
    }
    final session = InventoryHttpsSession(
      workspace: workspace,
      projectId: project,
      uid: workspace.uid,
      emailVerified: auth.currentUser?.emailVerified == true,
      revision: ++_realInventoryRevision,
    );
    late final client = _realInventoryClient = http.Client();
    InventoryHttpsSession? currentSession() {
      final user = auth.currentUser;
      return _realInventoryRevision == session.revision &&
              workspace.isActive &&
              user?.uid == workspace.uid &&
              user?.emailVerified == true
          ? session
          : null;
    }

    late final tokenProvider = WorkspaceInventoryFirebaseTokenProvider(
      auth: auth,
      projectId: project,
      currentSession: currentSession,
    );
    final store = realInventoryJournal(workspace, directFirestore: direct);

    if (_businessInsightsEnabled &&
        restOrigin &&
        project == HttpsWorkspaceInventory.realProject &&
        workspace.isActive &&
        currentSession() != null) {
      WorkspaceSession? currentBusinessWorkspace() {
        if (_realInventoryRevision != session.revision ||
            !identical(widget.workspaceSession, workspace) ||
            !workspace.isActive ||
            currentSession() == null ||
            auth.currentUser?.uid != workspace.uid ||
            auth.currentUser?.emailVerified != true) {
          return null;
        }

        return workspace;
      }

      void requireBusinessAuthority() {
        if (!identical(currentBusinessWorkspace(), workspace)) {
          throw const BusinessInsightsFailure('stale-session');
        }
      }

      final businessTransport = BusinessInsightsTransport(
        client: client,
        origin: Uri.https(HttpsWorkspaceInventory.realHost, ''),
        freshToken: () async {
          requireBusinessAuthority();

          final token = await tokenProvider.call(session, forceRefresh: false);

          requireBusinessAuthority();

          return token;
        },
        requireCurrent: requireBusinessAuthority,
      );

      final businessService = BusinessInsightsService(
        workspace: workspace,
        currentWorkspace: currentBusinessWorkspace,
        transport: businessTransport,
      );

      _businessInsightsService = businessService;

      if (store != null) {
        _workspaceMenuCoordinator = WorkspaceMenuCoordinator(
          service: businessService,
          journal: WorkspaceMenuJournal(
            store: store,
            projectId: project,
            workspace: workspace,
          ),
        );

        _businessSalesCoordinator = BusinessSalesCoordinator(
          service: businessService,
          journal: BusinessSalesJournal(
            store: store,
            projectId: project,
            workspace: workspace,
          ),
        );
      }
    }
    if (recipeFrontend.savedRecipes && currentSession() != null) {
      final savedSession = SavedRecipeSession(
        projectId: project,
        uid: session.uid,
        revision: session.revision,
        emailVerified: auth.currentUser?.emailVerified == true,
        workspace: workspace,
      );
      SavedRecipeSession? currentSaved() =>
          _realInventoryRevision == session.revision &&
              workspace.canReadCached &&
              auth.currentUser?.uid == workspace.uid &&
              auth.currentUser?.emailVerified == true
          ? savedSession
          : null;
      final port = SavedRecipeHttps(
        client,
        currentSaved,
        () => tokenProvider.call(session, forceRefresh: false),
        classifiedRecipes: true,
      );
      _realSavedRecipes = WorkspaceSavedRecipeRepository(
        pilotPolicy: policy,
        currentSession: currentSaved,
        sessionChanges: _inventorySessionChanges.stream.map((_) => null),
        readPort: port,
        observationPort: port,
        mutationPort: port,
        journal: store,
      );
    }
    if (store != null) {
      final inventorySdk = direct
          ? FirestoreInventoryMutations.sdk(
              FirebaseFirestore.instanceFor(app: auth.app),
              store.sha256,
            )
          : null;
      final cookNowMode = cookNowModeForClient(
        mode: const String.fromEnvironment('VELORA_COOK_NOW_QUALIFICATION'),
        workspace: workspace,
        android: !kIsWeb && defaultTargetPlatform == TargetPlatform.android,
        debug: kDebugMode,
        browserOrigin: kIsWeb ? Uri.base.origin : '',
      );
      if (cookNowMode != null && inventorySdk != null) {
        _cookNow = WorkspaceInventoryTransport(
          pilotPolicy: policy,
          endpoint: Uri.https(WorkspaceInventoryTransport.realHost),
          projectId: project,
          endpointProjectId: project,
          client: client,
          currentSession: currentSession,
          sessionChanges: _inventorySessionChanges.stream,
          idToken: (captured) =>
              tokenProvider.call(captured, forceRefresh: false),
          guardedStore: store,
          recipeQualification: cookNowMode,
          recipePreflight: inventorySdk.checkServer,
        );
      }
      _realInventory = inventorySdk != null
          ? WorkspaceInventoryTransport.firestore(
              repository: inventorySdk,
              pilotPolicy: policy,
              currentSession: currentSession,
              sessionChanges: _inventorySessionChanges.stream,
              guardedStore: store,
            )
          : HttpsWorkspaceInventory(
              pilotPolicy: policy,
              endpoint: Uri.https(HttpsWorkspaceInventory.realHost),
              projectId: project,
              endpointProjectId: project,
              client: client,
              currentSession: currentSession,
              sessionChanges: _inventorySessionChanges.stream,
              idToken: tokenProvider.call,
              guardedStore: store,
            );
      if (_realInventory != null) {
        _recoverySession = workspace;
        workspace.addListener(_recoverInventory);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && identical(_recoverySession, workspace)) {
            _recoverInventory();
          }
        });
      }
    } else {
      _inventoryUnavailableMessage =
          'Inventory changes require durable storage on a supported device or browser.';
    }
    if (!recipeFrontend.discover) {
      return;
    }
    final aiSession = SecureAiHttpsSession(
      uid: session.uid,
      projectId: project,
      revision: session.revision,
      emailVerified: auth.currentUser?.emailVerified == true,
      workspace: workspace,
    );
    final recipeTransport = SecureAiHttpsTransport(
      pilotPolicy: policy,
      endpoint: Uri.https(HttpsWorkspaceInventory.realHost),
      projectId: project,
      endpointProjectId: project,
      client: client,
      currentSession: () => currentSession() == null ? null : aiSession,
      sessionChanges: _inventorySessionChanges.stream.map((_) => null),
      sessionScope: workspace,
      now: () => DateTime.now().millisecondsSinceEpoch,
      idToken: (captured) async =>
          identical(captured, aiSession) && currentSession() != null
          ? tokenProvider.call(session, forceRefresh: false)
          : null,
      enabled: recipeFrontend.discover,
      classifiedRecipes: true,
      timeout: const Duration(seconds: 45),
    );
    _recipeService = SecureAiService(
      pilotPolicy: policy,
      currentSession: () => currentSession()?.workspace,
      cacheProjectId: project,
      currentCacheSession: () =>
          _realInventoryRevision == session.revision &&
              workspace.canReadCached &&
              auth.currentUser?.uid == workspace.uid &&
              auth.currentUser?.emailVerified == true
          ? workspace
          : null,
      transport: recipeTransport,
      timeout: const Duration(seconds: 55),
    );
  }

  void _invalidateInventoryMutations() {
    _recoverySession?.removeListener(_recoverInventory);
    _recoverySession = null;
    if (_inventoryMutations == null &&
        _realInventory == null &&
        _realInventoryClient == null) {
      return;
    }
    ++_realInventoryRevision;
    _inventoryMutations = null;
    _realInventory = null;
    _cookNow = null;
    _recipeService = null;
    unawaited(_realSavedRecipes?.dispose());
    _realSavedRecipes = null;
    _businessSalesCoordinator = null;
    _workspaceMenuCoordinator = null;
    _businessInsightsService = null;
    _inventorySessionChanges.add(null);
    _realInventoryClient?.close();
    _realInventoryClient = null;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.workspaceSession.removeListener(_watchNotifications);
    _stopNotifications();
    _notifications?.dispose();
    _notifications = null;
    _invalidateInventoryMutations();
    _menuCreated.dispose();
    unawaited(_inventorySessionChanges.close());
    super.dispose();
  }

  void _recoverInventory() {
    if (_recoverySession?.isActive == true) {
      unawaited(
        _realInventory?.recoverPending(skipRecipeStockOut: _cookNow != null),
      );
      unawaited(_cookNow?.recoverPending());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _notificationsForeground = state == AppLifecycleState.resumed;

    if (_notificationsForeground) {
      _recoverInventory();
      _watchNotifications();
    } else {
      _stopNotifications();
    }
  }

  void _stopNotifications() {
    _notificationRevision++;
    unawaited(_notificationSubscription?.cancel());
    _notificationSubscription = null;
  }

  void _configureNotifications() {
    _stopNotifications();
    _notifications?.dispose();
    _notifications = null;

    if (widget.offlineInventoryRest != null ||
        _policy?.state != AndroidPilotState.normal ||
        _buildPolicy.state != AndroidPilotState.normal) {
      return;
    }

    final workspace = widget.workspaceSession;
    final FirebaseAuth auth;

    try {
      auth = FirebaseAuth.instance;
      if (auth.app.options.projectId != HttpsWorkspaceInventory.realProject) {
        return;
      }
    } catch (_) {
      return;
    }

    bool current() =>
        mounted &&
        identical(workspace, widget.workspaceSession) &&
        auth.currentUser?.uid == workspace.uid &&
        auth.currentUser?.emailVerified == true;

    if (!current() || !workspace.canReadCached) return;

    final service = NotificationService(session: workspace, isCurrent: current);

    _notifications = service;
    _watchNotifications();
  }

  void _watchNotifications() {
    _stopNotifications();

    final service = _notifications;
    final repository = _inventoryRepository;

    if (!_notificationsForeground ||
        service == null ||
        !service.canAccess ||
        !identical(repository.session, service.session)) {
      return;
    }

    if (!service.ready) unawaited(service.load());
    final revision = _notificationRevision;

    _notificationSubscription = repository.watchItems().listen(
      (items) {
        final authorityRevision = service.session.authorityRevision;

        bool fresh() =>
            mounted &&
            _notificationsForeground &&
            revision == _notificationRevision &&
            identical(_notifications, service) &&
            service.session.authorityRevision == authorityRevision &&
            service.canAccess;

        if (fresh()) {
          unawaited(service.observe(items, isFresh: fresh));
        }
      },
      onError: (Object _) {
        // Notifications reports errors from its scoped inventory stream.
      },
    );
  }

  void _configureRepositories() {
    _inventoryRepository = WorkspaceInventoryRepository(
      session: widget.workspaceSession,
    );
    _activityRepository = WorkspaceActivityRepository(
      session: widget.workspaceSession,
    );
  }

  void _configurePages() {
    final stockAdjuster = _realInventory ?? _inventoryMutations;
    _pages = [
      DashboardPage(
        addToMenu: _workspaceMenuCoordinator == null ? null : _addAiSuggestion,
        cookNow: _cookNow,
        notifications: _notifications,
        aiService: _recipeService,
        workspaceSession: widget.workspaceSession,
        inventoryRepository: _inventoryRepository,
        activityRepository: _activityRepository,
        savedRecipesRepository:
            widget.savedRecipesRepository ?? _realSavedRecipes,
        onAddTap: _openAddItem,
        onInventoryTap: () => _changePage(1),
        onStockInTap: stockAdjuster == null
            ? null
            : () => _openStock(StockAdjustmentType.stockIn),
        onStockOutTap: stockAdjuster == null
            ? null
            : () => _openStock(StockAdjustmentType.stockOut),
        onAlertTap: _openNotifications,
        onStockAlertTap: (attention) =>
            _openNotifications(stockAttention: attention),
        onActivityTap: _openActivity,
      ),
      InventoryPage(
        menuService: _businessInsightsService,
        menuCoordinator: _workspaceMenuCoordinator,
        menuCookNow: _cookNow,
        menuAi: _recipeService,
        menuCreated: _menuCreated,
        showStandaloneAdd: false,
        reserveBottomNavigationInset: true,
        workspaceSession: widget.workspaceSession,
        mutationsUnavailableMessage: _inventoryUnavailableMessage,
        repository: _inventoryRepository,
        inventoryCreator: _realInventory ?? _inventoryMutations,
        inventoryUpdater: _realInventory ?? _inventoryMutations,
        stockAdjuster: _realInventory ?? _inventoryMutations,
        lifecycleManager: _realInventory ?? _inventoryMutations,
      ),
      const SizedBox(),
      SuggestionsPage.discover(
        addToMenu: _workspaceMenuCoordinator == null ? null : _addAiSuggestion,
        businessInsightsService: _businessInsightsService,
        businessSalesCoordinator: _businessSalesCoordinator,
        aiService: _recipeService,
        cookNow: _cookNow,
        workspaceSession: widget.workspaceSession,
        repository: _inventoryRepository,
        savedRecipesRepository:
            widget.savedRecipesRepository ?? _realSavedRecipes,
      ),
      SettingsPage(workspaceSession: widget.workspaceSession),
    ];
  }

  Future<void> _addAiSuggestion(
    BuildContext context,
    SecureAiRecipe recipe,
    bool Function() isCurrent,
  ) async {
    final coordinator = _workspaceMenuCoordinator;
    if (!mounted || coordinator == null) return;
    final created = await InventoryPage.addAiSuggestion(
      context,
      coordinator: coordinator,
      repository: _inventoryRepository,
      recipe: recipe,
      isCurrent: () =>
          mounted &&
          isCurrent() &&
          identical(_workspaceMenuCoordinator, coordinator),
    );
    if (created &&
        mounted &&
        identical(_workspaceMenuCoordinator, coordinator)) {
      _menuCreated.value++;
    }
  }

  void _changePage(int index) {
    if (index == 2) {
      _openAddItem();
      return;
    }

    if (index == _selectedIndex) return;
    setState(() {
      _selectedIndex = index;
      _visitedTabs.add(index);
    });
  }

  Route<void>? _featureRoute;

  void _openFeature(WidgetBuilder builder) {
    if (!widget.workspaceSession.canReadCached ||
        _featureRoute?.isActive == true) {
      return;
    }
    final route = MaterialPageRoute<bool>(builder: builder);
    _featureRoute = route;
    unawaited(Navigator.of(context).push<bool>(route));
  }

  void _openAddItem() {
    final creator = _realInventory ?? _inventoryMutations;
    final session = widget.workspaceSession;
    if (session.limitedOffline) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'You\'re offline. Reconnect to the internet to add an item.',
          ),
        ),
      );
      return;
    }
    if (creator != null && session.isActive) {
      _openFeature(
        (_) => AddItemPage(workspaceSession: session, creator: creator),
      );
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _inventoryUnavailableMessage ??
              'Inventory changes are unavailable until secure workspace updates are enabled.',
        ),
      ),
    );
  }

  void _openStock(StockAdjustmentType direction) {
    final session = widget.workspaceSession;
    final repository = _inventoryRepository;
    final adjuster = _realInventory ?? _inventoryMutations;
    if (!session.canReadCached || !identical(repository.session, session)) {
      return;
    }
    if (!session.isActive || adjuster == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            session.limitedOffline
                ? 'Reconnect to the internet to adjust stock.'
                : (_inventoryUnavailableMessage ??
                      'Stock adjustments are unavailable.'),
          ),
        ),
      );
      return;
    }
    _openFeature(
      (_) => InventoryPage(
        workspaceSession: session,
        repository: repository,
        stockAdjuster: adjuster,
        stockAction: direction,
        showStandaloneAdd: false,
      ),
    );
  }

  void _openNotifications({StockAttention? stockAttention}) {
    final workspace = widget.workspaceSession;
    final repository = _inventoryRepository;
    if (!workspace.canReadCached || !identical(repository.session, workspace)) {
      return;
    }
    final mutations = _realInventory ?? _inventoryMutations;
    final service = _notifications;
    _openFeature(
      (_) => NotificationsPage(
        workspaceSession: workspace,
        repository: repository,
        inventoryMutations: mutations,
        initialStockAttention: stockAttention,
        notifications: service,
        onRetryInventory: () {
          if (mounted && identical(_notifications, service)) {
            _watchNotifications();
          }
        },
      ),
    );
  }

  void _openActivity() {
    final session = widget.workspaceSession;
    _openFeature((_) => ActivityPage(workspaceSession: session));
  }

  @override
  Widget build(BuildContext context) {
    final navigation = VeloraBottomBar(
      currentIndex: _selectedIndex,
      onTap: _changePage,
    );
    final content = widget.workspaceSession.canReadCached
        ? KeyedSubtree(
            key: ObjectKey(widget.workspaceSession),
            child: IndexedStack(
              index: _selectedIndex,
              children: [
                for (var index = 0; index < _pages.length; index++)
                  if (_visitedTabs.contains(index))
                    _HomeTab(
                      selected: index == _selectedIndex,
                      child: _pages[index],
                    )
                  else
                    const SizedBox.shrink(),
              ],
            ),
          )
        : const Center(child: Text('Workspace access could not be verified.'));
    return Scaffold(
      extendBody: true,
      body: KeyedSubtree(
        key: const ValueKey('workspace-content'),
        child: content,
      ),
      bottomNavigationBar: navigation,
    );
  }
}

class _HomeTab extends StatefulWidget {
  const _HomeTab({required this.selected, required this.child});

  final bool selected;
  final Widget child;

  @override
  State<_HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<_HomeTab> {
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TickerMode(
    enabled: widget.selected,
    child: ExcludeFocus(
      excluding: !widget.selected,
      child: PrimaryScrollController(
        controller: _scrollController,
        child: widget.child,
      ),
    ),
  );
}
