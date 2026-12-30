import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:velora/services/business_insights_service.dart';
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:velora/models/cafe_workspace.dart';
import 'package:velora/models/workspace_activity.dart';
import 'package:velora/repositories/workspace_activity_repository.dart';
import 'package:velora/services/workspace_session.dart';

class _Source implements WorkspaceActivityInventorySource {
  List<WorkspaceActivityDocument> documents = const [];
  Object? error;
  String? path;
  int? limit;
  bool? descending;
  Object? startAfter;
  final inventoryPaths = <String>[];
  FutureOr<Map<String, dynamic>?> Function(String)? readItem;

  @override
  Future<Map<String, dynamic>?> fetchInventoryItem(String path) async {
    inventoryPaths.add(path);
    return await readItem?.call(path);
  }

  @override
  Future<List<WorkspaceActivityDocument>> fetchPage({
    required String path,
    required int limit,
    required bool descending,
    Object? startAfter,
  }) async {
    this.path = path;
    this.limit = limit;
    this.descending = descending;
    this.startAfter = startAfter;
    if (error != null) throw error!;
    return documents;
  }
}

class _PagedSource implements WorkspaceActivityDataSource {
  final List<WorkspaceActivityDocument> documents;
  _PagedSource(this.documents);

  @override
  Future<List<WorkspaceActivityDocument>> fetchPage({
    required String path,
    required int limit,
    required bool descending,
    Object? startAfter,
  }) async {
    expect(path, 'cafes/cafe-a/activities');
    expect(descending, isTrue);
    final start = startAfter == null
        ? 0
        : documents.indexWhere((doc) => doc.cursorToken == startAfter) + 1;
    return documents.skip(start).take(limit).toList(growable: false);
  }
}

WorkspaceSession _session(String cafeId) => WorkspaceSession.fromVerified(
  CafeWorkspace(
    cafeId: cafeId,
    uid: 'staff-a',
    ownerUid: 'owner-a',
    role: CafeRole.staff,
  ),
);

Map<String, dynamic> _created({
  String cafeId = 'cafe-a',
  DateTime? createdAt,
}) => {
  'cafeId': cafeId,
  'itemId': 'item-a',
  'actorUid': 'staff-a',
  'type': 'inventory_created',
  'itemName': 'Milk',
  'quantity': 2,
  'unit': 'L',
  'requestHash': 'request-hash',
  'schemaVersion': 1,
  'createdAt': createdAt ?? DateTime.utc(2030),
};

Map<String, dynamic> _updated({bool changed = true}) => {
  'cafeId': 'cafe-a',
  'itemId': 'item-a',
  'actorUid': 'staff-a',
  'type': changed ? 'inventory_updated' : 'inventory_update_noop',
  'changedFields': changed ? ['name'] : <String>[],
  'fromVersion': 1,
  'resultVersion': changed ? 2 : 1,
  'updated': changed,
  'requestHash': 'request-hash',
  'schemaVersion': 1,
  'createdAt': DateTime.utc(2030),
};

Map<String, dynamic> _stock() => {
  'cafeId': 'cafe-a',
  'itemId': 'item-a',
  'actorUid': 'staff-a',
  'type': 'inventory_stock_adjusted',
  'direction': 'out',
  'quantity': 2,
  'previousQuantity': 5,
  'resultingQuantity': 3,
  'unit': 'L',
  'fromVersion': 1,
  'resultVersion': 2,
  'requestHash': 'request-hash',
  'schemaVersion': 1,
  'createdAt': DateTime.utc(2030),
};

Map<String, dynamic> _removed() => {
  ..._updated(),
  'type': 'inventory_archived',
  'fromState': 'active',
  'resultState': 'archived',
  'preservedQuantity': 0,
  'fromVersion': 4,
  'resultVersion': 5,
  'createdAt': DateTime.utc(2030, 1, 5),
};

