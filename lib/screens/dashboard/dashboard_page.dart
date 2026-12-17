import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/inventory_item.dart';
import '../../repositories/workspace_activity_repository.dart';
import '../../logic/low_stock_policy.dart';
import '../../logic/inventory_expiry_policy.dart';
import '../../repositories/workspace_inventory_repository.dart';
import '../../repositories/workspace_saved_recipe_repository.dart';
import '../../services/workspace_session.dart';
import '../../services/secure_ai_service.dart';
import '../../services/workspace_inventory_https_transport.dart';
import '../../core/theme/app_tokens.dart';
import '../../widgets/loading_skeleton.dart';
import '../../widgets/dashboard/dashboard_content.dart';
import '../../widgets/workspace_profile_avatar.dart';
import '../../services/android_pilot_policy.dart';
import '../auth/workspace_gate.dart';
import '../../widgets/dashboard/inventory_health_card.dart';
import '../home/widgets_home/notification_bell.dart';
import '../notifications/notification_service.dart';
import '../home/widgets_home/recent_activity_card.dart';
import '../suggestions/suggestions_page.dart';

class DashboardPage extends StatefulWidget {
  final SecureAiService? aiService;
  final WorkspaceInventoryTransport? cookNow;
  final WorkspaceSession workspaceSession;
  final WorkspaceSavedRecipeRepository? savedRecipesRepository;
  final WorkspaceInventoryRepository? inventoryRepository;
  final FirebaseFirestore? firestore;
  final WorkspaceActivityRepository? activityRepository;
  final NotificationService? notifications;
  final VoidCallback? onCheckNotifications;
  final VoidCallback? onAddTap;
  final VoidCallback? onInventoryTap;
  final VoidCallback? onStockInTap;
  final VoidCallback? onStockOutTap;
  final VoidCallback? onAlertTap;
  final ValueChanged<StockAttention>? onStockAlertTap;
  final VoidCallback? onActivityTap;

  const DashboardPage({
    super.key,
    required this.workspaceSession,
    this.aiService,
    this.cookNow,
    this.savedRecipesRepository,
    this.inventoryRepository,
    this.firestore,
    this.activityRepository,
    this.notifications,
    this.onCheckNotifications,
    this.onAddTap,
    this.onInventoryTap,
    this.onStockInTap,
    this.onStockOutTap,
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
  Future<bool>? _firstDashboardVisit;

  late WorkspaceActivityRepository _activityRepository;
  MaterialPageRoute<void>? _discoverRoute;

  @override
  void initState() {
    super.initState();
    _configure();
  }

  @override
  void didUpdateWidget(covariant DashboardPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.workspaceSession, widget.workspaceSession)) {
      _firstDashboardVisit = null;
    }
    if (!identical(oldWidget.aiService, widget.aiService) ||
        !identical(oldWidget.cookNow, widget.cookNow) ||
        !identical(oldWidget.workspaceSession, widget.workspaceSession) ||
        !identical(
          oldWidget.savedRecipesRepository,
          widget.savedRecipesRepository,
        )) {
      final route = _discoverRoute;
      _discoverRoute = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (route != null && route.isActive) {
          route.navigator?.removeRoute(route);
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

  Future<bool> _recordDashboardVisit(WorkspaceSession session) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted ||
          !identical(session, widget.workspaceSession) ||
          !session.canReadCached) {
        return false;
      }
      final key = 'velora_dashboard_visited_${session.uid}';
      if (prefs.getBool(key) ?? false) return false;
      return await prefs.setBool(key, true);
    } catch (_) {
      // A local preferences failure must not block the Dashboard.
      return false;
    }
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

  int _nearExpiryCount(List<InventoryItem> items) => items
      .where((item) => InventoryExpiryPolicy.isNearExpiry(item.expiryDate))
      .length;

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
                onInventoryTap: widget.onInventoryTap == null
                    ? null
                    : () {
                        navigator.pop();
                        widget.onInventoryTap!();
                      },
                aiService: widget.aiService,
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

  void _showMutationsUnavailable(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          Localizations.localeOf(context).languageCode == 'ms'
              ? 'Perubahan inventori tidak tersedia sehingga kemas kini ruang kerja yang selamat didayakan.'
              : 'Inventory changes are unavailable until secure workspace updates are enabled.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: StreamBuilder<List<InventoryItem>>(
          key: ObjectKey(_inventoryStream),
          stream: _inventoryStream,
          builder: (context, snapshot) {
            if (!_hasVerifiedInventory || snapshot.hasError) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: InventoryHealthCard(unavailable: true),
                ),
              );
            }
            if (!snapshot.hasData) {
              return const _DashboardSkeleton();
            }

            final items = snapshot.data!;
            var lowStock = 0, outOfStock = 0;
            for (final item in items) {
              switch (LowStockPolicy.attention(item)) {
                case StockAttention.lowStock:
                  lowStock++;
                case StockAttention.outOfStock:
                  outOfStock++;
                case null:
                  break;
              }
            }
            final user = widget.firestore == null
                ? FirebaseAuth.instance.currentUser
                : null;

            final pilot = AndroidPilotAuthScope.read(context);

            final showAvatar =
                user != null &&
                widget.firestore == null &&
                (pilot == null ||
                    pilot.policy.state == AndroidPilotState.normal);

            return DashboardContent(
              firstDashboardVisit: _firstDashboardVisit ??=
                  _recordDashboardVisit(widget.workspaceSession),
              firstName: user?.displayName,
              photoUrl: null,
              avatar: showAvatar
                  ? WorkspaceProfileAvatar(
                      auth: FirebaseAuth.instance,
                      session: widget.workspaceSession,
                      displayName: user.displayName ?? '',
                      radius: 15,
                      usePersonFallback: true,
                    )
                  : null,
              businessIdentity:
                  widget.workspaceSession.businessName ??
                  widget.workspaceSession.workspaceCategory,
              totalItems: items.length,
              nearExpiry: _nearExpiryCount(items),
              lowStock: lowStock,
              outOfStock: outOfStock,
              expired: items
                  .where(
                    (item) => InventoryExpiryPolicy.isExpired(item.expiryDate),
                  )
                  .length,
              notificationBell: _buildNotificationBell(),
              recentActivity: RecentActivityCard(
                workspaceSession: widget.workspaceSession,
                activityRepository: _activityRepository,
                refreshRevision: _activityRefreshRevision,
                onViewAll: widget.onActivityTap,
              ),
              onAddTap:
                  widget.onAddTap ?? () => _showMutationsUnavailable(context),
              onInventoryTap:
                  widget.onInventoryTap ??
                  () => _showMutationsUnavailable(context),
              onSuggestionTap: () => _openSuggestions(context),
              onAlertTap:
                  widget.onAlertTap ?? () => _showMutationsUnavailable(context),
              onStockAlertTap: widget.onStockAlertTap,
              onStockInTap: widget.onStockInTap,
              onStockOutTap: widget.onStockOutTap,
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

// The nested root still offers Back to the enclosing Dashboard route.
class _DiscoverRootRoute extends MaterialPageRoute<void> {
  _DiscoverRootRoute({required super.builder});
  @override
  bool get impliesAppBarDismissal => true;
}
