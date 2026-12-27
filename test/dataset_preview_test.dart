import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:velora/models/cafe_workspace.dart';
import 'package:velora/services/business_insights_service.dart';
import 'package:velora/services/workspace_session.dart';
import 'package:velora/logic/dataset_preview.dart';
import 'package:velora/models/inventory_item.dart';
import 'package:velora/services/workspace_inventory_create_service.dart';

import 'platform_journal_store_test.dart' show FakeTransactionalJournalEngine;

InventoryItem stock(
  String id,
  String name,
  String unit,
  int quantity, {
  bool archived = false,
}) => InventoryItem(
  id: id,
  name: name,
  category: 'Dairy',
  quantity: quantity,
  unit: unit,
  expiryDate: DateTime.utc(2030, 1, 1),
  createdAt: DateTime.utc(2026),
  imageUrl: '',
  lifecycleState: archived
      ? InventoryLifecycleState.archived
      : InventoryLifecycleState.active,
);

DatasetPreview read(
  String data, {
  List<InventoryItem> inventory = const [],
  List<({String name, int priceSen, String? priceBasis})> menus = const [],
}) => DatasetPreview.read(
  Uint8List.fromList(utf8.encode(data)),
  inventory: inventory,
  menus: menus,
);

void main() {
  test('unified CSV entry detects English and Malay historical headers', () {
    for (final header in ['Source Transaction ID', 'ID Transaksi Sumber']) {
      expect(
        DatasetPreview.isHistoricalCsv(
          Uint8List.fromList(
            utf8.encode('\uFEFF\r\n"$header",Business Date,Quantity\r\n'),
          ),
        ),
        isTrue,
      );
    }
    expect(
      DatasetPreview.isHistoricalCsv(
        Uint8List.fromList(utf8.encode('Ingredient,Quantity,Unit\nRice,2,kg')),
      ),
      isFalse,
    );
    expect(
      () => DatasetPreview.isHistoricalCsv(
        Uint8List.fromList(utf8.encode('"Source Transaction ID,Quantity')),
      ),
      throwsFormatException,
    );
  });
  group('V45A historical CSV preview', () {
    final qualifiedPath = Platform.environment['VELORA_HISTORICAL_CSV'];
    if (qualifiedPath != null) {
      test('qualified Android historical CSV reaches a 166-row plan', () async {
        final bytes = File(qualifiedPath).readAsBytesSync();
        const period = (
          source: 'synthetic-cafe-a-aligned',
          start: '2026-11-14',
          end: '2026-12-25',
        );
        const menus = [
          (id: 'latte', name: 'House Latte'),
          (id: 'tea', name: 'Iced Milk Tea'),
          (id: 'toast', name: 'Egg Salad Toast'),
          (id: 'pancakes', name: 'Banana Pancakes'),
        ];
        DatasetPreview parse(HistoricalImportPeriod input, Uint8List data) =>
            DatasetPreview.readHistoricalSales(
              data,
              period: input,
              menus: menus,
              now: DateTime.utc(2026, 12, 26),
            );
        final sales = parse(period, bytes).registrationPlan().historicalSales;
        expect(sales, hasLength(166));
        expect(
          sales.map((row) => row.payload['sourceId']).toSet(),
          hasLength(166),
        );
        for (final (month, count, expectedSen) in [
          ('2026-11', 66, 538400),
          ('2026-12', 100, 930250),
        ]) {
          final rows = sales.where(
            (row) => (row.payload['businessDate'] as String).startsWith(month),
          );
          expect(rows, hasLength(count));
          expect(
            rows.fold<int>(
              0,
              (total, row) =>
                  total +
                  (row.payload['quantity'] as int) *
                      (row.payload['unitPriceSen'] as int),
            ),
            expectedSen,
          );
        }
        expect(
          () => parse((
            source: 'Existing Cafe',
            start: period.start,
            end: period.end,
          ), bytes),
          throwsA(
            isA<FormatException>().having(
              (error) => error.message,
              'message',
              'historical-period',
            ),
          ),
        );
        expect(
          () => parse(period, Uint8List.fromList([...bytes, 0x22])),
          throwsA(
            isA<FormatException>().having(
              (error) => error.message,
              'message',
              'quotes',
            ),
          ),
        );
        final fixture = _ImportFixture()..interruptSaleStatusAfter = 27;
        final coordinator = fixture.coordinator;
        final plan = parse(period, bytes).registrationPlan();
        final progress = <DatasetImportResult>[];
        await expectLater(
          coordinator.confirm(
            coordinator.bind(plan),
            ownerConfirmed: true,
            onProgress: progress.add,
          ),
          throwsA(isA<BusinessInsightsFailure>()),
        );
        expect(fixture.mutations, hasLength(27));
        expect(progress.last.rows[28]!.state, DatasetRowState.committed);
        expect(progress.last.rows[29]!.state, DatasetRowState.pending);
        fixture.interruptSaleStatusAfter = null;
        final reopened = fixture.newCoordinator();
        final recovered = await reopened.recover(progress.last.datasetId);
        expect(recovered.observedRows, hasLength(27));
        expect(recovered.rows[29]!.state, DatasetRowState.pending);
        expect(fixture.mutations, hasLength(27));
        final complete = await reopened.confirm(
          reopened.bind(plan),
          ownerConfirmed: true,
        );
        expect(complete.completed, isTrue);
        expect(fixture.mutations, hasLength(166));
        expect(fixture.mutations.toSet(), hasLength(166));
      });
    }

    const period = (source: 'old-pos', start: '2025-12-20', end: '2026-01-09');
    const header =
        'source transaction id,business date,menu name,quantity,revenue\n';
    final now = DateTime.utc(2026, 2);
    DatasetPreview preview(String rows, {bool ambiguous = false}) =>
        DatasetPreview.readHistoricalSales(
          Uint8List.fromList(utf8.encode('$header$rows')),
          period: period,
          now: now,
          menus: [
            (id: 'menu-one', name: 'Latte'),
            if (ambiguous) (id: 'menu-two', name: 'Latte'),
          ],
        );

    test(
      'preserves historical date, exact revenue and distinct source IDs',
      () {
        final result = preview(
          'pos-1,2025-12-31,Latte,3,12.60\npos-2,2025-12-31,Latte,3,12.60',
        ).registrationPlan();
        expect(result.period, period);
        expect(
          result.historicalSales.map((row) => row.payload['unitPriceSen']),
          [420, 420],
        );
        expect(result.historicalSales.map((row) => row.payload['sourceId']), [
          'pos-1',
          'pos-2',
        ]);
        expect(
          result.historicalSales.first.payload['businessDate'],
          '2025-12-31',
        );
      },
    );

    test(
      'eligible imported observations can forecast across January without inventory',
      () {
        final rows = StringBuffer();
        for (var day = 17; day <= 31; day++) {
          rows.writeln('pos-$day,2025-12-$day,Latte,10,42.00');
        }
        final plan = DatasetPreview.readHistoricalSales(
          Uint8List.fromList(utf8.encode('$header$rows')),
          period: (source: 'old-pos', start: '2025-12-17', end: '2025-12-31'),
          now: DateTime.utc(2026, 1, 2),
          menus: [(id: 'menu-one', name: 'Latte')],
        ).registrationPlan();
        final prior = <String, Object?>{
          'cafeId': 'new-cafe',
          'month': '2025-12',
          'coverage': {'salesComplete': true},
          'salesHistory': [
            for (final row in plan.historicalSales)
              {
                ...row.payload,
                'eventId': row.row.toRadixString(16).padLeft(64, '0'),
                'menuName': 'Latte',
                'type': 'sale',
                'originalEventId': null,
                'revenueSen': 4200,
              },
          ],
        };
        expect(
          businessDemandForecasts(
            <String, Object?>{
              'cafeId': 'new-cafe',
              'month': '2026-01',
              'coverage': {'salesComplete': true},
              'salesHistory': <Object?>[],
            },
            previousMonth: prior,
            now: DateTime.utc(2026, 1, 2),
          ).single.daily.values,
          everyElement(10),
        );
        final truncated = {
          ...prior,
          'coverage': {'salesComplete': false},
        };
        expect(
          businessDemandForecasts(
            <String, Object?>{
              'cafeId': 'new-cafe',
              'month': '2026-01',
              'coverage': {'salesComplete': true},
              'salesHistory': <Object?>[],
            },
            previousMonth: truncated,
            now: DateTime.utc(2026, 1, 2),
          ),
          isEmpty,
        );
      },
    );

    test('blocks ambiguous, duplicate, malformed and inexact sales', () {
      expect(
        preview(
          'pos-1,2025-12-31,Latte,3,12.60',
          ambiguous: true,
        ).rows.single.issues,
        contains(ImportIssue.ambiguous),
      );
      final invalid = preview(
        'pos-1,2025-12-31,Latte,3,12.61\n'
        'pos-1,2025-12-31,Latte,3,12.60\n'
        'pos-3,2025-12-32,Latte,0,12.60\n'
        'pos-4,2026-03-01,Latte,1,12.60',
      );
      expect(
        invalid.rows.first.issues,
        containsAll([ImportIssue.duplicate, ImportIssue.invalid]),
      );
      expect(invalid.rows[1].issues, contains(ImportIssue.duplicate));
      expect(invalid.rows[2].issues, contains(ImportIssue.invalid));
      expect(invalid.rows[3].issues, contains(ImportIssue.invalid));
      expect(invalid.registrationPlan, throwsA(isA<DatasetPlanException>()));
    });
  });

  group('V44B.2 dataset execution', () {
    const csv =
        'ingredient name,menu name,category,quantity,unit,expiry date,ingredients,servings,price,price basis\n'
        'Milk,,Dairy,1.25,L,2030-01-01,,,,\n'
        ',Latte,beverage,,,,Milk:250:ml,4,6.50,per serving\n'
        ',Tea,beverage,,,,Milk:100:ml,2,5.00,per serving\n';

    test('oversized UTF-8 registration is rejected during bind', () {
      final f = _ImportFixture();
      final name = List.filled(50, '\u00e9').join();
      final category = List.filled(40, '\u00e9').join();
      final source = StringBuffer(
        'ingredient,category,quantity,unit,expiry date\n',
      );
      for (var index = 0; index < 490; index++) {
        source.writeln('$name$index,$category,1,g,2030-01-01');
      }
      final plan = read(source.toString()).registrationPlan();
      expect(plan.newIngredients, hasLength(490));
      expect(
        () => f.coordinator.bind(plan),
        throwsA(
          isA<BusinessInsightsFailure>().having(
            (error) => error.code,
            'code',
            'too-large',
          ),
        ),
      );
      expect(f.mutations, isEmpty);
      expect(f.journal.commits, 0);
    });

    test(
      'Owner confirmation persists ingredient and menus in dependency order',
      () async {
        final f = _ImportFixture();
        final plan = f.coordinator.bind(read(csv).registrationPlan());
        await expectLater(
          f.coordinator.confirm(plan, ownerConfirmed: false),
          throwsA(isA<BusinessInsightsFailure>()),
        );
        expect(f.mutations, isEmpty);
        final progress = <DatasetImportResult>[];
        final complete = await f.coordinator.confirm(
          plan,
          ownerConfirmed: true,
          onProgress: progress.add,
        );
        expect(
          progress.first.rows.values.every(
            (row) => row.state == DatasetRowState.pending,
          ),
          isTrue,
        );
        expect(progress[1].partiallyCompleted, isTrue);
        expect(progress.last.completed, isTrue);
        expect(complete.completed, isTrue);
        expect(f.mutations, ['ingredient:Milk', 'menu:Latte', 'menu:Tea']);
        expect(complete.rows[2]!.createdId, f.itemId);
        expect(
          f.journal.values.values.any((value) => value.contains(f.itemId)),
          isTrue,
        );
        expect(
          (await f.coordinator.confirm(plan, ownerConfirmed: true)).completed,
          isTrue,
        );
        expect(f.mutations, hasLength(3));
      },
    );

    test(
      'lost acknowledgements recover by receipt only with a fresh coordinator',
      () async {
        final f = _ImportFixture()..loseIngredientAck = true;
        final plan = f.coordinator.bind(read(csv).registrationPlan());
        final first = await f.coordinator.confirm(plan, ownerConfirmed: true);
        expect(first.rows[2]!.state, DatasetRowState.outcomeUnknown);
        expect(first.rows[3]!.state, DatasetRowState.blockedDependency);
        expect(f.mutations, ['ingredient:Milk']);
        final restarted = f.newCoordinator();
        final recovered = await restarted.recover(first.datasetId);
        expect(recovered.partiallyCompleted, isTrue);
        expect(recovered.rows[2]!.createdId, f.itemId);
        expect(f.mutations, ['ingredient:Milk']);
        final resumed = await restarted.confirm(
          restarted.bind(read(csv).registrationPlan()),
          ownerConfirmed: true,
        );
        expect(resumed.completed, isTrue);
        expect(f.mutations, ['ingredient:Milk', 'menu:Latte', 'menu:Tea']);
      },
    );

    test(
      'cooperative cancellation preserves an uncertain in-flight row',
      () async {
        final fixture = _ImportFixture()
          ..loseIngredientAck = true
          ..commitBeforeLoss = false;
        final started = Completer<void>();
        final release = Completer<void>();
        fixture.beforeMutation = () {
          started.complete();
          return release.future;
        };
        final coordinator = fixture.coordinator;
        final plan = coordinator.bind(read(csv).registrationPlan());
        final operation = coordinator.startRegistration(plan);
        await started.future;
        await expectLater(
          coordinator.startRegistration(plan),
          throwsA(isA<BusinessInsightsFailure>()),
        );
        coordinator.requestCancel();
        release.complete();
        final result = (await operation)!;
        expect(coordinator.cancelled, isTrue);
        expect(result.rows[2]!.state, DatasetRowState.outcomeUnknown);
        expect(result.rows[3]!.state, DatasetRowState.pending);
        expect(fixture.mutations, ['ingredient:Milk']);
        coordinator.acknowledge();
        expect(coordinator.hasSession, isFalse);
        final recovered = (await coordinator.startRecovery(result.datasetId))!;
        expect(recovered.rows[2]!.state, DatasetRowState.outcomeUnknown);
        expect(fixture.mutations, ['ingredient:Milk']);
      },
    );

    test(
      'cooperative cancellation before first dispatch does not mutate',
      () async {
        final fixture = _ImportFixture();
        final coordinator = fixture.coordinator;
        coordinator.addListener(() {
          if (coordinator.canCancel) coordinator.requestCancel();
        });
        final plan = coordinator.bind(read(csv).registrationPlan());
        final result = (await coordinator.startRegistration(plan))!;
        expect(coordinator.cancelled, isTrue);
        expect(
          result.rows.values.every(
            (row) => row.state == DatasetRowState.pending,
          ),
          isTrue,
        );
        expect(fixture.mutations, isEmpty);
      },
    );

    test(
      'workspace authority loss hides session and blocks further dispatch',
      () async {
        for (final switchWorkspace in [false, true]) {
          final fixture = _ImportFixture();
          final started = Completer<void>();
          final release = Completer<void>();
          fixture.beforeMutation = () {
            started.complete();
            return release.future;
          };
          final coordinator = fixture.coordinator;
          final operation = coordinator.startRegistration(
            coordinator.bind(read(csv).registrationPlan()),
          );
          await started.future;
          if (switchWorkspace) {
            fixture.current = _ImportFixture(cafe: 'other').session;
          } else {
            fixture.session.suspendAuthority();
          }
          expect(coordinator.hasSession, isFalse);
          expect(coordinator.progress, isNull);
          release.complete();
          await operation;
          expect(fixture.mutations, ['ingredient:Milk']);
        }
      },
    );

    test(
      'missing receipt stays unknown and confirmation never replays it',
      () async {
        final f = _ImportFixture()
          ..loseIngredientAck = true
          ..commitBeforeLoss = false;
        final plan = f.coordinator.bind(read(csv).registrationPlan());
        final first = await f.coordinator.confirm(plan, ownerConfirmed: true);
        final recovered = await f.newCoordinator().recover(first.datasetId);
        expect(recovered.rows[2]!.state, DatasetRowState.outcomeUnknown);
        expect(recovered.rows[4]!.state, DatasetRowState.blockedDependency);
        await f.coordinator.confirm(plan, ownerConfirmed: true);
        expect(f.mutations, ['ingredient:Milk']);
      },
    );

    test(
      'rejects Staff, stale confirmation, switched workspace and Limited Offline Mode',
      () async {
        final plan = read(csv).registrationPlan();
        final staff = _ImportFixture(role: CafeRole.staff);
        expect(
          () => staff.coordinator.bind(plan),
          throwsA(isA<BusinessInsightsFailure>()),
        );
        final offline = _ImportFixture();
        offline.session.suspendAuthority();
        expect(
          () => offline.coordinator.bind(plan),
          throwsA(isA<BusinessInsightsFailure>()),
        );
        final stale = _ImportFixture();
        final bound = stale.coordinator.bind(plan);
        stale.session.suspendAuthority();
        stale.session.resumeAuthority();
        await expectLater(
          stale.coordinator.confirm(bound, ownerConfirmed: true),
          throwsA(isA<BusinessInsightsFailure>()),
        );
        final switched = _ImportFixture();
        final earlier = switched.coordinator.bind(plan);
        switched.current = _ImportFixture(cafe: 'other').session;
        await expectLater(
          switched.coordinator.confirm(earlier, ownerConfirmed: true),
          throwsA(isA<BusinessInsightsFailure>()),
        );
        expect(
          [
            staff,
            offline,
            stale,
            switched,
          ].expand((fixture) => fixture.mutations),
          isEmpty,
        );
      },
    );

    test(
      'journal failure prevents dispatch and authority loss stops further rows',
      () async {
        final failed = _ImportFixture();
        failed.journal.failCommit = true;
        await expectLater(
          failed.coordinator.confirm(
            failed.coordinator.bind(read(csv).registrationPlan()),
            ownerConfirmed: true,
          ),
          throwsStateError,
        );
        expect(failed.mutations, isEmpty);

        final interrupted = _ImportFixture();
        interrupted.onMutation = () => interrupted.session.suspendAuthority();
        await expectLater(
          interrupted.coordinator.confirm(
            interrupted.coordinator.bind(read(csv).registrationPlan()),
            ownerConfirmed: true,
          ),
          throwsA(isA<BusinessInsightsFailure>()),
        );
        expect(interrupted.mutations, ['ingredient:Milk']);
        interrupted.session.resumeAuthority();
        final restarted = interrupted.newCoordinator();
        final saved = await restarted.savedImports();
        expect(saved, [interrupted.datasetId]);
        final recovered = await restarted.recover(saved.single);
        expect(recovered.rows[2]!.state, DatasetRowState.committed);
        expect(interrupted.mutations, ['ingredient:Milk']);
      },
    );

    test(
      'two local coordinators share a durable per-row dispatch marker',
      () async {
        final f = _ImportFixture();
        final entered = Completer<void>();
        final release = Completer<void>();
        f.beforeMutation = () async {
          if (!entered.isCompleted) {
            entered.complete();
            await release.future;
          }
        };
        final one = f.coordinator;
        final two = f.newCoordinator();
        final plan = read(csv).registrationPlan();
        final pending = one.confirm(one.bind(plan), ownerConfirmed: true);
        try {
          await Future.any([
            entered.future,
            pending.then((_) {
              throw StateError('Dispatch did not reach transport.');
            }),
          ]);
          final result = await two.confirm(
            two.bind(plan),
            ownerConfirmed: true,
          );
          expect(result.rows[2]!.state, DatasetRowState.outcomeUnknown);
          expect(f.mutations, ['ingredient:Milk']);
        } finally {
          release.complete();
        }
        expect((await pending).completed, isTrue);
        expect(f.mutations, ['ingredient:Milk', 'menu:Latte', 'menu:Tea']);
      },
    );
  });

  group('V44B.1 registration plan', () {
    const ingredientCsv =
        'ingredient,category,quantity,unit,expiry date,purchase cost,purchase quantity,purchase unit\n';
    const menuCsv =
        'menu name,menu category,ingredients,servings,price,price basis\n';
    const mixedCsv =
        'ingredient name,menu name,category,quantity,unit,expiry date,ingredients,servings,price,price basis\n';
    const operation = 'ingredient-operation-01';
    String receiptId(String digit) => 'item_${List.filled(64, digit).join()}';

    test(
      'ingredient-only plan preserves source rows, stock basis and optional cost',
      () {
        final plan = read(
          '${ingredientCsv}Milk,Dairy,0.125,L,2030-01-01,7.00,1,L\nFlour,Other,1.250,kg,2030-04-01,,,\nRice,Other,2,kg,2030-04-01,,,\n',
        ).registrationPlan();
        expect(plan.newMenus, isEmpty);
        expect(plan.newIngredients.map((row) => row.rowNumber), [2, 3, 4]);
        final milk = plan.newIngredients.first.createRequest(operation);
        expect(milk.toCallableData(), {
          'idempotencyKey': operation,
          'name': 'Milk',
          'category': 'Dairy',
          'quantity': 125,
          'unit': 'ml',
          'expiryDate': '2030-01-01T00:00:00.000Z',
          'imageUrl': '',
          'purchaseCost': {'amountSen': 700, 'quantity': '1', 'unit': 'L'},
        });
        expect(plan.newIngredients[1].createRequest(operation).quantity, 1250);
        expect(plan.newIngredients[1].createRequest(operation).unit, 'g');
        expect(plan.newIngredients[2].createRequest(operation).unit, 'kg');
        expect(
          plan.newIngredients[1].createRequest(operation).purchaseCost,
          isNull,
        );
        expect(
          () => plan.newIngredients.first.createRequest('short'),
          throwsA(isA<DatasetPlanException>()),
        );
        expect(
          () => read(
            '${ingredientCsv}Milk,Dairy,0.0001,L,2030-01-01,,,\n',
          ).registrationPlan(),
          throwsA(isA<DatasetPlanException>()),
        );
      },
    );

    test(
      'menu-only rows share existing identity and preserve confirmed menu payload',
      () {
        final inventory = [stock('verified-milk', 'Milk', 'L', 1)];
        final plan = read(
          '${menuCsv}Latte,Beverage,Milk:200:ml,2,6.50,per serving\nWhite Coffee,Minuman,Milk:0.1250:L,3,7.00,setiap hidangan\n',
          inventory: inventory,
        ).registrationPlan();
        expect(plan.existingIngredients.keys, ['verified-milk']);
        expect(plan.newIngredients, isEmpty);
        expect(plan.newMenus.first.configurationWithReceipts({}), {
          'menuName': 'Latte',
          'categoryId': 'beverage',
          'servingYield': 2,
          'sellingPriceSen': 650,
          'sellingPriceBasis': 'per_serving',
          'photoId': null,
          'savedRecipeId': null,
          'ingredientRequirements': [
            {'itemId': 'verified-milk', 'quantity': '200', 'unit': 'ml'},
          ],
        });
        expect(
          plan.newMenus.last.configurationWithReceipts(
            {},
          )['ingredientRequirements'],
          [
            {'itemId': 'verified-milk', 'quantity': '0.125', 'unit': 'L'},
          ],
        );
      },
    );

    test(
      'mixed plans use local row references and require committed receipts',
      () {
        final plan = read(
          '${mixedCsv}Milk,,Dairy,1,L,2030-01-01,,,,\n,Latte,Beverage,,,,Milk:200:ml,2,6.50,per serving\n,White Coffee,Beverage,,,,Milk:100:ml,1,7.00,per serving\n',
        ).registrationPlan();
        expect(plan.existingIngredients, isEmpty);
        expect(
          plan.newMenus.map((row) => row.ingredients.single.newIngredientRow),
          [2, 2],
        );
        final menu = plan.newMenus.first;
        expect(
          () => menu.configurationWithReceipts({}),
          throwsA(
            isA<DatasetPlanException>().having(
              (error) => error.rows.keys,
              'source rows',
              [3],
            ),
          ),
        );
        expect(
          () => menu.configurationWithReceipts({
            2: const WorkspaceInventoryCreateResult(
              itemId: 'local-2',
              created: true,
            ),
          }),
          throwsA(isA<DatasetPlanException>()),
        );
        final id = receiptId('a');
        for (final entry in plan.newMenus) {
          expect(
            (entry.configurationWithReceipts({
                      2: WorkspaceInventoryCreateResult(
                        itemId: id,
                        created: false,
                      ),
                    })['ingredientRequirements']
                    as List)
                .single['itemId'],
            id,
          );
        }
      },
    );

    test(
      'ambiguous, archived, invalid IDs and incompatible units block all planning',
      () {
        for (final inventory in [
          [stock('a', 'Milk', 'L', 1), stock('b', 'milk', 'L', 1)],
          [stock('archived', 'Milk', 'L', 0, archived: true)],
          [stock('../outside', 'Milk', 'L', 1)],
          [stock('flour-unit', 'Milk', 'kg', 1)],
        ]) {
          final preview = read(
            '${menuCsv}Latte,Beverage,Milk:200:ml,1,5,per serving\n',
            inventory: inventory,
          );
          expect(
            () => preview.registrationPlan(),
            throwsA(isA<DatasetPlanException>()),
          );
        }
      },
    );

    test(
      'duplicate and conflicted rows are reported with original row numbers',
      () {
        final preview = read(
          '${ingredientCsv}Milk,Dairy,1,L,2030-01-01,,,\n\nmilk,Dairy,2,L,2030-01-01,,,\n',
        );
        expect(
          () => preview.registrationPlan(),
          throwsA(
            isA<DatasetPlanException>().having(
              (error) => error.rows.keys,
              'source rows',
              [2, 4],
            ),
          ),
        );
      },
    );

    test(
      'existing menus and unconfirmed price basis never produce registrations',
      () {
        final inventory = [stock('milk', 'Milk', 'L', 1)];
        final unknown = read(
          '${menuCsv}Latte,Beverage,Milk:200:ml,1,5,\n',
          inventory: inventory,
        );
        expect(unknown.rows.single.valid, isTrue);
        expect(
          () => unknown.registrationPlan(),
          throwsA(isA<DatasetPlanException>()),
        );
        final existing = read(
          '${menuCsv}Latte,Beverage,Milk:200:ml,1,5,per serving\n',
          inventory: inventory,
          menus: [(name: 'Latte', priceSen: 500, priceBasis: 'per_serving')],
        );
        expect(
          () => existing.registrationPlan(),
          throwsA(isA<DatasetPlanException>()),
        );
      },
    );

    test('menu refuses different local rows resolving to the same item ID', () {
      final plan = read(
        '${mixedCsv}Milk,,Dairy,1,L,2030-01-01,,,,\nCream,,Dairy,1,L,2030-01-01,,,,\n,Latte,Beverage,,,,Milk:200:ml;Cream:20:ml,1,6.50,per serving\n',
      ).registrationPlan();
      final duplicate = WorkspaceInventoryCreateResult(
        itemId: receiptId('b'),
        created: true,
      );
      expect(
        () => plan.newMenus.single.configurationWithReceipts({
          2: duplicate,
          3: duplicate,
        }),
        throwsA(
          isA<DatasetPlanException>().having(
            (error) => error.rows[4],
            'reason',
            'duplicate-resolved-ingredient',
          ),
        ),
      );
    });

    test(
      'planning and payload construction detach data without HTTP dispatch',
      () {
        var clients = 0;
        HttpOverrides.runZoned(
          () {
            final rows = [stock('milk', 'Milk', 'L', 1)];
            final bytes = Uint8List.fromList(
              utf8.encode(
                '${menuCsv}Latte,Beverage,Milk:200:ml,1,5,per serving\n',
              ),
            );
            final preview = DatasetPreview.read(
              bytes,
              inventory: rows,
              menus: [],
            );
            bytes.fillRange(0, bytes.length, 0);
            rows.clear();
            final plan = preview.registrationPlan();
            expect(plan.existingIngredients.keys, ['milk']);
            expect(
              () => plan.existingIngredients.clear(),
              throwsUnsupportedError,
            );
            expect(() => plan.newMenus.clear(), throwsUnsupportedError);
            expect(
              () => plan.newMenus.single.ingredients.clear(),
              throwsUnsupportedError,
            );
            final payload = plan.newMenus.single.configurationWithReceipts({});
            expect(() => payload.clear(), throwsUnsupportedError);
            final ingredients = payload['ingredientRequirements'] as List;
            expect(() => ingredients.clear(), throwsUnsupportedError);
            expect(
              () => (ingredients.single as Map).clear(),
              throwsUnsupportedError,
            );
          },
          createHttpClient: (_) {
            clients++;
            throw StateError('Planning must not create an HTTP client.');
          },
        );
        expect(clients, 0);
      },
    );
  });

  test(
    'equivalent stock quantities are duplicates without a quantity conflict',
    () {
      final data = read(
        'ingredient,category,quantity,unit,expiry date\n'
        'Milk,Dairy,1,L,2030-01-01\n'
        'milk,dairy,1000,ml,2030-01-01\n',
      );
      expect(data.rows.map((row) => row.issues), [
        {ImportIssue.duplicate},
        {ImportIssue.duplicate},
      ]);
    },
  );

  test('quoted CSV supports BOM, commas, escaped quotes and multiline cells', () {
    final result = read(
      '\uFEFFingredient_name,category,stock_quantity,stock_unit,expiry_date,notes\r\n'
      '"Milk, ""Fresh""",Dairy,0.5,L,2030-02-28,"line one\r\nline two"\r\n'
      'Flour,Other,1,kg,2030-01-01,',
    );
    expect(result.mapping.last, isNull);
    expect(result.rows.map((row) => row.number), [2, 4]);
    expect(result.rows.first.values[ImportField.ingredient], 'Milk, "Fresh"');
    expect(result.rows.every((row) => row.valid), isTrue);
  });

  test(
    'rejects invalid UTF-8, malformed quotes, duplicate headings and changing width',
    () {
      for (final csv in [
        'ingredient,name\n"Milk,Flour',
        'ingredient,ingredient name\nMilk,Milk',
        'ingredient,quantity\nMilk',
        'ingredient,quantity\n"Milk"x,1',
        'ingredient,quantity\nMilk,1\u0000',
      ]) {
        expect(() => read(csv), throwsFormatException, reason: csv);
      }
      expect(
        () => DatasetPreview.read(
          Uint8List.fromList([255, 255]),
          inventory: [],
          menus: [],
        ),
        throwsFormatException,
      );
    },
  );

  test('bounds bytes, lines, columns and field size', () {
    expect(
      () => DatasetPreview.read(
        Uint8List(DatasetPreview.maxBytes + 1),
        inventory: [],
        menus: [],
      ),
      throwsFormatException,
    );
    expect(
      () => read('ingredient\n${List.filled(501, 'Milk\n').join()}'),
      throwsFormatException,
    );
    expect(
      () => read('ingredient,${List.filled(24, 'x').join(',')}\nMilk'),
      throwsFormatException,
    );
    expect(
      () => read('ingredient\n${List.filled(4097, 'x').join()}'),
      throwsFormatException,
    );
  });

  test(
    'bilingual mixed file maps explicit requirements to a compatible dataset ingredient',
    () {
      final result = read(
        'Jenis,Nama,Kategori,Kuantiti stok,Unit stok,Tarikh luput,Kos belian,Kuantiti belian,Unit belian,Keperluan bahan,Jumlah hidangan,Harga jualan,Asas harga\n'
        'Bahan,Susu,Tenusu,1,L,2030-01-01,7.00,1,L,,,,\n'
        'Menu,Latte,Minuman,,,,,,,Susu:200:ml,2,6.50,Setiap hidangan\n',
      );
      expect(result.rows.map((row) => row.kind), [
        ImportKind.ingredient,
        ImportKind.menu,
      ]);
      expect(result.rows.every((row) => row.valid && !row.review), isTrue);
    },
  );

  test(
    'existing matches distinguish ambiguous identity, conflicting amount and units',
    () {
      final result = read(
        'ingredient,category,quantity,unit,expiry date\n'
        'Milk,Dairy,900,ml,2030-01-01\n'
        'Flour,Other,1,L,2030-01-01\n'
        'Egg,Other,1,pcs,2030-01-01\n',
        inventory: [
          stock('one', 'Milk', 'L', 1),
          stock('two', 'Flour', 'kg', 1),
          stock('three', 'Egg', 'pcs', 10),
          stock('four', 'egg', 'pcs', 10),
        ],
      );
      expect(result.rows.every((row) => row.existing), isTrue);
      expect(result.rows[0].issues, {ImportIssue.conflict});
      expect(result.rows[1].issues, {ImportIssue.incompatible});
      expect(result.rows[2].issues, {ImportIssue.ambiguous});
    },
  );

  test(
    'duplicate ingredient rows and dangling or incompatible links require review',
    () {
      final result = read(
        'ingredient name,menu name,category,quantity,unit,expiry date,ingredients,servings,price\n'
        'Milk,,Dairy,1,L,2030-01-01,,,\n'
        'milk,,Dairy,2,L,2030-01-01,,,\n'
        ',Latte,Beverage,,,,Milk:200:ml;Sugar:5:g;Flour:1:L,2,6\n',
        inventory: [stock('one', 'Flour', 'kg', 1)],
      );
      expect(
        result.rows[0].issues,
        containsAll([ImportIssue.duplicate, ImportIssue.conflict]),
      );
      expect(
        result.rows[2].issues,
        containsAll([
          ImportIssue.ambiguous,
          ImportIssue.unresolved,
          ImportIssue.incompatible,
          ImportIssue.unconfirmed,
        ]),
      );
    },
  );

  test(
    'cost remains optional and an unconfirmed menu price stays under review',
    () {
      final result = read(
        'ingredient name,menu name,category,quantity,unit,expiry date,purchase cost,purchase quantity,purchase unit,ingredients,servings,price\n'
        'Milk,,Dairy,1,L,2030-01-01,,,,,,\n'
        'Flour,,Other,1,kg,2030-01-01,0.00,1,kg,,,\n'
        'Egg,,Other,1,pcs,2030-01-01,2,1,L,,,\n'
        ',Latte,Unclassified,,,,,,,Milk:200:ml,2,8.00\n',
        menus: [(name: 'Latte', priceSen: 700, priceBasis: 'per_serving')],
      );
      expect(result.rows[0].issues, isEmpty);
      expect(result.rows[1].issues, isEmpty);
      expect(result.rows[2].issues, {ImportIssue.incompatible});
      expect(result.rows.last.existing, isTrue);
      expect(result.rows.last.issues, {
        ImportIssue.unconfirmed,
        ImportIssue.conflict,
      });
    },
  );

  test(
    'invalid calendar dates, missing values and spreadsheet expressions fail closed',
    () {
      final result = read(
        'ingredient,category,quantity,unit,expiry date,notes\n'
        'Milk,Dairy,1,L,2030-02-30,invalid date\n'
        'Flour,Other,1,kg,,missing expiry\n'
        'Egg,Other,1,pcs,2030-01-01,"=HYPERLINK(""https://example.invalid"")"\n',
      );
      expect(result.rows[0].issues, {ImportIssue.invalid});
      expect(result.rows[1].issues, {ImportIssue.missing});
      expect(result.rows[2].issues, {ImportIssue.unsafe});
      expect(result.rows.every((row) => !row.valid), isTrue);
    },
  );
}

