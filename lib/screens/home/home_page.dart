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
import '../suggestions/business_insights_page.dart';
import '../settings/settings_page.dart';
import '../notifications/notifications_page.dart';
import '../notifications/notification_service.dart';
import '../../models/inventory_item.dart';
import '../activity/activity_page.dart';
import '../auth/workspace_gate.dart';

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
  final _menuJump = ValueNotifier(0);
  final _dashboardRefresh = ValueNotifier(0);
  final _analyticsRevision = ValueNotifier(0);
  final _activityRevision = ValueNotifier(0);
  Route<void>? _activityRoute;
  bool _activityDirty = false;
  final _menuRevision = ValueNotifier(0);
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _revisionWatch;
  Future<void> _revisionStopped = Future.value();
  VoidCallback? _restartRevisionWatch;
  Timer? _revisionFlush;
  int _revisionEpoch = 0;
  (String, String) _lastRevision = ('', '');
  bool _analyticsDirty = false;
  bool _dashboardDirty = false;
  bool _dashboardMenuDirty = false;
  final _dashboardMenuRefresh = ValueNotifier(0);
  final _dashboardSalesRefresh = ValueNotifier(0);
  bool _menuDirty = false;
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
        workspace.canReadCached) {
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
      _restartRevisionWatch = () {
        if (currentBusinessWorkspace() == null) {
          _stopRevisionWatch();
          if (workspace.limitedOffline) {
            // Dashboard clears its authorized data on authority suspension.
            // Reload on reattach even if the server revisions are unchanged.
            _dashboardDirty = true;
            _dashboardMenuDirty = true;
          }
          return;
        }
        if (_revisionWatch != null) return;
        final epoch = _revisionEpoch;
        unawaited(_revisionStopped.then((_) {
          if (!mounted || epoch != _revisionEpoch || _revisionWatch != null ||
              currentBusinessWorkspace() == null) {
            return;
          }
          _revisionWatch = FirebaseFirestore.instanceFor(app: auth.app)
              .doc('cafes/${workspace.cafeId}/sync/revisions')
              .snapshots(includeMetadataChanges: true)
              .listen((snapshot) {
            if (!mounted || epoch != _revisionEpoch ||
                currentBusinessWorkspace() == null ||
                snapshot.metadata.isFromCache || snapshot.metadata.hasPendingWrites) {
              return;
            }
            final data = snapshot.data();
            final sales = data?['sales'];
            final menu = data?['menu'];
            if (data != null && (sales is! String || menu is! String)) return;
            final next = (sales as String? ?? '', menu as String? ?? '');
            final menuChanged = next.$2 != _lastRevision.$2;
            final salesChanged = next.$1 != _lastRevision.$1;
            _menuDirty |= menuChanged;
            _dashboardMenuDirty |= menuChanged;
            _dashboardDirty |= salesChanged;
            _activityDirty |= salesChanged;
            _analyticsDirty |= salesChanged || menuChanged;
            _lastRevision = next;
            if (_dashboardDirty || _dashboardMenuDirty || _menuDirty ||
                _analyticsDirty || _activityDirty) {
              _revisionFlush ??= Timer(Duration.zero, _flushRevision);
            }
          }, onError: (Object _) {
            if (epoch == _revisionEpoch) _stopRevisionWatch();
            // Keep the existing authorized on-demand refresh path.
          });
        }));
      };
      workspace.addListener(_revisionAuthorityChanged);
      _revisionAuthorityChanged();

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

  void _revisionAuthorityChanged() => _restartRevisionWatch?.call();

  void _stopRevisionWatch() {
    _revisionEpoch++;
    _revisionFlush?.cancel();
    _revisionFlush = null;
    final subscription = _revisionWatch;
    _revisionWatch = null;
    if (subscription != null) {
      _revisionStopped = subscription.cancel().then<void>((_) {},
        onError: (Object _) {});
    }
  }

  void _flushRevision() {
    _revisionFlush = null;
    if (!mounted || !widget.workspaceSession.isActive) return;
    if (_activityRoute?.isActive == true) {
      if (_activityDirty) {
        _activityDirty = false;
        _activityRevision.value++;
      }
      return;
    }
    if (_featureRoute?.isActive == true) return;
    if (_selectedIndex == 0) {
      if (_dashboardDirty) {
        _dashboardDirty = false;
        _dashboardSalesRefresh.value++;
      }
      if (_dashboardMenuDirty) {
        _dashboardMenuDirty = false;
        _dashboardMenuRefresh.value++;
      }
    } else if (_selectedIndex == 1 && _menuDirty) {
      _menuDirty = false;
      _menuRevision.value++;
    } else if (_selectedIndex == 2 && _analyticsDirty) {
      _analyticsDirty = false;
      _analyticsRevision.value++;
    }
  }

  void _invalidateInventoryMutations() {
    _businessInsightsService?.workspace.removeListener(_revisionAuthorityChanged);
    _restartRevisionWatch = null;
    _stopRevisionWatch();
    _lastRevision = ('', '');
    _analyticsDirty = _dashboardDirty = _dashboardMenuDirty = _menuDirty = _activityDirty = false;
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
    _menuJump.dispose();
    _dashboardRefresh.dispose();
    _dashboardMenuRefresh.dispose();
    _dashboardSalesRefresh.dispose();
    _analyticsRevision.dispose();
    _activityRevision.dispose();
    _menuRevision.dispose();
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
      if (_revisionWatch == null) _revisionAuthorityChanged();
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

  WorkspaceActivityRepository _activityFeed(int limit) {
    final sales = _businessInsightsService;
    return sales == null
        ? _activityRepository
        : UnifiedWorkspaceActivityReader(_activityRepository, sales, limit: limit);
  }

  void _configurePages() {
    _pages = [
      DashboardPage(
        businessInsightsService: _businessInsightsService,
        businessSalesCoordinator: _businessSalesCoordinator,
        cookNow: _cookNow,
        notifications: _notifications,
        aiService: _recipeService,
        workspaceSession: widget.workspaceSession,
        inventoryRepository: _inventoryRepository,
        activityRepository: _activityFeed(5),
        savedRecipesRepository:
            widget.savedRecipesRepository ?? _realSavedRecipes,
        onInsightsTap: () => _changePage(2),
        onAccountTap: () => _changePage(3),
        onInventoryTap: () => _changePage(1),
        onMenuTap: () {
          _menuJump.value++;
          _changePage(1);
        },
        menuChanges: _dashboardRefresh,
        menuRevision: _dashboardMenuRefresh,
        salesRevision: _dashboardSalesRefresh,
        onAlertTap: _openNotifications,
        onStockAlertTap: (attention) =>
            _openNotifications(stockAttention: attention),
        onActivityTap: _openActivity,
      ),
      InventoryPage(
        menuService: _businessInsightsService,
        menuSales: _businessSalesCoordinator,
        menuCoordinator: _workspaceMenuCoordinator,
        menuCookNow: _cookNow,
        menuAi: _recipeService,
        menuCreated: _menuCreated,
        menuRevision: _menuRevision,
        menuJump: _menuJump,
        showStandaloneAdd: true,
        reserveBottomNavigationInset: true,
        workspaceSession: widget.workspaceSession,
        mutationsUnavailableMessage: _inventoryUnavailableMessage,
        repository: _inventoryRepository,
        inventoryCreator: _realInventory ?? _inventoryMutations,
        inventoryUpdater: _realInventory ?? _inventoryMutations,
        stockAdjuster: _realInventory ?? _inventoryMutations,
        lifecycleManager: _realInventory ?? _inventoryMutations,
      ),
      if (_businessInsightsService case final service?)
        BusinessInsightsPage(
          service: service,
          coordinator: _businessSalesCoordinator,
          savedRecipes: widget.savedRecipesRepository ?? _realSavedRecipes,
          inventoryItems: _inventoryRepository.watchItems(),
          quotaService: _recipeService,
          analyticsRevision: _analyticsRevision,
          mainDestination: true,
        )
      else
        Builder(
          builder: (context) {
            final ms = Localizations.localeOf(context).languageCode == 'ms';
            return Scaffold(
              key: const ValueKey('insights-unavailable'),
              appBar: AppBar(title: Text(ms ? 'Analisis' : 'Insights')),
              body: Center(
                child: Text(
                  ms ? 'Analisis tidak tersedia.' : 'Insights unavailable.',
                ),
              ),
            );
          },
        ),
      SettingsPage(workspaceSession: widget.workspaceSession),
    ];
  }

  void _changePage(int index) {
    if (index == _selectedIndex) return;
    setState(() {
      _selectedIndex = index;
      _visitedTabs.add(index);
    });
    if (index == 0 && !_dashboardDirty) _dashboardRefresh.value++;
    _revisionFlush?.cancel();
    _flushRevision();
  }

  Route<void>? _featureRoute;

  void _openFeature(WidgetBuilder builder) {
    if (!widget.workspaceSession.canReadCached ||
        _featureRoute?.isActive == true) {
      return;
    }
    final route = MaterialPageRoute<bool>(builder: builder);
    _featureRoute = route;
    unawaited(Navigator.of(context).push<bool>(route).then((_) {
      if (identical(_activityRoute, route)) _activityRoute = null;
      if (mounted) _flushRevision();
    }));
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
    if (_featureRoute?.isActive == true || !widget.workspaceSession.canReadCached) return;
    final session = widget.workspaceSession;
    final reader = _activityFeed(20);
    _openFeature((_) => ActivityPage(workspaceSession: session, activityReader: reader,
      salesCoordinator: _businessSalesCoordinator,
      revision: _activityRevision,
    ));
    _activityRoute = _featureRoute;
    _activityDirty = false;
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
