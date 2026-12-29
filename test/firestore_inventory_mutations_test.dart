import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:velora/repositories/firestore_inventory_mutations.dart';
import 'package:velora/services/android_pilot_policy.dart';
import 'package:velora/services/workspace_inventory_create_service.dart';
import 'package:velora/services/workspace_inventory_https_transport.dart';
import 'package:velora/services/workspace_inventory_lifecycle_service.dart';
import 'package:velora/services/workspace_inventory_stock_service.dart';
import 'package:velora/services/workspace_session.dart';
import 'workspace_inventory_https_transport_test.dart' as fixtures;
import 'mutation_recovery_service_test.dart' show syntheticSha256;
import 'platform_journal_store_test.dart' as local;

// Serialized transaction fake, including rollback and post-commit loss.
class _Transaction implements InventoryTransaction {
  final Map<String, InventoryRow> docs;
  int writes = 0;
  _Transaction(this.docs);
  @override
  Future<InventoryRow?> read(String path) async {
    expect(writes, 0);
    return docs[path];
  }

  @override
  void set(String path, InventoryRow data) {
    final resolved = <String, dynamic>{};
    for (final entry in data.entries) {
      if (entry.value is FieldValue) {
        if (data['lifecycleState'] == 'active' &&
            ['archivedAt', 'archivedBy'].contains(entry.key)) {
          continue;
        }
        resolved[entry.key] = Timestamp.fromMillisecondsSinceEpoch(123456789);
      } else {
        resolved[entry.key] = entry.value;
      }
    }
    docs[path] = resolved;
    writes++;
  }

  @override
  void update(String path, InventoryRow changes) =>
      set(path, {...docs[path]!, ...changes});
}

class _Fixture {
  final WorkspaceSession session;
  final store = local.store(local.FakeTransactionalJournalEngine());
  final changes = StreamController<InventoryHttpsSession?>.broadcast(
    sync: true,
  );
  late InventoryHttpsSession? current = fixtures.snapshot(
    session,
    uid: session.uid,
    project: 'velora-73222',
  );
  late Map<String, InventoryRow> docs = {
    'user_cafe_memberships/${session.uid}': {
      'uid': session.uid,
      'cafeId': session.cafeId,
      'schemaVersion': 1,
      'status': 'active',
    },
  };
  bool reachable = true, lostAck = false;
  bool automatic = false;
  bool recipeStockOutEnabled = true;
  int commits = 0, probes = 0, transactions = 0;
  void Function()? beforeCommit;
  Future<void> _turn = Future.value();
  _Fixture([String uid = 'owner']) : session = fixtures.workspace(uid: uid);
  late final repository = FirestoreInventoryMutations(
    recipeStockOutEnabled: recipeStockOutEnabled,
    readOnly: automatic
        ? (body) async {
            final reader = _Transaction({...docs});
            final result = await body(reader);
            expect(reader.writes, 0);
            return result;
          }
        : null,
    sha256: (s) => s == 'owner\u0000cafe\u0000create-request-0001'
        ? fixtures.canonicalItemId.substring(5)
        : syntheticSha256(s),
    checkServer: (s) async {
      probes++;
      if (!reachable) {
        s.suspendAuthority();
        throw const DirectInventoryFailure('unavailable');
      }
    },
    atomic: (body) {
      final result = _turn.then((_) async {
        transactions++;
        final tx = _Transaction({...docs});
        final result = await body(tx);
        beforeCommit?.call();
        if (!reachable) throw StateError('Network interrupted');
        docs = tx.docs;
        if (tx.writes > 0) commits++;
        if (lostAck) throw StateError('Acknowledgement lost');
        return result;
      });
      _turn = result.then<void>((_) {}, onError: (Object _) {});
      return result;
    },
  );
  WorkspaceInventoryTransport adapter() =>
      WorkspaceInventoryTransport.firestore(
        pilotPolicy: AndroidPilotPolicy.parse(
          {},
          isWeb: false,
          platform: TargetPlatform.android,
        ),
        currentSession: () => current,
        sessionChanges: changes.stream,
        repository: repository,
        guardedStore: store,
      );
  Future<InventoryRow> run(
    String op,
    Map<String, Object> payload, {
    bool observe = false,
  }) => repository.execute(
    op,
    {...payload, ...session.mutationData},
    session,
    () {
      if (!session.isActive) throw StateError('Expired');
    },
    observe: observe,
  );
}

