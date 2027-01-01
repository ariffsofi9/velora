import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:velora/services/business_insights_service.dart';
import 'platform_journal_store_test.dart' as journal;
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:velora/core/theme/app_theme.dart';
import 'package:velora/models/cafe_workspace.dart';
import 'package:velora/models/inventory_item.dart';
import 'package:velora/models/workspace_activity.dart';
import 'package:velora/repositories/workspace_activity_repository.dart';
import 'package:velora/screens/activity/activity_page.dart';
import 'package:velora/screens/inventory/item_details_page.dart';
import 'package:velora/screens/inventory/stock/stock_history_page.dart';
import 'package:velora/screens/home/widgets_home/recent_activity_card.dart';
import 'package:velora/services/workspace_session.dart';
import 'item_history_test_reader.dart';

WorkspaceSession _session(String cafeId) => WorkspaceSession.fromVerified(
  CafeWorkspace(
    cafeId: cafeId,
    uid: 'staff-a',
    ownerUid: 'owner-a',
    role: CafeRole.staff,
  ),
);

WorkspaceActivity _activity(
  String id, {
  WorkspaceActivityType type = WorkspaceActivityType.inventoryCreated,
  String cafeId = 'cafe-a',
  String direction = 'out',
  String itemId = 'item-a',
  String? itemName,
  bool baseVolume = false,
}) => WorkspaceActivity(
  id: id,
  cafeId: cafeId,
  itemId: itemId,
  actorUid: 'staff-a',
  type: type,
  createdAt: DateTime.utc(2030, 1, 2, 3, 4),
  itemName:
      itemName ??
      (type == WorkspaceActivityType.inventoryCreated ? 'Milk' : null),
  quantity: type == WorkspaceActivityType.inventoryUpdated
      ? null
      : (baseVolume ? 2000 : 2),
  unit: type == WorkspaceActivityType.inventoryUpdated
      ? null
      : (baseVolume ? 'ml' : 'L'),
  direction: type == WorkspaceActivityType.inventoryStockAdjusted
      ? direction
      : null,
  previousQuantity: type == WorkspaceActivityType.inventoryStockAdjusted
      ? (baseVolume ? 5000 : 5)
      : null,
  resultingQuantity: type == WorkspaceActivityType.inventoryStockAdjusted
      ? (direction == 'in' ? 7 : 3) * (baseVolume ? 1000 : 1)
      : null,
  changedFields: type == WorkspaceActivityType.inventoryUpdated
      ? const ['name']
      : const [],
  updated: type == WorkspaceActivityType.inventoryUpdated ? true : null,
  reason: null,
);

class _Reader implements WorkspaceActivityReader {
  final List<Object> outcomes;
  int calls = 0;
  _Reader(this.outcomes);

  @override
  Future<WorkspaceActivityPage> getActivities({
    WorkspaceActivityCursor? cursor,
  }) async {
    calls++;
    final outcome = outcomes.removeAt(0);
    if (outcome is Future<WorkspaceActivityPage>) return outcome;
    if (outcome is WorkspaceActivityPage) return outcome;
    throw outcome;
  }
}

class _CursorSource implements WorkspaceActivityDataSource {
  final bool sparseItems;
  final positions = <Object?>[];

  _CursorSource({this.sparseItems = false});

  @override
  Future<List<WorkspaceActivityDocument>> fetchPage({
    required String path,
    required int limit,
    required bool descending,
    Object? startAfter,
  }) async {
    expect(path, 'cafes/cafe-a/activities');
    expect(descending, isTrue);
    positions.add(startAfter);
    final start = (startAfter as int? ?? -1) + 1;
    return [
      for (
        var index = start;
        index < start + limit && index < (sparseItems ? 43 : 20);
        index++
      )
        WorkspaceActivityDocument(
          id: sparseItems ? 'event-$index' : 'page-$index',
          cursorToken: index,
          data: {
            'cafeId': 'cafe-a',
            'itemId': sparseItems && index != 40 && index != 42
                ? 'item-b'
                : 'item-a',
            'actorUid': 'staff-a',
            'type': 'inventory_created',
            'itemName': 'Item $index',
            'quantity': index,
            'unit': 'pcs',
            'requestHash': 'request-$index',
            'schemaVersion': 1,
            'createdAt': DateTime.utc(2030).subtract(Duration(minutes: index)),
          },
        ),
    ];
  }
}