Map<String, dynamic> _inventory({bool archived = false}) => {
  'cafeId': 'cafe-a',
  'name': 'Oat Milk',
  'category': 'Dairy',
  'createdAt': DateTime.utc(2030),
  'expiryDate': DateTime.utc(2030, 2),
  'quantity': 0,
  'unit': 'L',
  'version': archived ? 5 : 4,
  'lifecycleState': archived ? 'archived' : 'active',
  if (archived) 'archivedAt': DateTime.utc(2030, 1, 5),
  if (archived) 'archivedBy': 'owner-a',
};

WorkspaceActivityDocument _document(String id, Map<String, dynamic> data) =>
    WorkspaceActivityDocument(id: id, data: data, cursorToken: 'cursor-$id');

void main() {
  test('unified reader buffers both sources and groups tied deductions', () async {
    final session = _session('cafe-a');
    addTearDown(session.dispose);
    final same = DateTime.utc(2030, 1, 1);
    final inventory = WorkspaceActivityRepository(session: session, dataSource:
      _PagedSource([
        WorkspaceActivityDocument(id: 'linked', data: _created(createdAt: same), cursorToken: 'linked'),
        WorkspaceActivityDocument(id: 'manual', data: _created(createdAt: same), cursorToken: 'manual'),
        WorkspaceActivityDocument(id: 'old', data: _created(createdAt: DateTime.utc(2029)), cursorToken: 'old'),
      ]));
    final calls = <Object?>[];
    var fail = true;
    final firstId = List.filled(64, 'b').join();
    final secondId = List.filled(64, 'a').join();
    const time = '2030-01-01T00:00:00.000000000Z';
    final client = MockClient((request) async {
      expect(request.url.path, '/sales/activity');
      final body = jsonDecode(request.body) as Map;
      final cursor = body['cursor'];
      calls.add(cursor);
      if (cursor != null && fail) return http.Response('{}', 503);
      return http.Response(jsonEncode({
        'cafeId': session.cafeId, 'schemaVersion': 1,
        'activities': [{
          'eventId': cursor == null ? firstId : secondId,
          'menuId': 'menu', 'menuName': 'Rice', 'type': 'sale', 'quantity': 2,
          'createdAt': time, 'revenueSen': 500,
          if (cursor != null) 'linkedDeductions': [{'activityId': 'linked'}],
        }],
        'nextCursor': cursor == null ? {'timestamp': time, 'id': firstId} : null,
      }), 200, headers: {'content-type': 'application/json'});
    });
    addTearDown(client.close);
    final sales = BusinessInsightsService(workspace: session,
      currentWorkspace: () => session,
      transport: BusinessInsightsTransport(origin: Uri.https('fixture.invalid'),
        freshToken: () async => 'synthetic-token', client: client, requireCurrent: () {}));
    final feed = UnifiedWorkspaceActivityReader(inventory, sales, limit: 1);
    await expectLater(feed.getActivities(), throwsA(isA<WorkspaceActivityException>()));
    fail = false;
    WorkspaceActivityCursor? cursor;
    final result = <String>[];
    do {
      final page = await feed.getActivities(cursor: cursor);
      result.addAll(page.activities.map((activity) => activity.id));
      cursor = page.nextCursor;
    } while (cursor != null);
    expect(result, [firstId, secondId, 'manual', 'old']);
    expect(calls, [null, {'timestamp': time, 'id': firstId}, null, {'timestamp': time, 'id': firstId}]);
  });

  test('strict model accepts only supported verified audit schemas', () {
    expect(
      WorkspaceActivity.fromMap('created', _created()).type,
      WorkspaceActivityType.inventoryCreated,
    );
    expect(
      WorkspaceActivity.fromMap('updated', _updated()).type,
      WorkspaceActivityType.inventoryUpdated,
    );
    expect(
      WorkspaceActivity.fromMap('noop', _updated(changed: false)).type,
      WorkspaceActivityType.inventoryUpdateNoop,
    );
    expect(WorkspaceActivity.fromMap('stock', _stock()).resultingQuantity, 3);
  });

  test('update activity preserves the name in stored SDK metadata', () {
    final activity = WorkspaceActivity.fromMap('rename', {
      ..._updated(),
      'metadata': {'name': 'Oat Milk'},
    });
    expect(activity.itemName, 'Oat Milk');
  });

  test(
    'stock and update identity survives removal and a fresh session',
    () async {
      final source = _Source()
        ..documents = [
          _document('out', {
            ..._stock(),
            'previousQuantity': 2,
            'resultingQuantity': 0,
            'fromVersion': 3,
            'resultVersion': 4,
            'createdAt': DateTime.utc(2030, 1, 4),
          }),
          _document('updated', {
            ..._updated(),
            'metadata': {'name': 'Oat Milk'},
            'fromVersion': 2,
            'resultVersion': 3,
            'createdAt': DateTime.utc(2030, 1, 3),
          }),
          _document('in', {
            ..._stock(),
            'itemName': 'Milk',
            'direction': 'in',
            'previousQuantity': 0,
            'resultingQuantity': 2,
            'createdAt': DateTime.utc(2030, 1, 2),
          }),
        ]
        ..readItem = (_) => _inventory();
      final before = await WorkspaceActivityRepository(
        session: _session('cafe-a'),
        dataSource: source,
      ).getActivities();
      expect(before.activities.map((a) => a.itemName), [
        'Oat Milk',
        'Oat Milk',
        'Milk',
      ]);

      source
        ..inventoryPaths.clear()
        ..documents = [_document('removed', _removed()), ...source.documents]
        ..readItem = (_) => _inventory(archived: true);
      final after = await WorkspaceActivityRepository(
        session: _session('cafe-a'),
        dataSource: source,
      ).getActivities();

      expect(source.inventoryPaths, ['cafes/cafe-a/inventory/item-a']);
      expect(after.activities.map((a) => a.id), [
        'removed',
        'out',
        'updated',
        'in',
      ]);
      expect(after.activities.map((a) => a.itemName), [
        'Oat Milk',
        'Oat Milk',
        'Oat Milk',
        'Milk',
      ]);
      final out = after.activities[1];
      expect(out.type, WorkspaceActivityType.inventoryStockAdjusted);
      expect(out.direction, 'out');
      expect(out.quantity, 2);
      expect(out.unit, 'L');
      expect(out.resultingQuantity, 0);
      expect(out.actorUid, 'staff-a');
      expect(out.createdAt, DateTime.utc(2030, 1, 4));
    },
  );

  test('missing and cross-workspace inventory names remain unknown', () async {
    final source = _Source()
      ..documents = [
        _document('wrong-cafe', _stock()),
        _document('missing', {..._removed(), 'itemId': 'missing'}),
      ]
      ..readItem = (path) => path.endsWith('/missing')
          ? null
          : {..._inventory(), 'cafeId': 'cafe-b'};
    final page = await WorkspaceActivityRepository(
      session: _session('cafe-a'),
      dataSource: source,
    ).getActivities();
    expect(page.activities.map((a) => a.itemName), [null, null]);
  });

  test(
    'a pending inventory name is discarded when authority changes',
    () async {
      final name = Completer<Map<String, dynamic>>();
      final started = Completer<void>();
      final source = _Source()
        ..documents = [_document('legacy', _stock())]
        ..readItem = (_) {
          started.complete();
          return name.future;
        };
      final session = _session('cafe-a');
      final page = WorkspaceActivityRepository(
        session: session,
        dataSource: source,
      ).getActivities();
      await started.future;
      session.suspendAuthority();
      session.resumeAuthority();
      name.complete(_inventory());
      await expectLater(
        page,
        throwsA(
          isA<WorkspaceActivityException>().having(
            (e) => e.failure,
            'failure',
            WorkspaceActivityFailure.permissionDenied,
          ),
        ),
      );
    },
  );

  test('strict model rejects unsupported and inconsistent records', () {
    expect(
      () =>
          WorkspaceActivity.fromMap('bad', {..._created(), 'type': 'unknown'}),
      throwsFormatException,
    );
    expect(
      () => WorkspaceActivity.fromMap('bad', {
        ..._stock(),
        'resultingQuantity': 4,
      }),
      throwsFormatException,
    );
    expect(
      () =>
          WorkspaceActivity.fromMap('bad', {..._created(), 'createdAt': null}),
      throwsFormatException,
    );
  });

  test(
    'uses verified cafe path, descending order and bounded page size',
    () async {
      final source = _Source()..documents = [_document('a', _created())];
      final page = await WorkspaceActivityRepository(
        session: _session('cafe-a'),
        dataSource: source,
      ).getActivities();

      expect(source.path, 'cafes/cafe-a/activities');
      expect(source.limit, 20);
      expect(source.descending, isTrue);
      expect(source.startAfter, isNull);
      expect(page.activities.single.id, 'a');
    },
  );

  test('paginates 21 records without duplicates and detects the end', () async {
    final documents = List.generate(
      21,
      (index) => _document(
        'activity-${index.toString().padLeft(2, '0')}',
        _created(
          createdAt: DateTime.utc(2030).subtract(Duration(minutes: index)),
        ),
      ),
    );
    final repository = WorkspaceActivityRepository(
      session: _session('cafe-a'),
      dataSource: _PagedSource(documents),
    );
    final first = await repository.getActivities();
    final second = await repository.getActivities(cursor: first.nextCursor);

    expect(first.activities, hasLength(20));
    expect(second.activities, hasLength(1));
    expect(second.nextCursor, isNull);
    expect({
      ...first.activities.map((item) => item.id),
      ...second.activities.map((item) => item.id),
    }, hasLength(21));
  });

  test('cross-cafe records and cursors fail closed', () async {
    final source = _Source()
      ..documents = List.generate(
        20,
        (index) => _document('$index', _created()),
      );
    final firstRepository = WorkspaceActivityRepository(
      session: _session('cafe-a'),
      dataSource: source,
    );
    final first = await firstRepository.getActivities();

    await expectLater(
      WorkspaceActivityRepository(
        session: _session('cafe-a'),
        dataSource: _Source(),
      ).getActivities(cursor: first.nextCursor),
      throwsA(
        isA<WorkspaceActivityException>().having(
          (error) => error.failure,
          'failure',
          WorkspaceActivityFailure.invalidData,
        ),
      ),
    );

    await expectLater(
      WorkspaceActivityRepository(
        session: _session('cafe-b'),
        dataSource: _Source(),
      ).getActivities(cursor: first.nextCursor),
      throwsA(
        isA<WorkspaceActivityException>().having(
          (error) => error.failure,
          'failure',
          WorkspaceActivityFailure.invalidData,
        ),
      ),
    );

    source.documents = [_document('wrong', _created(cafeId: 'cafe-b'))];
    await expectLater(
      firstRepository.getActivities(),
      throwsA(isA<WorkspaceActivityException>()),
    );
  });

  test(
    'permission and network failures remain sanitized and distinct',
    () async {
      final source = _Source()
        ..error = FirebaseException(
          plugin: 'cloud_firestore',
          code: 'permission-denied',
        );
      final repository = WorkspaceActivityRepository(
        session: _session('cafe-a'),
        dataSource: source,
      );
      await expectLater(
        repository.getActivities(),
        throwsA(
          isA<WorkspaceActivityException>().having(
            (error) => error.failure,
            'failure',
            WorkspaceActivityFailure.permissionDenied,
          ),
        ),
      );

      source.error = StateError('offline details');
      await expectLater(
        repository.getActivities(),
        throwsA(
          isA<WorkspaceActivityException>().having(
            (error) => error.failure,
            'failure',
            WorkspaceActivityFailure.unavailable,
          ),
        ),
      );
    },
  );

  test(
    'suspended authority rejects a pending read and blocks a new read',
    () async {
      final source = _Source()..documents = [_document('a', _created())];
      final session = _session('cafe-a');
      final repository = WorkspaceActivityRepository(
        session: session,
        dataSource: source,
      );
      final pending = repository.getActivities();
      session.suspendAuthority();
      final denied = throwsA(
        isA<WorkspaceActivityException>().having(
          (error) => error.failure,
          'failure',
          WorkspaceActivityFailure.permissionDenied,
        ),
      );
      await expectLater(pending, denied);
      source.path = null;
      await expectLater(repository.getActivities(), denied);
      expect(source.path, isNull);
    },
  );
}
