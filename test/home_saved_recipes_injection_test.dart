import 'package:velora/services/android_pilot_policy.dart';
// Test-only plugin delegates keep Home's existing inventory construction offline.
// ignore_for_file: depend_on_referenced_packages
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart'
    show debugDefaultTargetPlatformOverride, kIsWeb;
import 'package:cloud_firestore/cloud_firestore.dart' show FirebaseFirestore;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth;
import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart';
import 'package:firebase_core_platform_interface/firebase_core_platform_interface.dart';
import 'package:cloud_firestore_platform_interface/cloud_firestore_platform_interface.dart';
import 'package:velora/models/cafe_workspace.dart';
import 'package:velora/repositories/firestore_inventory_mutations.dart';
import 'package:velora/repositories/workspace_saved_recipe_repository.dart'
    as saved;
import 'package:velora/screens/home/home_page.dart';
import 'package:velora/screens/auth/workspace_session_boundary.dart';
import 'package:velora/screens/home/widgets_home/bottom_bar.dart';
import 'package:velora/screens/dashboard/dashboard_page.dart';
import 'package:velora/screens/notifications/notifications_page.dart';
import 'package:velora/screens/inventory/add_item/add_item_page.dart';
import 'package:velora/screens/inventory/inventory_page.dart';
import 'package:velora/services/mutation_recovery_service.dart';
import 'package:velora/services/workspace_inventory_create_service.dart';
import 'package:velora/services/workspace_inventory_https_transport.dart';
import 'package:velora/services/workspace_session.dart';
import 'package:velora/services/workspace_resolver.dart';
import 'mutation_recovery_service_test.dart'
    show FakeMutationPersistence, syntheticSha256;

WorkspaceSession e8Session({CafeRole role = CafeRole.owner}) =>
    WorkspaceSession.fromVerified(
      CafeWorkspace(
        cafeId: 'dashboard-cafe',
        uid: role == CafeRole.owner ? 'owner-a' : 'staff-a',
        ownerUid: 'owner-a',
        role: role,
      ),
    );

class E8SavedFixture
    implements saved.SavedRecipeReadPort, saved.SavedRecipeObservationPort {
  final WorkspaceSession workspace;
  final changes = StreamController<saved.SavedRecipeSession?>.broadcast(
    sync: true,
  );
  late final saved.SavedRecipeSession session;
  late final saved.WorkspaceSavedRecipeRepository repository;
  final operations = <String>[];
  bool populated = false;
  int reconciles = 0;
  E8SavedFixture(this.workspace) {
    session = saved.SavedRecipeSession(
      projectId: 'velora-spark-test',
      uid: workspace.uid,
      revision: 1,
      emailVerified: true,
      workspace: workspace,
    );
    repository = saved.WorkspaceSavedRecipeRepository(
      pilotPolicy: _normalPolicy,
      readPort: this,
      observationPort: this,
      currentSession: () => session,
      sessionChanges: changes.stream,
    );
  }
  @override
  Future<Object?> read(
    saved.SavedRecipeSession session,
    String operation,
    Map<String, Object?> request,
  ) async {
    operations.add(operation);
    final id = 'recipe_${'a' * 64}';
    final common = <String, Object?>{
      'recipeId': id,
      'source': 'workspace-submitted',
      'provenanceEvidence': 'unverified-attribution',
      'submittedAttribution': {
        'kind': 'sample',
        'provider': null,
        'ticketId': null,
      },
      'version': 1,
      'isArchived': false,
      'createdAt': '2026-01-01T00:00:00.000Z',
      'updatedAt': '2026-01-01T00:00:00.000Z',
    };
    if (operation == 'get') {
      return {
        'schemaVersion': 1,
        'cafeId': workspace.cafeId,
        'item': {
          ...common,
          'schemaVersion': 1,
          'projectId': 'velora-spark-test',
          'cafeId': workspace.cafeId,
          'contentDigest': 'b' * 64,
          'createdBy': workspace.uid,
          'updatedBy': workspace.uid,
          'archivedBy': null,
          'archivedAt': null,
          'recipe': {
            'title': 'Offline latte',
            'ingredients': [
              {'itemId': 'milk', 'quantity': 1, 'unit': 'L'},
            ],
            'steps': ['Serve.'],
            'whyRecommended': 'Offline sample.',
          },
        },
      };
    }
    expect(operation, 'list');
    return {
      'schemaVersion': 1,
      'cafeId': workspace.cafeId,
      'items': populated
          ? [
              {...common, 'title': 'Offline latte'},
            ]
          : [],
      'nextCursor': null,
    };
  }

  @override
  Future<Object?> reconcile(
    saved.SavedRecipeSession session,
    Map<String, Object?> request,
  ) async {
    reconciles++;
    throw StateError('Unexpected reconciliation');
  }

  Future<void> close() async {
    await repository.dispose();
    await changes.close();
  }
}

class _Core extends FirebasePlatform {
  _Core([String name = '[DEFAULT]', String projectId = 'offline'])
    : offline = FirebaseAppPlatform(
        name,
        FirebaseOptions(
          apiKey: 'offline',
          appId: 'offline',
          messagingSenderId: 'offline',
          projectId: projectId,
        ),
      );

  final FirebaseAppPlatform offline;
  @override
  FirebaseAppPlatform app([String name = '[DEFAULT]']) => offline;
}

class _NotificationAuth extends FirebaseAuthPlatform {
  _NotificationAuth(String uid, {required bool verified}) {
    _user = _NotificationUser(
      this,
      _NotificationMultiFactor(),
      InternalUserDetails(
        userInfo: InternalUserInfo(
          uid: uid,
          isAnonymous: false,
          isEmailVerified: verified,
        ),
        providerData: const [],
      ),
    );
  }

  late final UserPlatform _user;

  @override
  UserPlatform get currentUser => _user;

