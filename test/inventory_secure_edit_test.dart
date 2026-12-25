import 'package:velora/services/secure_ai_service.dart';
import 'package:velora/services/business_insights_service.dart' as menu_journal;
import 'package:http/testing.dart' as menu_mock;
import 'package:velora/services/business_insights_service.dart'
    as menu_business;
import 'home_saved_recipes_injection_test.dart' as menu_home;
import 'package:velora/services/android_pilot_policy.dart';
import 'package:velora/screens/auth/workspace_gate.dart';
import 'dart:async';
import 'item_history_test_reader.dart';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:velora/core/theme/app_theme.dart';
import 'package:velora/models/cafe_workspace.dart';
import 'package:velora/models/inventory_item.dart';
import 'package:velora/repositories/workspace_inventory_repository.dart';
import 'package:velora/screens/inventory/edit_item_page.dart';
import 'package:velora/screens/inventory/add_item/add_item_page.dart';
import 'package:velora/screens/inventory/inventory_page.dart';
import 'package:velora/services/workspace_inventory_https_transport.dart';
import 'package:velora/services/workspace_inventory_create_service.dart';
import 'package:velora/services/workspace_inventory_update_service.dart';
import 'package:velora/services/workspace_session.dart';
import 'package:velora/screens/inventory/add_item/widgets_add/add_item_text_field.dart';

import 'platform_journal_store_test.dart' as journal;
import 'workspace_inventory_https_transport_test.dart' as transport;

final _session = WorkspaceSession.fromVerified(
  const CafeWorkspace(
    cafeId: 'verified-cafe',
    uid: 'staff-a',
    ownerUid: 'owner-a',
    role: CafeRole.staff,
  ),
);

InventoryItem _item({
  String id = 'item-a',
  String name = 'Milk',
  int version = 1,
}) => InventoryItem(
  id: id,
  name: name,
  category: 'Dairy',
  quantity: 4,
  unit: 'L',
  expiryDate: DateTime(2030, 1, 2),
  imageUrl: 'https://example.test/milk.png',
  createdAt: DateTime(2026),
  version: version,
);

class _SmartMenuFixture implements SecureAiTransport, SmartMenuTransport {
  final names = <String>[];
  bool allMissing = false;
  Completer<void>? release;
  @override
  bool get available => true;
  @override
  bool get isDemo => false;
  @override
  bool get supportsSmartMenu => true;
  @override
  String? pendingMenuName(WorkspaceSession workspace) => null;
  @override
  Future<Object?> call(Map<String, Object> data) =>
      throw StateError('Recipe generation was not requested');
  @override
  Future<SmartMenuSuggestion> matchMenu(
    WorkspaceSession workspace,
    String name,
  ) async {
    expect(workspace.isOwner, isTrue);
    names.add(name);
    await release?.future;

    if (allMissing) {
      return (
        ingredients: const <SecureAiIngredient>[],
        missingIngredients: const [
          (name: 'Flour', quantity: 60, unit: 'g'),
          (name: 'Cream', quantity: 30, unit: 'ml'),
        ],
      );
    }

    return (
      ingredients: const [SecureAiIngredient('item-a', 1, 'L')],
      missingIngredients: const <({String name, num quantity, String unit})>[],
    );
  }
}

class _UnsubmittedIngredientCreator implements WorkspaceInventoryCreator {
  @override
  Future<WorkspaceInventoryCreateResult> createItem(
    WorkspaceInventoryCreateRequest request,
  ) async => throw StateError('Opening registration must not create inventory');
}

class _Updater implements WorkspaceInventoryUpdater {
  final List<Object> outcomes;
  final requests = <WorkspaceInventoryUpdateRequest>[];

  _Updater(this.outcomes);

  @override
  Future<WorkspaceInventoryUpdateResult> updateItem(
    WorkspaceInventoryUpdateRequest request,
  ) async {
    requests.add(request);
    final outcome = outcomes.removeAt(0);
    if (outcome is Future<WorkspaceInventoryUpdateResult>) return outcome;
    if (outcome is WorkspaceInventoryUpdateResult) return outcome;
    throw outcome;
  }
}

class _Source implements WorkspaceInventoryDataSource {
  List<WorkspaceInventoryDocument> documents;
  int subscriptions = 0;
  _Source(this.documents);

  @override
  Future<List<WorkspaceInventoryDocument>> readCollection(String path) async =>
      documents;

  @override
  Stream<List<WorkspaceInventoryDocument>> watchCollection(String path) {
    subscriptions++;
    return Stream.value(documents);
  }
}

WorkspaceInventoryRepository _repository(InventoryItem item) =>
    WorkspaceInventoryRepository(
      session: _session,
      dataSource: _Source([
        WorkspaceInventoryDocument(
          id: item.id,
          data: {
            'name': item.name,
            'category': item.category,
            'quantity': item.quantity,
            'unit': item.unit,
            'expiryDate': item.expiryDate,
            'imageUrl': item.imageUrl,
            'createdAt': item.createdAt,
            'version': item.version,
          },
        ),
      ]),
    );

Widget _app({
  required InventoryItem item,
  WorkspaceInventoryUpdater? updater,
  WorkspaceInventoryRepository? repository,
  bool verified = true,
  String Function()? keyFactory,
}) => MaterialApp(
  theme: AppTheme.light,
  home: Builder(
    builder: (context) => Scaffold(
      body: TextButton(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => EditItemPage(
              item: item,
              workspaceSession: verified ? _session : null,
              updater: updater,
              repository: repository,
              idempotencyKeyFactory: keyFactory,
            ),
          ),
        ),
        child: const Text('Open Edit'),
      ),
    ),
  ),
);

Future<void> _open(WidgetTester tester) async {
  await tester.tap(find.text('Open Edit'));
  await tester.pumpAndSettle();
}

Future<void> _save(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Save Changes'));
  await tester.tap(find.text('Save Changes'));
}

Future<void> _settleMutation(WidgetTester tester) async {
  // Flush stream cleanup before the next advance of the fake clock.
  for (var turn = 0; turn < 3; turn++) {
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  }
  await tester.pumpAndSettle();
}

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

// Preload the real catalog outside the widget test fake clock.
// Larger JSON assets can otherwise decode through a background isolate.
late String _preloadedInventoryCatalog;

