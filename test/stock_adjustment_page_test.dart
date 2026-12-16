import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:velora/core/theme/app_theme.dart';
import 'package:velora/models/cafe_workspace.dart';
import 'package:velora/models/inventory_item.dart';
import 'package:velora/repositories/workspace_inventory_repository.dart';
import 'package:velora/screens/inventory/stock/stock_adjustment_page.dart';
import 'package:velora/services/workspace_inventory_https_transport.dart'
    show
        HttpsWorkspaceInventory,
        InventoryHttpsFailure,
        InventoryHttpsStockException;
import 'package:velora/services/workspace_inventory_stock_service.dart';
import 'package:velora/services/workspace_session.dart';

import 'platform_journal_store_test.dart' as journal;
import 'workspace_inventory_https_transport_test.dart' as transport;

final session = WorkspaceSession.fromVerified(
  const CafeWorkspace(
    cafeId: 'verified-cafe',
    uid: 'staff-a',
    ownerUid: 'owner-a',
    role: CafeRole.staff,
  ),
);
InventoryItem item({int quantity = 4, int version = 1}) => InventoryItem(
  id: 'milk',
  name: 'Milk',
  category: 'Dairy',
  quantity: quantity,
  unit: 'L',
  expiryDate: DateTime(2030),
  imageUrl: '',
  createdAt: DateTime(2029),
  version: version,
);

class _Adjuster implements WorkspaceInventoryStockAdjuster {
  final List<Object> outcomes;
  final requests = <WorkspaceInventoryStockRequest>[];
  _Adjuster(this.outcomes);
  @override
  Future<WorkspaceInventoryStockResult> adjustStock(
    WorkspaceInventoryStockRequest request,
  ) async {
    requests.add(request);
    final outcome = outcomes.removeAt(0);
    if (outcome is Future<WorkspaceInventoryStockResult>) return outcome;
    if (outcome is WorkspaceInventoryStockResult) return outcome;
    throw outcome;
  }
}

class _Source implements WorkspaceInventoryDataSource {
  final InventoryItem latest;
  _Source(this.latest);
  @override
  Future<List<WorkspaceInventoryDocument>> readCollection(String path) async =>
      [
        WorkspaceInventoryDocument(
          id: latest.id,
          data: {
            'name': latest.name,
            'category': latest.category,
            'quantity': latest.quantity,
            'unit': latest.unit,
            'expiryDate': latest.expiryDate,
            'imageUrl': latest.imageUrl,
            'createdAt': latest.createdAt,
            'version': latest.version,
          },
        ),
      ];
  @override
  Stream<List<WorkspaceInventoryDocument>> watchCollection(String path) =>
      const Stream.empty();
}

