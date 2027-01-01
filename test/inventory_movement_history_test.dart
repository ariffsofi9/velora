import 'item_history_test_reader.dart';
import 'package:velora/screens/inventory/stock/stock_adjustment_page.dart';
import 'package:velora/services/workspace_inventory_stock_service.dart';
import 'package:velora/services/android_pilot_policy.dart';
import 'package:velora/screens/auth/workspace_gate.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:velora/core/theme/app_theme.dart';
import 'package:velora/logic/item_history_controller.dart';
import 'package:velora/models/cafe_workspace.dart';
import 'package:velora/models/inventory_item.dart';
import 'package:velora/models/inventory_movement.dart';
import 'package:velora/repositories/workspace_activity_repository.dart';
import 'package:velora/repositories/workspace_inventory_movement_repository.dart';
import 'package:velora/repositories/workspace_inventory_repository.dart';
import 'package:velora/screens/inventory/inventory_page.dart';
import 'package:velora/screens/inventory/item_details_page.dart';
import 'package:velora/screens/inventory/stock/stock_history_page.dart';
import 'package:velora/services/workspace_session.dart';

WorkspaceSession session(String cafeId) => WorkspaceSession.fromVerified(
  CafeWorkspace(
    cafeId: cafeId,
    uid: 'staff-a',
    ownerUid: 'owner-a',
    role: CafeRole.staff,
  ),
);

InventoryItem item(String id, {String name = 'Flour'}) => InventoryItem(
  id: id,
  name: name,
  category: 'Dry Goods',
  quantity: 5,
  unit: 'kg',
  expiryDate: DateTime.utc(2030),
  imageUrl: '',
  createdAt: DateTime.utc(2029),
);

InventoryMovement movement(
  String id,
  InventoryMovementType type, {
  String? reason,
  int minute = 30,
  String itemId = 'item-a',
  String unit = 'kg',
}) {
  final initial = type == InventoryMovementType.initialStock;
  final stockIn = type == InventoryMovementType.stockIn;
  final factor = unit == 'g' ? 1000 : 1;
  return InventoryMovement(
    id: id,
    cafeId: 'cafe-a',
    itemId: itemId,
    actorUid: 'staff-a',
    type: type,
    direction: initial ? null : (stockIn ? 'in' : 'out'),
    quantity: (initial ? 5 : 2) * factor,
    delta: initial ? null : (stockIn ? 2 : -2) * factor,
    previousQuantity: initial ? null : (stockIn ? 3 : 5) * factor,
    resultingQuantity: initial ? null : (stockIn ? 5 : 3) * factor,
    unit: unit,
    reason: reason,
    createdAt: DateTime.utc(2030, 1, 2, 10, minute),
    fromVersion: initial ? null : 1,
    resultVersion: initial ? null : 2,
    requestHash: 'hash-$id',
  );
}

class _Reader implements WorkspaceInventoryMovementReader {
  final List<Object> outcomes;
  final calls = <(String, WorkspaceMovementCursor?)>[];
  _Reader(this.outcomes);

  @override
  Future<WorkspaceMovementPage> getItemMovements(
    String itemId, {
    WorkspaceMovementCursor? cursor,
  }) async {
    calls.add((itemId, cursor));
    final outcome = outcomes.removeAt(0);
    if (outcome is Future<WorkspaceMovementPage>) return outcome;
    if (outcome is WorkspaceMovementPage) return outcome;
    throw outcome;
  }
}

class _DelayedActivityReader implements WorkspaceActivityReader {
  final firstPage = Completer<WorkspaceActivityPage>();
  int calls = 0;

  @override
  Future<WorkspaceActivityPage> getActivities({
    WorkspaceActivityCursor? cursor,
  }) async {
    if (calls++ == 0) return firstPage.future;
    return const WorkspaceActivityPage(activities: []);
  }
}