class _CatalogTestAssetBundle extends PlatformAssetBundle {
  @override
  Future<String> loadString(String key, {bool cache = true}) async {
    if (key == InventoryCatalog.asset) {
      return _preloadedInventoryCatalog;
    }
    return super.loadString(key, cache: cache);
  }
}

void main() {
  testWidgets('Workspace Menu R4 Owner confirmed mutation lifecycle', (
    tester,
  ) async {
    final workspace = menu_home.e8Session();
    final engine = journal.FakeTransactionalJournalEngine();

    final menuJournal = menu_journal.WorkspaceMenuJournal(
      store: journal.store(engine),
      projectId: 'synthetic-project',
      workspace: workspace,
    );

    final routes = <String>[];
    final mutations = <String>[];
    final keys = <String>{};
    final records = <String, Map<String, dynamic>>{};

    Map<String, dynamic>? original;
    Map<String, dynamic>? receipt;
    String? pendingOperation;

    Object? transportError;

    http.Response response(Map<String, dynamic> data) => http.Response(
      jsonEncode(data),
      200,
      headers: {'content-type': 'application/json'},
    );

    final client = menu_mock.MockClient((request) async {
      try {
        final route = request.url.path;
        routes.add(route);

        final body = jsonDecode(request.body) as Map<String, dynamic>;

        if (route == '/workspace-menu/list') {
          expect(body['expectedCafeId'], workspace.cafeId);

          return response({
            'schemaVersion': 1,
            'cafeId': workspace.cafeId,
            'menus': [
              for (final record in records.values)
                if (record['state'] == body['mode']) record,
            ],
            'nextCursor': null,
          });
        }

        expect(await menuJournal.pending(), isNotNull);

        if (route == '/workspace-menu/status') {
          expect(body['operation'], pendingOperation);
          expect(body['original'], original);
          expect(receipt, isNotNull);

          return response({
            'schemaVersion': 1,
            'status': 'committed',
            'result': {...receipt!, 'replayed': true},
          });
        }

        final operation = route.split('/').last;

        expect(operation, isIn(['create', 'update', 'archive', 'restore']));

        expect(body['expectedCafeId'], workspace.cafeId);
        expect(
          body['expectedMembershipGeneration'],
          workspace.membershipGeneration,
        );

        final key = body['idempotencyKey'];
        expect(key, isA<String>());
        expect(keys.add(key as String), isTrue);

        final previous = records['menu-1'];

        if (operation == 'create') {
          expect(previous, isNull);
        } else {
          expect(previous, isNotNull);
          expect(body['menuId'], 'menu-1');
          expect(body['expectedVersion'], previous!['version']);
        }

        // Accept only the existing request configuration shape.
        // Validate the exact submitted values independently.
        if (operation == 'create' || operation == 'update') {
          final configuration = body['configuration'] is Map
              ? Map<String, dynamic>.from(body['configuration'] as Map)
              : body;

          expect(
            configuration['menuName'],
            operation == 'create' ? 'Synthetic Soup' : 'Updated Soup',
          );

          expect(
            configuration['sellingPriceSen'],
            operation == 'create' ? 550 : 650,
          );

          expect(configuration['servingYield'], 2);

          expect(configuration['ingredientRequirements'], [
            {'itemId': 'item-a', 'unit': 'L', 'quantity': '1'},
          ]);

          records['menu-1'] = {
            'menuId': 'menu-1',
            'cafeId': workspace.cafeId,
            'configuration': 'registered',
            'state': 'active',
            'menuName': configuration['menuName'],
            'sellingPriceSen': configuration['sellingPriceSen'],
            'servingYield': configuration['servingYield'],
            'photoId': configuration['photoId'],
            'ingredientRequirements': configuration['ingredientRequirements'],
            'version': operation == 'create'
                ? 1
                : (previous!['version'] as int) + 1,
          };
        } else {
          expect(
            previous!['state'],
            operation == 'archive' ? 'active' : 'archived',
          );

          records['menu-1'] = {
            ...previous,
            'state': operation == 'archive' ? 'archived' : 'active',
            'version': (previous['version'] as int) + 1,
          };
        }

        mutations.add(operation);
        pendingOperation = operation;
        original = body;

        receipt = {
          'schemaVersion': 1,
          'menuId': 'menu-1',
          'cafeId': workspace.cafeId,
          'version': records['menu-1']!['version'],
          'state': records['menu-1']!['state'],
          'replayed': false,
        };

        return response(receipt!);
      } catch (error) {
        transportError = error;
        rethrow;
      }
    });

    final service = menu_business.BusinessInsightsService(
      workspace: workspace,
      currentWorkspace: () => workspace,
      transport: menu_business.BusinessInsightsTransport(
        client: client,
        origin: Uri.https('fixture.invalid', ''),
        freshToken: () async => 'synthetic-token',
        requireCurrent: () {},
      ),
    );

    final coordinator = menu_business.WorkspaceMenuCoordinator(
      service: service,
      journal: menuJournal,
    );

    final source = _Source([
      WorkspaceInventoryDocument(
        id: 'item-a',
        data: {
          'name': 'Milk',
          'category': 'Dairy',
          'quantity': 0,
          'unit': 'L',
          'expiryDate': DateTime(2030, 1, 2),
          'imageUrl': '',
          'createdAt': DateTime(2026),
          'version': 1,
        },
      ),
    ]);

    final repository = WorkspaceInventoryRepository(
      session: workspace,
      dataSource: source,
    );

    final aiTransport = _SmartMenuFixture();
    final ai = SecureAiService(
      pilotPolicy: AndroidPilotPolicy.parse(
        const {},
        isWeb: false,
        platform: TargetPlatform.android,
      ),
      currentSession: () => workspace,
      transport: aiTransport,
    );

    Future<void> advance(String stage) async {
      debugPrint('R4: $stage');

      for (var turn = 0; turn < 20; turn++) {
        await tester.pump(const Duration(milliseconds: 100));

        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        });
      }

      expect(transportError, isNull, reason: stage);
      expect(tester.takeException(), isNull, reason: stage);
    }

    Future<void> tap(Finder finder, String stage) async {
      expect(finder, findsOneWidget, reason: stage);
      await tester.ensureVisible(finder);
      await tester.pump();
      await tester.tap(finder);
      await advance(stage);
    }

    Future<void> enter(String label, String value) async {
      final field = find.widgetWithText(TextFormField, label);

      expect(field, findsOneWidget);
      await tester.ensureVisible(field);
      await tester.enterText(field, value);
      await tester.pump();
    }

    Future<void> verifyCommitted(String operation, int version) async {
      expect(mutations.last, operation);
      expect(records['menu-1']!['version'], version);
      expect(coordinator.isBusy, isFalse);

      await tester.runAsync(() async {
        expect(await menuJournal.pending(), isNull);
      });

      expect(
        routes.where((route) => route == '/workspace-menu/$operation'),
        hasLength(1),
      );

      expect(
        routes.where((route) => route == '/workspace-menu/status'),
        hasLength(version),
      );

      expect(engine.commits, version * 2);
    }

    final malayDark = ValueNotifier(false);
    try {
      await tester.pumpWidget(
        DefaultAssetBundle(
          bundle: _CatalogTestAssetBundle(),
          child: ValueListenableBuilder<bool>(
            valueListenable: malayDark,
            builder: (context, localized, _) => MaterialApp(
              locale: localized ? const Locale('ms') : const Locale('en'),
              supportedLocales: const [Locale('en'), Locale('ms')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              theme: localized ? AppTheme.dark : AppTheme.light,
              home: Scaffold(
                body: InventoryPage(
                  workspaceSession: workspace,
                  repository: repository,
                  inventoryCreator: _UnsubmittedIngredientCreator(),
                  menuService: service,
                  menuCoordinator: coordinator,
                  menuAi: ai,
                  movementReader: EmptyHistoryMovementReader(),
                  activityReader: EmptyHistoryActivityReader(),
                ),
              ),
            ),
          ),
        ),
      );

      await advance('Inventory mounted');
      await tap(find.text('Menu'), 'Menu opened');

      final transferred = InventoryPage.addAiSuggestion(
        tester.element(find.byType(InventoryPage)),
        coordinator: coordinator,
        repository: repository,
        recipe: const SecureAiRecipe(
          'Transferred Soup',
          [SecureAiIngredient('item-a', 0.25, 'L')],
          ['Mix'],
          'Uses milk',
        ),
        isCurrent: () => true,
      );
      await advance('Transfer opened existing editor');
      String value(String label) => tester
          .widget<TextFormField>(find.widgetWithText(TextFormField, label))
          .controller!
          .text;
      expect(value('Menu Name'), 'Transferred Soup');
      expect(value('Serving Yield (1-20)'), '1');
      expect(value('Quantity'), '0.25');
      expect(value('Selling Price (RM)'), isEmpty);
      expect(mutations, isEmpty);
      expect(aiTransport.names, isEmpty);
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await advance('Transfer cancelled');
      await transferred;

      await tap(find.byTooltip('Add Menu'), 'Create editor opened');

      await enter('Menu Name', 'Synthetic Soup');
      await enter('Selling Price (RM)', '5.50');
      await enter('Serving Yield (1-20)', '2');

      // A menu without any configured ingredients must not mutate storage.
      final incompleteSave = find.widgetWithText(FilledButton, 'Save Menu');
      expect(incompleteSave, findsOneWidget);
      tester.testTextInput.hide();
      await tester.pump();
      await tester.ensureVisible(incompleteSave);
      await tester.pump();

      final incompleteButton = tester.widget<FilledButton>(incompleteSave);

      if (incompleteButton.onPressed != null) {
        await tester.tap(incompleteSave);
        await tester.pump();
      }

      expect(mutations, isEmpty);
      expect(find.text('Auto-Fill Ingredients'), findsOneWidget);

      expect(find.widgetWithText(TextFormField, 'Quantity'), findsNothing);

      // An all-missing result must remain a draft and never mutate storage.
      aiTransport.allMissing = true;

      aiTransport.release = Completer<void>();
      final autoFill = find.text('Auto-Fill Ingredients');
      await tester.ensureVisible(autoFill);
      await tester.pump();
      await tester.tap(autoFill);
      await tester.pump();
      final loading = find.widgetWithText(TextButton, 'Getting Ingredients...');
      expect(tester.widget<TextButton>(loading).onPressed, isNull);
      await tester.tap(loading);
      expect(aiTransport.names, ['Synthetic Soup']);
      aiTransport.release!.complete();
      await advance('All-missing Smart Menu result');

      expect(aiTransport.names, ['Synthetic Soup']);
      expect(mutations, isEmpty);
      expect(find.widgetWithText(TextFormField, 'Quantity'), findsNothing);

      final missingFlour = find.byKey(const ValueKey(('missing', 'Flour')));
      final missingCream = find.byKey(const ValueKey(('missing', 'Cream')));

      expect(missingFlour, findsOneWidget);
      expect(missingCream, findsOneWidget);

      final flourField = tester.widget<InputDecorator>(
        find.descendant(
          of: missingFlour,
          matching: find.byType(InputDecorator),
        ),
      );

      final creamField = tester.widget<InputDecorator>(
        find.descendant(
          of: missingCream,
          matching: find.byType(InputDecorator),
        ),
      );

      expect(flourField.decoration.labelText, 'Missing: Flour');
      expect(flourField.decoration.helperText, '60 g');
      expect(creamField.decoration.labelText, 'Missing: Cream');
      expect(creamField.decoration.helperText, '30 ml');

      tester.testTextInput.hide();
      await tester.pump();

      final blockedSave = find.widgetWithText(FilledButton, 'Save Menu');

      expect(blockedSave, findsOneWidget);
      await tester.ensureVisible(blockedSave);
      await tester.pump();

      final blockedButton = tester.widget<FilledButton>(blockedSave);

      if (blockedButton.onPressed != null) {
        await tester.tap(blockedSave);
        await tester.pump();
      }

      expect(mutations, isEmpty);
      expect(missingFlour, findsOneWidget);
      expect(missingCream, findsOneWidget);
      expect(aiTransport.names, ['Synthetic Soup']);

      malayDark.value = true;
      await advance('Malay dark draft');
      final malayAutoFill = find.text('Isi Bahan Automatik');
      expect(malayAutoFill, findsOneWidget);
      expect(
        Theme.of(tester.element(malayAutoFill)).brightness,
        Brightness.dark,
      );
      malayDark.value = false;
      await advance('English light draft');

      await tap(find.text('Register Inventory Item'), 'Registration opened');
      expect(find.byType(AddItemPage), findsOneWidget);
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await advance('Registration cancelled');
      expect(value('Menu Name'), 'Synthetic Soup');
      expect(missingFlour, findsOneWidget);
      expect(missingCream, findsOneWidget);
      expect(aiTransport.names, ['Synthetic Soup']);

      await tap(missingCream, 'Compatible mapping opened');
      await tap(find.text('Milk').last, 'Compatible mapping selected');
      expect(missingFlour, findsOneWidget);
      expect(missingCream, findsNothing);
      expect(value('Quantity'), '0.03');
      expect(value('Menu Name'), 'Synthetic Soup');
      expect(value('Selling Price (RM)'), '5.50');
      expect(mutations, isEmpty);
      expect(aiTransport.names, ['Synthetic Soup']);

      // A deliberate new match may replace the unresolved draft.
      aiTransport.allMissing = false;

      await tap(find.text('Auto-Fill Ingredients'), 'Auto-fill requested');
      await tap(find.text('Replace Ingredients'), 'Replace confirmed');

      expect(aiTransport.names, ['Synthetic Soup', 'Synthetic Soup']);
      expect(missingFlour, findsNothing);
      expect(missingCream, findsNothing);
      expect(value('Quantity'), '1');
      expect(mutations, isEmpty);

      tester.testTextInput.hide();
      await tester.pump();

      await tap(
        find.widgetWithText(FilledButton, 'Save Menu'),
        'Create submitted',
      );

      await verifyCommitted('create', 1);
      expect(find.text('Synthetic Soup'), findsOneWidget);

      await tap(find.text('Synthetic Soup'), 'Created menu details');

      await tap(find.text('Edit Menu'), 'Update editor opened');

      await enter('Menu Name', 'Updated Soup');
      await enter('Selling Price (RM)', '6.50');

      tester.testTextInput.hide();
      await tester.pump();

      await tap(
        find.widgetWithText(FilledButton, 'Save Menu'),
        'Update submitted',
      );

      await verifyCommitted('update', 2);
      expect(find.text('Updated Soup'), findsOneWidget);
      expect(find.text('Synthetic Soup'), findsNothing);

      await tap(find.text('Updated Soup'), 'Updated menu details');

      await tap(find.text('Deactivate'), 'Deactivate dialog');

      expect(find.text('Deactivate Menu?'), findsOneWidget);

      await tap(find.text('Confirm'), 'Deactivate confirmed');

      await verifyCommitted('archive', 3);

      expect(records['menu-1']!['state'], 'archived');
      expect(find.text('Updated Soup'), findsNothing);

      await tap(find.text('Inactive'), 'Inactive list');

      await tap(find.text('Updated Soup'), 'Inactive menu details');

      expect(find.text('Check Stock & Prepare'), findsNothing);

      await tap(find.text('Activate'), 'Activate dialog');

      expect(find.text('Activate Menu?'), findsOneWidget);

      await tap(find.text('Confirm'), 'Activate confirmed');

      await verifyCommitted('restore', 4);

      expect(records['menu-1']!['state'], 'active');
      expect(find.text('Updated Soup'), findsNothing);

      await tap(find.text('Active'), 'Active list restored');

      expect(find.text('Updated Soup'), findsOneWidget);

      expect(mutations, ['create', 'update', 'archive', 'restore']);

      expect(keys, hasLength(4));
      expect(engine.commits, 8);

      // Menu management must not mutate ingredient stock.
      expect(source.documents, hasLength(1));
      expect(
        routes.every((route) => route.startsWith('/workspace-menu/')),
        isTrue,
      );
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await advance('Fixture disposed');
      malayDark.dispose();
      client.close();
      workspace.dispose();
    }
  });

  group('Workspace Menu R3 qualification', () {
    for (final owner in <bool>[true, false]) {
      testWidgets('${owner ? "Owner" : "Staff"} Menu interaction', (
        tester,
      ) async {
        final workspace = menu_home.e8Session(
          role: owner ? CafeRole.owner : CafeRole.staff,
        );

        final routes = <String>[];
        final modes = <String>[];

        Future<void> advance(String stage) async {
          for (var turn = 0; turn < 12; turn++) {
            await tester.pump(const Duration(milliseconds: 100));

            await tester.runAsync(() async {
              await Future<void>.delayed(const Duration(milliseconds: 10));
            });
          }

          expect(tester.takeException(), isNull, reason: stage);
        }

        final client = menu_mock.MockClient((request) async {
          routes.add(request.url.path);

          expect(request.url.path, '/workspace-menu/list');

          final body = jsonDecode(request.body) as Map<String, dynamic>;

          final mode = body['mode'] as String;
          modes.add(mode);

          expect(body['expectedCafeId'], workspace.cafeId);

          return http.Response(
            jsonEncode({
              'schemaVersion': 1,
              'cafeId': workspace.cafeId,
              'menus': [
                {
                  'menuId': 'menu-1',
                  'cafeId': workspace.cafeId,
                  'configuration': 'registered',
                  'state': mode,
                  'menuName': 'Synthetic Soup',
                  'sellingPriceSen': 500,
                  'servingYield': 2,
                  'version': 1,
                  'photoId': null,
                  'ingredientRequirements': [
                    {'itemId': 'item-a', 'unit': 'L', 'quantity': '1'},
                  ],
                },
              ],
              'nextCursor': null,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        });

        final service = menu_business.BusinessInsightsService(
          workspace: workspace,
          currentWorkspace: () => workspace,
          transport: menu_business.BusinessInsightsTransport(
            client: client,
            origin: Uri.https('fixture.invalid', ''),
            freshToken: () async => 'synthetic-token',
            requireCurrent: () {},
          ),
        );

        final engine = journal.FakeTransactionalJournalEngine();

        final coordinator = menu_business.WorkspaceMenuCoordinator(
          service: service,
          journal: menu_journal.WorkspaceMenuJournal(
            store: journal.store(engine),
            projectId: 'synthetic-project',
            workspace: workspace,
          ),
        );

        final source = _Source([
          WorkspaceInventoryDocument(
            id: 'item-a',
            data: {
              'name': 'Milk',
              'category': 'Dairy',
              'quantity': 4,
              'unit': 'L',
              'expiryDate': DateTime(2030, 1, 2),
              'imageUrl': '',
              'createdAt': DateTime(2026),
              'version': 1,
            },
          ),
        ]);

        final repository = WorkspaceInventoryRepository(
          session: workspace,
          dataSource: source,
        );

        Future<void> closeModal() async {
          tester.state<NavigatorState>(find.byType(Navigator).first).pop();

          await advance('Modal dismissed');
        }

        Future<void> verifyEditor(String title) async {
          expect(find.text(title), findsWidgets);

          final save = find.widgetWithText(FilledButton, 'Save Menu');

          expect(save, findsOneWidget);

          expect(
            tester.widget<FilledButton>(save).onPressed,
            isNotNull,
            reason: 'Ingredient stream must be ready',
          );

          expect(source.subscriptions, greaterThan(0));
        }

        try {
          await tester.pumpWidget(
            DefaultAssetBundle(
              bundle: _CatalogTestAssetBundle(),
              child: MaterialApp(
                theme: AppTheme.light,
                home: Scaffold(
                  body: InventoryPage(
                    workspaceSession: workspace,
                    repository: repository,
                    menuService: service,
                    menuCoordinator: coordinator,
                    movementReader: EmptyHistoryMovementReader(),
                    activityReader: EmptyHistoryActivityReader(),
                  ),
                ),
              ),
            ),
          );

          await advance('Inventory mounted');

          await tester.tap(find.text('Menu'));
          await advance('Menu loaded');

          expect(find.text('Synthetic Soup'), findsOneWidget);
          expect(modes, contains('active'));

          expect(
            find.byTooltip('Add Menu'),
            owner ? findsOneWidget : findsNothing,
          );

          expect(find.text('Inactive'), owner ? findsOneWidget : findsNothing);

          await tester.tap(find.text('Synthetic Soup'));
          await advance('Menu details opened');

          expect(find.text('Check Stock & Prepare'), findsOneWidget);

          expect(find.text('Edit Menu'), owner ? findsOneWidget : findsNothing);

          expect(
            find.text('Deactivate'),
            owner ? findsOneWidget : findsNothing,
          );

          if (owner) {
            await tester.tap(find.text('Edit Menu'));
            await advance('Edit Menu opened');

            await verifyEditor('Edit Menu');

            final nameField = find.byWidgetPredicate(
              (widget) =>
                  widget is TextFormField &&
                  widget.controller?.text == 'Synthetic Soup',
            );

            expect(nameField, findsOneWidget);

            await closeModal();

            // Normalize navigation if details remain open.
            if (find.text('Check Stock & Prepare').evaluate().isNotEmpty) {
              await closeModal();
            }

            await tester.tap(find.byTooltip('Add Menu'));
            await advance('Add Menu opened');

            await verifyEditor('Add Menu');
            await closeModal();

            await tester.tap(find.text('Synthetic Soup'));
            await advance('Active details opened');

            await tester.tap(find.text('Deactivate'));
            await advance('Deactivate confirmation');

            expect(find.text('Deactivate Menu?'), findsOneWidget);

            await tester.tap(find.text('Cancel'));
            await advance('Deactivate cancelled');

            if (find.text('Check Stock & Prepare').evaluate().isNotEmpty) {
              await closeModal();
            }

            await tester.tap(find.text('Inactive'));
            await advance('Inactive Menu loaded');

            expect(modes, contains('archived'));
            expect(find.byTooltip('Add Menu'), findsNothing);

            await tester.tap(find.text('Synthetic Soup'));
            await advance('Inactive details opened');

            expect(find.text('Activate'), findsOneWidget);
            expect(find.text('Edit Menu'), findsNothing);
            expect(find.text('Check Stock & Prepare'), findsNothing);

            await tester.tap(find.text('Activate'));
            await advance('Activate confirmation');

            expect(find.text('Activate Menu?'), findsOneWidget);

            await tester.tap(find.text('Cancel'));
            await advance('Activate cancelled');
          } else {
            await closeModal();
            expect(modes, everyElement('active'));
          }

          expect(routes, isNotEmpty);
          expect(routes, everyElement('/workspace-menu/list'));
          expect(engine.commits, 0);
          expect(tester.takeException(), isNull);
        } finally {
          await tester.pumpWidget(const SizedBox.shrink());
          await advance('Fixture disposed');
          client.close();
          workspace.dispose();
        }
      });
    }
  });

  setUpAll(() async {
    _preloadedInventoryCatalog = await rootBundle.loadString(
      InventoryCatalog.asset,
    );
  });

  for (final theme in [AppTheme.light, AppTheme.dark]) {
    testWidgets('Edit Item form respects ${theme.brightness.name} theme', (
      tester,
    ) async {
      final item = _item();
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: EditItemPage(
            item: item,
            workspaceSession: _session,
            updater: _Updater([]),
            repository: _repository(item),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final scaffold = tester.element(find.byType(Scaffold));
      expect(
        Theme.of(scaffold).scaffoldBackgroundColor,
        theme.colorScheme.surface,
      );
      final stock = tester.widget<Container>(
        find.byKey(const ValueKey('edit-current-stock')),
      );
      expect(
        (stock.decoration! as BoxDecoration).color,
        theme.colorScheme.surfaceContainer,
      );
      expect(find.text('Save Changes'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
  for (final mode in ['changed', 'unchanged', 'lost']) {
    testWidgets('REAL guarded Edit Item confirms and refreshes: $mode', (
      tester,
    ) async {
      final lost = mode == 'lost';
      final changed = mode != 'unchanged';
      final initial = _item();
      final confirmed = changed
          ? _item(name: 'Fresh Milk', version: 2)
          : initial;
      final result = {
        'cafeId': 'cafe',
        'itemId': initial.id,
        'updated': changed,
        'version': confirmed.version,
      };
      final source = _Source([
        WorkspaceInventoryDocument(id: initial.id, data: initial.toMap()),
      ]);
      final engine = journal.FakeTransactionalJournalEngine();
      final store = journal.store(engine);
      final fixture = transport.Fixture();
      addTearDown(fixture.close);
      const project = HttpsWorkspaceInventory.realProject;
      Map<String, dynamic>? original;
      void publishConfirmedItem() {
        source.documents = [
          WorkspaceInventoryDocument(id: confirmed.id, data: confirmed.toMap()),
        ];
      }

      fixture.client = transport.FakeClient((sent) async {
        final data =
            jsonDecode((sent as http.Request).body) as Map<String, dynamic>;
        if (sent.url.path == '/inventory/reconcile') {
          expect(data, {'operation': 'update', 'request': original});
          publishConfirmedItem();
          return transport.response({'state': 'committed', 'result': result});
        }
        expect(sent.url.path, '/inventory/update');
        expect(original, isNull);
        original = data;
        expect(data, {
          'idempotencyKey': data['idempotencyKey'],
          'itemId': initial.id,
          'expectedVersion': initial.version,
          'expectedCafeId': 'cafe',
          'expectedMembershipGeneration': 3,
          'name': confirmed.name,
          'category': initial.category,
          'unit': initial.unit,
          'expiryDate': '2030-01-02T00:00:00.000Z',
          'imageUrl': initial.imageUrl,
        });
        final key = jsonEncode([
          project,
          'staff',
          'update',
          data['idempotencyKey'],
        ]);
        expect((await store.mutations.read(key) as Map)['state'], 'dispatched');
        if (lost) throw http.ClientException('synthetic lost response');
        publishConfirmedItem();
        return transport.response(result);
      });

      Future<void> openInventory(int revision) async {
        final workspace = transport.workspace(uid: 'staff', generation: 3);
        fixture.current = transport.snapshot(
          workspace,
          uid: 'staff',
          project: project,
          revision: revision,
        );
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: InventoryPage(
              workspaceSession: workspace,
              repository: WorkspaceInventoryRepository(
                session: workspace,
                dataSource: source,
              ),
              inventoryUpdater: fixture.realAdapter(journal.store(engine)),
              movementReader: EmptyHistoryMovementReader(),
              activityReader: EmptyHistoryActivityReader(),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      Future<void> editItem() async {
        await tester.tap(find.text(initial.name));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Edit Item'));
        await tester.pumpAndSettle();
        if (changed) {
          await tester.enterText(find.byType(TextField).first, confirmed.name);
        }
        await _save(tester);
        await _settleMutation(tester);
      }

      await openInventory(1);
      var before = source.subscriptions;
      await editItem();
      if (lost) {
        expect(find.textContaining('Confirmation pending'), findsOneWidget);
        expect(
          tester
              .widget<FilledButton>(
                find.widgetWithText(FilledButton, 'Save Changes'),
              )
              .onPressed,
          isNull,
        );
        fixture.current!.workspace.invalidate();
        await tester.pumpWidget(const SizedBox.shrink());
        await openInventory(2);
        await editItem();
        expect(find.textContaining('Confirmation pending'), findsOneWidget);
        expect(fixture.client.requests, hasLength(1));
        await tester.pageBack();
        await tester.pumpAndSettle();
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.byTooltip('Inventory recovery'), findsNothing);

        final verifier = fixture.realAdapter(journal.store(engine));
        await tester.runAsync(() async {
          await verifier.recoverPending();
        });

        // Refresh the fake snapshot source on a fresh session.
        fixture.current!.workspace.invalidate();
        await tester.pumpWidget(const SizedBox.shrink());
        before = source.subscriptions;
        await openInventory(3);
      } else {
        expect(
          find.text(
            changed ? 'Item updated successfully' : 'No changes were needed.',
          ),
          findsOneWidget,
        );
      }
      expect(source.subscriptions, before + 1);
      await tester.tap(find.text(confirmed.name));
      await tester.pumpAndSettle();
      final history = find.byKey(const ValueKey('open-stock-history'));
      await tester.scrollUntilVisible(history, 240);
      expect(history.hitTestable(), findsOneWidget);
      expect(fixture.client.requests.map((request) => request.url.path), [
        '/inventory/update',
        if (lost) '/inventory/reconcile',
      ]);
    });
  }

  testWidgets(
    'verified Edit requires an explicit updater before allocating a key',
    (tester) async {
      var keys = 0;
      await tester.pumpWidget(
        _app(item: _item(), keyFactory: () => 'edit-key-${++keys}'),
      );
      await _open(tester);
      await _save(tester);
      await tester.pump();

      expect(
        find.text('Secure inventory updates are unavailable.'),
        findsOneWidget,
      );
      expect(find.byType(EditItemPage), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(keys, 0);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'uncertain HTTPS edit neither auto-retries nor offers stale reload',
    (tester) async {
      var keys = 0;
      final updater = _Updater([
        InventoryHttpsUpdateException(
          WorkspaceInventoryUpdateFailure.stale,
          const InventoryHttpsFailure('aborted', outcomeUnknown: true),
        ),
      ]);
      await tester.pumpWidget(
        _app(
          item: _item(),
          updater: updater,
          keyFactory: () => 'unknown-edit-${++keys}',
        ),
      );
      await _open(tester);
      await _save(tester);
      await tester.pumpAndSettle();

      expect(
        find.textContaining('The item update could not be confirmed'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('reload-latest-item')), findsNothing);
      expect(find.byType(EditItemPage), findsOneWidget);
      expect(updater.requests, hasLength(1));
      expect(keys, 1);
    },
  );

  for (final invalid in [false, true]) {
    testWidgets('direct Edit invalid=$invalid rejects injected updater', (
      tester,
    ) async {
      final updater = _Updater([]);
      var keys = 0;
      await tester.pumpWidget(
        AndroidPilotAuthScope(
          dependencies: AndroidPilotAuthDependencies(
            policy: _pilotPolicy(invalid),
          ),
          child: MaterialApp(
            home: EditItemPage(
              item: _item(),
              workspaceSession: _session,
              updater: updater,
              idempotencyKeyFactory: () {
                keys++;
                return 'edit-request-01';
              },
            ),
          ),
        ),
      );
      expect(find.byType(PilotAccessBlockedPage), findsOneWidget);
      expect(updater.requests, isEmpty);
      expect(keys, 0);
      await tester.pumpWidget(const SizedBox());
    });
    testWidgets(
      'captured valid Edit callback invalid=$invalid allocates nothing',
      (tester) async {
        var policy = _normalPolicy;
        late StateSetter update;
        final updater = _Updater([]), item = _item();
        var keys = 0;
        await tester.pumpWidget(
          StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return AndroidPilotAuthScope(
                dependencies: AndroidPilotAuthDependencies(policy: policy),
                child: MaterialApp(
                  home: EditItemPage(
                    item: item,
                    workspaceSession: _session,
                    updater: updater,
                    idempotencyKeyFactory: () {
                      keys++;
                      return 'edit-request-01';
                    },
                  ),
                ),
              );
            },
          ),
        );
        final submit = tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Save Changes'),
            )
            .onPressed!;
        update(() => policy = _pilotPolicy(invalid));
        await tester.pump();
        submit();
        submit();
        await tester.pump();
        expect(updater.requests, isEmpty);
        expect(keys, 0);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
  testWidgets('pending Edit does not publish after policy replacement', (
    tester,
  ) async {
    final pending = Completer<WorkspaceInventoryUpdateResult>(), item = _item();
    final updater = _Updater([pending.future]);
    var policy = _normalPolicy;
    late StateSetter update;
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) {
          update = setState;
          return AndroidPilotAuthScope(
            dependencies: AndroidPilotAuthDependencies(policy: policy),
            child: MaterialApp(
              home: EditItemPage(
                item: item,
                workspaceSession: _session,
                updater: updater,
              ),
            ),
          );
        },
      ),
    );
    tester
        .widget<FilledButton>(find.widgetWithText(FilledButton, 'Save Changes'))
        .onPressed!();
    await tester.pump();
    expect(updater.requests, hasLength(1));
    update(() => policy = _pilotPolicy(false));
    await tester.pump();
    pending.complete(
      const WorkspaceInventoryUpdateResult(
        itemId: 'item-a',
        updated: true,
        version: 2,
      ),
    );
    await tester.pump();
    expect(find.text('Item updated successfully'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  test('legacy items use version 1 while invalid versions fail closed', () {
    final legacy = InventoryItem.fromMap('legacy', {
      'name': 'Legacy',
      'category': 'General',
      'quantity': 1,
      'expiryDate': DateTime(2030),
      'createdAt': DateTime(2029),
    });
    expect(legacy.version, 1);
    expect(
      () => InventoryItem.fromMap('invalid', {
        'name': 'Invalid',
        'category': 'General',
        'quantity': 1,
        'expiryDate': DateTime(2030),
        'createdAt': DateTime(2029),
        'version': 0,
      }),
      throwsFormatException,
    );
  });

  testWidgets('prefills metadata and keeps quantity read-only', (tester) async {
    final updater = _Updater([
      const WorkspaceInventoryUpdateResult(
        itemId: 'item-a',
        updated: false,
        version: 1,
      ),
    ]);
    await tester.pumpWidget(
      DefaultAssetBundle(
        bundle: _CatalogTestAssetBundle(),
        child: _app(item: _item(), updater: updater),
      ),
    );
    await _open(tester);

    expect(find.text('Milk'), findsOneWidget);
    expect(find.text('Dairy'), findsOneWidget);
    expect(find.text('4 L'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('edit-current-stock')),
        matching: find.byType(EditableText),
      ),
      findsNothing,
    );
    expect(find.byType(DropdownButton<String>), findsOneWidget);
    await tester.tap(find.text('Change photo'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.byType(TextFormField), findsNothing);
    expect(find.text('Take photo'), findsNothing);
    expect(find.text('Choose from gallery'), findsNothing);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    final image = tester.widget<Image>(find.byType(Image).first);
    expect((image.image as NetworkImage).url, 'https://example.test/milk.png');
    await _save(tester);
    await tester.pumpAndSettle();
    expect(updater.requests.single.imageUrl, 'https://example.test/milk.png');
  });

  testWidgets(
    'Edit category validates, cancels and applies a normalized name',
    (tester) async {
      final updater = _Updater([]);
      await tester.pumpWidget(_app(item: _item(), updater: updater));
      await _open(tester);
      Future<void> openCategory() async {
        await tester.tap(find.byType(DropdownButton<String>));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Custom category…').last);
        await tester.pumpAndSettle();
      }

      await openCategory();
      final dialog = find.byType(AlertDialog);
      final input = find.descendant(
        of: dialog,
        matching: find.byType(TextFormField),
      );
      await tester.tap(find.text('Use category'));
      await tester.pumpAndSettle();
      expect(
        find.text('Enter a category name of up to 60 characters.'),
        findsOneWidget,
      );
      await tester.enterText(input, 'Fresh produce');
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Dairy'), findsOneWidget);
      await openCategory();
      await tester.enterText(input, '  Fresh   produce  ');
      await tester.tap(find.text('Use category'));
      await tester.pumpAndSettle();
      expect(dialog, findsNothing);
      expect(find.text('Fresh produce'), findsOneWidget);
      expect(updater.requests, isEmpty);

      final expiry = find.byKey(const ValueKey('edit-expiry-date'));
      await tester.ensureVisible(expiry);
      await tester.tap(expiry);
      await tester.pumpAndSettle();
      expect(find.byType(DatePickerDialog), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(DatePickerDialog), findsNothing);
      await tester.tap(expiry);
      await tester.pumpAndSettle();
      final picker = find.byType(DatePickerDialog);
      await tester.tap(find.descendant(of: picker, matching: find.text('15')));
      await tester.tap(find.descendant(of: picker, matching: find.text('OK')));
      await tester.pumpAndSettle();
      expect(picker, findsNothing);
      await tester.tap(expiry);
      await tester.pumpAndSettle();
      expect(
        tester.widget<DatePickerDialog>(picker).initialDate,
        DateTime(2030, 1, 15),
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    },
  );

  testWidgets('Edit replaces an HTTPS photo with the matched catalog asset', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final updater = _Updater([
      const WorkspaceInventoryUpdateException(
        WorkspaceInventoryUpdateFailure.unavailable,
      ),
      const WorkspaceInventoryUpdateResult(
        itemId: 'item-a',
        updated: true,
        version: 2,
      ),
    ]);
    await tester.pumpWidget(
      DefaultAssetBundle(
        bundle: _CatalogTestAssetBundle(),
        child: MaterialApp(
          theme: AppTheme.dark,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(2)),
            child: child!,
          ),
          home: EditItemPage(
            item: _item(),
            workspaceSession: _session,
            updater: updater,
          ),
        ),
      ),
    );
    await tester.tap(find.text('Change photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use catalog photo'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Image>(find.byType(Image).first).image,
      isA<AssetImage>(),
    );
    await _save(tester);
    await tester.pumpAndSettle();
    expect(find.byType(EditItemPage), findsOneWidget);
    expect(find.textContaining('Check your connection'), findsOneWidget);
    tester
        .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
        .clearSnackBars();
    await tester.pumpAndSettle();
    await _save(tester);
    await tester.pumpAndSettle();
    expect(updater.requests.map((request) => request.imageUrl), [
      'https://velora.invalid/inventory-catalog/v1/fresh-milk',
      'https://velora.invalid/inventory-catalog/v1/fresh-milk',
    ]);
    expect(
      updater.requests.first.idempotencyKey,
      updater.requests.last.idempotencyKey,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'a catalog photo replaces a custom item photo without changing its metadata',
    (tester) async {
      final updater = _Updater([
        const WorkspaceInventoryUpdateResult(
          itemId: 'item-a',
          updated: true,
          version: 2,
        ),
      ]);
      await tester.pumpWidget(
        DefaultAssetBundle(
          bundle: _CatalogTestAssetBundle(),
          child: _app(
            item: _item(name: 'House blend'),
            updater: updater,
          ),
        ),
      );
      await _open(tester);
      await tester.tap(find.text('Change photo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Choose from catalog'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Search catalog photos'),
        'pisang',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, 'Banana'));
      await tester.pumpAndSettle();
      await _save(tester);
      await tester.pumpAndSettle();
      final request = updater.requests.single;
      expect(request.name, 'House blend');
      expect(request.category, 'Dairy');
      expect(request.unit, 'L');
      expect(
        request.imageUrl,
        'https://velora.invalid/inventory-catalog/v1/banana',
      );
    },
  );

  testWidgets('removing an item photo only clears its metadata reference', (
    tester,
  ) async {
    final updater = _Updater([
      const WorkspaceInventoryUpdateResult(
        itemId: 'item-a',
        updated: true,
        version: 2,
      ),
    ]);
    await tester.pumpWidget(
      DefaultAssetBundle(
        bundle: _CatalogTestAssetBundle(),
        child: _app(
          item: _item(name: 'House blend no. 8'),
          updater: updater,
        ),
      ),
    );
    await _open(tester);
    await tester.tap(find.text('Change photo'));
    await tester.pumpAndSettle();
    expect(find.text('Use catalog photo'), findsNothing);
    await tester.tap(find.text('Remove photo'));
    await tester.pumpAndSettle();
    expect(find.text('Add photo'), findsOneWidget);
    expect(find.text('Change photo'), findsNothing);
    expect(find.byIcon(Icons.water_drop_outlined), findsOneWidget);
    await _save(tester);
    await tester.pumpAndSettle();
    final request = updater.requests.single;
    expect(request.imageUrl, isEmpty);
    expect(request.unit, 'L');
    expect(request.toCallableData().containsKey('quantity'), isFalse);
  });

  testWidgets('missing workspace or item identity fails closed', (
    tester,
  ) async {
    final updater = _Updater(const []);
    await tester.pumpWidget(
      _app(
        item: _item(id: ''),
        updater: updater,
        verified: false,
      ),
    );
    await _open(tester);
    await _save(tester);
    await tester.pump();

    expect(
      find.textContaining('requires a verified workspace'),
      findsOneWidget,
    );
    expect(updater.requests, isEmpty);
  });

  testWidgets('success disables duplicate taps and returns to Inventory', (
    tester,
  ) async {
    final pending = Completer<WorkspaceInventoryUpdateResult>();
    final updater = _Updater([pending.future]);
    await tester.pumpWidget(
      _app(
        item: _item(),
        updater: updater,
        keyFactory: () => 'fixed-update-key-001',
      ),
    );
    await _open(tester);
    await tester.enterText(find.byType(TextField).first, 'Whole Milk');
    await _save(tester);
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    await tester.tap(find.byType(FilledButton), warnIfMissed: false);
    expect(updater.requests, hasLength(1));
    final request = updater.requests.single;
    expect(request.itemId, 'item-a');
    expect(request.name, 'Whole Milk');
    expect(request.category, 'Dairy');
    expect(request.unit, 'L');
    expect(request.expiryDate, DateTime(2030, 1, 2));
    expect(request.imageUrl, 'https://example.test/milk.png');
    expect(request.expectedVersion, 1);
    expect(request.idempotencyKey, 'fixed-update-key-001');

    pending.complete(
      const WorkspaceInventoryUpdateResult(
        itemId: 'item-a',
        updated: true,
        version: 2,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Open Edit'), findsOneWidget);
  });

  testWidgets('unchanged retry keeps key and changed form rotates it', (
    tester,
  ) async {
    var keyIndex = 0;
    final updater = _Updater([
      const WorkspaceInventoryUpdateException(
        WorkspaceInventoryUpdateFailure.unavailable,
      ),
      const WorkspaceInventoryUpdateException(
        WorkspaceInventoryUpdateFailure.unavailable,
      ),
      const WorkspaceInventoryUpdateResult(
        itemId: 'item-a',
        updated: true,
        version: 2,
      ),
    ]);
    await tester.pumpWidget(
      _app(
        item: _item(),
        updater: updater,
        keyFactory: () => 'update-key-${++keyIndex}'.padRight(16, '0'),
      ),
    );
    await _open(tester);
    await tester.enterText(find.byType(TextField).first, 'Whole Milk');
    await _save(tester);
    await tester.pumpAndSettle();
    tester
        .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
        .clearSnackBars();
    await tester.pumpAndSettle();
    await _save(tester);
    await tester.pumpAndSettle();
    expect(
      updater.requests[1].idempotencyKey,
      updater.requests[0].idempotencyKey,
    );

    tester
        .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
        .clearSnackBars();
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Oat Milk');
    await _save(tester);
    await tester.pumpAndSettle();
    expect(
      updater.requests[2].idempotencyKey,
      isNot(updater.requests[1].idempotencyKey),
    );
  });

  testWidgets('stale edit requires explicit reload before resubmission', (
    tester,
  ) async {
    final refreshed = _item(name: 'Remote Milk', version: 2);
    final updater = _Updater([
      const WorkspaceInventoryUpdateException(
        WorkspaceInventoryUpdateFailure.stale,
      ),
      const WorkspaceInventoryUpdateResult(
        itemId: 'item-a',
        updated: true,
        version: 3,
      ),
    ]);
    await tester.pumpWidget(
      _app(
        item: _item(),
        updater: updater,
        repository: _repository(refreshed),
        keyFactory: () => 'refresh-update-key',
      ),
    );
    await _open(tester);
    await tester.enterText(find.byType(TextField).first, 'Local Milk');
    await _save(tester);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('reload-latest-item')), findsOneWidget);
    expect(find.textContaining('changed elsewhere'), findsWidgets);
    final reload = find.byKey(const ValueKey('reload-latest-item'));
    await tester.ensureVisible(reload);
    await tester.tap(reload);
    await tester.pumpAndSettle();
    expect(find.text('Remote Milk'), findsOneWidget);
    tester
        .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
        .clearSnackBars();
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'Reviewed Milk');
    await _save(tester);
    await tester.pumpAndSettle();
    expect(updater.requests[1].expectedVersion, 2);
  });
}