Widget app(Widget child) => MaterialApp(theme: AppTheme.light, home: child);
const success = WorkspaceInventoryStockResult(
  itemId: 'milk',
  direction: StockDirection.stockIn,
  quantity: 2,
  resultingQuantity: 6,
  version: 2,
  adjusted: true,
);
Future<void> submit(WidgetTester tester, String value) async {
  final quantityField = find.byKey(const ValueKey('stock-quantity-field'));
  await tester.scrollUntilVisible(
    quantityField,
    -100,
    scrollable: find
        .descendant(
          of: find.byType(ListView).first,
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await tester.ensureVisible(quantityField);
  await tester.enterText(
    find.byKey(const ValueKey('stock-quantity-field')),
    value,
  );
  await tester.scrollUntilVisible(
    find.byKey(const ValueKey('stock-confirm-button')),
    100,
    scrollable: find
        .descendant(
          of: find.byType(ListView).first,
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await tester.ensureVisible(
    find.byKey(const ValueKey('stock-confirm-button')),
  );
  await tester.pump();
  final buttonFinder = find.byKey(const ValueKey('stock-confirm-button'));
  final button = tester.widget<ElevatedButton>(buttonFinder);
  expect(button.onPressed, isNotNull);
  expect(buttonFinder.hitTestable(), findsOneWidget);
  await tester.tap(buttonFinder);
}

Future<void> dismissFeedback(WidgetTester tester) async {
  tester
      .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
      .clearSnackBars();
  await tester.pumpAndSettle();
}

void main() {
  for (final type in StockAdjustmentType.values) {
    testWidgets('${type.name} requires an explicitly injected adjuster', (
      tester,
    ) async {
      var keys = 0;
      await tester.pumpWidget(
        app(
          StockAdjustmentPage(
            item: item(),
            type: type,
            workspaceSession: session,
            idempotencyKeyFactory: () {
              keys++;
              return 'missing-adjuster-key';
            },
          ),
        ),
      );
      final confirm = find.byKey(const ValueKey('stock-confirm-button'));
      await tester.enterText(
        find.byKey(const ValueKey('stock-quantity-field')),
        '2',
      );
      await tester.ensureVisible(confirm);
      await tester.pump();
      expect(find.text('Stock adjustment is unavailable.'), findsOneWidget);
      expect(tester.widget<ElevatedButton>(confirm).onPressed, isNull);
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(keys, 0);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('validates limit and previews exact-zero stock out', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(
        StockOutPage(
          item: item(),
          workspaceSession: session,
          adjuster: _Adjuster(const []),
        ),
      ),
    );
    await tester.enterText(
      find.byKey(const ValueKey('stock-quantity-field')),
      '5',
    );
    await tester.pump();
    expect(
      find.text('Quantity cannot exceed available stock.'),
      findsOneWidget,
    );
    await tester.enterText(
      find.byKey(const ValueKey('stock-quantity-field')),
      '1.5',
    );
    await tester.pump();
    expect(
      find.text('This quantity requires fractional stock support.'),
      findsNothing,
    );
    expect(
      tester
          .widget<ElevatedButton>(
            find.byKey(const ValueKey('stock-confirm-button')),
          )
          .onPressed,
      isNotNull,
    );
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('stock-result-preview')))
          .data,
      '2.5 L',
    );
    await tester.enterText(
      find.byKey(const ValueKey('stock-quantity-field')),
      '4',
    );
    await tester.pump();
    final preview = find.byKey(const ValueKey('stock-result-preview'));
    await tester.scrollUntilVisible(
      preview,
      100,
      scrollable: find
          .descendant(
            of: find.byType(ListView).first,
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(tester.widget<Text>(preview).data, '0 L');
    expect(find.text('Remaining stock'), findsOneWidget);
  });

  testWidgets('missing verified session fails closed', (tester) async {
    final adjuster = _Adjuster(const []);
    await tester.pumpWidget(app(StockInPage(item: item(), adjuster: adjuster)));
    await submit(tester, '2');
    await tester.pump();
    expect(find.text('A verified workspace item is required.'), findsOneWidget);
    expect(adjuster.requests, isEmpty);
  });

  testWidgets('success blocks double tap and sends snapshot version', (
    tester,
  ) async {
    final pending = Completer<WorkspaceInventoryStockResult>();
    final adjuster = _Adjuster([pending.future]);
    await tester.pumpWidget(
      app(
        StockInPage(
          item: item(),
          workspaceSession: session,
          adjuster: adjuster,
          idempotencyKeyFactory: () => 'fixed-stock-key-001',
        ),
      ),
    );
    expect(find.text('Current stock: 4 L'), findsOneWidget);
    await submit(tester, '2');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('stock-confirm-button')));
    expect(adjuster.requests, hasLength(1));
    expect(adjuster.requests.single.toCallableData(), {
      'idempotencyKey': 'fixed-stock-key-001',
      'itemId': 'milk',
      'direction': 'in',
      'quantity': 2,
      'expectedVersion': 1,
    });
    pending.complete(success);
    await tester.pumpAndSettle();
  });

  testWidgets('stock out sends the direction and snapshot to the adjuster', (
    tester,
  ) async {
    final adjuster = _Adjuster([
      const WorkspaceInventoryStockResult(
        itemId: 'milk',
        direction: StockDirection.stockOut,
        quantity: 4,
        resultingQuantity: 0,
        version: 8,
        adjusted: true,
      ),
    ]);
    await tester.pumpWidget(
      app(
        StockOutPage(
          item: item(version: 7),
          workspaceSession: session,
          adjuster: adjuster,
          idempotencyKeyFactory: () => 'fixed-stock-out-key',
        ),
      ),
    );
    final reason = find.byKey(const ValueKey('stock-reason-field'));
    await tester.scrollUntilVisible(
      reason,
      100,
      scrollable: find
          .descendant(
            of: find.byType(ListView).first,
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.ensureVisible(reason);
    await tester.tap(reason);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Damaged').last);
    await tester.pumpAndSettle();
    await submit(tester, '4');
    await tester.pumpAndSettle();
    expect(adjuster.requests.single.toCallableData(), {
      'idempotencyKey': 'fixed-stock-out-key',
      'itemId': 'milk',
      'direction': 'out',
      'quantity': 4,
      'expectedVersion': 7,
      'reason': 'Damaged',
    });
  });

  testWidgets('default runtime key generation reaches the injected adjuster', (
    tester,
  ) async {
    final adjuster = _Adjuster([success]);
    await tester.pumpWidget(
      app(
        StockInPage(
          item: item(),
          workspaceSession: session,
          adjuster: adjuster,
        ),
      ),
    );

    await submit(tester, '3');
    await tester.pumpAndSettle();

    expect(adjuster.requests, hasLength(1));
    expect(
      adjuster.requests.single.idempotencyKey.length,
      inInclusiveRange(16, 128),
    );
    expect(adjuster.requests.single.quantity, 3);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'unexpected pre-call failure restores button and shows feedback',
    (tester) async {
      final adjuster = _Adjuster(const []);
      await tester.pumpWidget(
        app(
          StockInPage(
            item: item(),
            workspaceSession: session,
            adjuster: adjuster,
            idempotencyKeyFactory: () => throw StateError('key failure'),
          ),
        ),
      );

      await submit(tester, '2');
      await tester.pump();

      expect(
        find.text('Unable to start the stock adjustment. Please try again.'),
        findsOneWidget,
      );
      expect(adjuster.requests, isEmpty);
      final button = tester.widget<ElevatedButton>(
        find.byKey(const ValueKey('stock-confirm-button')),
      );
      expect(button.onPressed, isNotNull);
    },
  );

  testWidgets('retry keeps key while changed quantity rotates key', (
    tester,
  ) async {
    var index = 0;
    final adjuster = _Adjuster([
      const WorkspaceInventoryStockException(
        WorkspaceInventoryStockFailure.unavailable,
      ),
      const WorkspaceInventoryStockException(
        WorkspaceInventoryStockFailure.unavailable,
      ),
      success,
    ]);
    await tester.pumpWidget(
      app(
        StockInPage(
          item: item(),
          workspaceSession: session,
          adjuster: adjuster,
          idempotencyKeyFactory: () => 'stock-key-${++index}'.padRight(16, '0'),
        ),
      ),
    );
    await submit(tester, '2');
    await tester.pumpAndSettle();
    expect(adjuster.requests, hasLength(1));
    final first = adjuster.requests.single;
    await dismissFeedback(tester);

    await submit(tester, '2');
    await tester.pumpAndSettle();
    expect(adjuster.requests, hasLength(2));
    final retry = adjuster.requests[1];
    expect(retry.idempotencyKey, first.idempotencyKey);
    expect(retry.fingerprint, first.fingerprint);
    await dismissFeedback(tester);

    await submit(tester, '3');
    await tester.pumpAndSettle();
    expect(adjuster.requests, hasLength(3));
    final changed = adjuster.requests[2];
    expect(changed.idempotencyKey, isNot(retry.idempotencyKey));
    expect(changed.quantity, 3);
    expect(changed.fingerprint, isNot(retry.fingerprint));
  });

  testWidgets('typed unknown result is distinct from credential rejection', (
    tester,
  ) async {
    final adjuster = _Adjuster([
      InventoryHttpsStockException(
        WorkspaceInventoryStockFailure.unauthenticated,
        const InventoryHttpsFailure('unauthenticated', outcomeUnknown: false),
      ),
      InventoryHttpsStockException(
        WorkspaceInventoryStockFailure.unavailable,
        const InventoryHttpsFailure('unavailable', outcomeUnknown: true),
      ),
      success,
    ]);
    var keys = 0;
    await tester.pumpWidget(
      app(
        StockInPage(
          item: item(),
          workspaceSession: session,
          adjuster: adjuster,
          idempotencyKeyFactory: () => 'stock-outcome-key-${++keys}',
        ),
      ),
    );
    await submit(tester, '2');
    await tester.pumpAndSettle();
    expect(find.text('Please log in again.'), findsOneWidget);
    expect(adjuster.requests, hasLength(1));
    await dismissFeedback(tester);

    await submit(tester, '2');
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Could not confirm the result. Review the original stock adjustment before submitting another.',
      ),
      findsOneWidget,
    );
    expect(adjuster.requests, hasLength(2));
    expect(
      find.byKey(const ValueKey('reload-latest-stock-item')),
      findsNothing,
    );
    await dismissFeedback(tester);

    await submit(tester, '2');
    await tester.pumpAndSettle();
    expect(adjuster.requests, hasLength(3));
    expect(
      adjuster.requests.map((request) => request.idempotencyKey),
      everyElement('stock-outcome-key-1'),
    );
    expect(keys, 1);
  });

  testWidgets('guarded unknown result locks the form and offers recovery', (
    tester,
  ) async {
    final fixture = transport.Fixture()
      ..current = transport.snapshot(
        session,
        uid: session.uid,
        project: HttpsWorkspaceInventory.realProject,
      )
      ..client = transport.FakeClient(
        (_) async => throw http.ClientException('synthetic lost response'),
      );
    addTearDown(fixture.close);
    final adapter = fixture.realAdapter(
      journal.store(journal.FakeTransactionalJournalEngine()),
    );
    await tester.pumpWidget(
      app(
        StockInPage(item: item(), workspaceSession: session, adjuster: adapter),
      ),
    );
    await submit(tester, '2');
    await tester.pumpAndSettle();
    expect(fixture.client.requests, hasLength(1));
    expect(
      find.text(
        'Confirmation pending. Reconnect and check Inventory before trying again.',
      ),
      findsOneWidget,
    );
    expect(
      tester
          .widget<ElevatedButton>(
            find.byKey(const ValueKey('stock-confirm-button')),
          )
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('stock-quantity-field')))
          .enabled,
      isFalse,
    );
    expect(find.text('Stock In completed successfully.'), findsNothing);
  });

  testWidgets('stale result requires explicit scoped reload', (tester) async {
    final latest = item(quantity: 8, version: 2);
    final repository = WorkspaceInventoryRepository(
      session: session,
      dataSource: _Source(latest),
    );
    final adjuster = _Adjuster([
      const WorkspaceInventoryStockException(
        WorkspaceInventoryStockFailure.stale,
      ),
      const WorkspaceInventoryStockResult(
        itemId: 'milk',
        direction: StockDirection.stockIn,
        quantity: 2,
        resultingQuantity: 10,
        version: 3,
        adjusted: true,
      ),
    ]);
    var keyCount = 0;
    await tester.pumpWidget(
      app(
        StockInPage(
          item: item(),
          workspaceSession: session,
          adjuster: adjuster,
          repository: repository,
          idempotencyKeyFactory: () => 'reload-stock-key-${++keyCount}',
        ),
      ),
    );
    await submit(tester, '2');
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('reload-latest-stock-item')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('reload-latest-stock-item')));
    await tester.pumpAndSettle();
    expect(find.text('Current stock: 8 L'), findsOneWidget);
    expect(find.text('Version 2'), findsNothing);
    expect(adjuster.requests, hasLength(1));
    expect(adjuster.requests.single.expectedVersion, 1);

    // Reload must not automatically redispatch the original request.
    expect(
      find.byKey(const ValueKey('reload-latest-stock-item')),
      findsNothing,
    );

    await dismissFeedback(tester);
    await submit(tester, '2');
    await tester.pumpAndSettle();

    expect(adjuster.requests, hasLength(2));
    expect(adjuster.requests.last.expectedVersion, 2);
    expect(adjuster.requests.last.itemId, 'milk');
    expect(adjuster.requests.last.quantity, 2);
    expect(adjuster.requests.last.direction, StockDirection.stockIn);
    expect(
      adjuster.requests.last.idempotencyKey,
      isNot(adjuster.requests.first.idempotencyKey),
    );
  });

  testWidgets('compatible ml input sends exact whole litres', (tester) async {
    final adjuster = _Adjuster([
      const WorkspaceInventoryStockResult(
        itemId: 'milk',
        direction: StockDirection.stockOut,
        quantity: 1,
        resultingQuantity: 3,
        version: 2,
        adjusted: true,
      ),
    ]);

    await tester.pumpWidget(
      app(
        StockOutPage(
          item: item(),
          workspaceSession: session,
          adjuster: adjuster,
          idempotencyKeyFactory: () => 'converted-stock-key-001',
        ),
      ),
    );

    await tester.tap(find.widgetWithText(ChoiceChip, 'ml'));
    await tester.pump();

    await tester.enterText(
      find.byKey(const ValueKey('stock-quantity-field')),
      '1000',
    );
    await tester.pump();

    expect(find.text('1000 ml = 1 L'), findsOneWidget);

    final preview = find.byKey(const ValueKey('stock-result-preview'));
    await tester.scrollUntilVisible(
      preview,
      100,
      scrollable: find
          .descendant(
            of: find.byType(ListView).first,
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(tester.widget<Text>(preview).data, '3 L');

    await submit(tester, '1000');
    await tester.pumpAndSettle();

    expect(adjuster.requests, hasLength(1));
    expect(adjuster.requests.single.quantity, 1);
    expect(adjuster.requests.single.itemId, 'milk');
    expect(adjuster.requests.single.expectedVersion, 1);
    expect(adjuster.requests.single.direction, StockDirection.stockOut);
    expect(
      adjuster.requests.single.toCallableData()['reason'],
      'Food preparation',
    );
  });

  testWidgets('fractional litre stock out submits exact millilitres', (
    tester,
  ) async {
    final adjuster = _Adjuster([
      const WorkspaceInventoryStockResult(
        itemId: 'milk',
        direction: StockDirection.stockOut,
        quantity: 250,
        resultingQuantity: 3750,
        version: 2,
        adjusted: true,
      ),
    ]);

    await tester.pumpWidget(
      app(
        StockOutPage(
          item: item(),
          workspaceSession: session,
          adjuster: adjuster,
        ),
      ),
    );

    await tester.tap(find.widgetWithText(ChoiceChip, 'ml'));
    await tester.pump();
    await tester.enterText(
      find.byKey(const ValueKey('stock-quantity-field')),
      '250',
    );
    await tester.pump();

    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('stock-result-preview')))
          .data,
      '3.75 L',
    );

    final confirm = find.byKey(const ValueKey('stock-confirm-button'));
    await tester.ensureVisible(confirm);
    await tester.pump();

    expect(tester.widget<ElevatedButton>(confirm).onPressed, isNotNull);
    await tester.tap(confirm);
    await tester.pumpAndSettle();

    expect(adjuster.requests, hasLength(1));
    expect(adjuster.requests.single.quantity, 250);
    expect(adjuster.requests.single.movementUnit, 'ml');
    expect(tester.takeException(), isNull);
  });

  testWidgets('zero stock disables Stock Out without dispatch', (tester) async {
    final adjuster = _Adjuster([]);

    await tester.pumpWidget(
      app(
        StockOutPage(
          item: item(quantity: 0),
          workspaceSession: session,
          adjuster: adjuster,
        ),
      ),
    );

    final confirm = find.byKey(const ValueKey('stock-confirm-button'));

    await tester.scrollUntilVisible(
      confirm,
      120,
      scrollable: find
          .descendant(
            of: find.byType(ListView).first,
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pump();

    expect(tester.widget<ElevatedButton>(confirm).onPressed, isNull);
    expect(adjuster.requests, isEmpty);
  });

  testWidgets('Stock In replenishes zero stock without reason input', (
    tester,
  ) async {
    final adjuster = _Adjuster([
      const WorkspaceInventoryStockResult(
        itemId: 'milk',
        direction: StockDirection.stockIn,
        quantity: 2,
        resultingQuantity: 2,
        version: 2,
        adjusted: true,
      ),
    ]);

    await tester.pumpWidget(
      app(
        StockInPage(
          item: item(quantity: 0),
          workspaceSession: session,
          adjuster: adjuster,
        ),
      ),
    );

    expect(find.byKey(const ValueKey('stock-reason-field')), findsNothing);

    await submit(tester, '2');
    await tester.pumpAndSettle();

    expect(adjuster.requests, hasLength(1));
    expect(adjuster.requests.single.quantity, 2);
    expect(adjuster.requests.single.direction, StockDirection.stockIn);
    expect(adjuster.requests.single.reason, '');
    expect(
      adjuster.requests.single.toCallableData().containsKey('reason'),
      isFalse,
    );
  });

  const normalizedCases = [
    ('g', 'kg', '0.5', 500, 1500, true),
    ('g', 'kg', '0.25', 250, 1500, false),
    ('ml', 'L', '0.5', 500, 1500, true),
    ('ml', 'L', '0.25', 250, 1500, false),
    ('g', 'kg', '1.5', 1500, 1500, false),
    ('ml', 'L', '1.5', 1500, 1500, false),
  ];

  for (final entry in normalizedCases) {
    testWidgets('normalized stock supports exact fractional '
        '${entry.$3} ${entry.$2} in=${entry.$6}', (tester) async {
      final direction = entry.$6
          ? StockDirection.stockIn
          : StockDirection.stockOut;

      final remaining = entry.$6 ? entry.$5 + entry.$4 : entry.$5 - entry.$4;

      final adjuster = _Adjuster([
        WorkspaceInventoryStockResult(
          itemId: 'milk',
          direction: direction,
          quantity: entry.$4,
          resultingQuantity: remaining,
          version: 2,
          adjusted: true,
        ),
      ]);

      final original = item(quantity: entry.$5);

      final normalized = InventoryItem(
        id: original.id,
        name: original.name,
        category: original.category,
        quantity: original.quantity,
        unit: entry.$1,
        expiryDate: original.expiryDate,
        imageUrl: original.imageUrl,
        createdAt: original.createdAt,
        version: original.version,
      );

      await tester.pumpWidget(
        app(
          entry.$6
              ? StockInPage(
                  item: normalized,
                  workspaceSession: session,
                  adjuster: adjuster,
                  idempotencyKeyFactory: () => 'normalized-stock-in-key',
                )
              : StockOutPage(
                  item: normalized,
                  workspaceSession: session,
                  adjuster: adjuster,
                  idempotencyKeyFactory: () => 'normalized-stock-out-key',
                ),
        ),
      );

      final chip = find.widgetWithText(ChoiceChip, entry.$2);

      await tester.ensureVisible(chip);
      await tester.tap(chip);
      await tester.pump();

      final field = find.byKey(const ValueKey('stock-quantity-field'));

      await tester.ensureVisible(field);
      await tester.enterText(field, entry.$3);
      await tester.pump();

      expect(
        find.text(
          '${entry.$3} ${entry.$2} = '
          '${entry.$4} ${entry.$1}',
        ),
        findsOneWidget,
      );

      final preview = find.byKey(const ValueKey('stock-result-preview'));

      await tester.scrollUntilVisible(
        preview,
        100,
        scrollable: find
            .descendant(
              of: find.byType(ListView).first,
              matching: find.byType(Scrollable),
            )
            .first,
      );

      final expectedBalance = switch ((remaining, entry.$1)) {
        (2000, 'g') => '2 kg',
        (1250, 'g') => '1.25 kg',
        (2000, 'ml') => '2 L',
        (1250, 'ml') => '1.25 L',
        _ => '$remaining ${entry.$1}',
      };

      expect(tester.widget<Text>(preview).data, expectedBalance);

      await submit(tester, entry.$3);
      await tester.pumpAndSettle();

      final request = adjuster.requests.single;

      expect(request.itemId, normalized.id);
      expect(request.quantity, entry.$4);
      expect(request.direction, direction);
      expect(request.expectedVersion, normalized.version);
    });
  }
}