  @override
  FirebaseAuthPlatform delegateFor({required FirebaseApp app}) => this;

  @override
  FirebaseAuthPlatform setInitialValues({
    InternalUserDetails? currentUser,
    String? languageCode,
  }) => this;

  @override
  Stream<UserPlatform?> idTokenChanges() => Stream.value(currentUser);
}

class _NotificationUser extends UserPlatform {
  _NotificationUser(super.auth, super.multiFactor, super.user);

  @override
  Future<IdTokenResult> getIdTokenResult(bool forceRefresh) async =>
      _VerifiedTokenResult();
}

class _VerifiedTokenResult extends Fake implements IdTokenResult {
  @override
  Map<String, dynamic> get claims => {'email_verified': true};
}

class _NotificationMultiFactor extends Fake implements MultiFactorPlatform {}

class _Firestore extends FirebaseFirestorePlatform {
  final authority = <String, StreamController<DocumentSnapshotPlatform>>{};
  Future<DocumentSnapshotPlatform> Function()? serverRead;

  @override
  DocumentReferencePlatform doc(String documentPath) =>
      _AuthorityDocument(this, documentPath);

  @override
  FirebaseFirestorePlatform delegateFor({
    required FirebaseApp app,
    required String databaseId,
  }) => this;
  @override
  CollectionReferencePlatform collection(String collectionPath) =>
      _Collection(this, collectionPath);
}

class _AuthorityDocument extends DocumentReferencePlatform {
  _AuthorityDocument(_Firestore super.firestore, super.path);

  @override
  Future<DocumentSnapshotPlatform> get([
    GetOptions options = const GetOptions(),
  ]) {
    expect(options.source, Source.server);
    return (firestore as _Firestore).serverRead!();
  }

  @override
  Stream<DocumentSnapshotPlatform> snapshots({
    bool includeMetadataChanges = false,
    required ListenSource listenSource,
  }) {
    expect(includeMetadataChanges, isTrue);
    return (firestore as _Firestore).authority
        .putIfAbsent(path, StreamController<DocumentSnapshotPlatform>.new)
        .stream;
  }
}

class _Collection extends CollectionReferencePlatform {
  _Collection(super.firestore, super.path);
  @override
  Stream<QuerySnapshotPlatform> snapshots({
    bool includeMetadataChanges = false,
    ListenSource listenSource = ListenSource.defaultSource,
  }) => Stream.error(StateError('Offline inventory fixture'));
}

final _normalPolicy = AndroidPilotPolicy.parse(
  const {},
  isWeb: false,
  platform: TargetPlatform.android,
);

final _tokenTime = DateTime.utc(2026, 11, 20);

String _testBearer(
  InventoryHttpsSession session, {
  Map<String, Object> overrides = const {},
}) {
  final claims = <String, Object>{
    'sub': session.uid,
    'aud': session.projectId,
    'iss': 'https://securetoken.google.com/${session.projectId}',
    'email_verified': true,
    'exp':
        _tokenTime.add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000,
    ...overrides,
  };
  final encoded = base64Url
      .encode(utf8.encode(jsonEncode(claims)))
      .replaceAll('=', '');
  return 'e30.$encoded.synthetic';
}

InventoryHttpsSession _inventorySession(
  WorkspaceSession workspace, {
  String projectId = OfflineInventoryRest.projectId,
  bool verified = true,
}) => InventoryHttpsSession(
  workspace: workspace,
  uid: workspace.uid,
  projectId: projectId,
  emailVerified: verified,
  revision: 1,
);

WorkspaceInventoryCreateRequest _createRequest() =>
    WorkspaceInventoryCreateRequest(
      idempotencyKey: 'synthetic-request-0001',
      name: 'Synthetic item',
      category: 'Meat',
      quantity: 1,
      unit: 'kg',
      expiryDate: DateTime.utc(2027),
      imageUrl: '',
    );

http.Response _createResponse(String cafeId) => http.Response(
  jsonEncode({
    'cafeId': cafeId,
    'itemId': 'item_${List.filled(64, 'a').join()}',
    'created': true,
  }),
  200,
  headers: {'content-type': 'application/json'},
);

