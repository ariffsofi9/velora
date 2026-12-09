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
  int commits = 0, probes = 0, transactions = 0;
  void Function()? beforeCommit;
  Future<void> _turn = Future.value();
  _Fixture([String uid = 'owner']) : session = fixtures.workspace(uid: uid);
  late final repository = FirestoreInventoryMutations(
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
    'malformed input, unverified user, cross-cafe and inactive or replaced mapping',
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
      f.current = fixtures.snapshot(
        f.session,
        project: 'velora-73222',
        verified: false,
      );
      await expectLater(
        f.adapter().createItem(fixtures.create()),
        throwsA(isA<InventoryHttpsCreateException>()),
      );
      expect(f.commits, 0);
      expect(f.probes, 0);
    },
  );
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
}