void main() {
  group('Journaled recipe operation', () {
    test('disabled recipe path never prepares, probes or dispatches', () async {
      final f = _Fixture()..recipeStockOutEnabled = false;
      addTearDown(f.changes.close);
      final adapter = f.adapter();
      await expectLater(
        adapter.deductRecipe(
          operationId: 'journaled-recipe-disabled-0001',
          ingredients: const [],
        ),
        throwsA(isA<InventoryHttpsFailure>()),
      );
      expect(await adapter.pendingInventory(), isEmpty);
      expect(f.probes, 0);
      expect(f.transactions, 0);
    });
    Future<List<Map<String, Object>>> prepare(_Fixture f) async {
      InventoryRow link(String uid, String role) => {
        'uid': uid,
        'cafeId': f.session.cafeId,
        'schemaVersion': 1,
        'status': 'active',
        'role': role,
      };
      f.docs.addAll({
        'cafes/cafe': {
          'status': 'active',
          'schemaVersion': 1,
          'ownerUid': 'owner',
        },
        'cafes/cafe/members/owner': link('owner', 'owner'),
        'user_cafe_memberships/owner': link('owner', 'owner'),
        'cafes/cafe/members/${f.session.uid}': link(
          f.session.uid,
          f.session.role.name,
        ),
      });
      final items = <Map<String, Object>>[];
      for (final (unit, deductionUnit, amount) in [
        ('kg', 'g', 500),
        ('L', 'ml', 250),
      ]) {
        final created = await f.run('create', {
          ...fixtures.create().toCallableData(),
          'idempotencyKey': 'journaled-recipe-create-$unit',
          'name': 'Recipe ingredient $unit',
          'quantity': 2,
          'unit': unit,
        });
        items.add({
          'itemId': created['itemId'] as String,
          'quantity': amount,
          'unit': deductionUnit,
          'expectedVersion': 1,
        });
      }
      return items;
    }

    for (final uid in ['owner', 'staff']) {
      test(
        '$uid commits exactly once and recovers a lost acknowledgement',
        () async {
          final f = _Fixture(uid);
          addTearDown(f.changes.close);
          final items = await prepare(f);
          final adapter = f.adapter();
          const key = 'journaled-recipe-deduction-0001';
          final before = f.commits;
          f.lostAck = true;
          await expectLater(
            adapter.deductRecipe(operationId: key, ingredients: items),
            throwsA(
              isA<InventoryHttpsFailure>().having(
                (e) => e.outcomeUnknown,
                'unknown',
                true,
              ),
            ),
          );
          f.lostAck = false;
          final restarted = f.adapter();
          final pending = (await restarted.pendingInventory()).single;
          expect(pending.stableKey, key);
          expect(pending.operation, 'recipe-stock-out');
          expect(f.commits, before + 1);
          for (final item in items) {
            await expectLater(
              restarted.adjustStock(
                fixtures.stock(itemId: item['itemId'] as String),
              ),
              throwsA(isA<InventoryHttpsStockException>()),
            );
          }
          await expectLater(
            restarted.deductRecipe(
              operationId: 'journaled-recipe-overlap-0001',
              ingredients: [items.last],
            ),
            throwsA(
              isA<InventoryHttpsFailure>().having(
                (e) => e.code,
                'code',
                'inventory-operation-pending',
              ),
            ),
          );
          expect(f.commits, before + 1);
          final receiptPath = f.docs.keys.singleWhere(
            (key) => key.contains('/recipe_stock_receipts/'),
          );
          final receipt = f.docs[receiptPath]!;

          // The consolidated receipt must bind every ingredient.
          expect(receipt['ingredientCount'], items.length);
          final ingredientMetadata = Map<String, dynamic>.from(
            receipt['ingredients'] as Map,
          );
          expect(ingredientMetadata.length, items.length);

          for (final item in items) {
            final stored = ingredientMetadata[item['itemId']] as Map;
            expect(stored['quantity'], item['quantity']);
            expect(stored['unit'], item['unit']);
            expect(stored['expectedVersion'], item['expectedVersion']);
          }

          final firstId = ingredientMetadata.keys.first;
          final firstMetadata = Map<String, dynamic>.from(
            ingredientMetadata[firstId] as Map,
          );

          final tamperedReceipts = [
            {...receipt, 'ingredientCount': items.length + 1},
            {...receipt, 'ingredientCount': items.length.toDouble()},
            {
              ...receipt,
              'ingredients': {
                ...ingredientMetadata,
                'unexpected-ingredient': firstMetadata,
              },
            },
            {
              ...receipt,
              'ingredients': {
                ...ingredientMetadata,
                firstId: {
                  ...firstMetadata,
                  'quantity': (firstMetadata['quantity'] as int) + 1,
                },
              },
            },
            {
              ...receipt,
              'ingredients': {
                ...ingredientMetadata,
                firstId: {...firstMetadata, 'unit': 'invalid-unit'},
              },
            },
            {
              ...receipt,
              'ingredients': {
                ...ingredientMetadata,
                firstId: {
                  ...firstMetadata,
                  'expectedVersion':
                      (firstMetadata['expectedVersion'] as int) + 1,
                },
              },
            },
            {
              ...receipt,
              'ingredients': {
                ...ingredientMetadata,
                firstId: {...firstMetadata, 'unexpectedField': true},
              },
            },
            {
              ...receipt,
              'ingredients': {...ingredientMetadata}..remove(firstId),
            },
            {...receipt}..remove('ingredientCount'),
            {...receipt, 'unexpectedReceiptField': true},
          ];

          for (final tampered in tamperedReceipts) {
            f.docs[receiptPath] = tampered;
            try {
              await expectLater(
                restarted.reconcile(pending),
                throwsA(isA<InventoryHttpsFailure>()),
              );
              expect(f.commits, before + 1);
            } finally {
              f.docs[receiptPath] = receipt;
            }
          }

          f.docs[receiptPath] = {...receipt, 'payloadHash': 'changed'};
          await expectLater(
            restarted.reconcile(pending),
            throwsA(isA<InventoryHttpsFailure>()),
          );
          f.docs[receiptPath] = receipt;
          final movementPath = f.docs.keys.firstWhere(
            (key) => key.contains('/inventory_movements/stock_'),
          );
          final movement = f.docs.remove(movementPath)!;
          expect((await restarted.reconcile(pending)).committed, isFalse);
          expect(await restarted.pendingInventory(), hasLength(1));
          f.docs[movementPath] = movement;
          final settled = await restarted.reconcile(pending);
          expect(settled.committed, isTrue);
          expect(settled.result?['operationId'], key);
          expect(
            (settled.result!['results'] as List).map(
              (row) => row['resultingQuantity'],
            ),
            [1500, 1750],
          );
          expect(await restarted.pendingInventory(), isEmpty);
          await expectLater(
            restarted.deductRecipe(operationId: key, ingredients: items),
            throwsA(isA<InventoryHttpsFailure>()),
          );
          expect(f.commits, before + 1);
        },
      );
    }

    for (final failure in [
      'stale',
      'insufficient',
      'expired',
      'unauthorized',
      'disconnect',
    ]) {
      test(
        '$failure leaves both ingredients and the recipe receipt unchanged',
        () async {
          final f = _Fixture('staff');
          addTearDown(f.changes.close);
          final items = await prepare(f);
          final first = 'cafes/cafe/inventory/${items.first['itemId']}';
          final second = 'cafes/cafe/inventory/${items.last['itemId']}';
          if (failure == 'stale') f.docs[second]!['version'] = 2;
          if (failure == 'expired') {
            f.docs[second]!['expiryDate'] = Timestamp.fromDate(
              DateTime.utc(2000),
            );
          }
          if (failure == 'insufficient') items.last['quantity'] = 3000;
          if (failure == 'unauthorized') {
            f.docs.remove('cafes/cafe/members/owner');
          }
          if (failure == 'disconnect') {
            f.beforeCommit = () => f.reachable = false;
          }
          final before = f.commits;
          final adapter = f.adapter();
          await expectLater(
            adapter.deductRecipe(
              operationId: 'journaled-recipe-deduction-0002',
              ingredients: items,
            ),
            throwsA(isA<InventoryHttpsFailure>()),
          );
          expect(f.docs[first]!['quantity'], 2);
          expect(f.docs[second]!['quantity'], 2);
          expect(
            f.docs.keys.where(
              (path) => path.contains('/recipe_stock_receipts/'),
            ),
            isEmpty,
          );
          expect(f.commits, before);
          if (failure == 'disconnect') {
            f.reachable = true;
            f.beforeCommit = null;
            final restarted = f.adapter();
            final pending = (await restarted.pendingInventory()).single;
            expect((await restarted.reconcile(pending)).committed, isFalse);
            expect(await restarted.pendingInventory(), hasLength(1));
            expect(f.commits, before);
          }
        },
      );
    }
  });

  group('Atomic normalized recipe persistence', () {
    for (final insufficient in [false, true]) {
      test('mixed units, insufficient=$insufficient', () async {
        final f = _Fixture();
        addTearDown(f.changes.close);

        final first = await f.run('create', {
          ...fixtures.create().toCallableData(),
          'idempotencyKey': 'recipe-create-first-001',
          'unit': 'kg',
          'quantity': 2,
        });

        final second = await f.run('create', {
          ...fixtures.create().toCallableData(),
          'idempotencyKey': 'recipe-create-second-002',
          'name': 'Recipe liquid ingredient',
          'unit': 'L',
          'quantity': 2,
        });

        final a = first['itemId'] as String;
        final b = second['itemId'] as String;

        final requests = <Map<String, Object>>[
          {
            ...fixtures.stock(itemId: a).toCallableData(),
            ...f.session.mutationData,
            'idempotencyKey': 'recipe-deduct-first-001',
            'direction': 'out',
            'quantity': 500,
          },
          {
            ...fixtures.stock(itemId: b).toCallableData(),
            ...f.session.mutationData,
            'idempotencyKey': 'recipe-deduct-second-002',
            'direction': 'out',
            'quantity': insufficient ? 2001 : 250,
          },
        ];

        Future<InventoryRow> deduct() => f.repository.executeRecipeStockOut(
          requests,
          f.session,
          () {},
          deductionUnits: {a: 'g', b: 'ml'},
        );

        final commits = f.commits;

        if (insufficient) {
          await expectLater(deduct(), throwsA(isA<DirectInventoryFailure>()));

          expect(f.commits, commits);
          expect(f.docs['cafes/cafe/inventory/$a']!['quantity'], 2);
          expect(f.docs['cafes/cafe/inventory/$a']!['unit'], 'kg');
          expect(f.docs['cafes/cafe/inventory/$b']!['quantity'], 2);
          expect(f.docs['cafes/cafe/inventory/$b']!['unit'], 'L');
          return;
        }

        final result = await deduct();
        expect(result['adjusted'], true);
        expect(result['itemCount'], 2);
        expect(f.commits, commits + 1);

        expect(f.docs['cafes/cafe/inventory/$a']!['quantity'], 1500);
        expect(f.docs['cafes/cafe/inventory/$a']!['unit'], 'g');
        expect(f.docs['cafes/cafe/inventory/$b']!['quantity'], 1750);
        expect(f.docs['cafes/cafe/inventory/$b']!['unit'], 'ml');

        final replay = await deduct();
        expect(replay['adjusted'], false);
        expect(f.commits, commits + 1);
      });
    }
  });

  group('Exact recipe persistence', () {
    for (final units in [('kg', 'g'), ('L', 'ml')]) {
      test('normalizes ${units.$1} to ${units.$2} exactly', () async {
        final f = _Fixture();
        addTearDown(f.changes.close);

        final created = await f.run('create', {
          ...fixtures.create().toCallableData(),
          'unit': units.$1,
          'quantity': 2,
        });

        final id = created['itemId'] as String;
        final request = <String, Object>{
          ...fixtures.stock(itemId: id).toCallableData(),
          ...f.session.mutationData,
          'quantity': 500,
          'direction': 'out',
        };

        Future<InventoryRow> deduct() => f.repository.execute(
          'adjust-stock',
          request,
          f.session,
          () {},
          recipeDeductionUnit: units.$2,
        );

        final result = await deduct();
        expect(result['resultingQuantity'], 1500);

        final item = f.docs['cafes/cafe/inventory/$id']!;
        expect(item['quantity'], 1500);
        expect(item['unit'], units.$2);

        final movement = f.docs.entries
            .singleWhere((entry) => entry.key.contains('/stock_'))
            .value;

        expect(movement['previousQuantity'], 2000);
        expect(movement['quantity'], 500);
        expect(movement['delta'], -500);
        expect(movement['resultingQuantity'], 1500);
        expect(movement['unit'], units.$2);

        final commits = f.commits;
        expect((await deduct())['adjusted'], false);
        expect(f.commits, commits);
      });
    }

    test('rejects incompatible units and insufficient stock', () async {
      final f = _Fixture();
      addTearDown(f.changes.close);

      final created = await f.run('create', {
        ...fixtures.create().toCallableData(),
        'unit': 'kg',
        'quantity': 2,
      });

      final id = created['itemId'] as String;
      final commits = f.commits;

      for (final entry in [('ml', 500), ('g', 2001)]) {
        await expectLater(
          f.repository.execute(
            'adjust-stock',
            {
              ...fixtures.stock(itemId: id).toCallableData(),
              ...f.session.mutationData,
              'quantity': entry.$2,
              'direction': 'out',
            },
            f.session,
            () {},
            recipeDeductionUnit: entry.$1,
          ),
          throwsA(isA<DirectInventoryFailure>()),
        );
      }

      expect(f.commits, commits);
      final item = f.docs['cafes/cafe/inventory/$id']!;
      expect(item['quantity'], 2);
      expect(item['unit'], 'kg');
    });
  });

  group('Atomic recipe stock-out primitive', () {
    Future<List<Map<String, Object>>> prepare(_Fixture fixture) async {
      final first = await fixture.run(
        'create',
        fixtures.create().toCallableData(),
      );

      final second = await fixture.run('create', {
        ...fixtures.create().toCallableData(),
        'idempotencyKey': 'recipe-second-item-0001',
        'name': 'Noodles',
      });

      return [
        {
          ...fixtures
              .stock(
                itemId: first['itemId'] as String,
                key: 'recipe-stock-first-0001',
              )
              .toCallableData(),
          ...fixture.session.mutationData,
        },
        {
          ...fixtures
              .stock(
                itemId: second['itemId'] as String,
                key: 'recipe-stock-second-0001',
              )
              .toCallableData(),
          ...fixture.session.mutationData,
        },
      ];
    }

    Future<InventoryRow> execute(
      _Fixture fixture,
      List<Map<String, Object>> requests,
    ) =>
        fixture.repository.executeRecipeStockOut(requests, fixture.session, () {
          if (!fixture.session.isActive) {
            throw StateError('Workspace inactive');
          }
        });

    int quantity(_Fixture fixture, Map<String, Object> request) =>
        fixture.docs['cafes/${fixture.session.cafeId}/inventory/${request['itemId']}']!['quantity']
            as int;

    for (final uid in ['owner', 'staff']) {
      test('$uid deducts all items in one transaction', () async {
        final fixture = _Fixture(uid);
        addTearDown(fixture.changes.close);

        final requests = await prepare(fixture);
        final before = requests
            .map((request) => quantity(fixture, request))
            .toList();

        final commits = fixture.commits;
        final transactions = fixture.transactions;

        final result = await execute(fixture, requests);

        expect(result['adjusted'], true);
        expect(result['itemCount'], 2);
        expect(fixture.commits, commits + 1);
        expect(fixture.transactions, transactions + 1);

        for (var i = 0; i < requests.length; i++) {
          expect(
            quantity(fixture, requests[i]),
            before[i] - (requests[i]['quantity'] as int),
          );
        }

        final replay = await execute(fixture, requests);
        expect(replay['adjusted'], false);
        expect(fixture.commits, commits + 1);
      });
    }

    test('insufficient second item rolls back all items', () async {
      final fixture = _Fixture();
      addTearDown(fixture.changes.close);

      final requests = await prepare(fixture);
      final before = requests
          .map((request) => quantity(fixture, request))
          .toList();

      final commits = fixture.commits;

      requests[1] = {...requests[1], 'quantity': before[1] + 1};

      await expectLater(
        execute(fixture, requests),
        throwsA(isA<DirectInventoryFailure>()),
      );

      expect(fixture.commits, commits);
      expect(requests.map((request) => quantity(fixture, request)), before);
    });

    test('stale second item prevents partial deduction', () async {
      final fixture = _Fixture();
      addTearDown(fixture.changes.close);

      final requests = await prepare(fixture);
      final before = requests
          .map((request) => quantity(fixture, request))
          .toList();

      final commits = fixture.commits;

      requests[1] = {...requests[1], 'expectedVersion': 99};

      await expectLater(
        execute(fixture, requests),
        throwsA(isA<DirectInventoryFailure>()),
      );

      expect(fixture.commits, commits);
      expect(requests.map((request) => quantity(fixture, request)), before);
    });

    test('duplicate item and operation keys are rejected', () async {
      final fixture = _Fixture();
      addTearDown(fixture.changes.close);

      final requests = await prepare(fixture);
      final commits = fixture.commits;

      await expectLater(
        execute(fixture, [
          requests[0],
          {...requests[0], 'idempotencyKey': 'duplicate-item-key-0001'},
        ]),
        throwsA(isA<DirectInventoryFailure>()),
      );

      await expectLater(
        execute(fixture, [
          requests[0],
          {...requests[1], 'idempotencyKey': requests[0]['idempotencyKey']!},
        ]),
        throwsA(isA<DirectInventoryFailure>()),
      );

      expect(fixture.commits, commits);
    });

    test('mixed existing receipts cannot deduct remaining items', () async {
      final fixture = _Fixture();
      addTearDown(fixture.changes.close);

      final requests = await prepare(fixture);

      await fixture.run('adjust-stock', requests[0]);

      final before = requests
          .map((request) => quantity(fixture, request))
          .toList();

      final commits = fixture.commits;

      await expectLater(
        execute(fixture, requests),
        throwsA(
          isA<DirectInventoryFailure>().having(
            (error) => error.reason,
            'reason',
            'mixed-recipe-receipts',
          ),
        ),
      );

      expect(fixture.commits, commits);
      expect(requests.map((request) => quantity(fixture, request)), before);
    });

    test('network interruption preserves all original quantities', () async {
      final fixture = _Fixture();
      addTearDown(fixture.changes.close);

      final requests = await prepare(fixture);
      final before = requests
          .map((request) => quantity(fixture, request))
          .toList();

      final commits = fixture.commits;

      fixture.beforeCommit = () {
        fixture.reachable = false;
      };

      await expectLater(execute(fixture, requests), throwsA(anything));

      expect(fixture.commits, commits);
      expect(requests.map((request) => quantity(fixture, request)), before);
    });

    test('lost acknowledgement cannot repeat the deduction', () async {
      final fixture = _Fixture();
      addTearDown(fixture.changes.close);

      final requests = await prepare(fixture);
      final commits = fixture.commits;

      fixture.lostAck = true;

      await expectLater(execute(fixture, requests), throwsA(anything));

      expect(fixture.commits, commits + 1);

      final after = requests
          .map((request) => quantity(fixture, request))
          .toList();

      fixture.lostAck = false;

      final result = await execute(fixture, requests);

      expect(result['adjusted'], false);
      expect(fixture.commits, commits + 1);
      expect(requests.map((request) => quantity(fixture, request)), after);
    });
  });

  test('verified reconnect recovers a pending Add without replay', () async {
    final fixture = _Fixture()..automatic = true;
    addTearDown(fixture.changes.close);
    fixture.beforeCommit = fixture.session.suspendAuthority;
    final transport = fixture.adapter();
    await expectLater(
      transport.createItem(fixtures.create()),
      throwsA(anything),
    );
    await transport.recoverPending();
    expect(fixture.transactions, 1);
    fixture.session.resumeAuthority();
    await transport.recoverPending();
    expect(await transport.pendingInventory(), isEmpty);
    expect(fixture.transactions, 1);
    expect(fixture.commits, 1);
  });
  test(
    'automatically confirms a lost Add acknowledgement without a second write transaction',
    () async {
      final fixture = _Fixture()
        ..automatic = true
        ..lostAck = true;
      addTearDown(fixture.changes.close);
      final transport = fixture.adapter();
      final created = await transport.createItem(fixtures.create());
      expect(created.itemId, fixtures.canonicalItemId);
      expect(fixture.transactions, 1);
      expect(fixture.commits, 1);
      expect(await transport.pendingInventory(), isEmpty);
    },
  );
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Fixture f;
  setUp(() => f = _Fixture());
  tearDown(() => f.changes.close());

  for (final uid in ['owner', 'staff']) {
    test(
      '$uid create, edit, noop, stock, archive and restore use SDK path',
      () async {
        if (uid != 'owner') {
          await f.changes.close();
          f = _Fixture(uid);
        }
        final adapter = f.adapter();
        expect([
          adapter.client,
          adapter.endpoint,
          adapter.idToken,
        ], everyElement(isNull));
        final id = (await adapter.createItem(fixtures.create())).itemId;
        if (uid == 'owner') expect(id, fixtures.canonicalItemId);
        final edit = {...fixtures.update().toCallableData(), 'itemId': id};
        expect((await f.run('update', edit))['version'], 2);
        expect(
          (await f.run('update', {
            ...edit,
            'expectedVersion': 2,
            'idempotencyKey': 'unchanged-request-001',
          }))['updated'],
          false,
        );
        await adapter.adjustStock(
          fixtures.stock(
            itemId: id,
            version: 2,
            direction: StockDirection.stockIn,
          ),
        );
        final stockOut = fixtures.stock(
          itemId: id,
          version: 3,
          key: 'second-stock-op-0001',
        );
        final quantityBefore = f.docs['cafes/cafe/inventory/$id']!['quantity'];
        await f.run('adjust-stock', {
          ...stockOut.toCallableData(),
          'quantity': quantityBefore,
        });
        for (final action in InventoryLifecycleAction.values) {
          await adapter.setLifecycle(
            WorkspaceInventoryLifecycleRequest(
              itemId: id,
              expectedVersion: action == InventoryLifecycleAction.archive
                  ? 4
                  : 5,
              idempotencyKey: 'lifecycle-operation-${action.name}',
              action: action,
            ),
          );
        }
        final item = f.docs['cafes/cafe/inventory/$id']!;
        expect(item['quantity'], 0);
        expect(item['version'], 6);
        expect(item['lifecycleState'], 'active');
        expect(item.containsKey('archivedAt'), false);
        expect(
          f.docs.keys.where((k) => k.contains('/activities/')),
          hasLength(7),
        );
        final audits = f.docs.entries
            .where((entry) => entry.key.contains('/activities/'))
            .map((entry) => entry.value)
            .toList();
        expect(
          audits.map(
            (audit) =>
                audit['itemName'] ?? (audit['metadata'] as Map?)?['name'],
          ),
          [
            'Rice',
            'New Rice',
            'New Rice',
            'New Rice',
            'New Rice',
            'New Rice',
            'New Rice',
          ],
        );
        expect(
          f.docs.keys.where((k) => k.contains('/inventory_movements/')),
          hasLength(3),
        );
      },
    );
  }
  test(
    'a Firestore commit denial is definite and leaves no unresolved hold',
    () async {
      f.beforeCommit = () => throw FirebaseException(
        plugin: 'cloud_firestore',
        code: 'permission-denied',
      );
      final adapter = f.adapter();
      await expectLater(
        adapter.createItem(fixtures.create()),
        throwsA(
          isA<InventoryHttpsCreateException>()
              .having((e) => e.outcomeUnknown, 'outcomeUnknown', false)
              .having(
                (e) => e.transport.reason,
                'stage',
                'firestore-transaction-commit',
              ),
        ),
      );
      expect(f.commits, 0);
      expect(await adapter.pendingInventory(), isEmpty);
    },
  );
  test(
    'duplicate, conflict, insufficient stock and concurrent expected version',
    () async {
      final payload = fixtures.create().toCallableData();
      final id = (await f.run('create', payload))['itemId'] as String;
      expect((await f.run('create', payload))['created'], false);
      await expectLater(
        f.run('create', {...payload, 'quantity': 99}),
        throwsA(isA<DirectInventoryFailure>()),
      );
      final stock = fixtures.stock(itemId: id).toCallableData();
      await expectLater(
        f.run('adjust-stock', {...stock, 'quantity': 8}),
        throwsA(
          isA<DirectInventoryFailure>().having(
            (e) => e.reason,
            'reason',
            'insufficient-stock',
          ),
        ),
      );
      final a = f.run('adjust-stock', stock);
      final b = f.run('adjust-stock', {
        ...stock,
        'idempotencyKey': 'different-stock-0001',
      });
      final denied = expectLater(
        b,
        throwsA(
          isA<DirectInventoryFailure>().having(
            (e) => e.code,
            'code',
            'aborted',
          ),
        ),
      );
      expect((await a)['resultingQuantity'], 3);
      await denied;
      expect((await f.run('adjust-stock', stock))['adjusted'], false);
      expect(f.commits, 2);
      final movement = f.docs.keys.singleWhere((k) => k.contains('/stock_'));
      f.docs[movement]!['delta'] = 100;
      expect(await f.run('adjust-stock', stock, observe: true), {
        'state': 'unknown',
      });
      f.docs.remove(movement);
      expect(await f.run('adjust-stock', stock, observe: true), {
        'state': 'unknown',
      });
    },
  );
  test(
    'malformed input, unverified Staff, cross-cafe and inactive or replaced mapping',
    () async {
      final payload = fixtures.create().toCallableData();
      for (final diff in <Map<String, Object>>[
        {'quantity': -1},
        {'unit': 'box'},
        {'unexpected': 'field'},
        {'category': ''},
      ]) {
        await expectLater(
          f.run('create', {...payload, ...diff}),
          throwsA(anything),
        );
      }
      final mapping = f.docs.values.single;
      for (final pair in [
        ('status', 'removed'),
        ('cafeId', 'other'),
        ('membershipGeneration', 1),
      ]) {
        final original = Map.of(mapping);
        mapping[pair.$1] = pair.$2;
        await expectLater(
          f.run('create', payload),
          throwsA(isA<DirectInventoryFailure>()),
        );
        mapping
          ..clear()
          ..addAll(original);
      }
      final staff = _Fixture('staff');
      addTearDown(staff.changes.close);
      staff.current = fixtures.snapshot(
        staff.session,
        uid: 'staff',
        project: 'velora-73222',
        verified: false,
      );
      await expectLater(
        staff.adapter().createItem(fixtures.create()),
        throwsA(isA<InventoryHttpsCreateException>()),
      );
      expect(f.commits, 0);
      expect(f.probes, 0);
      expect(staff.commits, 0);
      expect(staff.probes, 0);
    },
  );
  test('canonical unverified Owner cannot make an inventory change', () async {
    f.current = fixtures.snapshot(
      f.session,
      project: 'velora-73222',
      verified: false,
    );
    await expectLater(
      f.adapter().createItem(fixtures.create()),
      throwsA(
        isA<InventoryHttpsCreateException>().having(
          (e) => e.outcomeUnknown,
          'unknown',
          false,
        ),
      ),
    );
    expect(f.commits, 0);
    expect(f.probes, 0);
    expect(f.transactions, 0);
    expect(
      f.docs.keys.where((path) => path.startsWith('cafes/cafe/inventory/')),
      isEmpty,
    );
    expect(
      f.docs.keys.where((path) => path.startsWith('cafes/cafe/activities/')),
      isEmpty,
    );
  });

  test(
    'offline before submission creates no journal permit or transaction',
    () async {
      final adapter = f.adapter();
      f.reachable = false;
      await expectLater(
        adapter.createItem(fixtures.create()),
        throwsA(
          isA<InventoryHttpsCreateException>().having(
            (e) => e.outcomeUnknown,
            'unknown',
            false,
          ),
        ),
      );
      expect(f.transactions, 0);
      f.session.resumeAuthority();
      expect(await adapter.pendingInventory(), isEmpty);
    },
  );
  for (final committed in [false, true]) {
    test(
      'disconnect with committed=$committed: restart observes, never resubmits',
      () async {
        final adapter = f.adapter();
        f.beforeCommit = () {
          if (!committed) f.reachable = false;
        };
        f.lostAck = committed;
        await expectLater(
          adapter.createItem(fixtures.create()),
          throwsA(
            isA<InventoryHttpsCreateException>().having(
              (e) => e.outcomeUnknown,
              'unknown',
              true,
            ),
          ),
        );
        f.beforeCommit = null;
        f.reachable = true;
        f.lostAck = false;
        final restart = f.adapter();
        final pending = (await restart.pendingInventory()).single;
        await expectLater(
          restart.createItem(fixtures.create()),
          throwsA(isA<InventoryHttpsCreateException>()),
        );
        expect((await restart.reconcile(pending)).committed, committed);
        expect(f.commits, committed ? 1 : 0);
        expect(
          await restart.pendingInventory(),
          committed ? isEmpty : hasLength(1),
        );
      },
    );
  }
  test(
    'legacy REST holds survive SDK selection including a different new create key',
    () async {
      final old = fixtures.Fixture()..current = f.current;
      addTearDown(old.close);
      old.client = fixtures.FakeClient(
        (_) async => throw StateError('lost transport'),
      );
      final rest = old.realAdapter(f.store);
      await expectLater(
        rest.createItem(fixtures.create()),
        throwsA(isA<InventoryHttpsCreateException>()),
      );
      final direct = f.adapter();
      final pending = (await direct.pendingInventory()).single;
      expect((await direct.reconcile(pending)).committed, false);
      await expectLater(
        direct.createItem(fixtures.create()),
        throwsA(isA<InventoryHttpsCreateException>()),
      );
      final different = {
        ...fixtures.create().toCallableData(),
        'idempotencyKey': 'different-create-0001',
      };
      await expectLater(
        direct.journal!.prepare(
          projectId: 'velora-73222',
          uid: 'owner',
          operation: 'create',
          request: {...different, ...f.session.mutationData},
        ),
        throwsA(anything),
      );
      final unrelated = await direct.createItem(
        WorkspaceInventoryCreateRequest(
          idempotencyKey: 'different-create-0002',
          name: 'Chicken',
          category: 'Meat',
          quantity: 9,
          unit: 'kg',
          expiryDate: DateTime(2030, 1, 2),
        ),
      );
      expect(unrelated.created, isTrue);
      expect(f.commits, 1);
      expect(await rest.pendingInventory(), hasLength(1));
      expect(old.client.requests, hasLength(1));
    },
  );

  test(
    'stock receipt survives lost acknowledgement and later stock changes',
    () async {
      final adapter = f.adapter();
      final id = (await adapter.createItem(fixtures.create())).itemId;
      final original = fixtures.stock(itemId: id);
      f.lostAck = true;
      await expectLater(
        adapter.adjustStock(original),
        throwsA(
          isA<InventoryHttpsStockException>().having(
            (e) => e.outcomeUnknown,
            'unknown',
            true,
          ),
        ),
      );
      f.lostAck = false;
      final restarted = f.adapter();
      final pending = (await restarted.pendingInventory()).single;
      await expectLater(
        restarted.adjustStock(original),
        throwsA(isA<InventoryHttpsStockException>()),
      );
      await f.run('adjust-stock', {
        ...fixtures
            .stock(itemId: id, version: 2, key: 'another-client-0001')
            .toCallableData(),
        'direction': 'in',
        'quantity': 10,
      });
      final observation = await restarted.reconcile(pending);
      expect(observation.committed, true);
      expect(observation.result!['resultingQuantity'], 3);
      expect(f.docs['cafes/cafe/inventory/$id']!['quantity'], 13);
      expect(
        f.docs.keys.where((p) => p.contains('/inventory_movements/')),
        hasLength(3),
      );
      expect(await restarted.pendingInventory(), isEmpty);
    },
  );

  test(
    'quantity bounds and archived-state checks preserve the original item',
    () async {
      final id = (await f.adapter().createItem(fixtures.create())).itemId;
      final original = fixtures.stock(itemId: id).toCallableData();
      for (final amount in [0, -1, 9007199254740991]) {
        await expectLater(
          f.run('adjust-stock', {
            ...original,
            'direction': 'in',
            'quantity': amount,
          }),
          throwsA(anything),
        );
      }
      expect(f.docs['cafes/cafe/inventory/$id']!['quantity'], 5);
      final lifecycle = {
        ...fixtures.lifecycle().toCallableData(),
        'itemId': id,
      };
      await expectLater(
        f.run('lifecycle', lifecycle),
        throwsA(
          isA<DirectInventoryFailure>().having(
            (e) => e.code,
            'code',
            'failed-precondition',
          ),
        ),
      );
      expect(f.commits, 1);
      await f.run('adjust-stock', {
        ...original,
        'direction': 'out',
        'quantity': 5,
      });
      await f.run('lifecycle', {...lifecycle, 'expectedVersion': 2});
      await expectLater(
        f.run('adjust-stock', {
          ...original,
          'idempotencyKey': 'archived-stock-adjustment',
          'expectedVersion': 3,
        }),
        throwsA(isA<DirectInventoryFailure>()),
      );
      await expectLater(
        f.run('update', {
          ...fixtures.update().toCallableData(),
          'itemId': id,
          'expectedVersion': 3,
        }),
        throwsA(isA<DirectInventoryFailure>()),
      );
      expect(f.commits, 3);
    },
  );

  for (final scenario in [
    ('kg', 1, 'g', 500, 'out', 500),
    ('kg', 3, 'g', 200, 'out', 2800),
    ('L', 1, 'ml', 250, 'out', 750),
    ('kg', 1, 'g', 500, 'in', 1500),
    ('L', 1, 'ml', 500, 'in', 1500),
  ]) {
    test('manual normalized transaction $scenario', () async {
      final (unit, quantity, movementUnit, amount, direction, balance) =
          scenario;

      final id =
          (await f.run('create', {
                ...fixtures.create().toCallableData(),
                'unit': unit,
                'quantity': quantity,
              }))['itemId']
              as String;

      final path = 'cafes/cafe/inventory/$id';
      expect(f.docs[path]!['unit'], unit);

      final request = {
        ...fixtures.stock(itemId: id).toCallableData(),
        'direction': direction,
        'quantity': amount,
        'movementUnit': movementUnit,
      };

      final result = await f.run('adjust-stock', request);
      expect(result['resultingQuantity'], balance);
      expect(f.docs[path]!['quantity'], balance);
      expect(f.docs[path]!['unit'], movementUnit);

      final movement = f.docs.entries
          .singleWhere(
            (entry) => entry.key.contains('/inventory_movements/stock_'),
          )
          .value;

      expect(movement['unit'], movementUnit);
      expect(movement['quantity'], amount);
      expect(movement['previousQuantity'], quantity * 1000);
      expect(movement['resultingQuantity'], balance);

      final commits = f.commits;
      final replay = await f.run('adjust-stock', request);
      expect(replay['adjusted'], false);
      expect(replay['resultingQuantity'], balance);

      final observation = await f.run('adjust-stock', request, observe: true);
      expect(observation['state'], 'committed');

      await expectLater(
        f.run('adjust-stock', {...request, 'movementUnit': unit}),
        throwsA(isA<DirectInventoryFailure>()),
      );

      expect(f.commits, commits);
      expect(f.docs[path]!['quantity'], balance);
    });
  }
}