void main() {
  test(
    'previously read saved recipes remain available within the suspended episode',
    () async {
      final fixture = E8SavedFixture(e8Session())..populated = true;
      addTearDown(fixture.close);
      final repo = fixture.repository;
      final page = await repo.list(mode: 'active', limit: 20);
      final id = page.items.single.recipeId;
      final detail = await repo.get(id);
      fixture.workspace.suspendAuthority();
      expect(await repo.list(mode: 'active', limit: 20), same(page));
      expect(await repo.get(id), same(detail));
      expect(fixture.operations, ['list', 'get']);
      expect(repo.canMutate, false);
      fixture.workspace.invalidate();
      await expectLater(
        repo.get(id),
        throwsA(isA<saved.SavedRecipeException>()),
      );
    },
  );
  TestWidgetsFlutterBinding.ensureInitialized();
  late FirebasePlatform oldCore;
  late FirebaseFirestorePlatform oldFirestore;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    oldCore = FirebasePlatform.instance;
    FirebasePlatform.instance = _Core();
    oldFirestore = FirebaseFirestorePlatform.instance;
    FirebaseFirestorePlatform.instance = _Firestore();
  });
  tearDown(() {
    FirebaseFirestorePlatform.instance = oldFirestore;
    FirebasePlatform.instance = oldCore;
  });

  for (final role in CafeRole.values) {
    testWidgets('REAL Android authority listener origin for ${role.name}', (
      tester,
    ) async {
      final workspace = e8Session(role: role);
      final core = _Core('authority-origin-${role.name}', 'velora-73222');
      final previousCore = Firebase.delegatePackingProperty;
      final previousAuth = FirebaseAuthPlatform.instance;
      Firebase.delegatePackingProperty = core;
      FirebaseAuthPlatform.instance = _NotificationAuth(
        workspace.uid,
        verified: true,
      );
      final firestore = FirebaseFirestorePlatform.instance as _Firestore;
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() async {
        debugDefaultTargetPlatformOverride = null;
        Firebase.delegatePackingProperty = previousCore;
        FirebaseAuthPlatform.instance = previousAuth;
        for (final stream in firestore.authority.values) {
          await stream.close();
        }
      });
      const content = Text('Authority fixture');
      var networkFailure = false;
      Completer<void>? verification;
      var resolutions = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: WorkspaceSessionBoundary(
            session: workspace,
            identities: Stream.value(workspace.uid),
            resolve: () async {
              resolutions++;
              await verification?.future;
              if (networkFailure) throw const WorkspaceNetworkUnavailable();
              return CafeWorkspace(
                cafeId: workspace.cafeId,
                uid: workspace.uid,
                ownerUid: workspace.ownerUid,
                role: workspace.role,
                membershipGeneration: workspace.membershipGeneration,
              );
            },
            child: content,
          ),
        ),
      );
      final path = 'cafes/${workspace.cafeId}';
      DocumentSnapshotPlatform snapshot(
        String path, {
        bool cached = false,
        String status = 'active',
      }) => DocumentSnapshotPlatform(
        firestore,
        path,
        {'ownerUid': workspace.ownerUid, 'status': status},
        InternalSnapshotMetadata(hasPendingWrites: false, isFromCache: cached),
      );
      for (final entry in firestore.authority.entries) {
        entry.value.add(snapshot(entry.key, cached: true));
      }
      await tester.pump();
      expect(resolutions, 0);
      expect(find.byWidget(content), findsNothing);
      expect(find.textContaining('Offline | Cached view'), findsNothing);
      verification = Completer<void>();
      for (final entry in firestore.authority.entries) {
        entry.value.add(snapshot(entry.key));
      }
      await tester.pump();
      expect(resolutions, 1);
      expect(find.byWidget(content), findsNothing);
      expect(find.textContaining('Offline | Cached view'), findsNothing);
      verification.complete();
      verification = null;
      await tester.pumpAndSettle();
      expect(resolutions, 1);
      expect(find.byWidget(content), findsOneWidget);
      expect(workspace.authorityRevision, 0);
      if (workspace.isOwner) {
        firestore.authority[path]!.add(snapshot(path));
        await tester.pumpAndSettle();
        expect(workspace.authorityRevision, 0);
        firestore.authority[path]!.add(snapshot(path, cached: true));
        await tester.pumpAndSettle();
        expect(workspace.isActive, isTrue);
        expect(workspace.authorityRevision, 0);
        firestore.authority[path]!.add(snapshot(path));
        await tester.pumpAndSettle();
        expect(workspace.authorityRevision, 0);
        final priorResolutions = resolutions;
        verification = Completer<void>();
        firestore.authority[path]!.add(
          snapshot(path, cached: true, status: 'inactive'),
        );
        await tester.pumpAndSettle();
        expect(workspace.limitedOffline, isTrue);
        expect(find.textContaining('Offline | Cached view'), findsNothing);
        expect(resolutions, priorResolutions + 1);
        firestore.authority[path]!.add(snapshot(path));
        await tester.pumpAndSettle();
        expect(workspace.isActive, isFalse);
        verification.complete();
        verification = null;
        await tester.pumpAndSettle();
        expect(workspace.isActive, isTrue);
        expect(resolutions, priorResolutions + 1);
        networkFailure = true;
        firestore.authority[path]!.add(snapshot(path, cached: true));
        await tester.pumpAndSettle();
        expect(workspace.limitedOffline, isTrue);
        expect(find.textContaining('Offline | Cached view'), findsOneWidget);
        networkFailure = false;
        final beforeResume = resolutions;
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await tester.pumpAndSettle();
        expect(workspace.isActive, isTrue);
        expect(resolutions, beforeResume + 1);
        expect(find.textContaining('Offline | Cached view'), findsNothing);
        expect(firestore.authority, hasLength(3));
      }
      firestore.authority[path]!.addError(
        FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied'),
      );
      await tester.pumpAndSettle();
      expect(workspace.isActive, isFalse);
      expect(
        workspace.lastAuthoritySuspensionOrigin,
        workspace.isOwner
            ? AuthoritySuspensionOrigin.cachedAuthoritySnapshot
            : AuthoritySuspensionOrigin.staffAuthorityPermissionDenied,
      );
      expect(workspace.authorityRevision, workspace.isOwner ? 2 : 1);
      await tester.pumpWidget(const SizedBox());
      debugDefaultTargetPlatformOverride = null;
    });
  }

  testWidgets('REAL inventory server check records network suspension only', (
    tester,
  ) async {
    final core = _Core('inventory-origin', 'velora-73222');
    final previousCore = Firebase.delegatePackingProperty;
    Firebase.delegatePackingProperty = core;
    addTearDown(() => Firebase.delegatePackingProperty = previousCore);
    final firestore = FirebaseFirestorePlatform.instance as _Firestore;
    final owner = e8Session();
    addTearDown(owner.dispose);
    final sdk = FirestoreInventoryMutations.sdk(
      FirebaseFirestore.instance,
      syntheticSha256,
    );
    for (final code in ['permission-denied', 'unavailable']) {
      firestore.serverRead = () async =>
          throw FirebaseException(plugin: 'cloud_firestore', code: code);
      await expectLater(
        sdk.checkServer(owner),
        throwsA(isA<DirectInventoryFailure>()),
      );
      expect(owner.isActive, code == 'permission-denied');
    }
    expect(
      owner.lastAuthoritySuspensionOrigin,
      AuthoritySuspensionOrigin.inventoryServerNetworkFailure,
    );
    expect(owner.authorityRevision, 1);
  });

  for (final (role, project, verified, authorized) in [
    (CafeRole.owner, HttpsWorkspaceInventory.realProject, true, true),
    (CafeRole.staff, HttpsWorkspaceInventory.realProject, true, true),
    (CafeRole.owner, HttpsWorkspaceInventory.realProject, false, false),
    (CafeRole.staff, HttpsWorkspaceInventory.realProject, false, false),
    (CafeRole.owner, 'another-project', true, false),
  ]) {
    testWidgets(
      'Default Home opens scoped Notifications for role=${role.name}, project=$project, verified=$verified',
      (tester) async {
        final workspace = e8Session(role: role);
        final core = _Core(
          'notifications-${role.name}-$project-$verified',
          project,
        );
        final previousCore = Firebase.delegatePackingProperty;
        Firebase.delegatePackingProperty = core;
        final previousAuth = FirebaseAuthPlatform.instance;
        FirebaseAuthPlatform.instance = _NotificationAuth(
          workspace.uid,
          verified: verified,
        );
        addTearDown(() {
          FirebaseAuthPlatform.instance = previousAuth;
          Firebase.delegatePackingProperty = previousCore;
        });
        final auth = FirebaseAuth.instance;
        expect(auth.app.options.projectId, project);
        expect(auth.currentUser?.uid, workspace.uid);
        expect(auth.currentUser?.emailVerified, verified);

        await tester.pumpWidget(
          MaterialApp(home: HomePage(workspaceSession: workspace)),
        );
        await tester.pumpAndSettle();
        tester.widget<DashboardPage>(find.byType(DashboardPage)).onAlertTap!();
        await tester.pumpAndSettle();
        final page = tester.widget<NotificationsPage>(
          find.byType(NotificationsPage),
        );
        if (authorized) {
          expect(page.notifications?.session, same(workspace));
          expect(page.notifications?.canAccess, isTrue);
          expect(page.repository?.session, same(workspace));
        } else {
          expect(page.notifications, isNull);
          expect(
            find.text(
              'Notifications are unavailable until workspace access is verified.',
            ),
            findsOneWidget,
          );
        }
        await tester.pumpWidget(const SizedBox());
        // The desktop fixture has no native journal channel.
        await tester.pump(const Duration(seconds: 3));
      },
    );
  }

  testWidgets('Home retains visited tabs within the current workspace only', (
    tester,
  ) async {
    final workspace = ValueNotifier(e8Session());
    addTearDown(workspace.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: ValueListenableBuilder<WorkspaceSession>(
          valueListenable: workspace,
          builder: (_, session, _) => HomePage(workspaceSession: session),
        ),
      ),
    );
    final home = find.byType(DashboardPage);
    final inventory = find.byType(InventoryPage);
    final insights = find.byKey(
      const ValueKey('insights-unavailable'),
      skipOffstage: false,
    );
    final bar = find.byType(VeloraBottomBar);
    final shell = find.ancestor(of: bar, matching: find.byType(Scaffold));
    expect(tester.widget<Scaffold>(shell).extendBody, isFalse);
    Future<void> select(String label) async {
      await tester.tap(find.descendant(of: bar, matching: find.text(label)));
      await tester.pumpAndSettle();
    }

    final dashboardState = tester.state(home);
    final dashboardScroll = PrimaryScrollController.of(tester.element(home));
    expect(insights, findsNothing);
    await select('Inventory');
    final inventoryState = tester.state(inventory);
    expect(
      tester.widget<InventoryPage>(inventory).reserveBottomNavigationInset,
      isTrue,
    );
    final inventoryScroll = PrimaryScrollController.of(
      tester.element(inventory),
    );
    expect(inventoryScroll, isNot(same(dashboardScroll)));
    expect(home, findsNothing);
    await select('Home');
    expect(tester.state(home), same(dashboardState));
    await select('Inventory');
    expect(tester.state(inventory), same(inventoryState));
    expect(
      PrimaryScrollController.of(tester.element(inventory)),
      same(inventoryScroll),
    );

    await select('Insights');
    final insightsState = tester.state(insights);
    workspace.value = e8Session(role: CafeRole.staff);
    await tester.pumpAndSettle();
    expect(inventoryState.mounted, isFalse);
    expect(insightsState.mounted, isFalse);
    expect(insights, findsOneWidget);
    expect(find.text('Generate Recipes'), findsNothing);
    expect(tester.widget<VeloraBottomBar>(bar).currentIndex, 2);
  });

  testWidgets('Home requires a matching verified offline inventory transport', (
    tester,
  ) async {
    final workspace = e8Session();
    var dispatches = 0;
    for (final session in [
      null,
      _inventorySession(e8Session()),
      _inventorySession(workspace, projectId: 'velora-73222'),
      _inventorySession(workspace, verified: false),
    ]) {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await tester.pumpWidget(
        MaterialApp(
          home: HomePage(
            workspaceSession: workspace,
            offlineInventoryRest: session == null
                ? null
                : OfflineInventoryRest(
                    session: session,
                    refreshSyntheticBearer: (_) async {
                      fail(
                        'Mismatched configuration must not refresh a token.',
                      );
                    },
                    respond: (_) async {
                      dispatches++;
                      return _createResponse(workspace.cafeId);
                    },
                  ),
          ),
        ),
      );
      final bottomBar = tester.widget<VeloraBottomBar>(
        find.byType(VeloraBottomBar),
      );
      bottomBar.onTap(1);
      await tester.pump();
      final inventory = tester.widget<InventoryPage>(
        find.byType(InventoryPage),
      );
      final contextualAdd = find.byKey(
        const ValueKey('inventory-add-ingredient'),
      );
      final fallbackAdd = find.descendant(
        of: find.byType(InventoryPage),
        matching: find.byType(FloatingActionButton),
      );

      expect(inventory.inventoryCreator, isNull);
      expect(inventory.inventoryUpdater, isNull);
      expect(inventory.stockAdjuster, isNull);
      expect(inventory.lifecycleManager, isNull);

      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 10));
      await tester.pumpAndSettle();

      final addAction = contextualAdd.evaluate().isNotEmpty
          ? contextualAdd
          : fallbackAdd;

      if (addAction.evaluate().isNotEmpty) {
        expect(addAction, findsOneWidget);
        final actionWidget = tester.widget(addAction);

        final disabled =
            (actionWidget is IconButton && actionWidget.onPressed == null) ||
            (actionWidget is FloatingActionButton &&
                actionWidget.onPressed == null);

        if (!disabled) {
          expect(addAction.hitTestable(), findsOneWidget);
          await tester.tap(addAction.hitTestable());
          await tester.pumpAndSettle();
        }
      }

      expect(find.byType(AddItemPage), findsNothing);
      expect(dispatches, 0);
      final inventoryState = tester.state(find.byType(InventoryPage));
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1920, 1080);
      await tester.pump();
      expect(tester.state(find.byType(InventoryPage)), same(inventoryState));
      final navigationFinder = find.byType(VeloraBottomBar);
      expect(tester.widget<VeloraBottomBar>(navigationFinder).currentIndex, 1);
      final window = tester.view.physicalSize / tester.view.devicePixelRatio;
      expect(tester.getRect(navigationFinder).bottom, window.height);
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      await tester.pump();
      expect(inventory.inventoryCreator, isNull);
      expect(inventory.inventoryUpdater, isNull);
      expect(inventory.stockAdjuster, isNull);
      expect(inventory.lifecycleManager, isNull);
      expect(find.byType(AddItemPage), findsNothing);
      if (session == null) {
        final message = inventory.mutationsUnavailableMessage;
        expect(
          message,
          kIsWeb
              ? 'Open Velora on its approved web address or use the REAL Android app to change inventory.'
              : startsWith('Inventory changes'),
        );
        expect(find.text(message!), findsOneWidget);
      }
    }
    expect(dispatches, 0);
  });

  testWidgets('Home forwards one synthetic REST adapter to the inventory UI', (
    tester,
  ) async {
    final workspace = e8Session(role: CafeRole.staff);
    final requests = <http.Request>[];
    final tokens = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: HomePage(
          workspaceSession: workspace,
          offlineInventoryRest: OfflineInventoryRest(
            session: _inventorySession(workspace),
            now: () => _tokenTime,
            refreshSyntheticBearer: (captured) async {
              expect(captured.workspace, same(workspace));
              final token = _testBearer(
                captured,
                overrides: {'fixture': tokens.length},
              );
              tokens.add(token);
              return token;
            },
            respond: (request) async {
              requests.add(request);
              return _createResponse(workspace.cafeId);
            },
          ),
        ),
      ),
    );
    final bottomBar = tester.widget<VeloraBottomBar>(
      find.byType(VeloraBottomBar),
    );
    bottomBar.onTap(1);
    await tester.pump();
    final inventory = tester.widget<InventoryPage>(find.byType(InventoryPage));
    final creator = inventory.inventoryCreator!;
    expect(creator, isA<HttpsWorkspaceInventory>());
    expect(inventory.inventoryUpdater, same(creator));
    expect(inventory.stockAdjuster, same(creator));
    expect(inventory.lifecycleManager, same(creator));
    bottomBar.onTap(0);
    await tester.pump();
    final dashboard = tester.widget<DashboardPage>(find.byType(DashboardPage));
    expect(dashboard.workspaceSession, same(workspace));
    expect(dashboard.inventoryRepository, same(inventory.repository));

    dashboard.onInventoryTap!();
    await tester.pumpAndSettle();

    final contextualInventory = tester.widget<InventoryPage>(
      find.byType(InventoryPage),
    );
    expect(contextualInventory.workspaceSession, same(workspace));
    expect(contextualInventory.repository, same(inventory.repository));
    expect(contextualInventory.stockAdjuster, same(creator));
    expect(contextualInventory.inventoryCreator, same(creator));
    expect(contextualInventory.inventoryUpdater, same(creator));
    expect(contextualInventory.lifecycleManager, same(creator));
    expect(requests, isEmpty);

    // Stock adjustment route security remains covered by
    // inventory_scoped_read_test.dart for both directions.
    final contextualAdd = find.byKey(
      const ValueKey('inventory-add-ingredient'),
    );
    final standaloneAdd = find.byType(FloatingActionButton);
    final addTarget = contextualAdd.evaluate().isNotEmpty
        ? contextualAdd
        : standaloneAdd;
    expect(addTarget, findsOneWidget);
    await tester.tap(addTarget);
    await tester.pumpAndSettle();
    final add = tester.widget<AddItemPage>(find.byType(AddItemPage));
    expect(add.workspaceSession, same(workspace));
    expect(add.creator, same(creator));
    expect(requests, isEmpty);
    final request = _createRequest();
    await tester.runAsync(() async {
      final result = await add.creator!.createItem(request);
      expect(result.created, isTrue);
      expect((await add.creator!.createItem(request)).created, isTrue);
    });
    expect(
      requests.map((request) => request.headers['authorization']),
      tokens.map((token) => 'Bearer $token'),
    );
    expect(tokens.toSet(), hasLength(2));
    final sent = requests.first;
    expect(
      sent.url.toString(),
      'https://inventory.offline.invalid/inventory/create',
    );
    final body = jsonDecode(sent.body) as Map<String, dynamic>;
    expect(body['expectedCafeId'], workspace.cafeId);
    expect(
      body['expectedMembershipGeneration'],
      workspace.membershipGeneration,
    );
    expect(body['idempotencyKey'], request.idempotencyKey);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(InventoryPage), findsOneWidget);
  });

  testWidgets('Home replacement fences a pending synthetic acknowledgement', (
    tester,
  ) async {
    final original = e8Session();
    var workspace = original;
    late StateSetter replace;
    var dispatches = 0;
    late Completer<void> started;
    late Completer<http.Response> reply;
    final offline = OfflineInventoryRest(
      session: _inventorySession(original),
      now: () => _tokenTime,
      refreshSyntheticBearer: (captured) async => _testBearer(captured),
      respond: (_) {
        dispatches++;
        if (!started.isCompleted) started.complete();
        return reply.future;
      },
    );
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (_, setState) {
            replace = setState;
            return HomePage(
              workspaceSession: workspace,
              offlineInventoryRest: offline,
            );
          },
        ),
      ),
    );
    tester.widget<VeloraBottomBar>(find.byType(VeloraBottomBar)).onTap(1);
    await tester.pump();
    final oldCreator = tester
        .widget<InventoryPage>(find.byType(InventoryPage))
        .inventoryCreator!;
    late Future<void> pending;
    await tester.runAsync(() async {
      started = Completer<void>();
      reply = Completer<http.Response>();
      pending = expectLater(
        oldCreator.createItem(_createRequest()),
        throwsA(
          isA<InventoryHttpsCreateException>()
              .having((e) => e.transport.code, 'code', 'session-changed')
              .having(
                (e) => e.transport.outcomeUnknown,
                'outcome unknown',
                true,
              ),
        ),
      );
      await started.future.timeout(const Duration(seconds: 5));
    });
    expect(dispatches, 1);
    replace(() => workspace = e8Session());
    await tester.pump();
    expect(original.isActive, isTrue);
    expect(
      tester.widget<InventoryPage>(find.byType(InventoryPage)).inventoryCreator,
      isNull,
    );
    await tester.runAsync(() async {
      reply.complete(_createResponse(original.cafeId));
      await pending;
      await expectLater(
        oldCreator.createItem(_createRequest()),
        throwsA(isA<InventoryHttpsCreateException>()),
      );
    });
    expect(dispatches, 1);
  });

  testWidgets(
    'Failed or mismatched refresh cannot prepare or dispatch a mutation',
    (tester) async {
      final workspace = e8Session();
      final storage = FakeMutationPersistence();
      var dispatches = 0;
      var refreshes = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: HomePage(
            workspaceSession: workspace,
            offlineInventoryRest: OfflineInventoryRest(
              session: _inventorySession(workspace),
              now: () => _tokenTime,
              journal: MutationRecoveryJournal(
                storage,
                sha256: syntheticSha256,
              ),
              refreshSyntheticBearer: (captured) async => switch (refreshes++) {
                0 => throw StateError('Fixture refresh failed'),
                1 => null,
                2 => 'synthetic-inventory-token',
                3 => _testBearer(
                  captured,
                  overrides: {'sub': 'different-user'},
                ),
                4 => _testBearer(captured, overrides: {'aud': 'velora-73222'}),
                5 => _testBearer(
                  captured,
                  overrides: {'email_verified': 'true'},
                ),
                _ => _testBearer(
                  captured,
                  overrides: {'exp': _tokenTime.millisecondsSinceEpoch ~/ 1000},
                ),
              },
              respond: (_) async {
                dispatches++;
                return _createResponse(workspace.cafeId);
              },
            ),
          ),
        ),
      );
      tester.widget<VeloraBottomBar>(find.byType(VeloraBottomBar)).onTap(1);
      await tester.pump();
      final creator = tester
          .widget<InventoryPage>(find.byType(InventoryPage))
          .inventoryCreator!;
      await tester.runAsync(() async {
        for (var i = 0; i < 7; i++) {
          await expectLater(
            creator.createItem(_createRequest()),
            throwsA(
              isA<InventoryHttpsCreateException>()
                  .having((e) => e.transport.code, 'code', 'unauthenticated')
                  .having((e) => e.transport.outcomeUnknown, 'unknown', false),
            ),
          );
        }
      });
      expect(refreshes, 7);
      expect(dispatches, 0);
      expect(storage.values, isEmpty);
    },
  );

  testWidgets('A late token cannot dispatch after workspace replacement', (
    tester,
  ) async {
    final original = e8Session();
    var workspace = original;
    late StateSetter replace;
    late Completer<void> started;
    late Completer<String?> token;
    var dispatches = 0;
    final session = _inventorySession(original);
    final config = OfflineInventoryRest(
      session: session,
      now: () => _tokenTime,
      refreshSyntheticBearer: (_) {
        started.complete();
        return token.future;
      },
      respond: (_) async {
        dispatches++;
        return _createResponse(original.cafeId);
      },
    );
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (_, setState) {
            replace = setState;
            return HomePage(
              workspaceSession: workspace,
              offlineInventoryRest: config,
            );
          },
        ),
      ),
    );
    tester.widget<VeloraBottomBar>(find.byType(VeloraBottomBar)).onTap(1);
    await tester.pump();
    final creator = tester
        .widget<InventoryPage>(find.byType(InventoryPage))
        .inventoryCreator!;
    late Future<void> pending;
    await tester.runAsync(() async {
      started = Completer<void>();
      token = Completer<String?>();
      pending = expectLater(
        creator.createItem(_createRequest()),
        throwsA(
          isA<InventoryHttpsCreateException>()
              .having((e) => e.transport.code, 'code', 'session-changed')
              .having((e) => e.transport.outcomeUnknown, 'unknown', false),
        ),
      );
      await started.future.timeout(const Duration(seconds: 5));
    });
    replace(() => workspace = e8Session());
    await tester.pump();
    await tester.runAsync(() async {
      token.complete(_testBearer(session));
      await pending.timeout(const Duration(seconds: 5));
    });
    expect(dispatches, 0);
  });

  testWidgets(
    'Recreated Home and journal reconcile through the canonical TEST entry',
    (tester) async {
      Process? child;
      late StreamIterator<String> lines;
      late CafeWorkspace fixtureWorkspace;
      late String fixtureBearer;
      final storage = FakeMutationPersistence();
      final requests = <String>[];
      final replies = <Map<String, dynamic>>[];
      final request = _createRequest();

      Future<Map<String, dynamic>> readReply() async {
        expect(
          await lines.moveNext().timeout(const Duration(seconds: 5)),
          isTrue,
        );
        final reply = jsonDecode(lines.current) as Map<String, dynamic>;
        expect(reply.containsKey('bridgeError'), isFalse);
        return reply;
      }

      Future<http.Response> dispatch(http.Request request) async {
        requests.add(request.url.path);
        child!.stdin.writeln(
          jsonEncode({
            'url': request.url.toString(),
            'method': request.method,
            'headers': request.headers,
            'body': request.body,
            'loseCommitResponse': request.url.path == '/inventory/create',
          }),
        );
        await child!.stdin.flush();
        final reply = await readReply();
        replies.add(reply);
        return http.Response(
          reply['body'] as String,
          reply['status'] as int,
          headers: Map<String, String>.from(reply['headers'] as Map),
        );
      }

      Future<HttpsWorkspaceInventory> mount(
        WorkspaceSession workspace,
        MutationRecoveryJournal journal,
      ) async {
        await tester.pumpWidget(
          MaterialApp(
            home: HomePage(
              workspaceSession: workspace,
              offlineInventoryRest: OfflineInventoryRest(
                session: _inventorySession(workspace),
                now: () => _tokenTime,
                refreshSyntheticBearer: (_) async => fixtureBearer,
                respond: dispatch,
                journal: journal,
              ),
            ),
          ),
        );
        tester.widget<VeloraBottomBar>(find.byType(VeloraBottomBar)).onTap(1);
        await tester.pump();
        return tester
                .widget<InventoryPage>(find.byType(InventoryPage))
                .inventoryCreator!
            as HttpsWorkspaceInventory;
      }

      try {
        await tester.runAsync(() async {
          final process = await Process.start('node', [
            'functions/feasibility/shared-backend/runtime/inventory-flutter-bridge.mjs',
          ]);
          child = process;
          unawaited(process.stderr.drain<void>());
          lines = StreamIterator(
            process.stdout
                .transform(utf8.decoder)
                .transform(const LineSplitter()),
          );
          final fixture = await readReply();
          expect(fixture['projectId'], OfflineInventoryRest.projectId);
          fixtureWorkspace = CafeWorkspace(
            cafeId: fixture['cafeId'] as String,
            uid: fixture['uid'] as String,
            ownerUid: fixture['ownerUid'] as String,
            role: CafeRole.staff,
            membershipGeneration: fixture['generation'] as int,
          );
          fixtureBearer = fixture['bearer'] as String;
        });
        final originalWorkspace = WorkspaceSession.fromVerified(
          fixtureWorkspace,
        );
        final adapter = await mount(
          originalWorkspace,
          MutationRecoveryJournal(storage, sha256: syntheticSha256),
        );
        await tester.runAsync(() async {
          final rejected = await dispatch(
            http.Request(
              'POST',
              Uri.https('inventory.offline.invalid', '/staff/list'),
            ),
          );
          expect(rejected.statusCode, 404);
          expect(replies.last['writeCommits'], 0);

          await expectLater(
            adapter.createItem(request),
            throwsA(
              isA<InventoryHttpsCreateException>().having(
                (error) => error.transport.outcomeUnknown,
                'outcomeUnknown',
                true,
              ),
            ),
          );
          expect(replies.last['status'], 503);
          expect(replies.last['writeCommits'], 1);
          expect(replies.last['lastWriteCount'], 3);
          expect(jsonEncode(storage.values).contains(fixtureBearer), isFalse);
        });

        originalWorkspace.invalidate();
        await tester.pumpWidget(const SizedBox.shrink());
        final reconstructedStorage = FakeMutationPersistence();
        reconstructedStorage.values.addAll(
          jsonDecode(jsonEncode(storage.values)) as Map<String, dynamic>,
        );
        final restoredJournal = MutationRecoveryJournal(
          reconstructedStorage,
          sha256: syntheticSha256,
        );
        final resumedWorkspace = WorkspaceSession.fromVerified(
          fixtureWorkspace,
        );
        final resumed = await mount(resumedWorkspace, restoredJournal);
        await tester.runAsync(() async {
          expect(requests, ['/staff/list', '/inventory/create']);
          expect(
            await restoredJournal.load(
              OfflineInventoryRest.projectId,
              'different-user',
              'create',
              request.idempotencyKey,
            ),
            isNull,
          );
          final pending = (await restoredJournal.load(
            OfflineInventoryRest.projectId,
            resumedWorkspace.uid,
            'create',
            request.idempotencyKey,
          ))!;
          expect(pending.unresolved, isTrue);
          expect((await resumed.reconcile(pending)).committed, isTrue);
          expect(replies.last['writeCommits'], 1);
          expect(replies.last['lastWriteCount'], 0);
          final terminal = await restoredJournal.load(
            OfflineInventoryRest.projectId,
            resumedWorkspace.uid,
            'create',
            request.idempotencyKey,
          );
          expect(terminal?.unresolved, isFalse);
          expect(
            jsonEncode(reconstructedStorage.values).contains(fixtureBearer),
            isFalse,
          );
          resumedWorkspace.invalidate();
          await expectLater(
            resumed.createItem(_createRequest()),
            throwsA(isA<InventoryHttpsCreateException>()),
          );
          expect(requests, [
            '/staff/list',
            '/inventory/create',
            '/inventory/reconcile',
          ]);
        });
      } finally {
        if (child case final process?) {
          await tester.runAsync(() async {
            await process.stdin.close();
            expect(
              await process.exitCode.timeout(const Duration(seconds: 5)),
              0,
            );
            await lines.cancel();
          });
        }
      }
    },
  );

  for (final role in [CafeRole.owner, CafeRole.staff]) {
    testWidgets('Home forwards the same borrowed repository for ${role.name}', (
      tester,
    ) async {
      final session = e8Session(role: role);
      final first = E8SavedFixture(session);
      final next = E8SavedFixture(session);
      var current = first.repository;
      late StateSetter update;
      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (_, setState) {
              update = setState;
              return HomePage(
                workspaceSession: session,
                savedRecipesRepository: current,
              );
            },
          ),
        ),
      );
      final dashboard = tester.widget<DashboardPage>(
        find.byType(DashboardPage),
      );
      expect(dashboard.savedRecipesRepository, same(first.repository));
      final inventory = dashboard.inventoryRepository;
      final activity = dashboard.activityRepository;
      update(() => current = next.repository);
      await tester.pump();
      final replaced = tester.widget<DashboardPage>(find.byType(DashboardPage));
      expect(replaced.savedRecipesRepository, same(next.repository));
      expect(replaced.inventoryRepository, same(inventory));
      expect(replaced.activityRepository, same(activity));
      tester.widget<VeloraBottomBar>(find.byType(VeloraBottomBar)).onTap(2);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('insights-unavailable')),
        findsOneWidget,
      );
      expect(find.text('Generate Recipes'), findsNothing);
      expect(
        find.byKey(const ValueKey('discover-saved-recipes')),
        findsNothing,
      );
      expect(next.operations, isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      // Both dependencies remain usable after borrowers have unmounted.
      await first.repository.list(mode: 'active', limit: 20);
      await next.repository.list(mode: 'active', limit: 20);
      expect(first.reconciles + next.reconciles, 0);
      await first.close();
      await next.close();
    });
  }

  for (final role in [CafeRole.owner, CafeRole.staff]) {
    testWidgets('R13D Home revision lifecycle for ${role.name}', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      final workspace = e8Session(role: role);
      final core = _Core('revision-${role.name}', 'velora-73222');
      final previousCore = Firebase.delegatePackingProperty;
      final previousAuth = FirebaseAuthPlatform.instance;
      Firebase.delegatePackingProperty = core;
      FirebaseAuthPlatform.instance = _NotificationAuth(workspace.uid, verified: true);
      final firestore = FirebaseFirestorePlatform.instance as _Firestore;
      final path = 'cafes/${workspace.cafeId}/sync/revisions';
      var starts = 0;
      var stops = 0;
      final revisions = StreamController<DocumentSnapshotPlatform>.broadcast(
        sync: true,
        onListen: () => starts++,
        onCancel: () => stops++,
      );
      firestore.authority[path] = revisions;
      addTearDown(() async {
        FirebaseAuthPlatform.instance = previousAuth;
        Firebase.delegatePackingProperty = previousCore;
        await revisions.close();
        workspace.dispose();
      });

      void publish(String sales, String menu, {bool fromCache = false}) {
        revisions.add(DocumentSnapshotPlatform(
          firestore, path, {'sales': sales, 'menu': menu},
          InternalSnapshotMetadata(
            hasPendingWrites: false, isFromCache: fromCache,
          ),
        ));
      }
      try {
        await tester.pumpWidget(MaterialApp(home: HomePage(workspaceSession: workspace)));
        await tester.pumpAndSettle();
        final page = tester.widget<DashboardPage>(find.byType(DashboardPage));
        final sales = page.salesRevision! as ValueNotifier<int>;
        final menu = page.menuRevision! as ValueNotifier<int>;
        expect((starts, stops), (1, 0));
        publish('s1', '', fromCache: true);
        await tester.pumpAndSettle();
        expect((sales.value, menu.value), (0, 0));
        publish('s1', '');
        publish('s2', '');
        await tester.pumpAndSettle();
        expect((sales.value, menu.value), (1, 0));
        publish('s2', 'm1');
        await tester.pumpAndSettle();
        expect((sales.value, menu.value), (1, 1));
        workspace.suspendAuthority();
        await tester.pumpAndSettle();
        expect((starts, stops), (1, 1));
        publish('s3', 'm1');
        await tester.runAsync(() async {
          workspace.resumeAuthority();
          await Future<void>.delayed(Duration.zero);
        });
        await tester.pumpAndSettle();
        expect(workspace.isActive, isTrue);
        expect(FirebaseAuth.instance.currentUser?.uid, workspace.uid);
        expect(revisions.hasListener, isTrue);
        expect((starts, stops), (2, 1));
        publish('s3', 'm1');
        await tester.pumpAndSettle();
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        expect((sales.value, menu.value), (2, 2));
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        expect((starts, stops), (2, 2));
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }

  testWidgets('Home defaults to unavailable Saved Recipes', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: HomePage(workspaceSession: e8Session())),
    );
    expect(
      tester
          .widget<DashboardPage>(find.byType(DashboardPage))
          .savedRecipesRepository,
      isNull,
    );
    tester.widget<VeloraBottomBar>(find.byType(VeloraBottomBar)).onTap(2);
    await tester.pump();
    expect(find.byKey(const ValueKey('discover-saved-recipes')), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'Home never consults a mismatched legacy repository from Discover',
    (tester) async {
      final workspace = e8Session();
      final wrong = E8SavedFixture(e8Session());
      await tester.pumpWidget(
        MaterialApp(
          home: HomePage(
            workspaceSession: workspace,
            savedRecipesRepository: wrong.repository,
          ),
        ),
      );
      tester.widget<VeloraBottomBar>(find.byType(VeloraBottomBar)).onTap(3);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('discover-saved-recipes')),
        findsNothing,
      );
      expect(wrong.operations, isEmpty);
      expect(wrong.reconciles, 0);
      await tester.pumpWidget(const SizedBox.shrink());
      await wrong.close();
    },
  );
}