class _ImportFixture {
  _ImportFixture({CafeRole role = CafeRole.owner, String cafe = 'cafe'}) {
    session = WorkspaceSession.fromVerified(
      CafeWorkspace(
        cafeId: cafe,
        uid: role.name,
        ownerUid: 'owner',
        role: role,
      ),
    );
    current = session;
    coordinator = newCoordinator();
  }

  late final WorkspaceSession session;
  late WorkspaceSession current;
  late final DatasetImportCoordinator coordinator;
  final journal = FakeTransactionalJournalEngine();
  final mutations = <String>[];
  final committed = <String, String>{};
  final datasetId = List.filled(64, 'a').join();
  final itemId = 'item_${List.filled(64, 'b').join()}';
  int? interruptSaleStatusAfter;
  bool loseIngredientAck = false;
  bool commitBeforeLoss = true;
  void Function()? onMutation;
  Future<void> Function()? beforeMutation;

  DatasetImportCoordinator newCoordinator() {
    final transport = BusinessInsightsTransport(
      client: MockClient(_request),
      origin: Uri.parse('https://dataset.example.test'),
      freshToken: () async => 'fixture',
      requireCurrent: () {},
    );
    return DatasetImportCoordinator(
      service: BusinessInsightsService(
        workspace: session,
        currentWorkspace: () => current,
        transport: transport,
      ),
      journal: journal,
      projectId: 'fixture',
    );
  }

