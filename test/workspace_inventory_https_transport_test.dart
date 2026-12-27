import 'package:flutter/material.dart';
import 'package:velora/services/android_pilot_policy.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:velora/models/cafe_workspace.dart';
import 'package:velora/models/inventory_item.dart';
import 'package:velora/models/saved_recipe.dart';
import 'package:velora/screens/suggestions/workspace_recipe_details.dart';
import 'package:velora/services/workspace_inventory_https_transport.dart';
import 'package:velora/services/workspace_inventory_create_service.dart';
import 'package:velora/services/workspace_inventory_update_service.dart';
import 'package:velora/services/workspace_inventory_stock_service.dart';
import 'package:velora/services/workspace_inventory_lifecycle_service.dart';
import 'package:velora/services/workspace_session.dart';
import 'package:velora/services/mutation_recovery_service.dart';
import 'package:velora/services/platform_journal_store.dart';
import 'mutation_recovery_service_test.dart'
    show FakeMutationPersistence, syntheticSha256;
import 'platform_journal_store_test.dart'
    as journal_test
    show FakeTransactionalJournalEngine, store;

class FakeClient extends http.BaseClient {
  final Future<http.StreamedResponse> Function(http.BaseRequest) handle;
  final requests = <http.BaseRequest>[];
  bool closed = false;
  FakeClient(this.handle);
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    requests.add(request);
    return handle(request);
  }

  @override
  void close() {
    closed = true;
  }
}

// An explicit cancellation seam: the source finishes normally; the subscription
// cancellation itself can fail or stall independently of source completion.
class CancelStream<T> extends Stream<T> {
  final Stream<T> source;
  final Future<void> Function() cancel;
  CancelStream(this.source, this.cancel);
  @override
  StreamSubscription<T> listen(
    void Function(T)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => CancelSubscription(
    source.listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    ),
    cancel,
  );
}

class CancelSubscription<T> implements StreamSubscription<T> {
  final StreamSubscription<T> source;
  final Future<void> Function() cleanup;
  CancelSubscription(this.source, this.cleanup);
  @override
  Future<void> cancel() async {
    await source.cancel();
    await cleanup();
  }

  @override
  void onData(void Function(T)? handler) => source.onData(handler);
  @override
  void onError(Function? handler) => source.onError(handler);
  @override
  void onDone(void Function()? handler) => source.onDone(handler);
  @override
  void pause([Future<void>? resumeSignal]) => source.pause(resumeSignal);
  @override
  void resume() => source.resume();
  @override
  bool get isPaused => source.isPaused;
  @override
  Future<E> asFuture<E>([E? futureValue]) => source.asFuture<E>(futureValue);
}

WorkspaceSession workspace({
  String cafe = 'cafe',
  int generation = 0,
  String uid = 'owner',
}) => WorkspaceSession.fromVerified(
  CafeWorkspace(
    cafeId: cafe,
    uid: uid,
    ownerUid: 'owner',
    role: uid == 'owner' ? CafeRole.owner : CafeRole.staff,
    membershipGeneration: generation,
  ),
);
InventoryHttpsSession snapshot(
  WorkspaceSession w, {
  String uid = 'owner',
  String project = 'velora-spark-test',
  int revision = 1,
  bool verified = true,
}) => InventoryHttpsSession(
  uid: uid,
  projectId: project,
  revision: revision,
  emailVerified: verified,
  workspace: w,
);

class Fixture {
  final changes = StreamController<InventoryHttpsSession?>.broadcast(
    sync: true,
  );
  late InventoryHttpsSession? current = snapshot(workspace());
  late FakeClient client;
  Object? body;
  int status = 200;
  String contentType = 'application/json';
  Future<String?> Function(InventoryHttpsSession)? token;
  Fixture() {
    client = FakeClient(
      (_) async => response(body, status: status, contentType: contentType),
    );
  }
  HttpsWorkspaceInventory adapter({
    AndroidPilotPolicy? policy,
    Uri? endpoint,
    String project = 'velora-spark-test',
    String endpointProject = 'velora-spark-test',
    Duration timeout = const Duration(seconds: 1),
    Duration cleanup = const Duration(milliseconds: 20),
    int max = 65536,
    Stream<InventoryHttpsSession?>? stream,
    MutationRecoveryJournal? journal,
    PlatformJournalStore? guardedStore,
    bool enableIsolatedRecipeStockOut = false,
    CookNowQualification? recipeQualification,
    Future<void> Function(WorkspaceSession)? recipePreflight,
  }) => HttpsWorkspaceInventory(
    pilotPolicy: policy ?? _normalPolicy,
    endpoint: endpoint ?? Uri.parse('https://offline.invalid'),
    projectId: project,
    endpointProjectId: endpointProject,
    client: client,
    currentSession: () => current,
    sessionChanges: stream ?? changes.stream,
    idToken: token ?? (_) async => 'fake.id.token',
    timeout: timeout,
    cleanupTimeout: cleanup,
    maxResponseBytes: max,
    journal: journal,
    guardedStore: guardedStore,
    enableIsolatedRecipeStockOut: enableIsolatedRecipeStockOut,
    recipeQualification: recipeQualification,
    recipePreflight: recipePreflight,
  );
  Future<void> close() async {
    await changes.close();
  }

  HttpsWorkspaceInventory realAdapter(PlatformJournalStore store) => adapter(
    endpoint: Uri.https(HttpsWorkspaceInventory.realHost),
    project: HttpsWorkspaceInventory.realProject,
    endpointProject: HttpsWorkspaceInventory.realProject,
    guardedStore: store,
  );
}

http.StreamedResponse response(
  Object? body, {
  int status = 200,
  String contentType = 'application/json',
}) => http.StreamedResponse(
  Stream.value(utf8.encode(jsonEncode(body))),
  status,
  headers: {'content-type': contentType},
);

WorkspaceInventoryCreateRequest create() => WorkspaceInventoryCreateRequest(
  idempotencyKey: 'create-request-0001',
  name: 'Rice',
  category: 'Dry',
  quantity: 5,
  unit: 'kg',
  expiryDate: DateTime(2030, 1, 2, 19),
);
WorkspaceInventoryUpdateRequest update() => WorkspaceInventoryUpdateRequest(
  idempotencyKey: 'update-request-0001',
  itemId: 'item',
  expectedVersion: 1,
  name: 'New Rice',
  category: 'Dry',
  unit: 'kg',
  expiryDate: DateTime(2030, 1, 2, 19),
  imageUrl: '',
);
WorkspaceInventoryStockRequest stock({
  StockDirection direction = StockDirection.stockOut,
  String key = 'stock-request-0001',
  String itemId = 'item',
  int version = 1,
}) => WorkspaceInventoryStockRequest(
  idempotencyKey: key,
  itemId: itemId,
  expectedVersion: version,
  direction: direction,
  quantity: 2,
  reason: ' Sale ',
);
WorkspaceInventoryLifecycleRequest lifecycle({
  InventoryLifecycleAction action = InventoryLifecycleAction.archive,
}) => WorkspaceInventoryLifecycleRequest(
  idempotencyKey: 'lifecycle-request-0001',
  itemId: 'item',
  action: action,
  expectedVersion: 1,
);
// Node crypto SHA-256 of owner + NUL + cafe + NUL + create-request-0001,
// matching inventory-create.js requestHash and the create() fixture.
const canonicalItemId =
    'item_5d85a22f1ecedce5c2ad46b49cc698622214bc3e935f130ea92c44b77c684256';
Map<String, Object> acknowledgement(String operation) => switch (operation) {
  'create' => {'cafeId': 'cafe', 'itemId': canonicalItemId, 'created': true},
  'update' => {
    'cafeId': 'cafe',
    'itemId': 'item',
    'updated': true,
    'version': 2,
  },
  'adjust-stock' => {
    'cafeId': 'cafe',
    'itemId': 'item',
    'direction': 'out',
    'quantity': 2,
    'resultingQuantity': 3,
    'version': 2,
    'adjusted': true,
  },
  _ => {
    'cafeId': 'cafe',
    'itemId': 'item',
    'lifecycleState': 'archived',
    'version': 2,
    'changed': true,
  },
};
Object requestFor(String operation) => switch (operation) {
  'create' => create(),
  'update' => update(),
  'adjust-stock' => stock(),
  _ => lifecycle(),
};
Map<String, Object> payloadFor(Object request) => switch (request) {
  WorkspaceInventoryCreateRequest r => r.toCallableData(),
  WorkspaceInventoryUpdateRequest r => r.toCallableData(),
  WorkspaceInventoryStockRequest r => r.toCallableData(),
  WorkspaceInventoryLifecycleRequest r => r.toCallableData(),
  _ => throw StateError('fixture'),
};
Future<Object> invoke(HttpsWorkspaceInventory adapter, Object request) =>
    switch (request) {
      WorkspaceInventoryCreateRequest r => adapter.createItem(r),
      WorkspaceInventoryUpdateRequest r => adapter.updateItem(r),
      WorkspaceInventoryStockRequest r => adapter.adjustStock(r),
      WorkspaceInventoryLifecycleRequest r => adapter.setLifecycle(r),
      _ => throw StateError('fixture'),
    };
InventoryHttpsFailure transport(Object error) => switch (error) {
  InventoryHttpsCreateException e => e.transport,
  InventoryHttpsUpdateException e => e.transport,
  InventoryHttpsStockException e => e.transport,
  InventoryHttpsLifecycleException e => e.transport,
  _ => throw StateError('Unexpected exception type'),
};
Matcher failure({bool unknown = true, String? code}) => predicate<Object>((e) {
  final t = transport(e);
  return t.outcomeUnknown == unknown && (code == null || t.code == code);
}, 'sanitized typed transport failure');

final _normalPolicy = AndroidPilotPolicy.parse(
  const {},
  isWeb: false,
  platform: TargetPlatform.android,
);

AndroidPilotPolicy _pilotPolicy(bool invalid) => AndroidPilotPolicy.parse(
  invalid
      ? {'VELORA_ANDROID_READ_ONLY_PILOT': 'false'}
      : {
          'VELORA_ANDROID_READ_ONLY_PILOT': 'true',
          'VELORA_FIREBASE_PROJECT': AndroidPilotPolicy.approvedProject,
          'VELORA_ANDROID_PILOT_BINDINGS': '[["owner","cafe"]]',
        },
  isWeb: false,
  platform: TargetPlatform.android,
);

class _PolicyPersistence extends FakeMutationPersistence {
  int reads = 0;
  @override
  Future<Object?> read(String key) {
    reads++;
    return super.read(key);
  }
}