class _CursorSource implements WorkspaceMovementDataSource {
  @override
  Future<List<WorkspaceMovementDocument>> fetchPage({
    required String path,
    required String itemId,
    required int limit,
    required bool descending,
    Object? startAfter,
  }) async => List.generate(
    20,
    (index) => WorkspaceMovementDocument(
      id: 'cursor-$index',
      cursorToken: 'token-$index',
      data: {
        'cafeId': 'cafe-a',
        'itemId': 'item-a',
        'actorUid': 'staff-a',
        'type': 'initial_stock',
        'quantity': 1,
        'unit': 'kg',
        'requestHash': 'hash-$index',
        'schemaVersion': 1,
        'createdAt': DateTime.utc(2030),
      },
    ),
  );
}

class _InventorySource implements WorkspaceInventoryDataSource {
  final paths = <String>[];

  @override
  Future<List<WorkspaceInventoryDocument>> readCollection(String path) async {
    paths.add(path);
    return [
      WorkspaceInventoryDocument(id: 'item-a', data: item('item-a').toMap()),
      WorkspaceInventoryDocument(
        id: 'archived-b',
        data: {
          ...item('archived-b', name: 'Archived Sugar').toMap(),
          'lifecycleState': 'archived',
          'archivedAt': DateTime.utc(2029),
          'archivedBy': 'owner-a',
        },
      ),
    ];
  }

  @override
  Stream<List<WorkspaceInventoryDocument>> watchCollection(String path) =>
      Stream.fromFuture(readCollection(path));
}

Future<WorkspaceMovementCursor> cursor() async {
  final page = await WorkspaceInventoryMovementRepository(
    session: session('cafe-a'),
    dataSource: _CursorSource(),
  ).getItemMovements('item-a');
  return page.nextCursor!;
}

Widget app(Widget child) => MaterialApp(theme: AppTheme.light, home: child);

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
final _normalPolicy = AndroidPilotPolicy.parse(
  const {},
  isWeb: false,
  platform: TargetPlatform.android,
);

class _PolicyAdjuster implements WorkspaceInventoryStockAdjuster {
  final requests = <WorkspaceInventoryStockRequest>[];
  Completer<WorkspaceInventoryStockResult>? pending;
  @override
  Future<WorkspaceInventoryStockResult> adjustStock(
    WorkspaceInventoryStockRequest request,
  ) async {
    requests.add(request);
    return pending == null
        ? WorkspaceInventoryStockResult(
            itemId: request.itemId,
            direction: request.direction,
            quantity: request.quantity,
            resultingQuantity: 4,
            version: 2,
            adjusted: true,
          )
        : await pending!.future;
  }
}

Future<void> _openItemHistory(WidgetTester tester, String itemName) async {
  await tester.tap(find.text(itemName));
  await tester.pumpAndSettle();

  final action = find.byKey(const ValueKey('open-stock-history'));

  await tester.scrollUntilVisible(action, 160);
  await tester.ensureVisible(action);
  await tester.tap(action);
  await tester.pumpAndSettle();
}

Future<void> _closeItemHistory(WidgetTester tester) async {
  await tester.pageBack();
  await tester.pumpAndSettle();
  await tester.pageBack();
  await tester.pumpAndSettle();
}