Widget _app(Widget home) => MaterialApp(theme: AppTheme.light, home: home);

void main() {
  for (final (owner, replaceWorkspace) in [(true, false), (true, true), (false, false)]) {
    testWidgets('Unified activity sale sheet owner=$owner replacement=$replaceWorkspace', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = owner ? const Size(393, 852) : const Size(1024, 900);
      addTearDown(tester.view.reset);
      final session = WorkspaceSession.fromVerified(CafeWorkspace(
        cafeId: 'cafe-a', uid: owner ? 'owner-a' : 'staff-a', ownerUid: 'owner-a',
        role: owner ? CafeRole.owner : CafeRole.staff,
      ));
      addTearDown(session.dispose);
      final id = List.filled(64, 'a').join();
      var reversed = false;
      final calls = <String>[];
      final client = MockClient((request) async {
        final path = request.url.path;
        calls.add(path);
        final body = jsonDecode(request.body) as Map;
        final sale = <String, Object?>{
          'eventId': id, 'menuId': 'rice', 'menuName': 'Recorded Rice',
          'type': 'sale', 'quantity': 2, 'unitPriceSen': 750, 'revenueSen': 1500,
          'unitCostSen': owner ? 100 : null, 'grossProfitSen': owner ? 1300 : null,
          'businessDate': '2026-12-31', 'createdAt': '2031-01-01T00:00:00.000000000Z',
          if (owner && !reversed) 'canReverse': true,
          'linkedDeductions': [{'activityId': 'unused', 'itemId': 'rice', 'quantity': 80, 'unit': 'g'}],
        };
        Map<String, Object?> result;
        if (path == '/sales/correct') {
          expect(body['originalEventId'], id);
          expect(body['reason'], 'Wrong sale');
          reversed = true;
          result = {'schemaVersion': 1};
        } else if (path == '/sales/status') {
          expect(body['operation'], 'correct');
          result = {'schemaVersion': 1, 'status': 'committed', 'result': {
            ...sale, 'schemaVersion': 1, 'eventId': List.filled(64, 'b').join(),
            'type': 'reversal', 'originalEventId': id, 'quantity': -2,
            'revenueSen': -1500, 'grossProfitSen': -1300, 'replayed': true,
            'savedRecipeId': null, 'photoId': null,
          }};
        } else {
          expect(path, '/sales/activity');
          result = {'schemaVersion': 1, 'cafeId': session.cafeId,
            'activities': [sale], 'nextCursor': null};
        }
        return http.Response(jsonEncode(result), 200, headers: {'content-type': 'application/json'});
      });
      addTearDown(client.close);
      final sales = BusinessInsightsService(workspace: session, currentWorkspace: () => session,
        transport: BusinessInsightsTransport(origin: Uri.https('fixture.invalid'), client: client,
          freshToken: () async => 'fixture', requireCurrent: () {}));
      final reader = UnifiedWorkspaceActivityReader(
        WorkspaceActivityRepository(session: session, dataSource: _CursorSource()),
        sales,
      );
      final activeWorkspace = ValueNotifier(session);
      addTearDown(activeWorkspace.dispose);
      final replacement = _session('other-cafe');
      addTearDown(replacement.dispose);
      await tester.pumpWidget(MaterialApp(
        locale: Locale(owner ? 'en' : 'ms'), supportedLocales: const [Locale('en'), Locale('ms')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: owner ? AppTheme.light : AppTheme.dark,
        home: ValueListenableBuilder<WorkspaceSession>(
          valueListenable: activeWorkspace,
          builder: (_, active, _) => ActivityPage(
            workspaceSession: active,
            activityReader: identical(active, session) ? reader : _Reader([
              const WorkspaceActivityPage(activities: []),
            ]),
          salesCoordinator: BusinessSalesCoordinator(service: sales,
            journal: BusinessSalesJournal(store: journal.store(journal.FakeTransactionalJournalEngine()),
              projectId: 'fixture', workspace: session)))),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, owner ? 'Inventory' : 'Inventori'));
      await tester.pumpAndSettle();
      expect(find.text('Recorded Rice'), findsNothing);
      await tester.tap(find.widgetWithText(ChoiceChip, owner ? 'Sales' : 'Jualan'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Recorded Rice'));
      await tester.pumpAndSettle();
      expect(find.text('rice: 80 g'), findsOneWidget);
      expect(find.text('Gross profit: RM 13.00'), owner ? findsOneWidget : findsNothing);
      expect(find.byType(PopupMenuButton<bool>), owner ? findsOneWidget : findsNothing);
      if (replaceWorkspace) {
        activeWorkspace.value = replacement;
        await tester.pumpAndSettle();
        expect(find.text('Gross profit: RM 13.00'), findsNothing);
        expect(find.text('Recorded Rice'), findsNothing);
        expect(find.byType(PopupMenuButton<bool>), findsNothing);
      } else if (owner) {
        await tester.tap(find.byType(PopupMenuButton<bool>));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Reverse Sale'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextFormField), 'Wrong sale');
        await tester.tap(find.widgetWithText(FilledButton, 'Reverse sale'));
        await tester.pumpAndSettle();
        expect(calls, ['/sales/activity', '/sales/correct', '/sales/status', '/sales/activity']);
        await tester.tap(find.text('Recorded Rice'));
        await tester.pumpAndSettle();
        expect(find.byType(PopupMenuButton<bool>), findsNothing);
        expect(find.text('Gross profit: RM 13.00'), findsOneWidget);
        session.invalidate();
        await tester.pumpAndSettle();
        expect(find.text('Gross profit: RM 13.00'), findsNothing);
        expect(find.text('Recorded Rice'), findsNothing);
        expect(find.byType(PopupMenuButton<bool>), findsNothing);
      } else {
        expect(calls, ['/sales/activity']);
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Global Activity and Item History use the Malay removal label', (
    tester,
  ) async {
    final session = _session('cafe-a');
    final removed = _activity(
      'removed',
      type: WorkspaceActivityType.inventoryArchived,
      itemName: 'Oat Milk',
    );
    final page = WorkspaceActivityPage(activities: [removed]);
    Widget malayApp(Widget home) => MaterialApp(
      locale: const Locale('ms'),
      supportedLocales: const [Locale('en'), Locale('ms')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: AppTheme.light,
      home: home,
    );

    await tester.pumpWidget(
      malayApp(
        ActivityPage(
          workspaceSession: session,
          activityReader: _Reader([page]),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Item Dialih Keluar'), findsOneWidget);
    expect(find.byIcon(Icons.delete_outline), findsOneWidget);
    await tester.tap(find.text('Oat Milk'));
    await tester.pumpAndSettle();
    expect(find.text('Dialih keluar daripada inventori aktif'), findsOneWidget);

    await tester.pumpWidget(
      malayApp(
        StockHistoryPage(
          workspaceSession: session,
          activityReader: _Reader([page]),
          movementReader: EmptyHistoryMovementReader(),
          item: InventoryItem(
            id: 'item-a',
            name: 'Oat Milk',
            category: 'Dairy',
            quantity: 0,
            unit: 'L',
            expiryDate: DateTime.utc(2030),
            imageUrl: '',
            createdAt: DateTime.utc(2029),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Oat Milk'), findsOneWidget);
    expect(find.text('Item Dialih Keluar'), findsOneWidget);
    expect(find.byIcon(Icons.delete_outline), findsOneWidget);
  });

  testWidgets(
    'Activity reopens the confirmed page while the session is offline',
    (tester) async {
      final session = _session('cafe-a');
      final source = _CursorSource();
      final repository = WorkspaceActivityRepository(
        session: session,
        dataSource: source,
      );
      await repository.getActivities();
      session.suspendAuthority();
      await tester.pumpWidget(
        _app(
          ActivityPage(workspaceSession: session, activityReader: repository),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Item 0'), findsWidgets);
      expect(source.positions, [null]);
    },
  );
  testWidgets('Item Details opens unified history for the exact item ID', (
    tester,
  ) async {
    final workspace = _session('cafe-a');
    final page = WorkspaceActivityPage(
      activities: [
        _activity('other-milk', itemId: 'item-b'),
        _activity('selected-milk'),
        _activity('selected-milk'),
      ],
    );
    final reader = _Reader([page, page]);
    final item = InventoryItem(
      id: 'item-a',
      name: 'Renamed Milk',
      category: 'Dairy',
      quantity: 2,
      unit: 'L',
      expiryDate: DateTime.utc(2030),
      imageUrl: '',
      createdAt: DateTime.utc(2029),
    );
    await tester.pumpWidget(
      _app(
        ItemDetailsPage(
          item: item,
          workspaceSession: workspace,
          activityReader: reader,
          movementReader: EmptyHistoryMovementReader(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('open-item-activity')), findsNothing);
    expect(
      find.byKey(const ValueKey('preview-activity:selected-milk')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('preview-activity:other-milk')),
      findsNothing,
    );
    final action = find.byKey(const ValueKey('open-stock-history'));
    await tester.scrollUntilVisible(action, 150);
    await tester.tap(action);
    await tester.pumpAndSettle();
    final feed = tester.widget<StockHistoryPage>(find.byType(StockHistoryPage));
    expect(feed.workspaceSession, same(workspace));
    expect(feed.item.id, 'item-a');
    expect(find.text('Renamed Milk'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('activity-selected-milk')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('activity-other-milk')), findsNothing);
    expect(find.byType(ChoiceChip), findsNWidgets(4));
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(ItemDetailsPage), findsOneWidget);
    expect(find.byKey(const ValueKey('open-stock-history')), findsOneWidget);
  });

  testWidgets(
    'item scope keeps the workspace cursor across nonmatching pages',
    (tester) async {
      final workspace = _session('cafe-a');
      final source = _CursorSource(sparseItems: true);
      await tester.pumpWidget(
        _app(
          ActivityPage(
            workspaceSession: workspace,
            activityReader: WorkspaceActivityRepository(
              session: workspace,
              dataSource: source,
            ),
            item: (id: 'item-a', name: 'Milk'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (var page = 0; page < 2; page++) {
        expect(
          find.text('No matching activity in the pages loaded so far.'),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('activity-empty')), findsNothing);
        await tester.drag(find.byType(Scrollable), const Offset(0, -1600));
        await tester.pumpAndSettle();
      }
      expect(source.positions, [null, 19, 39]);
      final newer = find.byKey(const ValueKey('activity-event-40'));
      final older = find.byKey(const ValueKey('activity-event-42'));
      expect(newer, findsOneWidget);
      expect(older, findsOneWidget);
      expect(
        tester.getTopLeft(newer).dy,
        lessThan(tester.getTopLeft(older).dy),
      );
      expect(find.byKey(const ValueKey('activity-event-41')), findsNothing);
      expect(find.byKey(const ValueKey('activity-load-more')), findsNothing);
    },
  );

  testWidgets('changing item scope discards a pending page', (tester) async {
    final workspace = _session('cafe-a');
    final pending = Completer<WorkspaceActivityPage>();
    final reader = _Reader([
      pending.future,
      const WorkspaceActivityPage(activities: []),
    ]);
    Future<void> show(String id) => tester.pumpWidget(
      _app(
        ActivityPage(
          workspaceSession: workspace,
          activityReader: reader,
          item: (id: id, name: id),
        ),
      ),
    );
    await show('item-a');
    expect(find.byKey(const ValueKey('activity-loading')), findsOneWidget);
    await show('item-b');
    await tester.pumpAndSettle();
    pending.complete(WorkspaceActivityPage(activities: [_activity('stale')]));
    await tester.pumpAndSettle();
    expect(find.text('Activity for item-b'), findsOneWidget);
    expect(find.text('No activity for this item'), findsOneWidget);
    expect(find.byKey(const ValueKey('activity-stale')), findsNothing);
    expect(reader.calls, 2);
  });

  testWidgets('item scope rejects foreign workspace records before retrying', (
    tester,
  ) async {
    final reader = _Reader([
      WorkspaceActivityPage(
        activities: [
          _activity('foreign', cafeId: 'cafe-b'),
          _activity('otherwise-valid'),
        ],
      ),
      const WorkspaceActivityException(
        WorkspaceActivityFailure.permissionDenied,
      ),
    ]);
    await tester.pumpWidget(
      _app(
        ActivityPage(
          workspaceSession: _session('cafe-a'),
          activityReader: reader,
          item: (id: 'item-a', name: 'Milk'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Activity data is invalid'), findsOneWidget);
    expect(find.byKey(const ValueKey('activity-foreign')), findsNothing);
    expect(
      find.byKey(const ValueKey('activity-otherwise-valid')),
      findsNothing,
    );
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Activity unavailable'), findsOneWidget);
  });

  testWidgets('All four filters use the same canonical activity page', (
    tester,
  ) async {
    final reader = _Reader([
      WorkspaceActivityPage(
        activities: [
          for (final type in WorkspaceActivityType.values)
            _activity(type.name, type: type),
          _activity(
            'stock-in',
            type: WorkspaceActivityType.inventoryStockAdjusted,
            direction: 'in',
          ),
        ],
      ),
    ]);
    await tester.pumpWidget(
      _app(
        ActivityPage(
          workspaceSession: _session('cafe-a'),
          activityReader: reader,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.binding.setSurfaceSize(const Size(800, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpAndSettle();

    final all = find.widgetWithText(ChoiceChip, 'All');

    final stockIn = find.widgetWithText(ChoiceChip, 'Stock In');

    final stockOut = find.widgetWithText(ChoiceChip, 'Stock Out');

    final other = find.widgetWithText(ChoiceChip, 'Other');

    final incoming = find.byKey(const ValueKey('activity-stock-in'));

    final outgoing = find.byKey(
      ValueKey('activity-${WorkspaceActivityType.inventoryStockAdjusted.name}'),
    );

    final otherRecords = [
      for (final type in WorkspaceActivityType.values)
        if (type != WorkspaceActivityType.inventoryStockAdjusted)
          find.byKey(ValueKey('activity-${type.name}')),
    ];

    expect(tester.widget<ChoiceChip>(all).selected, isTrue);

    expect(incoming, findsOneWidget);
    expect(outgoing, findsOneWidget);

    for (final record in otherRecords) {
      expect(record, findsOneWidget);
    }

    await tester.tap(stockIn);
    await tester.pumpAndSettle();

    expect(tester.widget<ChoiceChip>(stockIn).selected, isTrue);
    expect(incoming, findsOneWidget);
    expect(outgoing, findsNothing);

    for (final record in otherRecords) {
      expect(record, findsNothing);
    }

    await tester.tap(stockOut);
    await tester.pumpAndSettle();

    expect(tester.widget<ChoiceChip>(stockOut).selected, isTrue);
    expect(incoming, findsNothing);
    expect(outgoing, findsOneWidget);

    for (final record in otherRecords) {
      expect(record, findsNothing);
    }

    await tester.tap(other);
    await tester.pumpAndSettle();

    expect(tester.widget<ChoiceChip>(other).selected, isTrue);
    expect(incoming, findsNothing);
    expect(outgoing, findsNothing);

    for (final record in otherRecords) {
      expect(record, findsOneWidget);
    }

    await tester.tap(all);
    await tester.pumpAndSettle();

    expect(tester.widget<ChoiceChip>(all).selected, isTrue);
    expect(incoming, findsOneWidget);
    expect(outgoing, findsOneWidget);

    for (final record in otherRecords) {
      expect(record, findsOneWidget);
    }

    expect(reader.calls, 1);
  });

  testWidgets('Other can continue past a page with no visible events', (
    tester,
  ) async {
    final fullPage = await WorkspaceActivityRepository(
      session: _session('cafe-a'),
      dataSource: _CursorSource(),
    ).getActivities();
    final reader = _Reader([
      WorkspaceActivityPage(activities: [], nextCursor: fullPage.nextCursor),
      WorkspaceActivityPage(
        activities: [_activity('older'), _activity('older')],
      ),
    ]);
    await tester.pumpWidget(
      _app(
        ActivityPage(
          workspaceSession: _session('cafe-a'),
          activityReader: reader,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Other'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('activity-empty')), findsNothing);
    expect(
      find.text('No matching activity in the pages loaded so far.'),
      findsOneWidget,
    );
    await tester.drag(find.byType(Scrollable), const Offset(0, -1600));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('activity-older')), findsOneWidget);
    expect(find.byKey(const ValueKey('activity-end')), findsOneWidget);
  });

  testWidgets(
    'replacing the session in the same cafe discards the previous result',
    (tester) async {
      final pending = Completer<WorkspaceActivityPage>();
      final reader = _Reader([
        pending.future,
        WorkspaceActivityPage(activities: [_activity('current')]),
      ]);
      for (var episode = 0; episode < 2; episode++) {
        await tester.pumpWidget(
          _app(
            ActivityPage(
              workspaceSession: _session('cafe-a'),
              activityReader: reader,
            ),
          ),
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();
      pending.complete(WorkspaceActivityPage(activities: [_activity('old')]));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('activity-current')), findsOneWidget);
      expect(find.byKey(const ValueKey('activity-old')), findsNothing);
    },
  );

  testWidgets(
    'permission denial on a later page hides previously loaded activity',
    (tester) async {
      final fullPage = await WorkspaceActivityRepository(
        session: _session('cafe-a'),
        dataSource: _CursorSource(),
      ).getActivities();
      final reader = _Reader([
        WorkspaceActivityPage(
          activities: [_activity('cached')],
          nextCursor: fullPage.nextCursor,
        ),
        const WorkspaceActivityException(
          WorkspaceActivityFailure.permissionDenied,
        ),
      ]);
      await tester.pumpWidget(
        _app(
          ActivityPage(
            workspaceSession: _session('cafe-a'),
            activityReader: reader,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Other'));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(Scrollable), const Offset(0, -1600));
      await tester.pumpAndSettle();
      expect(find.text('Activity unavailable'), findsOneWidget);
      expect(find.byKey(const ValueKey('activity-cached')), findsNothing);
      expect(find.byKey(const ValueKey('activity-load-more')), findsNothing);
    },
  );

  testWidgets('renders supported events with honest details and actor label', (
    tester,
  ) async {
    final reader = _Reader([
      WorkspaceActivityPage(
        activities: [
          _activity('created'),
          _activity('updated', type: WorkspaceActivityType.inventoryUpdated),
          _activity(
            'stock',
            type: WorkspaceActivityType.inventoryStockAdjusted,
            baseVolume: true,
          ),
        ],
      ),
    ]);

    await tester.pumpWidget(
      _app(
        ActivityPage(
          workspaceSession: _session('cafe-a'),
          activityReader: reader,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.binding.setSurfaceSize(const Size(800, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpAndSettle();

    final created = find.byKey(const ValueKey('activity-created'));
    final updated = find.byKey(const ValueKey('activity-updated'));
    final stock = find.byKey(const ValueKey('activity-stock'));

    expect(created, findsOneWidget);
    expect(updated, findsOneWidget);
    expect(stock, findsOneWidget);

    expect(
      find.descendant(of: created, matching: find.textContaining('Milk')),
      findsWidgets,
    );

    expect(
      find.descendant(of: stock, matching: find.textContaining('−2 L')),
      findsOneWidget,
    );

    Future<void> expand(Finder row) async {
      final control = find.descendant(of: row, matching: find.byType(InkWell));
      expect(control, findsWidgets);
      await tester.ensureVisible(control.first);
      await tester.tap(control.first);
      await tester.pumpAndSettle();
    }

    await expand(created);

    expect(
      find.descendant(
        of: created,
        matching: find.text('Initial quantity: 2 L'),
      ),
      findsOneWidget,
    );

    expect(
      find.descendant(of: created, matching: find.text('By: You')),
      findsOneWidget,
    );

    await expand(updated);

    expect(
      find.descendant(
        of: updated,
        matching: find.textContaining(
          RegExp(r'Metadata updated|Changed fields:'),
        ),
      ),
      findsOneWidget,
    );

    expect(
      find.descendant(of: updated, matching: find.text('By: You')),
      findsOneWidget,
    );

    await expand(stock);

    expect(find.text('Stock: 5 L → 3 L'), findsOneWidget);
    expect(
      find.descendant(of: stock, matching: find.text('By: You')),
      findsOneWidget,
    );

    expect(tester.takeException(), isNull);
  });

  testWidgets('shows empty, sanitized error and safe retry states', (
    tester,
  ) async {
    final reader = _Reader([
      const WorkspaceActivityException(WorkspaceActivityFailure.unavailable),
      const WorkspaceActivityPage(activities: []),
    ]);
    await tester.pumpWidget(
      _app(
        ActivityPage(
          workspaceSession: _session('cafe-a'),
          activityReader: reader,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('activity-error')), findsOneWidget);
    expect(find.textContaining('offline details'), findsNothing);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('activity-empty')), findsOneWidget);
    expect(reader.calls, 2);
  });

  testWidgets('cafe switch clears stale in-flight results and cursor state', (
    tester,
  ) async {
    final pending = Completer<WorkspaceActivityPage>();
    final firstReader = _Reader([pending.future]);
    final secondReader = _Reader([
      WorkspaceActivityPage(
        activities: [_activity('cafe-b', cafeId: 'cafe-b')],
      ),
    ]);

    await tester.pumpWidget(
      _app(
        ActivityPage(
          workspaceSession: _session('cafe-a'),
          activityReader: firstReader,
        ),
      ),
    );
    await tester.pump();
    await tester.pumpWidget(
      _app(
        ActivityPage(
          workspaceSession: _session('cafe-b'),
          activityReader: secondReader,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('activity-cafe-b')), findsOneWidget);

    pending.complete(
      WorkspaceActivityPage(activities: [_activity('stale-cafe-a')]),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('activity-stale-cafe-a')), findsNothing);
    expect(find.byKey(const ValueKey('activity-cafe-b')), findsOneWidget);
  });

  testWidgets(
    'load-more failure preserves records and retry appends older data',
    (tester) async {
      final firstPage = await WorkspaceActivityRepository(
        session: _session('cafe-a'),
        dataSource: _CursorSource(),
      ).getActivities();
      final reader = _Reader([
        firstPage,
        const WorkspaceActivityException(WorkspaceActivityFailure.unavailable),
        WorkspaceActivityPage(activities: [_activity('older')]),
      ]);

      await tester.pumpWidget(
        _app(
          ActivityPage(
            workspaceSession: _session('cafe-a'),
            activityReader: reader,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('activity-page-0')), findsOneWidget);

      expect(find.text('Load More'), findsNothing);
      await tester.drag(find.byType(Scrollable), const Offset(0, -1600));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('activity-page-0')),
        -500,
        scrollable: find.byType(Scrollable),
      );
      expect(find.byKey(const ValueKey('activity-page-0')), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('activity-load-more-error')),
        500,
        scrollable: find.byType(Scrollable),
      );
      expect(
        find.byKey(const ValueKey('activity-load-more-error')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('activity-load-more')));
      await tester.pumpAndSettle();

      final scrollable = find.byType(Scrollable);

      expect(scrollable, findsOneWidget);

      final position = tester.state<ScrollableState>(scrollable).position;

      position.jumpTo(position.minScrollExtent);
      await tester.pumpAndSettle();

      final older = find.byKey(const ValueKey('activity-older'));

      await tester.scrollUntilVisible(older, 300, scrollable: scrollable);

      expect(older, findsOneWidget);
      expect(reader.calls, 3);

      expect(
        find.byKey(const ValueKey('activity-load-more-error')),
        findsNothing,
      );
    },
  );

  for (final (role, status, code, attempts) in [
    (CafeRole.owner, 503, 'unavailable', 2),
    (CafeRole.staff, 503, 'unavailable', 2),
    (CafeRole.staff, 429, 'resource-exhausted', 1),
    (CafeRole.staff, 403, 'permission-denied', 1),
  ]) {
    testWidgets('Recent Activity retries only its failed sales read for ${role.name} $status',
        (tester) async {
      final workspace = WorkspaceSession.fromVerified(CafeWorkspace(
        cafeId: 'cafe-a', uid: role == CafeRole.owner ? 'owner-a' : 'staff-a',
        ownerUid: 'owner-a', role: role,
      ));
      final source = _CursorSource();
      var calls = 0;
      final client = MockClient((request) async {
        calls++;
        expect(request.url.path, '/sales/activity');
        expect((jsonDecode(request.body) as Map)['expectedCafeId'], 'cafe-a');
        final body = calls == 1 ? {'error': code} : {
          'schemaVersion': 1, 'cafeId': 'cafe-a', 'nextCursor': null,
          'activities': [{
            'eventId': List.filled(64, 'a').join(), 'type': 'sale',
            'menuId': 'rice', 'menuName': 'Verified sale', 'quantity': 1,
            'unitCostSen': role == CafeRole.owner ? 125 : null,
            'revenueSen': 500, 'createdAt': '2030-01-01T00:00:00.000000000Z',
          }],
        };
        return http.Response(jsonEncode(body), calls == 1 ? status : 200,
          headers: {'content-type': 'application/json'});
      });
      addTearDown(client.close);
      addTearDown(workspace.dispose);
      final service = BusinessInsightsService(
        workspace: workspace, currentWorkspace: () => workspace,
        transport: BusinessInsightsTransport(
          origin: Uri.https('fixture.invalid'), client: client,
          freshToken: () async => 'synthetic', requireCurrent: () {},
        ),
      );
      await tester.pumpWidget(_app(Scaffold(body: RecentActivityCard(
        workspaceSession: workspace,
        activityRepository: UnifiedWorkspaceActivityReader(
          WorkspaceActivityRepository(session: workspace, dataSource: source),
          service, limit: 5,
        ),
      ))));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(calls, attempts);
      expect(source.positions, [null]);
      expect(find.text('Verified sale'), attempts == 2 ? findsOneWidget : findsNothing);
      expect(find.text('Retry'), attempts == 2 ? findsNothing : findsOneWidget);
      expect(find.text('RM 1.25'), findsNothing);
    });
  }

  testWidgets('Dashboard shows three latest logical activities with View all', (tester) async {
    final session = _session('cafe-a');
    addTearDown(session.dispose);
    final client = MockClient((request) async {
      final body = jsonDecode(request.body) as Map;
      expect(request.url.path, '/sales/activity');
      expect(body['limit'], 5);
      return http.Response(jsonEncode({
        'schemaVersion': 1, 'cafeId': session.cafeId, 'nextCursor': null,
        'activities': [{
          'eventId': List.filled(64, 'a').join(), 'menuId': 'rice',
          'menuName': 'Latest sale', 'type': 'sale', 'quantity': 2, 'revenueSen': 1500,
          'createdAt': '2030-01-01T00:00:00.000000000Z',
          'linkedDeductions': [{'activityId': 'page-0'}],
        }],
      }), 200, headers: {'content-type': 'application/json'});
    });
    addTearDown(client.close);
    final source = _CursorSource();
    final sales = BusinessInsightsService(workspace: session, currentWorkspace: () => session,
      transport: BusinessInsightsTransport(origin: Uri.https('fixture.invalid'), client: client,
        freshToken: () async => 'fixture', requireCurrent: () {}));
    var opened = false;
    await tester.pumpWidget(_app(Scaffold(body: RecentActivityCard(
      workspaceSession: session,
      activityRepository: UnifiedWorkspaceActivityReader(
        WorkspaceActivityRepository(session: session, dataSource: source), sales, limit: 5),
      previewLimit: 3,
      onViewAll: () => opened = true,
    ))));
    await tester.pumpAndSettle();
    final names = ['Latest sale', 'Item 1', 'Item 2'];
    for (var i = 0; i < names.length; i++) {
      expect(find.text(names[i]), findsOneWidget);
      if (i > 0) {
        expect(tester.getTopLeft(find.text(names[i])).dy,
          greaterThan(tester.getTopLeft(find.text(names[i - 1])).dy));
      }
    }
    expect(find.text('Item 0'), findsNothing);
    expect(find.text('Item 3'), findsNothing);
    expect(source.positions, [null]);
    await tester.tap(find.text('View all'));
    expect(opened, isTrue);
  });

  testWidgets('dashboard entry action remains explicit and functional', (
    tester,
  ) async {
    var opened = false;
    await tester.pumpWidget(
      _app(Scaffold(body: RecentActivityCard(onViewAll: () => opened = true))),
    );

    await tester.tap(find.text('View all'));
    expect(opened, isTrue);
    expect(
      find.text('Open Activity to view your workspace inventory history.'),
      findsOneWidget,
    );
  });
}