void main() {
  group('Workspace Menu stale callback qualification', () {
    for (final disposePage in [false, true]) {
      testWidgets(
        disposePage
            ? 'disposed preparation rejects captured confirmation'
            : 'authority loss rejects captured confirmation',
        (tester) async {
          final f = Fixture();
          addTearDown(f.close);

          final transport = (await tester.runAsync(() async {
            return f.adapter(
              guardedStore: journal_test.store(
                journal_test.FakeTransactionalJournalEngine(),
              ),
              enableIsolatedRecipeStockOut: true,
            );
          }))!;

          final inventory = ValueNotifier<Map<String, InventoryItem>?>({
            'rice': InventoryItem(
              id: 'rice',
              name: 'Rice',
              category: 'Dry',
              quantity: 2,
              unit: 'kg',
              imageUrl: '',
              expiryDate: DateTime.utc(2099),
              createdAt: DateTime.utc(2026),
            ),
          });

          final access = ValueNotifier(true);
          addTearDown(inventory.dispose);
          addTearDown(access.dispose);

          var refreshed = 0;

          await tester.pumpWidget(
            MaterialApp(
              home: WorkspaceRecipeDetails.menuPreparation(
                registeredMenu: const {
                  'configuration': 'registered',
                  'state': 'active',
                  'menuId': 'rice-menu',
                  'cafeId': 'cafe',
                  'menuName': 'Rice',
                  'version': 1,
                  'servingYield': 5,
                  'ingredientRequirements': [
                    {'itemId': 'rice', 'quantity': '250', 'unit': 'g'},
                  ],
                },
                inventory: inventory,
                access: access,
                isCurrent: () => access.value,
                cookNow: transport,
                onCooked: () => refreshed++,
              ),
            ),
          );

          await tester.pumpAndSettle();

          final cook = find.text('Prepare');
          await tester.scrollUntilVisible(cook, 200);
          await tester.tap(cook);
          await tester.pumpAndSettle();

          final confirm = find.widgetWithText(
            FilledButton,
            'Confirm & Prepare',
          );

          expect(confirm, findsOneWidget);

          final captured = tester.widget<FilledButton>(confirm).onPressed;

          expect(captured, isNotNull);
          expect(f.client.requests, isEmpty);
          expect(tester.takeException(), isNull);

          if (disposePage) {
            final sheet = find.byType(BottomSheet);

            expect(sheet, findsOneWidget);

            final close = find.descendant(
              of: sheet,
              matching: find.byType(CloseButton),
            );

            expect(close, findsOneWidget);

            await tester.tap(close);
            await tester.pumpAndSettle();

            expect(sheet, findsNothing);
            expect(
              tester.takeException(),
              isNull,
              reason: 'Normal modal dismissal must be safe.',
            );

            await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));

            await tester.pumpAndSettle();

            expect(find.byType(WorkspaceRecipeDetails), findsNothing);

            expect(
              tester.takeException(),
              isNull,
              reason: 'Preparation disposal must be safe.',
            );
          } else {
            access.value = false;
            await tester.pumpAndSettle();
          }

          expect(confirm, findsNothing);

          await tester.runAsync(() async {
            captured!();
            await Future<void>.delayed(const Duration(milliseconds: 50));
          });

          await tester.pumpAndSettle();

          expect(f.client.requests, isEmpty);
          expect(refreshed, 0);
          expect(inventory.value!['rice']!.quantity, 2);

          expect(
            tester.takeException(),
            isNull,
            reason: 'Stale confirmation must be safe.',
          );
        },
      );
    }
  });

  test('production Cook Now uses Android and the approved Web origin', () {
    final member = workspace(uid: 'staff');
    CookNowQualification? select(
      String mode, {
      bool android = false,
      bool debug = false,
      String origin = '',
    }) => cookNowModeForClient(
      mode: mode,
      workspace: member,
      android: android,
      debug: debug,
      browserOrigin: origin,
    );
    const approvedOrigin = 'https://${WorkspaceInventoryTransport.realHost}';
    expect(select('', android: true), isNull);
    expect(select('deduct', android: true, debug: true), isNull);
    expect(
      select('production', android: true),
      CookNowQualification.production,
    );
    expect(
      select('production', origin: approvedOrigin),
      CookNowQualification.production,
    );
    expect(select('production', origin: 'http://localhost:58561'), isNull);
    expect(
      select('production-observe', android: true),
      CookNowQualification.productionObserve,
    );
  });

  for (final uid in ['owner', 'staff']) {
    test('production Cook Now requires live authority for $uid', () async {
      final f = Fixture();
      addTearDown(f.close);
      const project = HttpsWorkspaceInventory.realProject;
      final member = workspace(uid: uid);
      addTearDown(member.dispose);
      f.current = snapshot(member, uid: uid, project: project, verified: false);
      final store = journal_test.store(
        journal_test.FakeTransactionalJournalEngine(),
      );
      var preflights = 0;
      var reachable = false;
      final transport = f.adapter(
        endpoint: Uri.https(HttpsWorkspaceInventory.realHost),
        project: project,
        endpointProject: project,
        guardedStore: store,
        recipeQualification: CookNowQualification.production,
        recipePreflight: (session) async {
          expect(session, same(member));
          preflights++;
          if (!reachable) member.suspendAuthority();
        },
      );
      Future<Map<String, Object>> deduct() => transport.deductRecipe(
        operationId: 'production-cook-now-client',
        ingredients: const [
          {'itemId': 'rice', 'expectedVersion': 1, 'quantity': 1, 'unit': 'kg'},
        ],
        portions: 1,
        requirements: const [
          {'quantity': '1', 'unit': 'kg'},
        ],
      );
      expect(transport.canAccessRecipeStockOut, isFalse);
      await expectLater(deduct(), throwsA(isA<InventoryHttpsFailure>()));
      expect(preflights, 0);
      expect(f.client.requests, isEmpty);
      f.current = snapshot(member, uid: uid, project: project);
      await expectLater(deduct(), throwsA(isA<InventoryHttpsFailure>()));
      expect(preflights, 1);
      expect(f.client.requests, isEmpty);
      reachable = true;
      member.resumeAuthority();
      expect(await transport.pendingInventory(), isEmpty);
      final receipt = {
        'cafeId': 'cafe',
        'operationId': 'production-cook-now-client',
        'adjusted': true,
        'results': [
          {
            'itemId': 'rice',
            'quantity': 1,
            'unit': 'kg',
            'version': 2,
            'resultingQuantity': 4,
          },
        ],
      };
      f.body = {'error': 'unavailable', 'outcomeUnknown': true};
      f.status = 503;
      await expectLater(
        deduct(),
        throwsA(
          isA<InventoryHttpsFailure>().having(
            (failure) => failure.outcomeUnknown,
            'outcomeUnknown',
            true,
          ),
        ),
      );
      expect(preflights, 2);
      final request = f.client.requests.single as http.Request;
      expect(request.url.host, HttpsWorkspaceInventory.realHost);
      expect(request.url.path, '/inventory/recipe-stock-out');
      expect(jsonDecode(request.body)['expectedCafeId'], 'cafe');
      f.body = {'state': 'committed', 'result': receipt};
      f.status = 200;
      final observer = f.adapter(
        endpoint: Uri.https(HttpsWorkspaceInventory.realHost),
        project: project,
        endpointProject: project,
        guardedStore: store,
        recipeQualification: CookNowQualification.productionObserve,
      );
      expect(observer.supportsRecipeStockOut, isFalse);
      expect(
        await observer.confirmOperation(
          'recipe-stock-out',
          'production-cook-now-client',
          allowGuardedObservation: true,
        ),
        receipt,
      );
      expect(await observer.pendingInventory(), isEmpty);
      expect(f.client.requests.map((request) => request.url.path), [
        '/inventory/recipe-stock-out',
        '/inventory/reconcile',
      ]);
    });
  }

  testWidgets('Cook Now blocks a saved 0.1 ml Oyster Sauce requirement', (
    tester,
  ) async {
    final f = Fixture();
    addTearDown(f.close);
    final transport = (await tester.runAsync(() async {
      return f.adapter(
        guardedStore: journal_test.store(
          journal_test.FakeTransactionalJournalEngine(),
        ),
        enableIsolatedRecipeStockOut: true,
      );
    }))!;
    final recipe = SavedRecipeContent.parse({
      'title': 'Oyster Sauce recipe',
      'steps': ['Cook.'],
      'whyRecommended': 'Uses stock.',
      'ingredients': [
        {'itemId': 'oyster-sauce', 'quantity': 0.1, 'unit': 'ml'},
      ],
    });
    final inventory = ValueNotifier<Map<String, InventoryItem>?>({
      'oyster-sauce': InventoryItem(
        id: 'oyster-sauce',
        name: 'Oyster Sauce',
        category: 'Sauces',
        quantity: 500,
        unit: 'ml',
        imageUrl: '',
        expiryDate: DateTime.utc(2099),
        createdAt: DateTime.utc(2026),
      ),
    });
    final access = ValueNotifier(true);
    addTearDown(inventory.dispose);
    addTearDown(access.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: WorkspaceRecipeDetails(
          recipe: recipe,
          inventory: inventory,
          access: access,
          isCurrent: () => true,
          cookNow: transport,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final cook = find.text('Cook Now');
    await tester.scrollUntilVisible(cook, 200);
    await tester.tap(cook);
    await tester.pumpAndSettle();
    final sheet = find.byType(BottomSheet);
    expect(
      find.descendant(
        of: sheet,
        matching: find.textContaining('Unsupported quantity or unit'),
      ),
      findsOneWidget,
    );
    final confirm = find.widgetWithText(FilledButton, 'Confirm & Cook');
    expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(f.client.requests, isEmpty);
  });

  testWidgets(
    'Cook Now confirms the reviewed multiplier once and refreshes after receipt',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 480));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      late Fixture f;
      late Completer<http.BaseRequest> sent;
      late Completer<http.StreamedResponse> pending;
      final transport = (await tester.runAsync(() async {
        f = Fixture();
        f.client = FakeClient((request) {
          sent.complete(request);
          return pending.future;
        });
        return f.adapter(
          guardedStore: journal_test.store(
            journal_test.FakeTransactionalJournalEngine(),
          ),
          enableIsolatedRecipeStockOut: true,
        );
      }))!;
      addTearDown(f.close);
      final recipe = SavedRecipeContent.parse({
        'title': 'Rice test',
        'steps': ['Cook.'],
        'whyRecommended': 'Uses stock.',
        'ingredients': [
          {'itemId': 'rice', 'quantity': 0.25, 'unit': 'kg'},
        ],
      });
      final access = ValueNotifier(true);
      final inventory = ValueNotifier<Map<String, InventoryItem>?>({
        'rice': InventoryItem(
          id: 'rice',
          name: 'Rice',
          category: 'Dry',
          quantity: 1,
          unit: 'kg',
          imageUrl: '',
          expiryDate: DateTime.utc(2099),
          createdAt: DateTime.utc(2026),
        ),
      });
      addTearDown(access.dispose);
      addTearDown(inventory.dispose);
      var refreshed = 0;
      late Completer<void> refresh;
      await tester.pumpWidget(
        MaterialApp(
          home: WorkspaceRecipeDetails(
            recipe: recipe,
            inventory: inventory,
            access: access,
            isCurrent: () => true,
            cookNow: transport,
            onCooked: () {
              refreshed++;
              refresh.complete();
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      final cook = find.text('Cook Now');
      await tester.scrollUntilVisible(cook, 200);
      await tester.tap(cook);
      await tester.pumpAndSettle();
      final sheet = find.byType(BottomSheet);
      final increase = find.byTooltip('Increase portions').last;
      await tester.tap(increase);
      await tester.pumpAndSettle();
      final confirm = find.widgetWithText(FilledButton, 'Confirm & Cook');
      final confirmPosition = tester.getTopLeft(confirm);
      final review = find.descendant(
        of: sheet,
        matching: find.byType(SingleChildScrollView),
      );
      await tester.drag(review, const Offset(0, -200));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(confirm), confirmPosition);
      expect(find.text('Required: 500 g\nAvailable: 1 kg'), findsOneWidget);
      final stock = inventory.value;
      inventory.value = null;
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
      inventory.value = stock;
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(confirm).onPressed, isNotNull);
      final submit = tester.widget<FilledButton>(confirm).onPressed!;
      await tester.runAsync(() async {
        sent = Completer<http.BaseRequest>();
        pending = Completer<http.StreamedResponse>();
        refresh = Completer<void>();
        submit();
        submit();
        final request = await sent.future.timeout(const Duration(seconds: 2));
        expect(refreshed, 0);
        final payload = jsonDecode((request as http.Request).body) as Map;
        expect(payload['portions'], 2);
        expect(recipeStockOutItems(payload).single['quantity'], 500);
        pending.complete(
          response({
            'cafeId': 'cafe',
            'operationId': payload['idempotencyKey'],
            'adjusted': true,
            'results': [
              {
                'itemId': 'rice',
                'version': 2,
                'quantity': 500,
                'unit': 'g',
                'resultingQuantity': 500,
              },
            ],
          }),
        );
        await refresh.future.timeout(const Duration(seconds: 2));
      });
      await tester.pumpAndSettle();
      expect(f.client.requests, hasLength(1));
      expect(refreshed, 1);
      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text('Stock deducted successfully.'), findsOneWidget);
      expect(sheet, findsNothing);
      expect(confirm, findsNothing);
      expect(find.byType(WorkspaceRecipeDetails), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  for (final invalid in [false, true]) {
    for (final operation in [
      'create',
      'update',
      'stock-in',
      'stock-out',
      'archive',
      'restore',
      'reconcile',
    ]) {
      test(
        'HTTPS policy invalid=$invalid $operation has zero token/journal/HTTP dispatch',
        () async {
          final f = Fixture();
          addTearDown(f.close);
          var tokens = 0;
          f.token = (_) async {
            tokens++;
            return 'synthetic.token';
          };
          final storage = _PolicyPersistence();
          final journal = MutationRecoveryJournal(
            storage,
            sha256: syntheticSha256,
          );
          final request = {
            ...stock().toCallableData(),
            ...f.current!.workspace.mutationData,
          };
          final permit = await journal.prepare(
            projectId: 'velora-spark-test',
            uid: 'owner',
            operation: 'adjust-stock',
            request: request,
          );
          await journal.markDispatched(permit);
          final pending = (await journal.load(
            'velora-spark-test',
            'owner',
            'adjust-stock',
            stock().idempotencyKey,
          ))!;
          final reads = storage.reads,
              writes = storage.writes,
              before = jsonEncode(storage.values);
          final adapter = f.adapter(
            policy: _pilotPolicy(invalid),
            journal: journal,
          );
          expect(
            adapter.pilotPolicy.state,
            invalid ? AndroidPilotState.invalid : AndroidPilotState.restricted,
          );
          if (operation == 'reconcile') {
            await expectLater(
              adapter.reconcile(pending),
              throwsA(
                isA<InventoryHttpsFailure>()
                    .having((e) => e.code, 'policy', 'pilot-policy-denied')
                    .having(
                      (e) => e.outcomeUnknown,
                      'original unresolved mutation',
                      true,
                    ),
              ),
            );
          } else {
            final request = switch (operation) {
              'create' => create(),
              'update' => update(),
              'stock-in' => stock(direction: StockDirection.stockIn),
              'stock-out' => stock(),
              'restore' => lifecycle(action: InventoryLifecycleAction.restore),
              _ => lifecycle(),
            };
            await expectLater(
              invoke(adapter, request),
              throwsA(failure(unknown: false, code: 'pilot-policy-denied')),
            );
          }
          expect(tokens, 0);
          expect(storage.reads, reads);
          expect(storage.writes, writes);
          expect(jsonEncode(storage.values), before);
          expect(f.client.requests, isEmpty);
        },
      );
    }
  }

  test(
    'reconciliation owns one session listener and cancels a single-subscription source',
    () async {
      final f = Fixture()
        ..status = 503
        ..body = {'error': 'unavailable'};
      addTearDown(f.close);
      final storage = FakeMutationPersistence(),
          journal = MutationRecoveryJournal(storage, sha256: syntheticSha256);
      await expectLater(
        f.adapter(journal: journal).createItem(create()),
        throwsA(failure()),
      );
      final pending = (await journal.load(
        'velora-spark-test',
        'owner',
        'create',
        'create-request-0001',
      ))!;
      final events = StreamController<InventoryHttpsSession?>();
      addTearDown(events.close);
      f.status = 200;
      f.body = {'state': 'unknown'};
      expect(
        (await f
                .adapter(journal: journal, stream: events.stream)
                .reconcile(pending))
            .committed,
        false,
      );
      expect(events.hasListener, false);
      expect(f.client.requests.length, 2);
    },
  );
  for (final operation in ['create', 'update', 'adjust-stock', 'lifecycle']) {
    test(
      'explicit $operation reconciliation accepts only a validated historical result',
      () async {
        final f = Fixture()
          ..status = 503
          ..body = {'error': 'unavailable'};
        addTearDown(f.close);
        final storage = FakeMutationPersistence(),
            journal = MutationRecoveryJournal(storage, sha256: syntheticSha256);
        final adapter = f.adapter(journal: journal), r = requestFor(operation);
        await expectLater(invoke(adapter, r), throwsA(failure()));
        final pending = (await journal.load(
          'velora-spark-test',
          'owner',
          operation,
          payloadFor(r)['idempotencyKey'] as String,
        ))!;
        f.status = 200;
        f.body = {
          'state': 'committed',
          'result': {...acknowledgement(operation), 'cafeId': 'other'},
        };
        await expectLater(
          adapter.reconcile(pending),
          throwsA(isA<InventoryHttpsFailure>()),
        );
        expect(
          (await journal.load(
            'velora-spark-test',
            'owner',
            operation,
            pending.stableKey,
          ))!.unresolved,
          true,
        );
        f.body = {'state': 'committed', 'result': acknowledgement(operation)};
        expect((await adapter.reconcile(pending)).committed, true);
        expect(
          f.client.requests
              .where((r) => r.url.path != '/inventory/reconcile')
              .length,
          1,
        );
      },
    );
  }
  for (final operation in ['create', 'update', 'adjust-stock', 'lifecycle']) {
    test(
      'journal $operation persists original envelope and acknowledgement before publishing',
      () async {
        final f = Fixture()..body = acknowledgement(operation);
        addTearDown(f.close);
        final storage = FakeMutationPersistence();
        final journal = MutationRecoveryJournal(
          storage,
          sha256: syntheticSha256,
        );
        final r = requestFor(operation), payload = payloadFor(r);
        f.client = FakeClient((request) async {
          final record = storage.values.values.single as Map;
          expect(record['state'], 'dispatched');
          expect(record['request'], jsonDecode((request as http.Request).body));
          return response(acknowledgement(operation));
        });
        await invoke(f.adapter(journal: journal), r);
        final saved = await journal.load(
          'velora-spark-test',
          'owner',
          operation,
          payload['idempotencyKey'] as String,
        );
        expect(saved!.state, 'acknowledged');
        expect(saved.result, acknowledgement(operation));
        expect(f.client.requests.length, 1);
        expect(jsonEncode(storage.values).contains('fake.id.token'), false);
      },
    );
  }

  for (final phase in [1, 2, 3]) {
    test(
      'journal write failure at $phase never falls back or publishes undurable success',
      () async {
        final f = Fixture()..body = acknowledgement('create');
        addTearDown(f.close);
        final storage = FakeMutationPersistence();
        storage.beforeWrite = (write) async {
          if (write == phase) throw StateError('SECRET');
        };
        final journal = MutationRecoveryJournal(
          storage,
          sha256: syntheticSha256,
        );
        await expectLater(
          f.adapter(journal: journal).createItem(create()),
          throwsA(failure()),
        );
        expect(f.client.requests.length, phase == 3 ? 1 : 0);
        expect(f.changes.hasListener, false);
      },
    );
  }

  test(
    'storage acknowledgement lost before dispatch cannot acquire a reconstructed permit',
    () async {
      final f = Fixture()..body = acknowledgement('create');
      addTearDown(f.close);
      final storage = FakeMutationPersistence()..lostAck = true;
      final first = MutationRecoveryJournal(storage, sha256: syntheticSha256);
      await expectLater(
        f.adapter(journal: first).createItem(create()),
        throwsA(failure()),
      );
      expect(f.client.requests, isEmpty);
      storage.lostAck = false;
      final restarted = MutationRecoveryJournal(
        storage,
        sha256: syntheticSha256,
      );
      await expectLater(
        f.adapter(journal: restarted).createItem(create()),
        throwsA(failure()),
      );
      expect(f.client.requests, isEmpty);
      expect(
        (await restarted.load(
          'velora-spark-test',
          'owner',
          'create',
          'create-request-0001',
        ))!.state,
        'prepared',
      );
    },
  );

  test(
    'unknown survives restart, missing receipt and later definite rejection; only observation resolves',
    () async {
      final f = Fixture()
        ..status = 503
        ..body = {'error': 'unavailable', 'outcomeUnknown': true};
      addTearDown(f.close);
      final storage = FakeMutationPersistence(),
          first = MutationRecoveryJournal(storage, sha256: syntheticSha256);
      await expectLater(
        f.adapter(journal: first).adjustStock(stock()),
        throwsA(failure()),
      );
      final restarted = MutationRecoveryJournal(
        storage,
        sha256: syntheticSha256,
      );
      final adapter = f.adapter(journal: restarted);
      final pending = (await restarted.load(
        'velora-spark-test',
        'owner',
        'adjust-stock',
        'stock-request-0001',
      ))!;
      expect(pending.state, 'unknown');
      expect(pending.everUncertain, true);
      await expectLater(adapter.adjustStock(stock()), throwsA(failure()));
      expect(f.client.requests.length, 1);
      f.status = 200;
      f.body = {'state': 'unknown'};
      expect((await adapter.reconcile(pending)).committed, false);
      final readRequest = f.client.requests.last as http.Request;
      expect(readRequest.url.path, '/inventory/reconcile');
      expect(jsonDecode(readRequest.body), pending.observationEnvelope);
      final before = jsonEncode(storage.values);
      f.status = 403;
      f.body = {'error': 'permission-denied'};
      await expectLater(
        adapter.reconcile(pending),
        throwsA(
          isA<InventoryHttpsFailure>().having(
            (e) => e.outcomeUnknown,
            'operation uncertainty',
            true,
          ),
        ),
      );
      expect(jsonEncode(storage.values), before);
      f.status = 200;
      f.body = {
        'state': 'committed',
        'result': acknowledgement('adjust-stock'),
      };
      expect(
        (await adapter.reconcile(pending)).result!['resultingQuantity'],
        3,
      );
      expect(
        (await restarted.load(
          'velora-spark-test',
          'owner',
          'adjust-stock',
          'stock-request-0001',
        ))!.state,
        'acknowledged',
      );
      expect(
        f.client.requests
            .where((r) => r.url.path == '/inventory/adjust-stock')
            .length,
        1,
      );
      expect(f.changes.hasListener, false);
    },
  );

  test(
    'REAL guarded Staff Stock Out retains the original key after restart and a lost response',
    () async {
      final f = Fixture();
      addTearDown(f.close);
      f.current = snapshot(
        workspace(uid: 'staff', generation: 7),
        uid: 'staff',
        project: HttpsWorkspaceInventory.realProject,
      );
      final engine = journal_test.FakeTransactionalJournalEngine();
      final store = journal_test.store(engine);

      final original = stock();
      final envelope = {
        ...original.toCallableData(),
        'expectedCafeId': 'cafe',
        'expectedMembershipGeneration': 7,
      };
      var quantity = 5;
      var version = 1;
      var receiptVisible = false;
      final movements = <String, Map<String, Object>>{};
      f.client = FakeClient((request) async {
        final body = jsonDecode((request as http.Request).body);
        if (request.url.path == '/inventory/reconcile') {
          expect(body, {'operation': 'adjust-stock', 'request': envelope});
          if (!receiptVisible) return response({'state': 'unknown'});
          return response({
            'state': 'committed',
            'result': movements[original.idempotencyKey],
          });
        }
        expect(request.url.path, '/inventory/adjust-stock');
        expect(body['direction'], 'out');
        expect(body['expectedVersion'], version);
        quantity -= body['quantity'] as int;
        version++;
        final result = {
          ...acknowledgement('adjust-stock'),
          'resultingQuantity': quantity,
          'version': version,
        };
        movements[body['idempotencyKey'] as String] = result;
        if (body['idempotencyKey'] == original.idempotencyKey) {
          expect(body, envelope);
          throw http.ClientException('synthetic acknowledgement lost');
        }
        return response(result);
      });

      final originating = f.realAdapter(store);
      expect(originating.isGuarded, true);
      await expectLater(originating.adjustStock(original), throwsA(failure()));
      expect(quantity, 3);
      expect(version, 2);
      expect(movements.keys, [original.idempotencyKey]);
      final before = Map.of(engine.values);
      final originalRecord = (await originating.pendingInventory()).single;
      expect(originalRecord.state, 'unknown');
      expect(originalRecord.stableKey, original.idempotencyKey);
      expect(originalRecord.request, envelope);

      // Recreate the adapter with the same storage and a freshly verified session.
      f.current!.workspace.invalidate();
      f.current = snapshot(
        workspace(uid: 'staff', generation: 7),
        uid: 'staff',
        revision: 2,
        project: HttpsWorkspaceInventory.realProject,
      );
      final recreated = f.realAdapter(journal_test.store(engine));
      final pending = (await recreated.pendingInventory()).single;
      expect(pending.toJson(), originalRecord.toJson());
      final replacement = stock(key: 'fresh-stock-request', version: version);
      await expectLater(
        recreated.adjustStock(replacement),
        throwsA(failure(code: 'inventory-operation-pending', unknown: false)),
      );
      expect(f.client.requests.map((r) => r.url.path), [
        '/inventory/adjust-stock',
      ]);
      expect(movements.keys, [original.idempotencyKey]);
      expect(engine.values, before);

      expect((await recreated.reconcile(pending)).committed, false);
      expect(engine.values, before);
      expect(
        (await recreated.pendingInventory()).single.toJson(),
        pending.toJson(),
      );
      receiptVisible = true;
      final observed = await recreated.reconcile(pending);
      expect(observed.committed, true);
      expect(observed.result, movements[original.idempotencyKey]);
      expect(await recreated.pendingInventory(), isEmpty);
      final settled = await store.mutations.read(pending.storageKey) as Map;
      expect(settled['state'], 'acknowledged');
      expect(settled['request'], envelope);
      expect(settled['payloadDigest'], pending.payloadDigest);
      expect(f.client.requests.map((r) => r.url.path), [
        '/inventory/adjust-stock',
        '/inventory/reconcile',
        '/inventory/reconcile',
      ]);
      expect(movements.keys, [original.idempotencyKey]);

      final next = stock(key: 'explicit-stock-next', version: version);
      final result = await recreated.adjustStock(next);
      expect(result.version, 3);
      expect(result.resultingQuantity, 1);
      expect(movements.keys, [original.idempotencyKey, next.idempotencyKey]);
      expect(f.client.requests.last.url.path, '/inventory/adjust-stock');
    },
  );

  for (final subset in [false, true]) {
    test(
      'Cook Now persists exact request before dispatch and reconciles after restart (subset: $subset)',
      () async {
        final f = Fixture();
        addTearDown(f.close);
        final store = journal_test.store(
          journal_test.FakeTransactionalJournalEngine(),
        );
        const key = 'isolated-recipe-test-0001';
        const operation = 'recipe-stock-out';
        const items = [
          {
            'itemId': 'rice',
            'expectedVersion': 1,
            'quantity': 500,
            'unit': 'g',
          },
        ];
        const requirements = [
          {'quantity': '0.25', 'unit': 'kg'},
        ];
        final expected = {
          'expectedCafeId': 'cafe',
          'expectedMembershipGeneration': 0,
          'idempotencyKey': key,
          'ingredients': encodeRecipeStockItems(items),
          'portions': 2,
          if (!subset) 'requirements': jsonEncode(requirements),
          if (subset) ...{
            'menuId': 'rice-menu',
            'expectedMenuVersion': 3,
            'subset': true,
          },
        };
        final receipt = {
          'cafeId': 'cafe',
          'operationId': key,
          'adjusted': true,
          'results': [
            {
              'itemId': 'rice',
              'version': 2,
              'quantity': 500,
              'unit': 'g',
              'resultingQuantity': 1500,
            },
          ],
        };
        final adapter = f.adapter(
          guardedStore: store,
          enableIsolatedRecipeStockOut: true,
        );
        f.client = FakeClient((sent) async {
          final body = jsonDecode((sent as http.Request).body);
          if (sent.url.path == '/inventory/recipe-stock-out') {
            expect(body, expected);
            final record = await adapter.journal!.load(
              'velora-spark-test',
              'owner',
              operation,
              key,
            );
            expect(record?.state, 'dispatched');
            return response({
              'error': 'unavailable',
              'outcomeUnknown': true,
            }, status: 503);
          }
          expect(sent.url.path, '/inventory/reconcile');
          expect(body, {'operation': operation, 'request': expected});
          return response({'state': 'committed', 'result': receipt});
        });
        final dispatcher = f.adapter(
          guardedStore: store,
          enableIsolatedRecipeStockOut: true,
        );
        Future<Map<String, Object>> deduct(
          WorkspaceInventoryTransport transport,
          String id,
        ) => transport.deductRecipe(
          operationId: id,
          ingredients: items,
          portions: 2,
          requirements: subset ? null : requirements,
          menuId: subset ? 'rice-menu' : null,
          expectedMenuVersion: subset ? 3 : null,
          subset: subset,
        );
        await expectLater(
          deduct(dispatcher, key),
          throwsA(
            isA<InventoryHttpsFailure>().having(
              (e) => e.outcomeUnknown,
              'unknown',
              true,
            ),
          ),
        );
        final restarted = f.adapter(
          guardedStore: store,
          enableIsolatedRecipeStockOut: true,
        );
        await expectLater(
          deduct(restarted, 'isolated-recipe-test-0002'),
          throwsA(
            isA<InventoryHttpsFailure>().having(
              (e) => e.code,
              'code',
              'inventory-operation-pending',
            ),
          ),
        );
        expect(
          await restarted.confirmOperation(
            operation,
            key,
            allowGuardedObservation: true,
          ),
          receipt,
        );
        expect(await restarted.pendingInventory(), isEmpty);
        expect(f.client.requests.map((request) => request.url.path), [
          '/inventory/recipe-stock-out',
          '/inventory/reconcile',
        ]);
        expect(
          () => f.adapter(
            guardedStore: store,
            enableIsolatedRecipeStockOut: true,
            project: HttpsWorkspaceInventory.realProject,
            endpointProject: HttpsWorkspaceInventory.realProject,
          ),
          throwsA(isA<InventoryHttpsFailure>()),
        );
      },
    );
  }

  test(
    'REAL Cook Now observes a lost response with deduction disabled',
    () async {
      final f = Fixture();
      addTearDown(f.close);
      const project = HttpsWorkspaceInventory.realProject;
      const uid = 'cook-now-20j-staff-a';
      const cafe = 'cook-now-20j-a';
      const item = 'cook-now-20j-item-01';
      const key = 'cook-now-20j-client-test';
      const operation = 'recipe-stock-out';
      final store = journal_test.store(
        journal_test.FakeTransactionalJournalEngine(),
      );
      final qualified = snapshot(
        workspace(cafe: cafe, generation: 1, uid: uid),
        uid: uid,
        project: project,
      );
      f.current = snapshot(workspace(), project: project);
      final receipt = {
        'cafeId': cafe,
        'operationId': key,
        'adjusted': true,
        'results': [
          {
            'itemId': item,
            'version': 2,
            'quantity': 500,
            'unit': 'g',
            'resultingQuantity': 1500,
          },
        ],
      };
      f.client = FakeClient((sent) async {
        if (sent.url.path == '/inventory/recipe-stock-out') {
          return response({
            'error': 'unavailable',
            'outcomeUnknown': true,
          }, status: 503);
        }
        expect(sent.url.path, '/inventory/reconcile');
        final body = jsonDecode((sent as http.Request).body) as Map;
        expect(body['operation'], operation);
        expect(body['request']['expectedCafeId'], cafe);
        expect(body['request']['idempotencyKey'], key);
        return response({'state': 'committed', 'result': receipt});
      });
      WorkspaceInventoryTransport adapter(CookNowQualification mode) =>
          f.adapter(
            endpoint: Uri.https(HttpsWorkspaceInventory.realHost),
            project: project,
            endpointProject: project,
            guardedStore: store,
            recipeQualification: mode,
          );
      Future<Map<String, Object>> deduct(
        WorkspaceInventoryTransport transport,
      ) => transport.deductRecipe(
        operationId: key,
        ingredients: const [
          {'itemId': item, 'expectedVersion': 1, 'quantity': 500, 'unit': 'g'},
        ],
        portions: 2,
        requirements: const [
          {'quantity': '0.25', 'unit': 'kg'},
        ],
      );
      final dispatcher = adapter(CookNowQualification.deduct);
      await expectLater(
        deduct(dispatcher),
        throwsA(isA<InventoryHttpsFailure>()),
      );
      expect(f.client.requests, isEmpty);
      f.current = qualified;
      await expectLater(
        deduct(dispatcher),
        throwsA(
          isA<InventoryHttpsFailure>().having(
            (e) => e.outcomeUnknown,
            'unknown',
            true,
          ),
        ),
      );
      final observer = adapter(CookNowQualification.observe);
      expect(observer.supportsRecipeStockOut, isFalse);
      await expectLater(
        deduct(observer),
        throwsA(isA<InventoryHttpsFailure>()),
      );
      expect(
        await observer.confirmOperation(
          operation,
          key,
          allowGuardedObservation: true,
        ),
        receipt,
      );
      expect(await observer.pendingInventory(), isEmpty);
      expect(f.client.requests.map((request) => request.url.path), [
        '/inventory/recipe-stock-out',
        '/inventory/reconcile',
      ]);
    },
  );

  test(
    'menu Cook Now retains its original payload for receipt-only recovery',
    () async {
      final f = Fixture();
      addTearDown(f.close);
      const project = HttpsWorkspaceInventory.realProject;
      const key = 'menu-preparation-test-01';
      final store = journal_test.store(
        journal_test.FakeTransactionalJournalEngine(),
      );
      f.current = snapshot(workspace(), project: project);
      WorkspaceInventoryTransport adapter(CookNowQualification mode) =>
          f.adapter(
            endpoint: Uri.https(HttpsWorkspaceInventory.realHost),
            project: project,
            endpointProject: project,
            guardedStore: store,
            recipeQualification: mode,
            recipePreflight: (_) async {},
          );
      Map? original;
      f.client = FakeClient((sent) async {
        final body = jsonDecode((sent as http.Request).body) as Map;
        if (sent.url.path == '/inventory/recipe-stock-out') {
          original = body;
          expect(body['menuId'], 'rice');
          expect(body['expectedMenuVersion'], 4);
          expect(body['portions'], 3);
          expect(body.containsKey('requirements'), isFalse);
          return response({
            'error': 'unavailable',
            'outcomeUnknown': true,
          }, status: 503);
        }
        expect(sent.url.path, '/inventory/reconcile');
        expect(body['request'], original);
        return response({
          'state': 'committed',
          'result': {
            'cafeId': body['request']['expectedCafeId'],
            'operationId': key,
            'adjusted': true,
            'results': [
              {
                'itemId': 'item',
                'version': 2,
                'quantity': 300,
                'unit': 'g',
                'resultingQuantity': 700,
              },
            ],
          },
        });
      });
      final writer = adapter(CookNowQualification.production);
      await expectLater(
        writer.deductRecipe(
          operationId: key,
          portions: 3,
          menuId: 'rice',
          expectedMenuVersion: 4,
          ingredients: const [
            {
              'itemId': 'item',
              'expectedVersion': 1,
              'quantity': 300,
              'unit': 'g',
            },
          ],
        ),
        throwsA(
          isA<InventoryHttpsFailure>().having(
            (e) => e.outcomeUnknown,
            'unknown',
            true,
          ),
        ),
      );
      final reader = adapter(CookNowQualification.productionObserve);
      expect(
        await reader.confirmOperation(
          'recipe-stock-out',
          key,
          allowGuardedObservation: true,
        ),
        isNotNull,
      );
      expect(await reader.pendingInventory(), isEmpty);
      expect(f.client.requests.map((r) => r.url.path), [
        '/inventory/recipe-stock-out',
        '/inventory/reconcile',
      ]);
    },
  );

  test(
    'REAL Stock In journals before dispatch and honors a staff denial',
    () async {
      final f = Fixture();
      addTearDown(f.close);
      const project = HttpsWorkspaceInventory.realProject;
      f.current = snapshot(
        workspace(uid: 'staff', generation: 8),
        uid: 'staff',
        project: project,
      );
      final engine = journal_test.FakeTransactionalJournalEngine();
      final store = PlatformJournalStore(
        engine: engine,
        sha256: (input) async => syntheticSha256(input),
      );
      final request = stock(direction: StockDirection.stockIn);
      final journalKey = jsonEncode([
        project,
        'staff',
        'adjust-stock',
        request.idempotencyKey,
      ]);
      var allowed = false;
      f.client = FakeClient((sent) async {
        expect(
          sent.url,
          Uri.https(
            HttpsWorkspaceInventory.realHost,
            '/inventory/adjust-stock',
          ),
        );
        final body = jsonDecode((sent as http.Request).body);
        expect(body, {
          ...request.toCallableData(),
          'expectedCafeId': 'cafe',
          'expectedMembershipGeneration': 8,
        });
        final persisted = await store.mutations.read(journalKey) as Map;
        expect(persisted['state'], 'dispatched');
        expect(persisted['request'], body);
        return allowed
            ? response({
                ...acknowledgement('adjust-stock'),
                'direction': 'in',
                'resultingQuantity': 7,
              })
            : response({'error': 'permission-denied'}, status: 403);
      });
      // Construct after installing the fake client.
      final stockAdapter = f.realAdapter(store);
      await expectLater(
        stockAdapter.adjustStock(request),
        throwsA(
          isA<InventoryHttpsStockException>()
              .having(
                (error) => error.failure,
                'failure',
                WorkspaceInventoryStockFailure.permissionDenied,
              )
              .having((error) => error.outcomeUnknown, 'unknown', false),
        ),
      );
      expect(
        (await store.mutations.read(journalKey) as Map)['state'],
        'rejected',
      );
      expect(await stockAdapter.pendingInventory(), isEmpty);
      allowed = true;
      final result = await stockAdapter.adjustStock(request);
      expect(result.resultingQuantity, 7);
      expect(
        (await store.mutations.read(journalKey) as Map)['state'],
        'acknowledged',
      );
      expect(
        () => f.adapter(
          project: project,
          endpointProject: project,
          guardedStore: store,
        ),
        throwsA(isA<InventoryHttpsFailure>()),
      );
    },
  );

  test('guarded mutation paths share the item hold after rejoin', () async {
    final f = Fixture()
      ..status = 503
      ..body = {'error': 'unavailable'};
    addTearDown(f.close);
    final engine = journal_test.FakeTransactionalJournalEngine();
    final store = journal_test.store(engine);
    final first = f.adapter(guardedStore: store);
    await expectLater(first.adjustStock(stock()), throwsA(failure()));
    final pending = (await first.pendingInventory()).single;
    final before = Map.of(engine.values);

    f.current!.workspace.invalidate();
    f.current = snapshot(workspace(uid: 'staff'), uid: 'staff', revision: 2);
    expect(await f.adapter(guardedStore: store).pendingInventory(), isEmpty);
    f.current = snapshot(workspace(cafe: 'other'), revision: 3);
    expect(await f.adapter(guardedStore: store).pendingInventory(), isEmpty);
    f.current = snapshot(workspace(generation: 1), revision: 4);
    final rejoined = f.adapter(guardedStore: store);
    expect(await rejoined.pendingInventory(), isEmpty);
    await expectLater(
      rejoined.reconcile(pending),
      throwsA(
        isA<InventoryHttpsFailure>().having(
          (error) => error.code,
          'code',
          'session-changed',
        ),
      ),
    );
    for (final overlapping in [
      stock(
        key: 'stock-request-0002',
        version: 2,
        direction: StockDirection.stockIn,
      ),
      update(),
      lifecycle(),
      lifecycle(action: InventoryLifecycleAction.restore),
    ]) {
      await expectLater(
        invoke(rejoined, overlapping),
        throwsA(failure(code: 'inventory-operation-pending', unknown: false)),
      );
    }
    expect(f.client.requests, hasLength(1));
    expect(engine.values, before);

    f.status = 200;
    f.body = {...acknowledgement('adjust-stock'), 'itemId': 'other-item'};
    final result = await rejoined.adjustStock(
      stock(key: 'other-stock-request', itemId: 'other-item'),
    );
    expect(result.adjusted, true);
    expect(f.client.requests, hasLength(2));
    expect(await store.mutations.read(pending.storageKey), pending.toJson());
  });

  for (final awayAndBack in [false, true]) {
    test(
      'guarded discovery rejects session changes during a read (away and back: $awayAndBack)',
      () async {
        final f = Fixture()
          ..status = 503
          ..body = {'error': 'unavailable'};
        addTearDown(f.close);
        final engine = journal_test.FakeTransactionalJournalEngine();
        final store = journal_test.store(engine);
        final first = f.adapter(guardedStore: store);
        await expectLater(first.adjustStock(stock()), throwsA(failure()));
        final original = (await first.pendingInventory()).single;
        final initialSession = f.current;
        final entered = Completer<void>(), release = Completer<void>();
        final holding = engine.transaction((_) async {
          entered.complete();
          await release.future;
        });
        await entered.future;
        final discovery = expectLater(
          first.pendingInventory(),
          throwsA(
            isA<InventoryHttpsFailure>().having(
              (error) => error.code,
              'code',
              'session-changed',
            ),
          ),
        );
        if (awayAndBack) {
          f.current = null;
          f.changes.add(null);
          f.current = initialSession;
        } else {
          f.current = snapshot(workspace(), revision: 2);
        }
        f.changes.add(f.current);
        release.complete();
        await holding;
        await discovery;
        final replacement = f.adapter(guardedStore: store);
        expect(
          (await replacement.pendingInventory()).single.toJson(),
          original.toJson(),
        );
        expect(f.client.requests, hasLength(1));
      },
    );
  }

  for (final fault in ['scan', 'commit']) {
    test(
      'guarded mutation fails closed before sending after a storage $fault failure',
      () async {
        final f = Fixture();
        addTearDown(f.close);
        final engine = journal_test.FakeTransactionalJournalEngine()
          ..failScan = fault == 'scan'
          ..failCommit = fault == 'commit';
        final adapter = f.adapter(guardedStore: journal_test.store(engine));
        await expectLater(adapter.adjustStock(stock()), throwsA(failure()));
        expect(f.client.requests, isEmpty);
        expect(engine.values, isEmpty);
        expect(engine.commits, 0);
      },
    );
  }

  test(
    'guarded observation fails closed with unavailable credentials',
    () async {
      final f = Fixture()
        ..status = 503
        ..body = {'error': 'unavailable'};
      addTearDown(f.close);
      final engine = journal_test.FakeTransactionalJournalEngine();
      final store = journal_test.store(engine);
      final first = f.adapter(guardedStore: store);
      await expectLater(first.adjustStock(stock()), throwsA(failure()));
      final pending = (await first.pendingInventory()).single;
      final before = Map.of(engine.values);

      f.token = (_) async => null;
      final withoutCredentials = f.adapter(guardedStore: store);
      await expectLater(
        withoutCredentials.reconcile(pending),
        throwsA(
          isA<InventoryHttpsFailure>().having(
            (error) => error.code,
            'code',
            'unauthenticated',
          ),
        ),
      );
      await expectLater(
        withoutCredentials.adjustStock(stock(key: 'new-stock-request')),
        throwsA(failure(unknown: false, code: 'unauthenticated')),
      );
      expect(f.client.requests, hasLength(1));
      expect(engine.values, before);
    },
  );

  test(
    'competing guarded observations cannot revise the same receipt twice',
    () async {
      final f = Fixture()
        ..status = 503
        ..body = {'error': 'unavailable'};
      addTearDown(f.close);
      final engine = journal_test.FakeTransactionalJournalEngine();
      final store = journal_test.store(engine);
      final first = f.adapter(guardedStore: store);
      await expectLater(first.adjustStock(stock()), throwsA(failure()));
      final pending = (await first.pendingInventory()).single;
      final waiting = Completer<void>(), release = Completer<void>();
      var observations = 0;
      final client = f.client = FakeClient((request) async {
        expect(request.url.path, '/inventory/reconcile');
        expect(
          jsonDecode((request as http.Request).body),
          pending.observationEnvelope,
        );
        if (++observations == 2) waiting.complete();
        await release.future;
        return response({
          'state': 'committed',
          'result': acknowledgement('adjust-stock'),
        });
      });

      Future<Object> observe() async {
        try {
          return await f.adapter(guardedStore: store).reconcile(pending);
        } on InventoryHttpsFailure catch (error) {
          return error;
        }
      }

      final outcomes = Future.wait([observe(), observe()]);
      try {
        await waiting.future.timeout(const Duration(seconds: 2));
      } finally {
        release.complete();
      }
      final results = await outcomes;
      expect(
        results.whereType<MutationReceiptObservation>().single.committed,
        true,
      );
      expect(
        results.whereType<InventoryHttpsFailure>().single.outcomeUnknown,
        true,
      );
      expect(client.requests, hasLength(2));
      final settled = await store.mutations.read(pending.storageKey) as Map;
      expect(settled['revision'], pending.revision + 1);
      expect(settled['state'], 'acknowledged');
      expect(engine.commits, 4);
    },
  );

  for (final phase in [1, 2, 3]) {
    test(
      'session away/back during journal write $phase never publishes a late result',
      () async {
        final f = Fixture()..body = acknowledgement('create');
        addTearDown(f.close);
        final storage = FakeMutationPersistence(),
            entered = Completer<void>(),
            gate = Completer<void>();
        storage.beforeWrite = (write) async {
          if (write == phase) {
            entered.complete();
            await gate.future;
          }
        };
        final journal = MutationRecoveryJournal(
          storage,
          sha256: syntheticSha256,
        );
        final result = expectLater(
          f.adapter(journal: journal).createItem(create()),
          throwsA(failure(unknown: phase == 3, code: 'session-changed')),
        );
        await entered.future;
        f.changes.add(null);
        f.changes.add(f.current);
        gate.complete();
        await result;
        expect(f.client.requests.length, phase == 3 ? 1 : 0);
        expect(f.changes.hasListener, false);
      },
    );
  }

  for (final (label, change, reasons)
      in <
        (String, void Function(Fixture, InventoryHttpsSession), List<String>)
      >[
        (
          'current session unavailable',
          (f, _) => f.current = null,
          ['current-session-unavailable'],
        ),
        (
          'session revision changed',
          (f, original) => f.current = snapshot(
            original.workspace,
            project: original.projectId,
            revision: original.revision + 1,
            verified: original.emailVerified,
          ),
          ['session-revision-mismatch'],
        ),
        (
          'workspace and auth snapshot replaced',
          (f, _) {
            final replacement = workspace(cafe: 'different-cafe', uid: 'staff');
            addTearDown(replacement.dispose);
            f.current = snapshot(replacement, uid: 'staff', verified: false);
          },
          [
            'workspace-identity-mismatch',
            'authentication-identity-mismatch',
            'authentication-project-mismatch',
            'verification-state-mismatch',
          ],
        ),
        (
          'workspace invalidated',
          (_, original) => original.workspace.invalidate(),
          ['workspace-inactive'],
        ),
        (
          'authority suspended',
          (f, original) {
            original.workspace.suspendAuthority(
              origin: AuthoritySuspensionOrigin.cachedAuthoritySnapshot,
            );
            f.current = null;
          },
          [
            'current-session-unavailable',
            'authority-revision-changed',
            'suspension-origin=cachedAuthoritySnapshot',
            'workspace-authority-suspended',
          ],
        ),
        (
          'authority suspended and resumed',
          (_, original) => original.workspace
            ..suspendAuthority(
              origin: AuthoritySuspensionOrigin.inventoryServerNetworkFailure,
            )
            ..resumeAuthority(),
          [
            'authority-revision-changed',
            'suspension-origin=inventoryServerNetworkFailure',
          ],
        ),
        (
          'session stream invalidated and restored',
          (f, original) => f.changes
            ..add(null)
            ..add(original),
          ['session-stream-invalidated'],
        ),
      ]) {
    test(
      'Cook Now journal prepare diagnoses $label without dispatch',
      () async {
        final f = Fixture();
        addTearDown(f.close);
        const project = HttpsWorkspaceInventory.realProject;
        const operationId = 'cook-now-session-diagnostic';
        final member = workspace();
        addTearDown(member.dispose);
        final original = snapshot(member, project: project);
        f.current = original;
        final engine = journal_test.FakeTransactionalJournalEngine()
          ..enteredCommit = Completer<void>()
          ..commitGate = Completer<void>();
        final transport = f.adapter(
          endpoint: Uri.https(HttpsWorkspaceInventory.realHost),
          project: project,
          endpointProject: project,
          guardedStore: journal_test.store(engine),
          recipeQualification: CookNowQualification.production,
          recipePreflight: (_) async {},
        );
        final attempt = transport.deductRecipe(
          operationId: operationId,
          ingredients: const [
            {
              'itemId': 'rice',
              'expectedVersion': 1,
              'quantity': 1,
              'unit': 'kg',
            },
          ],
          portions: 1,
          requirements: const [
            {'quantity': '1', 'unit': 'kg'},
          ],
        );
        final rejected = expectLater(
          attempt,
          throwsA(
            isA<InventoryHttpsFailure>()
                .having((error) => error.code, 'code', 'session-changed')
                .having(
                  (error) => error.outcomeUnknown,
                  'outcomeUnknown',
                  false,
                )
                .having(
                  veloraCookNowFailureDiagnostic,
                  'sanitized diagnostic',
                  veloraCookNowInAppDiagnostics
                      ? 'Stage: journal-prepare\n'
                            'Code: session-changed\n'
                            'Dispatched: false\n'
                            'Outcome unknown: false\n'
                            'Session reasons: ${reasons.join(', ')}'
                      : null,
                ),
          ),
        );
        try {
          await engine.enteredCommit!.future.timeout(
            const Duration(seconds: 2),
          );
          change(f, original);
        } finally {
          engine.commitGate!.complete();
        }
        await rejected;
        expect(f.client.requests, isEmpty);
        final entry = await transport.journal!.load(
          project,
          original.uid,
          'recipe-stock-out',
          operationId,
        );
        expect(entry?.state, 'rejected');
        expect(entry?.revision, 2);
      },
    );
  }

  for (final verified in [true, false]) {
    test(
      'Cook Now waits for matching cache server verification: $verified',
      () async {
        final f = Fixture();
        addTearDown(f.close);
        const project = HttpsWorkspaceInventory.realProject;
        const key = 'cook-now-cache-verification';
        final member = workspace();
        addTearDown(member.dispose);
        f.current = snapshot(member, project: project);
        final engine = journal_test.FakeTransactionalJournalEngine()
          ..enteredCommit = Completer<void>()
          ..commitGate = Completer<void>();
        final transport = f.adapter(
          endpoint: Uri.https(HttpsWorkspaceInventory.realHost),
          project: project,
          endpointProject: project,
          guardedStore: journal_test.store(engine),
          recipeQualification: CookNowQualification.production,
          recipePreflight: (_) async {},
        );
        f.body = {
          'cafeId': 'cafe',
          'operationId': key,
          'adjusted': true,
          'results': [
            {
              'itemId': 'rice',
              'quantity': 1,
              'unit': 'kg',
              'version': 2,
              'resultingQuantity': 4,
            },
          ],
        };
        final deduction = transport.deductRecipe(
          operationId: key,
          ingredients: const [
            {
              'itemId': 'rice',
              'expectedVersion': 1,
              'quantity': 1,
              'unit': 'kg',
            },
          ],
          portions: 1,
          requirements: const [
            {'quantity': '1', 'unit': 'kg'},
          ],
        );
        final outcome = expectLater(
          deduction,
          verified
              ? completion(f.body)
              : throwsA(
                  isA<InventoryHttpsFailure>()
                      .having((error) => error.code, 'code', 'session-changed')
                      .having(
                        (error) => error.outcomeUnknown,
                        'outcomeUnknown',
                        false,
                      ),
                ),
        );
        await engine.enteredCommit!.future.timeout(const Duration(seconds: 2));
        final verification = Completer<void>();
        member.matchingCacheVerification = verification.future;
        engine.commitGate!.complete();
        await Future<void>.delayed(Duration.zero);
        expect(engine.commits, 1);
        expect(f.client.requests, isEmpty);
        if (!verified) member.suspendAuthority();
        member.matchingCacheVerification = null;
        verification.complete();
        await outcome;
        expect(f.client.requests, hasLength(verified ? 1 : 0));
        final journal = await transport.journal!.load(
          project,
          member.uid,
          'recipe-stock-out',
          key,
        );
        expect(journal?.state, verified ? 'acknowledged' : 'rejected');
      },
    );
  }

  test(
    'pending journal can be explicitly observed after verified session reconstruction, never replayed',
    () async {
      final f = Fixture()
        ..status = 503
        ..body = {'error': 'unavailable'};
      addTearDown(f.close);
      final storage = FakeMutationPersistence(),
          first = MutationRecoveryJournal(storage, sha256: syntheticSha256);
      await expectLater(
        f.adapter(journal: first).createItem(create()),
        throwsA(failure()),
      );
      f.current!.workspace.invalidate();
      f.current = snapshot(workspace(), revision: 2);
      final restarted = MutationRecoveryJournal(
            storage,
            sha256: syntheticSha256,
          ),
          adapter = f.adapter(journal: restarted);
      final pending = (await restarted.load(
        'velora-spark-test',
        'owner',
        'create',
        'create-request-0001',
      ))!;
      f.status = 200;
      f.body = {'state': 'committed', 'result': acknowledgement('create')};
      expect((await adapter.reconcile(pending)).committed, true);
      expect(
        f.client.requests
            .where((r) => r.url.path == '/inventory/create')
            .length,
        1,
      );
    },
  );

  for (final mismatch in [
    'uid',
    'cafe',
    'generation',
    'project',
    'unverified',
  ]) {
    test('reconciliation rejects $mismatch session before HTTP', () async {
      final f = Fixture()
        ..status = 503
        ..body = {'error': 'unavailable'};
      addTearDown(f.close);
      final storage = FakeMutationPersistence(),
          journal = MutationRecoveryJournal(storage, sha256: syntheticSha256);
      final adapter = f.adapter(journal: journal);
      await expectLater(adapter.createItem(create()), throwsA(failure()));
      final pending = (await journal.load(
        'velora-spark-test',
        'owner',
        'create',
        'create-request-0001',
      ))!;
      f.current = switch (mismatch) {
        'uid' => snapshot(workspace(), uid: 'other'),
        'cafe' => snapshot(workspace(cafe: 'other')),
        'generation' => snapshot(workspace(generation: 7)),
        'project' => snapshot(workspace(), project: 'velora-73222'),
        _ => snapshot(workspace(), verified: false),
      };
      await expectLater(
        adapter.reconcile(pending),
        throwsA(isA<InventoryHttpsFailure>()),
      );
      expect(f.client.requests.length, 1);
    });
  }

  test(
    'observation acknowledgement during session transition is retained but never published',
    () async {
      final f = Fixture()
        ..status = 503
        ..body = {'error': 'unavailable'};
      addTearDown(f.close);
      final storage = FakeMutationPersistence(),
          journal = MutationRecoveryJournal(storage, sha256: syntheticSha256);
      final adapter = f.adapter(journal: journal);
      await expectLater(adapter.createItem(create()), throwsA(failure()));
      final pending = (await journal.load(
        'velora-spark-test',
        'owner',
        'create',
        'create-request-0001',
      ))!;
      final entered = Completer<void>(), gate = Completer<void>();
      storage.beforeWrite = (_) async {
        entered.complete();
        await gate.future;
      };
      f.status = 200;
      f.body = {'state': 'committed', 'result': acknowledgement('create')};
      final result = expectLater(
        adapter.reconcile(pending),
        throwsA(
          isA<InventoryHttpsFailure>().having(
            (e) => e.code,
            'session',
            'session-changed',
          ),
        ),
      );
      await entered.future;
      f.changes.add(null);
      f.changes.add(f.current);
      gate.complete();
      await result;
      expect(f.changes.hasListener, false);
    },
  );
  for (final created in [true, false]) {
    test('canonical creation acknowledgement created=$created', () async {
      final f = Fixture()
        ..body = {...acknowledgement('create'), 'created': created};
      addTearDown(f.close);
      final result = await f.adapter().createItem(create());
      expect(result.itemId, canonicalItemId);
      expect(result.created, created);
      expect(f.client.requests.length, 1);
    });
    final invalidIds = <Object?>[
      null,
      12,
      '',
      '   ',
      '.',
      '..',
      'item',
      ' $canonicalItemId',
      '$canonicalItemId ',
      '$canonicalItemId\n',
      canonicalItemId.replaceFirst('item_', 'other_'),
      canonicalItemId.substring(0, canonicalItemId.length - 1),
      '${canonicalItemId}a',
      canonicalItemId.toUpperCase(),
      'item_${'A' * 64}',
      'item_${'g' * 64}',
      'item_${'a' * 63}/',
      'item_${'a' * 63}\u0000',
    ];
    for (var i = 0; i < invalidIds.length; i++) {
      test('invalid create ID case $i created=$created is uncertain', () async {
        final f = Fixture()
          ..body = {
            ...acknowledgement('create'),
            'itemId': invalidIds[i],
            'created': created,
          };
        addTearDown(f.close);
        await expectLater(
          f.adapter().createItem(create()),
          throwsA(failure(code: 'invalid-response')),
        );
        expect(f.client.requests.length, 1);
        expect(f.changes.hasListener, false);
      });
    }
  }
  for (final adjusted in [true, false]) {
    for (final direction in StockDirection.values) {
      final stockIn = direction == StockDirection.stockIn;
      for (final quantity in stockIn ? [2, 3, 9007199254740991] : [0, 3]) {
        test(
          '$direction result $quantity adjusted=$adjusted accepted',
          () async {
            final f = Fixture()
              ..body = {
                ...acknowledgement('adjust-stock'),
                'direction': stockIn ? 'in' : 'out',
                'resultingQuantity': quantity,
                'adjusted': adjusted,
              };
            addTearDown(f.close);
            final result = await f.adapter().adjustStock(
              stock(direction: direction),
            );
            expect(result.resultingQuantity, quantity);
            expect(result.adjusted, adjusted);
            expect(
              result.itemId,
              'item',
            ); // Existing legacy IDs remain supported.
            expect(f.client.requests.length, 1);
          },
        );
      }
    }
    for (final quantity in <Object?>[
      0,
      1,
      -1,
      1.5,
      9007199254740992,
      '2',
      null,
      true,
    ]) {
      test(
        'stock-in result $quantity adjusted=$adjusted is uncertain',
        () async {
          final f = Fixture()
            ..body = {
              ...acknowledgement('adjust-stock'),
              'direction': 'in',
              'resultingQuantity': quantity,
              'adjusted': adjusted,
            };
          addTearDown(f.close);
          await expectLater(
            f.adapter().adjustStock(stock(direction: StockDirection.stockIn)),
            throwsA(failure(code: 'invalid-response')),
          );
          expect(f.client.requests.length, 1);
          expect(f.changes.hasListener, false);
        },
      );
    }
  }
  test(
    'nonzero generation and token identity use the captured verified episode',
    () async {
      final f = Fixture()..body = acknowledgement('create');
      addTearDown(f.close);
      f.current = snapshot(workspace(generation: 7));
      final original = f.current;
      f.token = (session) async {
        expect(identical(session, original), true);
        return 'token';
      };
      await f.adapter().createItem(create());
      expect(
        jsonDecode(
          (f.client.requests.single as http.Request).body,
        )['expectedMembershipGeneration'],
        7,
      );
    },
  );
  for (final value in [-1, 1.5, '2', 9007199254740992]) {
    test('stock rejects noncanonical numeric quantity $value', () async {
      final f = Fixture()
        ..body = {...acknowledgement('adjust-stock'), 'quantity': value};
      addTearDown(f.close);
      await expectLater(
        f.adapter().adjustStock(stock()),
        throwsA(failure(code: 'invalid-response')),
      );
    });
  }
  for (final value in ['other', 'active', 12]) {
    test('archive rejects mismatched lifecycle state $value', () async {
      final f = Fixture()
        ..body = {...acknowledgement('lifecycle'), 'lifecycleState': value};
      addTearDown(f.close);
      await expectLater(
        f.adapter().setLifecycle(lifecycle()),
        throwsA(failure(code: 'invalid-response')),
      );
    });
  }
  test(
    'response advertised byte limit rejects and cancels without body completion',
    () async {
      final f = Fixture();
      addTearDown(f.close);
      var cancelled = false;
      final stream = StreamController<List<int>>(
        onCancel: () {
          cancelled = true;
        },
      );
      f.client = FakeClient(
        (_) async => http.StreamedResponse(
          stream.stream,
          200,
          contentLength: 65537,
          headers: {'content-type': 'application/json'},
        ),
      );
      await expectLater(
        f.adapter().createItem(create()),
        throwsA(failure(code: 'invalid-response')),
      );
      expect(cancelled, true);
      await stream.close();
    },
  );
  test(
    'definite rejection survives cleanup failure without leaking details',
    () async {
      final f = Fixture();
      addTearDown(f.close);
      final stream = CancelStream<InventoryHttpsSession?>(
        f.changes.stream,
        () async {
          throw StateError('SECRET');
        },
      );
      f.status = 403;
      f.body = {'error': 'permission-denied'};
      await expectLater(
        f.adapter(stream: stream).createItem(create()),
        throwsA(failure(unknown: false, code: 'permission-denied')),
      );
      expect(f.client.requests.length, 1);
    },
  );
  test('session provider failure during final cleanup is sanitized', () async {
    final f = Fixture()..body = acknowledgement('create');
    addTearDown(f.close);
    var broken = false;
    final events = StreamController<InventoryHttpsSession?>(
      onCancel: () {
        broken = true;
      },
    );
    final a = HttpsWorkspaceInventory(
      pilotPolicy: _normalPolicy,
      endpoint: Uri.parse('https://offline.invalid'),
      projectId: 'velora-spark-test',
      endpointProjectId: 'velora-spark-test',
      client: f.client,
      sessionChanges: events.stream,
      currentSession: () {
        if (broken) throw StateError('SECRET');
        return f.current;
      },
      idToken: (_) async => 'token',
    );
    await expectLater(
      a.createItem(create()),
      throwsA(failure(code: 'session-changed')),
    );
    await events.close();
  });
  for (final operation in ['create', 'update', 'adjust-stock', 'lifecycle']) {
    test(
      '$operation uses exact canonical payload and interface; manual duplicate retains key',
      () async {
        final f = Fixture()..body = acknowledgement(operation);
        addTearDown(f.close);
        final adapter = f.adapter();
        final request = requestFor(operation);
        final original = payloadFor(request);
        final result = await invoke(adapter, request);
        expect(result, switch (operation) {
          'create' => isA<WorkspaceInventoryCreateResult>(),
          'update' => isA<WorkspaceInventoryUpdateResult>(),
          'adjust-stock' => isA<WorkspaceInventoryStockResult>(),
          _ => isA<WorkspaceInventoryLifecycleResult>(),
        });
        await invoke(adapter, request);
        expect(f.client.requests.length, 2);
        for (final sent in f.client.requests.cast<http.Request>()) {
          expect(
            sent.url.toString(),
            'https://offline.invalid/inventory/$operation',
          );
          expect(sent.method, 'POST');
          expect(sent.followRedirects, false);
          expect(sent.maxRedirects, 0);
          expect(sent.headers['authorization'], 'Bearer fake.id.token');
          expect(sent.headers['content-type'], 'application/json');
          expect(jsonDecode(sent.body), {
            ...original,
            'expectedCafeId': 'cafe',
            'expectedMembershipGeneration': 0,
          });
        }
        expect(payloadFor(request), original);
        expect(f.client.closed, false);
        expect(f.changes.hasListener, false);
      },
    );
    test(
      '$operation cross-workspace acknowledgement is uncertain, no retry',
      () async {
        final f = Fixture()
          ..body = {...acknowledgement(operation), 'cafeId': 'other'};
        addTearDown(f.close);
        await expectLater(
          invoke(f.adapter(), requestFor(operation)),
          throwsA(failure(code: 'invalid-response')),
        );
        expect(f.client.requests.length, 1);
        expect(f.changes.hasListener, false);
      },
    );
    test('$operation lost response is uncertain, no retry', () async {
      final f = Fixture();
      addTearDown(f.close);
      f.client = FakeClient((_) async => throw StateError('SECRET TOKEN'));
      await expectLater(
        invoke(f.adapter(), requestFor(operation)),
        throwsA(failure(code: 'unavailable')),
      );
      expect(f.client.requests.length, 1);
    });
  }
  test(
    'UTC serialization, fingerprints and keys remain the original models',
    () {
      expect(
        create().toCallableData()['expiryDate'],
        '2030-01-02T00:00:00.000Z',
      );
      expect(
        update().toCallableData()['expiryDate'],
        '2030-01-02T00:00:00.000Z',
      );
      expect(stock().toCallableData()['reason'], 'Sale');
      expect(stock().fingerprint, stock().fingerprint);
    },
  );
  for (final entry in <String, Object>{
    'itemId': 'other',
    'version': 0,
    'updated': 'true',
    'cafeId': 12,
  }.entries) {
    test('update rejects malformed/correlated ${entry.key}', () async {
      final f = Fixture()
        ..body = {...acknowledgement('update'), entry.key: entry.value};
      addTearDown(f.close);
      await expectLater(
        f.adapter().updateItem(update()),
        throwsA(failure(code: 'invalid-response')),
      );
    });
  }
  for (final entry in <String, Object>{
    'itemId': 'other',
    'direction': 'in',
    'quantity': 3,
    'resultingQuantity': -1,
    'version': 9007199254740992,
    'adjusted': 1,
  }.entries) {
    test('stock rejects malformed/correlated ${entry.key}', () async {
      final f = Fixture()
        ..body = {...acknowledgement('adjust-stock'), entry.key: entry.value};
      addTearDown(f.close);
      await expectLater(
        f.adapter().adjustStock(stock()),
        throwsA(failure(code: 'invalid-response')),
      );
    });
  }
  for (final operation in ['create', 'lifecycle']) {
    for (final field
        in operation == 'create'
            ? ['itemId', 'created']
            : ['itemId', 'lifecycleState', 'version', 'changed']) {
      test('$operation rejects missing $field', () async {
        final body = acknowledgement(operation)..remove(field);
        final f = Fixture()..body = body;
        addTearDown(f.close);
        await expectLater(
          invoke(f.adapter(), requestFor(operation)),
          throwsA(failure(code: 'invalid-response')),
        );
      });
    }
  }
  test(
    'no-op metadata, stock replay and lifecycle replay retain canonical versions',
    () async {
      final f = Fixture();
      addTearDown(f.close);
      final a = f.adapter();
      f.body = {...acknowledgement('update'), 'updated': false, 'version': 1};
      expect((await a.updateItem(update())).updated, false);
      f.body = {...acknowledgement('adjust-stock'), 'adjusted': false};
      expect((await a.adjustStock(stock())).version, 2);
      f.body = {...acknowledgement('lifecycle'), 'changed': false};
      expect((await a.setLifecycle(lifecycle())).version, 2);
      f.body = {...acknowledgement('lifecycle'), 'lifecycleState': 'active'};
      expect(
        (await a.setLifecycle(
          lifecycle(action: InventoryLifecycleAction.restore),
        )).lifecycleState,
        'active',
      );
    },
  );
  for (final url in [
    'http://offline.invalid',
    'https://localhost',
    'https://127.0.0.1',
    'https://[::1]',
    'https://a.localhost',
    'https://user:pass@offline.invalid',
    'https://offline.invalid/path',
    'https://offline.invalid?x=1',
    'https://offline.invalid#x',
    'https://offline.invalid:8443',
  ]) {
    test('rejects unsafe endpoint $url', () async {
      final f = Fixture();
      addTearDown(f.close);
      expect(
        () => f.adapter(endpoint: Uri.parse(url)),
        throwsA(isA<InventoryHttpsFailure>()),
      );
      expect(f.client.requests, isEmpty);
    });
  }
  test(
    'configuration rejects wrong project binding and unsafe processing budgets',
    () async {
      final f = Fixture();
      addTearDown(f.close);
      expect(
        () => f.adapter(endpointProject: 'velora-73222'),
        throwsA(isA<InventoryHttpsFailure>()),
      );
      expect(
        () => f.adapter(project: 'unknown', endpointProject: 'unknown'),
        throwsA(isA<InventoryHttpsFailure>()),
      );
      expect(
        () => f.adapter(timeout: Duration.zero),
        throwsA(isA<InventoryHttpsFailure>()),
      );
      expect(
        () => f.adapter(cleanup: Duration.zero),
        throwsA(isA<InventoryHttpsFailure>()),
      );
      expect(
        () => f.adapter(max: 65537),
        throwsA(isA<InventoryHttpsFailure>()),
      );
    },
  );
  for (final kind in [
    'missing',
    'uid',
    'project',
    'unverified',
    'invalidated',
  ]) {
    test('rejects $kind session before token/send', () async {
      final f = Fixture();
      addTearDown(f.close);
      var tokens = 0;
      f.token = (_) async {
        tokens++;
        return 'token';
      };
      final w = workspace();
      f.current = switch (kind) {
        'missing' => null,
        'uid' => snapshot(w, uid: 'staff'),
        'project' => snapshot(w, project: 'velora-73222'),
        'unverified' => snapshot(w, verified: false),
        _ => snapshot(w),
      };
      if (kind == 'invalidated') w.invalidate();
      await expectLater(
        f.adapter().createItem(create()),
        throwsA(failure(unknown: false)),
      );
      expect(tokens, 0);
      expect(f.client.requests, isEmpty);
    });
  }
  for (final token in <String?>[null, '', 'Bearer x', 'x\r\nsecret']) {
    test(
      'rejects malformed/missing token before dispatch ${token?.length}',
      () async {
        final f = Fixture();
        addTearDown(f.close);
        f.token = (_) async => token;
        await expectLater(
          f.adapter().createItem(create()),
          throwsA(failure(unknown: false, code: 'unauthenticated')),
        );
        expect(f.client.requests, isEmpty);
      },
    );
  }
  test('bounds encoded request before dispatch', () async {
    final f = Fixture();
    addTearDown(f.close);
    final r = WorkspaceInventoryCreateRequest(
      idempotencyKey: 'create-request-0001',
      name: 'a' * 4096,
      category: 'Dry',
      quantity: 1,
      unit: 'kg',
      expiryDate: DateTime(2030),
    );
    await expectLater(
      f.adapter().createItem(r),
      throwsA(failure(unknown: false, code: 'invalid-argument')),
    );
    expect(f.client.requests, isEmpty);
  });
  for (final c in [
    ('unauthenticated', 401),
    ('permission-denied', 403),
    ('aborted', 409),
    ('already-exists', 409),
    ('out-of-range', 409),
    ('not-found', 404),
  ]) {
    test('definite ${c.$1} preserves stock UI classification', () async {
      final f = Fixture()
        ..status = c.$2
        ..body = {'error': c.$1};
      addTearDown(f.close);
      final expected = switch (c.$1) {
        'unauthenticated' => WorkspaceInventoryStockFailure.unauthenticated,
        'permission-denied' => WorkspaceInventoryStockFailure.permissionDenied,
        'aborted' => WorkspaceInventoryStockFailure.stale,
        'already-exists' => WorkspaceInventoryStockFailure.conflict,
        'not-found' => WorkspaceInventoryStockFailure.notFound,
        _ => WorkspaceInventoryStockFailure.outOfRange,
      };
      await expectLater(
        f.adapter().adjustStock(stock()),
        throwsA(
          isA<InventoryHttpsStockException>()
              .having((e) => e.failure, 'UI failure', expected)
              .having((e) => e.outcomeUnknown, 'unknown', false),
        ),
      );
      expect(f.client.requests.length, 1);
    });
  }
  test(
    'allowlisted insufficient stock maps to existing reload behavior',
    () async {
      final f = Fixture()
        ..status = 409
        ..body = {
          'error': 'failed-precondition',
          'reason': 'insufficient-stock',
        };
      addTearDown(f.close);
      await expectLater(
        f.adapter().adjustStock(stock()),
        throwsA(
          isA<InventoryHttpsStockException>()
              .having(
                (e) => e.failure,
                'failure',
                WorkspaceInventoryStockFailure.insufficientStock,
              )
              .having((e) => e.outcomeUnknown, 'unknown', false),
        ),
      );
    },
  );
  for (final entry in [
    ({'error': 'failed-precondition', 'reason': 'SECRET'}, 409),
    ({'error': 'permission-denied', 'details': 'SECRET'}, 403),
    ({'error': 'unauthenticated'}, 403),
    ({'error': 'unavailable', 'outcomeUnknown': true}, 503),
    ({'error': 'unavailable'}, 500),
    ({'error': 'failed-precondition', 'outcomeUnknown': true}, 409),
  ]) {
    test('unexpected/error response ${entry.$1} remains uncertain', () async {
      final f = Fixture()
        ..status = entry.$2
        ..body = entry.$1;
      addTearDown(f.close);
      await expectLater(f.adapter().adjustStock(stock()), throwsA(failure()));
      expect(f.client.requests.length, 1);
    });
  }
  for (final status in [301, 302, 307, 308]) {
    test('redirect $status rejected with one dispatch', () async {
      final f = Fixture()
        ..status = status
        ..body = acknowledgement('create');
      addTearDown(f.close);
      await expectLater(
        f.adapter().createItem(create()),
        throwsA(failure(code: 'redirect-rejected')),
      );
      expect(f.client.requests.length, 1);
    });
  }
  for (final kind in [
    'json',
    'utf8',
    'array',
    'content-type',
    'oversize',
    'stream-error',
    'status201',
  ]) {
    test('invalid response $kind rejected and listener cleaned', () async {
      final f = Fixture();
      addTearDown(f.close);
      f.client = FakeClient((_) async {
        if (kind == 'stream-error') {
          return http.StreamedResponse(
            Stream.error(StateError('SECRET')),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        final bytes = switch (kind) {
          'json' => utf8.encode('{'),
          'utf8' => [255],
          'oversize' => List.filled(65537, 32),
          'array' => utf8.encode('[]'),
          _ => utf8.encode(jsonEncode(acknowledgement('create'))),
        };
        return http.StreamedResponse(
          Stream.value(bytes),
          kind == 'status201' ? 201 : 200,
          headers: {
            'content-type': kind == 'content-type'
                ? 'text/html'
                : 'application/json',
          },
        );
      });
      await expectLater(f.adapter().createItem(create()), throwsA(failure()));
      expect(f.changes.hasListener, false);
      expect(f.client.requests.length, 1);
    });
  }
  for (final phase in ['token', 'response']) {
    for (final transition in [
      'away-back',
      'workspace',
      'invalidate',
      'stream-error',
      'stream-done',
    ]) {
      test(
        '$phase rejects $transition, including late same-identity result',
        () async {
          final f = Fixture();
          addTearDown(f.close);
          final entered = Completer<void>();
          final gate = Completer<void>();
          final original = f.current!;
          if (phase == 'token') {
            f.token = (_) async {
              entered.complete();
              await gate.future;
              return 'token';
            };
          } else {
            f.client = FakeClient((_) async {
              entered.complete();
              await gate.future;
              return response(acknowledgement('create'));
            });
          }
          final result = f.adapter().createItem(create());
          final assertion = expectLater(
            result,
            throwsA(
              failure(unknown: phase == 'response', code: 'session-changed'),
            ),
          );
          await entered.future;
          switch (transition) {
            case 'away-back':
              f.changes.add(null);
              f.changes.add(original);
              break;
            case 'workspace':
              f.current = snapshot(workspace(cafe: 'other'), revision: 2);
              break;
            case 'invalidate':
              original.workspace.invalidate();
              break;
            case 'stream-error':
              f.changes.addError(StateError('SECRET'));
              break;
            case 'stream-done':
              await f.changes.close();
              break;
          }
          gate.complete();
          await assertion;
          expect(f.client.requests.length, phase == 'response' ? 1 : 0);
          expect(f.changes.hasListener, false);
        },
      );
    }
  }
  test('same request cannot adopt a reconstructed session revision', () async {
    final f = Fixture()..body = acknowledgement('create');
    addTearDown(f.close);
    final r = create();
    await f.adapter().createItem(r);
    f.current = snapshot(f.current!.workspace, revision: 2);
    await expectLater(
      f.adapter().createItem(r),
      throwsA(failure(unknown: false, code: 'session-changed')),
    );
    expect(f.client.requests.length, 1);
  });
  for (final phase in ['token', 'send', 'body']) {
    test(
      '$phase timeout bounds completion and ignores late continuation',
      () async {
        final f = Fixture();
        addTearDown(f.close);
        final gate = Completer<void>();
        var bodyCancelled = false;
        final body = StreamController<List<int>>(
          onCancel: () {
            bodyCancelled = true;
          },
        );
        if (phase == 'token') {
          f.token = (_) async {
            await gate.future;
            return 'token';
          };
        }
        if (phase == 'send') {
          f.client = FakeClient((_) async {
            await gate.future;
            return response(acknowledgement('create'));
          });
        }
        if (phase == 'body') {
          f.client = FakeClient(
            (_) async => http.StreamedResponse(
              body.stream,
              200,
              headers: {'content-type': 'application/json'},
            ),
          );
        }
        await expectLater(
          f
              .adapter(timeout: const Duration(milliseconds: 15))
              .createItem(create()),
          throwsA(
            failure(unknown: phase != 'token', code: 'deadline-exceeded'),
          ),
        );
        gate.complete();
        await Future<void>.delayed(const Duration(milliseconds: 5));
        expect(f.client.requests.length, phase == 'token' ? 0 : 1);
        expect(f.changes.hasListener, false);
        if (phase == 'body') expect(bodyCancelled, true);
        if (phase == 'body') {
          await body.close();
        }
      },
    );
  }
  for (final stalled in [false, true]) {
    test(
      'cleanup ${stalled ? 'stall' : 'error'} rejects success; both cancellations start',
      () async {
        final f = Fixture();
        addTearDown(f.close);
        var authCancelled = false, bodyCancelled = false;
        final release = Completer<void>();
        final events = StreamController<InventoryHttpsSession?>(
          onCancel: () {
            authCancelled = true;
          },
        );
        final bytes = CancelStream<List<int>>(
          Stream.value(utf8.encode(jsonEncode(acknowledgement('create')))),
          () {
            bodyCancelled = true;
            return stalled
                ? release.future
                : Future<void>.error(StateError('SECRET'));
          },
        );
        f.client = FakeClient((_) async {
          return http.StreamedResponse(
            bytes,
            200,
            headers: {'content-type': 'application/json'},
          );
        });
        await expectLater(
          f.adapter(stream: events.stream).createItem(create()),
          throwsA(failure(code: 'cleanup-failed')),
        );
        expect(authCancelled, true);
        expect(bodyCancelled, true);
        expect(f.client.requests.length, 1);
        if (stalled) release.complete();
        await events.close();
      },
    );
  }
  test(
    'session invalidation during cleanup prevents publishing success',
    () async {
      final f = Fixture()..body = acknowledgement('create');
      addTearDown(f.close);
      final events = StreamController<InventoryHttpsSession?>(
        onCancel: () {
          f.current!.workspace.invalidate();
        },
      );
      await expectLater(
        f.adapter(stream: events.stream).createItem(create()),
        throwsA(failure(code: 'session-changed')),
      );
      await events.close();
    },
  );
}