void main() {
  for (final invalid in [false, true]) {
    for (final out in [false, true]) {
      testWidgets(
        'direct Stock out=$out invalid=$invalid rejects injected adjuster',
        (tester) async {
          final adjuster = _PolicyAdjuster(),
              workspace = session('cafe-a'),
              record = item('item-a');
          var keys = 0;
          final page = StockAdjustmentPage(
            item: record,
            type: out
                ? StockAdjustmentType.stockOut
                : StockAdjustmentType.stockIn,
            workspaceSession: workspace,
            adjuster: adjuster,
            idempotencyKeyFactory: () {
              keys++;
              return 'stock-request-01';
            },
          );
          await tester.pumpWidget(
            AndroidPilotAuthScope(
              dependencies: AndroidPilotAuthDependencies(
                policy: _pilotPolicy(invalid),
              ),
              child: app(page),
            ),
          );
          expect(find.byType(PilotAccessBlockedPage), findsOneWidget);
          expect(adjuster.requests, isEmpty);
          expect(keys, 0);
          await tester.pumpWidget(const SizedBox());
        },
      );
      testWidgets(
        'captured Stock out=$out invalid=$invalid performs zero allocation',
        (tester) async {
          final adjuster = _PolicyAdjuster(),
              workspace = session('cafe-a'),
              record = item('item-a');
          var keys = 0, policy = _normalPolicy;
          late StateSetter update;
          await tester.pumpWidget(
            StatefulBuilder(
              builder: (context, setState) {
                update = setState;
                return AndroidPilotAuthScope(
                  dependencies: AndroidPilotAuthDependencies(policy: policy),
                  child: app(
                    StockAdjustmentPage(
                      item: record,
                      type: out
                          ? StockAdjustmentType.stockOut
                          : StockAdjustmentType.stockIn,
                      workspaceSession: workspace,
                      adjuster: adjuster,
                      idempotencyKeyFactory: () {
                        keys++;
                        return 'stock-request-01';
                      },
                    ),
                  ),
                );
              },
            ),
          );
          expect(
            tester
                .widget<ElevatedButton>(
                  find.byKey(const ValueKey('stock-confirm-button')),
                )
                .onPressed,
            isNull,
            reason: 'Empty quantity must disable confirmation',
          );

          await tester.enterText(find.byType(TextField).first, '1');
          await tester.pump();

          expect(
            tester
                .widget<ElevatedButton>(
                  find.byKey(const ValueKey('stock-confirm-button')),
                )
                .onPressed,
            isNotNull,
            reason: 'Valid quantity must enable confirmation',
          );
          final submit = tester
              .widget<ElevatedButton>(
                find.byKey(const ValueKey('stock-confirm-button')),
              )
              .onPressed!;
          update(() => policy = _pilotPolicy(invalid));
          await tester.pump();
          submit();
          submit();
          await tester.pump();
          expect(adjuster.requests, isEmpty);
          expect(keys, 0);
          await tester.pumpWidget(const SizedBox());
        },
      );
    }
  }
  testWidgets('pending Stock completion is fenced by session replacement', (
    tester,
  ) async {
    final adjuster = _PolicyAdjuster()
          ..pending = Completer<WorkspaceInventoryStockResult>(),
        record = item('item-a');
    var workspace = session('cafe-a');
    late StateSetter update;
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) {
          update = setState;
          return AndroidPilotAuthScope(
            dependencies: AndroidPilotAuthDependencies(policy: _normalPolicy),
            child: app(
              StockAdjustmentPage(
                item: record,
                type: StockAdjustmentType.stockOut,
                workspaceSession: workspace,
                adjuster: adjuster,
              ),
            ),
          );
        },
      ),
    );
    await tester.enterText(find.byType(TextField).first, '1');
    await tester.pump();

    expect(
      tester
          .widget<ElevatedButton>(
            find.byKey(const ValueKey('stock-confirm-button')),
          )
          .onPressed,
      isNotNull,
      reason: 'Valid quantity must enable confirmation',
    );
    tester
        .widget<ElevatedButton>(
          find.byKey(const ValueKey('stock-confirm-button')),
        )
        .onPressed!();
    await tester.pump();
    expect(adjuster.requests, hasLength(1));
    update(() => workspace = session('cafe-b'));
    await tester.pump();
    adjuster.pending!.complete(
      const WorkspaceInventoryStockResult(
        itemId: 'item-a',
        direction: StockDirection.stockOut,
        quantity: 1,
        resultingQuantity: 4,
        version: 2,
        adjusted: true,
      ),
    );
    await tester.pump();
    expect(find.textContaining('completed successfully'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Stock History navigation uses selected verified item', (
    tester,
  ) async {
    final reader = _Reader([
      const WorkspaceMovementPage(movements: []),
      const WorkspaceMovementPage(movements: []),
    ]);
    await tester.pumpWidget(
      app(
        ItemDetailsPage(
          item: item('item-a'),
          workspaceSession: session('cafe-a'),
          movementReader: reader,
          activityReader: EmptyHistoryActivityReader(),
        ),
      ),
    );
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('open-stock-history')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -140));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('open-stock-history')).hitTestable(),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('open-stock-history')));
    await tester.pumpAndSettle();
    expect(find.byType(StockHistoryPage), findsOneWidget);
    expect(reader.calls.map((call) => call.$1), ['item-a', 'item-a']);
    expect(find.byType(UnifiedItemHistoryContent), findsOneWidget);
    expect(find.byType(UnifiedItemHistoryRow), findsNothing);
    expect(find.text('Stock In'), findsOneWidget);
    expect(find.byKey(const ValueKey('stock-history-empty')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows initial loading then empty history', (tester) async {
    final pending = Completer<WorkspaceMovementPage>();
    await tester.pumpWidget(
      app(
        StockHistoryPage(
          activityReader: EmptyHistoryActivityReader(),
          item: item('item-a'),
          workspaceSession: session('cafe-a'),
          movementReader: _Reader([pending.future]),
        ),
      ),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    pending.complete(const WorkspaceMovementPage(movements: []));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('stock-history-empty')), findsOneWidget);
  });

  for (final dark in [false, true]) {
    testWidgets(
      'latest three open filterable and expandable history, dark=$dark',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final page = WorkspaceMovementPage(
          movements: [
            movement('recent-in', InventoryMovementType.stockIn, minute: 40),
            movement(
              'recent-out',
              InventoryMovementType.stockOut,
              minute: 35,
              reason: 'Food preparation',
              unit: 'g',
            ),
            movement('earliest', InventoryMovementType.initialStock),
          ],
        );
        final reader = _Reader([page, page]);
        await tester.pumpWidget(
          MaterialApp(
            theme: dark ? AppTheme.dark : AppTheme.light,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(2)),
              child: child!,
            ),
            home: ItemDetailsPage(
              item: item('item-a'),
              workspaceSession: session('cafe-a'),
              movementReader: reader,
              activityReader: EmptyHistoryActivityReader(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final latest = find.byKey(const ValueKey('preview-movement:recent-in'));
        await tester.scrollUntilVisible(latest, 180);
        expect(latest, findsOneWidget);
        expect(
          find.byKey(const ValueKey('preview-movement:recent-out')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('preview-movement:earliest')),
          findsOneWidget,
        );
        await Scrollable.ensureVisible(tester.element(latest), alignment: .5);
        await tester.pumpAndSettle();
        expect(latest.hitTestable(), findsOneWidget);
        await tester.tap(latest);
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(ChoiceChip, 'Stock Out'));
        await tester.pumpAndSettle();
        final out = find.byKey(const ValueKey('movement-recent-out'));
        expect(find.byKey(const ValueKey('movement-recent-in')), findsNothing);
        final heading = find.descendant(
          of: out,
          matching: find.text('Stock Out'),
        );
        await tester.scrollUntilVisible(
          heading,
          150,
          scrollable: find.descendant(
            of: find.byType(UnifiedItemHistoryContent),
            matching: find.byType(Scrollable),
          ),
        );
        await tester.pumpAndSettle();
        expect(heading.hitTestable(), findsOneWidget);
        expect(
          find.descendant(of: out, matching: find.text('−2 kg')),
          findsOneWidget,
        );
        await tester.tap(heading);
        await tester.pumpAndSettle();
        final reason = find.text('Reason: Food preparation');
        expect(reason, findsOneWidget);
        expect(find.text('Previous stock: 5 kg'), findsOneWidget);
        expect(find.text('New balance: 3 kg'), findsOneWidget);
        expect(find.text('Performed by: You'), findsOneWidget);
        await tester.ensureVisible(heading);
        await tester.pumpAndSettle();
        await tester.tap(heading);
        await tester.pumpAndSettle();
        expect(reason, findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }

  test('invalid scoped or out-of-order pages are never published', () async {
    for (final failure in [
      const WorkspaceMovementException(
        WorkspaceMovementFailure.permissionDenied,
      ),
      WorkspaceMovementPage(
        movements: [
          movement('older', InventoryMovementType.stockOut, minute: 29),
          movement('newer', InventoryMovementType.stockIn, minute: 30),
        ],
      ),
    ]) {
      final controller = ItemHistoryController(
        session: session('cafe-a'),
        itemId: 'item-a',
        movementReader: _Reader([failure]),
        activityReader: EmptyHistoryActivityReader(),
      );
      addTearDown(controller.dispose);
      await controller.loadMore();
      expect(controller.allowed, isFalse);
      expect(controller.records, isEmpty);
      expect(controller.preview, isEmpty);
    }
  });

  test(
    'pending unified history stays hidden across authority suspension and retry',
    () async {
      final workspace = session('cafe-a');
      final pending = Completer<WorkspaceMovementPage>();
      final controller = ItemHistoryController(
        session: workspace,
        itemId: 'item-a',
        movementReader: _Reader([
          pending.future,
          const WorkspaceMovementPage(movements: []),
        ]),
        activityReader: EmptyHistoryActivityReader(),
      );
      addTearDown(controller.dispose);
      final loading = controller.loadMore();
      workspace.suspendAuthority();
      workspace.resumeAuthority();
      pending.complete(
        WorkspaceMovementPage(
          movements: [movement('stale', InventoryMovementType.stockOut)],
        ),
      );
      await loading;
      expect(controller.records, isEmpty);
      expect(controller.complete, isFalse);
      await controller.loadMore();
      expect(controller.complete, isTrue);
      expect(controller.preview, isEmpty);
    },
  );

  test('partial history retries only the unconfirmed source', () async {
    final activity = _DelayedActivityReader();
    final reader = _Reader([
      WorkspaceMovementPage(
        movements: [movement('recent', InventoryMovementType.stockIn)],
      ),
    ]);
    final controller = ItemHistoryController(
      session: session('cafe-a'),
      itemId: 'item-a',
      movementReader: reader,
      activityReader: activity,
    );
    addTearDown(controller.dispose);
    final loading = controller.loadMore();
    await Future<void>.value();
    expect(controller.records, isEmpty);
    activity.firstPage.completeError(
      const WorkspaceActivityException(WorkspaceActivityFailure.unavailable),
    );
    await loading;
    expect(controller.records.single.primary.id, 'recent');
    expect(controller.preview, isEmpty);
    expect(controller.complete, isFalse);
    expect(controller.error, isNotNull);
    await controller.loadMore();
    expect(reader.calls, [('item-a', null)]);
    expect(activity.calls, 2);
    expect(controller.preview.single.primary.id, 'recent');
    expect(controller.complete, isTrue);
    expect(controller.error, isNull);
  });

  testWidgets('renders movement types, reason, signed values and balances', (
    tester,
  ) async {
    final reader = _Reader([
      WorkspaceMovementPage(
        movements: [
          movement('initial', InventoryMovementType.initialStock),
          movement('in', InventoryMovementType.stockIn, reason: 'Delivery'),
          movement('out', InventoryMovementType.stockOut),
        ],
      ),
    ]);
    await tester.pumpWidget(
      app(
        StockHistoryPage(
          activityReader: EmptyHistoryActivityReader(),
          item: item('item-a'),
          workspaceSession: session('cafe-a'),
          movementReader: reader,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('movement-initial')), findsOneWidget);
    expect(find.byKey(const ValueKey('movement-out')), findsOneWidget);
    expect(find.text('+2 kg'), findsOneWidget);
    expect(find.text('\u22122 kg'), findsOneWidget);
    final stockIn = find.byKey(const ValueKey('movement-in'));
    await tester.ensureVisible(stockIn);
    await tester.tap(
      find.descendant(of: stockIn, matching: find.text('Stock In')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Reason: Delivery'), findsOneWidget);
    expect(find.text('Previous stock: 3 kg'), findsOneWidget);
    expect(find.text('New balance: 5 kg'), findsOneWidget);
  });

  testWidgets('maps permission, unavailable and invalid-data states', (
    tester,
  ) async {
    final cases = {
      WorkspaceMovementFailure.permissionDenied: 'History unavailable',
      WorkspaceMovementFailure.unavailable:
          'Unable to load all history. Please retry.',
      WorkspaceMovementFailure.invalidData: 'History unavailable',
    };
    for (final entry in cases.entries) {
      await tester.pumpWidget(
        app(
          StockHistoryPage(
            activityReader: EmptyHistoryActivityReader(),
            item: item('item-a'),
            workspaceSession: session('cafe-a'),
            movementReader: _Reader([WorkspaceMovementException(entry.key)]),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(entry.value), findsOneWidget);
      expect(
        find.text('Retry'),
        entry.key == WorkspaceMovementFailure.unavailable
            ? findsOneWidget
            : findsNothing,
      );
      expect(find.byType(UnifiedItemHistoryRow), findsNothing);
    }
  });

  testWidgets('initial error can retry without changing scope', (tester) async {
    final reader = _Reader([
      const WorkspaceMovementException(WorkspaceMovementFailure.unavailable),
      WorkspaceMovementPage(
        movements: [movement('initial', InventoryMovementType.initialStock)],
      ),
    ]);
    await tester.pumpWidget(
      app(
        StockHistoryPage(
          activityReader: EmptyHistoryActivityReader(),
          item: item('item-a'),
          workspaceSession: session('cafe-a'),
          movementReader: reader,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Item registration'), findsOneWidget);
    expect(reader.calls.map((call) => call.$1), everyElement('item-a'));
  });

  testWidgets('load more appends unique records and reaches end', (
    tester,
  ) async {
    final next = await cursor();
    final reader = _Reader([
      WorkspaceMovementPage(
        movements: [movement('initial', InventoryMovementType.initialStock)],
        nextCursor: next,
      ),
      WorkspaceMovementPage(
        movements: [
          movement('initial', InventoryMovementType.initialStock),
          movement('in', InventoryMovementType.stockIn),
        ],
      ),
    ]);
    await tester.pumpWidget(
      app(
        StockHistoryPage(
          activityReader: EmptyHistoryActivityReader(),
          item: item('item-a'),
          workspaceSession: session('cafe-a'),
          movementReader: reader,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('movement-in')), findsOneWidget);
    expect(find.byKey(const ValueKey('movement-initial')), findsOneWidget);
    expect(find.text('Load More'), findsNothing);
    expect(find.text('More history may be available.'), findsNothing);
  });

  testWidgets('load-more failure preserves records and retries same cursor', (
    tester,
  ) async {
    final next = await cursor();
    final reader = _Reader([
      WorkspaceMovementPage(
        movements: [movement('initial', InventoryMovementType.initialStock)],
        nextCursor: next,
      ),
      const WorkspaceMovementException(WorkspaceMovementFailure.unavailable),
      WorkspaceMovementPage(
        movements: [movement('out', InventoryMovementType.stockOut)],
      ),
    ]);
    await tester.pumpWidget(
      app(
        StockHistoryPage(
          activityReader: EmptyHistoryActivityReader(),
          item: item('item-a'),
          workspaceSession: session('cafe-a'),
          movementReader: reader,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('movement-initial')), findsOneWidget);
    expect(
      find.text('Unable to load all history. Please retry.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('movement-out')), findsOneWidget);
    expect(reader.calls[1].$2, same(reader.calls[2].$2));
  });

  testWidgets('repeated scroll gestures start only one active request', (
    tester,
  ) async {
    final next = await cursor();
    final pending = Completer<WorkspaceMovementPage>();
    final reader = _Reader([
      WorkspaceMovementPage(
        movements: [movement('initial', InventoryMovementType.initialStock)],
        nextCursor: next,
      ),
      pending.future,
    ]);
    await tester.pumpWidget(
      app(
        StockHistoryPage(
          activityReader: EmptyHistoryActivityReader(),
          item: item('item-a'),
          workspaceSession: session('cafe-a'),
          movementReader: reader,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final loadMore = find.byType(ListView);
    await tester.drag(loadMore, const Offset(0, -600));
    await tester.pump();
    expect(reader.calls, hasLength(2));
    await tester.drag(loadMore, const Offset(0, -600));
    await tester.pump();
    expect(reader.calls, hasLength(2));
    pending.complete(const WorkspaceMovementPage(movements: []));
    await tester.pumpAndSettle();
  });

  testWidgets('disposing during a pending request is safe', (tester) async {
    final pending = Completer<WorkspaceMovementPage>();
    await tester.pumpWidget(
      app(
        StockHistoryPage(
          activityReader: EmptyHistoryActivityReader(),
          item: item('item-a'),
          workspaceSession: session('cafe-a'),
          movementReader: _Reader([pending.future]),
        ),
      ),
    );
    await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
    pending.complete(
      WorkspaceMovementPage(
        movements: [movement('stale', InventoryMovementType.stockIn)],
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('stale results cannot replace a changed item scope', (
    tester,
  ) async {
    final stale = Completer<WorkspaceMovementPage>();
    final reader = _Reader([
      stale.future,
      WorkspaceMovementPage(
        movements: [
          movement('new', InventoryMovementType.stockIn, itemId: 'item-b'),
        ],
      ),
    ]);
    const pageKey = ValueKey('history-page');
    await tester.pumpWidget(
      app(
        StockHistoryPage(
          activityReader: EmptyHistoryActivityReader(),
          key: pageKey,
          item: item('item-a'),
          workspaceSession: session('cafe-a'),
          movementReader: reader,
        ),
      ),
    );
    await tester.pumpWidget(
      app(
        StockHistoryPage(
          activityReader: EmptyHistoryActivityReader(),
          key: pageKey,
          item: item('item-b', name: 'Sugar'),
          workspaceSession: session('cafe-a'),
          movementReader: reader,
        ),
      ),
    );
    await tester.pumpAndSettle();
    stale.complete(
      WorkspaceMovementPage(
        movements: [movement('stale', InventoryMovementType.stockOut)],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Sugar'), findsOneWidget);
    expect(find.byKey(const ValueKey('movement-new')), findsOneWidget);
    expect(find.byKey(const ValueKey('movement-stale')), findsNothing);
    expect(reader.calls[1].$1, 'item-b');
  });

  testWidgets('stale results cannot replace a new session in the same cafe', (
    tester,
  ) async {
    final stale = Completer<WorkspaceMovementPage>();
    final reader = _Reader([
      stale.future,
      WorkspaceMovementPage(
        movements: [movement('current', InventoryMovementType.stockIn)],
      ),
    ]);
    const pageKey = ValueKey('history-session-page');
    await tester.pumpWidget(
      app(
        StockHistoryPage(
          activityReader: EmptyHistoryActivityReader(),
          key: pageKey,
          item: item('item-a'),
          workspaceSession: session('cafe-a'),
          movementReader: reader,
        ),
      ),
    );
    await tester.pumpWidget(
      app(
        StockHistoryPage(
          activityReader: EmptyHistoryActivityReader(),
          key: pageKey,
          item: item('item-a'),
          workspaceSession: session('cafe-a'),
          movementReader: reader,
        ),
      ),
    );
    await tester.pumpAndSettle();
    stale.complete(
      WorkspaceMovementPage(
        movements: [movement('stale', InventoryMovementType.stockOut)],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('movement-current')), findsOneWidget);
    expect(find.byKey(const ValueKey('movement-stale')), findsNothing);
    expect(reader.calls.map((call) => call.$1), everyElement('item-a'));
  });

  testWidgets('active item history works and archive navigation is absent', (
    tester,
  ) async {
    final workspace = session('cafe-a');
    final source = _InventorySource();
    final reader = _Reader([
      WorkspaceMovementPage(
        movements: [movement('listed', InventoryMovementType.stockIn)],
      ),
      WorkspaceMovementPage(
        movements: [movement('listed', InventoryMovementType.stockIn)],
      ),
      const WorkspaceMovementPage(movements: []),
    ]);
    await tester.pumpWidget(
      app(
        InventoryPage(
          workspaceSession: workspace,
          repository: WorkspaceInventoryRepository(
            session: workspace,
            dataSource: source,
          ),
          movementReader: reader,
          activityReader: EmptyHistoryActivityReader(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _openItemHistory(tester, 'Flour');
    expect(find.byKey(const ValueKey('movement-listed')), findsOneWidget);
    expect(
      tester
          .widget<StockHistoryPage>(find.byType(StockHistoryPage))
          .workspaceSession,
      same(workspace),
    );
    await _closeItemHistory(tester);
    expect(find.byTooltip('Archived Items'), findsNothing);
    expect(find.byKey(const ValueKey('open-archived-items')), findsNothing);
    expect(find.text('Archived Sugar'), findsNothing);
    expect(reader.calls, [('item-a', null), ('item-a', null)]);
    expect(source.paths, everyElement('cafes/cafe-a/inventory'));
  });

  testWidgets(
    'opening history after confirmed Stock Out fetches the movement',
    (tester) async {
      final workspace = session('cafe-a');
      final adjuster = _PolicyAdjuster();
      final reader = _Reader([
        const WorkspaceMovementPage(movements: []),
        const WorkspaceMovementPage(movements: []),
        const WorkspaceMovementPage(movements: []),
        WorkspaceMovementPage(
          movements: [movement('confirmed', InventoryMovementType.stockOut)],
        ),
        WorkspaceMovementPage(
          movements: [movement('confirmed', InventoryMovementType.stockOut)],
        ),
      ]);
      await tester.pumpWidget(
        app(
          InventoryPage(
            workspaceSession: workspace,
            repository: WorkspaceInventoryRepository(
              session: workspace,
              dataSource: _InventorySource(),
            ),
            stockAdjuster: adjuster,
            movementReader: reader,
            activityReader: EmptyHistoryActivityReader(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _openItemHistory(tester, 'Flour');
      expect(find.byKey(const ValueKey('stock-history-empty')), findsOneWidget);
      await _closeItemHistory(tester);
      await tester.tap(find.text('Flour'));
      await tester.pumpAndSettle();
      final stockOut = find.text('Stock Out');
      await tester.ensureVisible(stockOut);
      await tester.tap(stockOut);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('stock-quantity-field')),
        '2',
      );
      await tester.pump();
      final confirm = find.byKey(const ValueKey('stock-confirm-button'));
      await tester.ensureVisible(confirm);
      await tester.pump();

      expect(
        tester.widget<ElevatedButton>(confirm).onPressed,
        isNotNull,
        reason: 'Valid Stock Out must enable confirmation',
      );
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(adjuster.requests.single.itemId, 'item-a');
      expect(adjuster.requests.single.direction, StockDirection.stockOut);
      await _openItemHistory(tester, 'Flour');
      expect(reader.calls, List.filled(5, ('item-a', null)));
      expect(find.byKey(const ValueKey('movement-confirmed')), findsOneWidget);
    },
  );

  testWidgets('history discards a pending result when authority is suspended', (
    tester,
  ) async {
    final workspace = session('cafe-a');
    final pending = Completer<WorkspaceMovementPage>();
    await tester.pumpWidget(
      app(
        StockHistoryPage(
          activityReader: EmptyHistoryActivityReader(),
          item: item('item-a'),
          workspaceSession: workspace,
          movementReader: _Reader([pending.future]),
        ),
      ),
    );
    workspace.suspendAuthority();
    pending.complete(
      WorkspaceMovementPage(
        movements: [movement('hidden', InventoryMovementType.stockIn)],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('movement-hidden')), findsNothing);
    expect(
      find.text('Unable to load all history. Please retry.'),
      findsOneWidget,
    );
  });
}