  Future<http.Response> _request(http.Request request) async {
    final data = businessObject(jsonDecode(request.body));
    expect(data['expectedCafeId'], session.cafeId);
    expect(data['expectedMembershipGeneration'], session.membershipGeneration);
    final row = data['row'] as String;
    if (row.startsWith('sale:')) return _historicalResponse(request, data, row);
    final ingredient = row.startsWith('ingredient:');
    final key = List.filled(
      64,
      ingredient
          ? '1'
          : row == 'menu:Tea'
          ? '2'
          : '3',
    ).join();
    if (request.url.path == '/dataset-import/row') {
      expect(data['datasetId'], datasetId);
      expect(data['operationKey'], key);
      expect(
        journal.values.values.any((value) => value.contains('"$key"')),
        isTrue,
      );
      mutations.add(row);
      await beforeMutation?.call();
      onMutation?.call();
      if (!ingredient) expect(committed['ingredient:Milk'], itemId);
      if (!ingredient || !loseIngredientAck || commitBeforeLoss) {
        committed[row] = ingredient ? itemId : 'menu_$key';
      }
      if (ingredient && loseIngredientAck) {
        throw http.ClientException('lost response');
      }
    } else {
      expect(request.url.path, '/dataset-import/status');
    }
    return http.Response(
      jsonEncode({
        'schemaVersion': 1,
        'datasetId': datasetId,
        'operationKey': key,
        'kind': ingredient ? 'ingredient' : 'menu',
        'status': committed.containsKey(row) ? 'committed' : 'unknown',
        'createdId': ?committed[row],
      }),
      200,
      headers: {'content-type': 'application/json'},
    );
  }

  http.Response _historicalResponse(
    http.Request request,
    BusinessJson data,
    String row,
  ) {
    final sales = businessObject(data['manifest'])['historicalSales'] as List;
    final index = sales.indexWhere(
      (sale) => row == 'sale:${businessObject(sale)['sourceId']}',
    );
    expect(index, greaterThanOrEqualTo(0));
    final key = (index + 1).toRadixString(16).padLeft(64, '0');
    if (request.url.path == '/dataset-import/row') {
      expect(data['datasetId'], datasetId);
      expect(data['operationKey'], key);
      expect(committed.containsKey(row), isFalse);
      mutations.add(row);
      committed[row] = key;
    } else {
      expect(request.url.path, '/dataset-import/status');
      if (mutations.length == interruptSaleStatusAfter) {
        throw http.ClientException('fixture status interruption');
      }
    }
    return http.Response(
      jsonEncode({
        'schemaVersion': 1,
        'datasetId': datasetId,
        'operationKey': key,
        'kind': 'sale',
        'status': committed.containsKey(row) ? 'committed' : 'unknown',
        'createdId': ?committed[row],
      }),
      200,
      headers: {'content-type': 'application/json'},
    );
  }
}
