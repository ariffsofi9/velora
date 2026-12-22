import 'package:velora/screens/suggestions/restock_suggestion_service.dart';
import 'package:velora/services/android_pilot_policy.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:velora/models/inventory_item.dart';
import 'package:velora/core/theme/app_theme.dart';
import 'package:velora/core/localization/app_language.dart';
import 'package:velora/logic/inventory_business_date.dart';
import 'package:velora/logic/recipe_stock_preview.dart';
import 'package:velora/repositories/workspace_inventory_repository.dart';
import 'package:velora/screens/suggestions/suggestions_page.dart';
import 'package:velora/screens/suggestions/widgets_suggestions/secure_ai_suggestions.dart';
import 'package:velora/screens/suggestions/widgets_suggestions/discover_recipe_thumbnail.dart';
import 'package:velora/services/secure_ai_service.dart';
import 'package:velora/services/workspace_session.dart';
import 'package:velora/models/cafe_workspace.dart';
import 'package:velora/screens/auth/workspace_session_boundary.dart';
import 'package:velora/screens/suggestions/widgets_suggestions/recipe_suggestions_content.dart';
import 'secure_ai_service_test.dart' as fixtures;
import 'package:velora/models/saved_recipe.dart';
import 'package:velora/repositories/workspace_saved_recipe_repository.dart';
import 'workspace_saved_recipe_repository_test.dart' as recipe_fixtures;

class _SaveRecipe extends Fake implements WorkspaceSavedRecipeRepository {
  final SavedRecipeSession session;
  final requests = <SavedRecipeSaveIntent>[];
  final lifecycleRequests = <SavedRecipeLifecycleIntent>[];
  bool successfulLifecycle = false;
  final response = Completer<SavedRecipeAcknowledgement>();
  SavedRecipe? activeRecipe;
  Future<SavedRecipe?> Function()? lookup;
  int lookups = 0;
  final Stream<void>? changes;
  _SaveRecipe(this.session, {this.changes});
  @override
  bool get canMutate => true;
  @override
  SavedRecipeSession? Function() get currentSession =>
      () => session;
  @override
  Stream<void> get sessionChanges => changes ?? const Stream.empty();
  @override
  Future<SavedRecipeAcknowledgement> save(SavedRecipeSaveIntent intent) {
    requests.add(intent);
    return response.future;
  }

  @override
  Future<SavedRecipeAcknowledgement> lifecycle(
    SavedRecipeLifecycleIntent intent,
  ) async {
    lifecycleRequests.add(intent);

    if (successfulLifecycle) {
      final archive = intent.request['action'] == 'archive';
      final version = intent.request['expectedVersion'] as int;

      return SavedRecipeAcknowledgement.parse(
        {
          ...recipe_fixtures.ack(
            outcome: archive ? 'archived' : 'restored',
            replayed: false,
          ),
          'version': version + 1,
        },
        cafeId: 'cafe',
        operation: 'lifecycle',
      );
    }
    throw const SavedRecipeException(SavedRecipeFailure.conflict);
  }

  @override
  Future<SavedRecipe?> findActiveContent(SavedRecipeContent recipe) async {
    lookups++;
    return lookup == null ? activeRecipe : await lookup!();
  }
}

class _Inventory extends Fake implements WorkspaceInventoryRepository {
  @override
  final WorkspaceSession session;
  final Stream<List<InventoryItem>>? inventory;
  _Inventory(this.session, [this.inventory]);

  @override
  Stream<List<InventoryItem>> watchItems() =>
      inventory ?? Stream.value(const []);
}

class _RecipeTransport implements SecureAiTransport {
  final requests = <Map<String, Object>>[];
  final completion = Completer<Object?>();
  final Future<Object?> Function(Map<String, Object>)? respond;
  _RecipeTransport([this.respond]);

  @override
  bool get available => true;
  @override
  bool get isDemo => false;

  @override
  Future<Object?> call(Map<String, Object> data) async {
    requests.add(data);
    if (respond case final callback?) return callback(data);
    return data['operation'] == 'issue' ? fixtures.issued() : completion.future;
  }
}

class _RecipeSeriesTransport implements SecureAiTransport {
  int generations = 0;
  String ingredientId = 'egg';

  @override
  bool get available => true;

  @override
  bool get isDemo => false;

  @override
  Future<Object?> call(Map<String, Object> data) async {
    if (data['operation'] == 'issue') {
      return {
        ...fixtures.issued(),
        'ticketId': (generations + 1).toRadixString(16).padLeft(64, '0'),
      };
    }
    final result = fixtures.result();
    final recipe = (result['recipes'] as List).single as Map;
    return {
      ...result,
      'ticketId': data['ticketId'],
      'recipes': [
        {
          ...recipe,
          'title': 'Dish ${++generations}',
          'ingredients': [
            {'itemId': ingredientId, 'quantity': 1, 'unit': 'pcs'},
          ],
        },
      ],
    };
  }
}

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

void main() {
  testWidgets(
    'Discover rotates feasible cached results and bypasses stale stock',
    (tester) async {
      final session = fixtures.session();
      final transport = _RecipeSeriesTransport();
      final service = SecureAiService(
        pilotPolicy: _normalPolicy,
        currentSession: () => session,
        transport: transport,
      );
      final now = InventoryBusinessDate.calendarDate(DateTime.now());
      Widget page(int quantity) => MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(
            child: SecureAiSuggestions(
              canonical: true,
              workspaceSession: session,
              service: service,
              ingredients: {
                'egg': InventoryItem(
                  id: 'egg',
                  name: 'Egg',
                  category: 'Food',
                  unit: 'pcs',
                  quantity: quantity,
                  expiryDate: now.add(const Duration(days: 7)),
                  imageUrl: '',
                  createdAt: now,
                ),
                'tomato': InventoryItem(
                  id: 'tomato',
                  name: 'Tomato',
                  category: 'Vegetable',
                  unit: 'pcs',
                  quantity: 3,
                  expiryDate: now.add(const Duration(days: 7)),
                  imageUrl: '',
                  createdAt: now,
                ),
              },
              hasEligibleIngredients: true,
            ),
          ),
        ),
      );
      await tester.pumpWidget(page(5));
      expect(find.text('Number of recipes'), findsNothing);

      Future<void> generate() async {
        final button = find.byKey(const ValueKey('discover-generate-recipes'));
        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pumpAndSettle();
      }

      for (var index = 1; index <= 3; index++) {
        await generate();
        expect(find.text('Dish $index'), findsOneWidget);
      }
      await generate();
      expect(transport.generations, 3);
      expect(find.text('Dish 1'), findsOneWidget);
      expect(find.text('Cached recipes'), findsOneWidget);

      await tester.pumpWidget(page(4));
      await generate();
      expect(transport.generations, 3);
      expect(find.text('Dish 2'), findsOneWidget);
      expect(find.text('Cached recipes'), findsOneWidget);

      transport.ingredientId = 'tomato';
      await tester.pumpWidget(page(0));
      await generate();
      expect(transport.generations, 4);
      expect(find.text('Dish 4'), findsOneWidget);
      expect(find.text('Cached recipes'), findsNothing);
    },
  );

  testWidgets(
    'Discover Restock switches language and theme without generating AI',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final old = AppLanguage.locale.value;
      addTearDown(() => AppLanguage.locale.value = old);
      AppLanguage.locale.value = const Locale('en');
      final session = fixtures.session();
      final transport = _RecipeTransport();
      final low = InventoryItem(
        id: 'lamb',
        name: 'Lamb',
        category: 'Meat',
        quantity: 2,
        unit: 'kg',
        expiryDate: DateTime.now().add(const Duration(days: 7)),
        imageUrl: 'https://velora.invalid/inventory-catalog/v1/lamb',
        createdAt: DateTime.now(),
      );
      final page = SuggestionsPage.discover(
        workspaceSession: session,
        repository: _Inventory(session, Stream.value([low])),
        aiService: SecureAiService(
          pilotPolicy: _normalPolicy,
          currentSession: () => session,
          transport: transport,
        ),
      );
      await tester.pumpWidget(
        ValueListenableBuilder<Locale?>(
          valueListenable: AppLanguage.locale,
          builder: (context, locale, child) => MaterialApp(
            locale: locale,
            supportedLocales: AppLanguage.supportedLocales,
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: locale?.languageCode == 'ms'
                ? ThemeMode.dark
                : ThemeMode.light,
            home: child,
          ),
          child: page,
        ),
      );
      await tester.pumpAndSettle();
      final reminder = find.byType(LocalRestockReminder);
      final card = find.descendant(of: reminder, matching: find.byType(Card));
      expect(find.text('Restock Suggestions'), findsOneWidget);
      expect(reminder, findsNothing);
      await tester.tap(find.text('Restock Suggestions'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.text('Restock Suggestions')).style,
        tester.widget<Text>(find.text('AI Suggestions')).style,
      );
      expect(
        (tester.widget<Card>(card).shape as RoundedRectangleBorder)
            .borderRadius,
        BorderRadius.circular(12),
      );
      expect(
        tester.getTopLeft(reminder).dy,
        lessThan(tester.getTopLeft(find.text('AI Suggestions')).dy),
      );
      expect(tester.widget<Card>(card).color, const Color(0xFFFCFCFC));
      expect(
        (tester.widget<Card>(card).shape as RoundedRectangleBorder).side,
        const BorderSide(color: Color(0xFFDDDDDD)),
      );
      final suggestion = tester
          .widget<LocalRestockReminder>(reminder)
          .suggestion;
      expect(suggestion.sourceItem, same(low));
      expect(suggestion.priorityLabel, 'Low stock');
      expect(suggestion.quantity, 2);
      expect(find.text('Low stock'), findsOneWidget);
      expect(find.text('2 kg in stock · Meat'), findsOneWidget);
      expect(
        find.text('Review current demand and replenish stock when needed.'),
        findsOneWidget,
      );
      expect(find.text('Lamb has only 2 kg remaining.'), findsNothing);
      final photo = find.descendant(
        of: card,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Image &&
              widget.image is AssetImage &&
              (widget.image as AssetImage).assetName ==
                  'assets/inventory_catalog/photos/lamb.webp',
        ),
      );
      expect(photo, findsOneWidget);
      expect(tester.widget<Image>(photo).fit, BoxFit.contain);
      expect(tester.getSize(card).height, lessThan(167));

      expect(transport.requests, isEmpty);

      AppLanguage.locale.value = const Locale('ms');
      await tester.pump();
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
      expect(find.text('Cadangan Tambah Stok'), findsOneWidget);
      expect(tester.widget<Card>(card).color, const Color(0xFF29292B));
      expect(
        (tester.widget<Card>(card).shape as RoundedRectangleBorder).side,
        const BorderSide(color: Color(0xFF505053)),
      );
      expect(
        find.descendant(
          of: reminder,
          matching: find.text('Daging Biri-biri Muda'),
        ),
        findsOneWidget,
      );
      expect(find.text('Stok rendah'), findsOneWidget);
      expect(find.text('2 kg dalam stok · Daging'), findsOneWidget);
      expect(transport.requests, isEmpty);
      session.invalidate();
      // WorkspaceSession.invalidate does not notify listeners. Rebuild this
      // directly mounted page as its real workspace boundary would.
      tester.element(find.byType(SuggestionsPage)).markNeedsBuild();
      await tester.pumpAndSettle();
      expect(reminder, findsNothing);
      expect(transport.requests, isEmpty);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          locale: const Locale('ms'),
          supportedLocales: AppLanguage.supportedLocales,
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: Scaffold(
            body: SingleChildScrollView(
              child: Align(
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: 280,
                  child: LocalRestockReminder(
                    suggestion: RestockSuggestion(
                      itemName: 'Long ingredient name for a narrow screen',
                      category: 'Meat',
                      reason: 'Review stock reserved for a confirmed order.',
                      suggestion: 'Review demand and replenish when needed.',
                      quantity: 0,
                      unit: 'kg',
                      priority: 1,
                      daysLeft: 0,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(
        find.text('Long ingredient name for a narrow screen'),
        findsOneWidget,
      );
      expect(find.text('Stok habis'), findsOneWidget);
      expect(find.text('Luput hari ini'), findsOneWidget);
      expect(
        find.text('Review stock reserved for a confirmed order.'),
        findsOneWidget,
      );
      expect(
        find.descendant(of: reminder, matching: find.byType(Icon)),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Discover refreshes localized content while Cook Now preserves title and photo identity',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final oldLocale = AppLanguage.locale.value;
      addTearDown(() => AppLanguage.locale.value = oldLocale);
      AppLanguage.locale.value = const Locale('en');
      final session = fixtures.session();
      final transport = _RecipeTransport();
      final egg = InventoryItem(
        id: 'egg',
        name: 'Farm eggs',
        category: 'Other',
        quantity: 3,
        expiryDate: DateTime.now().add(const Duration(days: 7)),
        imageUrl: '',
        createdAt: DateTime.now(),
      );
      final discover = SuggestionsPage.discover(
        workspaceSession: session,
        repository: _Inventory(session, Stream.value([egg])),
        aiService: SecureAiService(
          pilotPolicy: _normalPolicy,
          currentSession: () => session,
          transport: transport,
        ),
      );
      await tester.pumpWidget(
        ValueListenableBuilder<Locale?>(
          valueListenable: AppLanguage.locale,
          builder: (_, locale, child) => MaterialApp(
            locale: locale,
            supportedLocales: AppLanguage.supportedLocales,
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: child,
          ),
          child: discover,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('discover-generate-recipes')));
      final result = fixtures.result();
      ((result['recipes'] as List).single as Map)['title'] = 'Banana Bread';
      transport.completion.complete(result);
      await tester.pumpAndSettle();
      expect(find.text('Banana Bread'), findsOneWidget);
      final requests = transport.requests.length;
      expect(transport.requests.last['locale'], 'en');
      AppLanguage.locale.value = const Locale('ms');
      await tester.pumpAndSettle();
      expect(find.text('Banana Bread'), findsNothing);
      expect(transport.requests, hasLength(requests));
      await tester.tap(find.byKey(const ValueKey('discover-generate-recipes')));
      await tester.pumpAndSettle();
      expect(find.text('Banana Bread'), findsOneWidget);
      expect(transport.requests.last['locale'], 'ms');
      expect(
        tester
            .widget<DiscoverRecipeThumbnail>(
              find.byType(DiscoverRecipeThumbnail),
            )
            .title,
        'Banana Bread',
      );

      final row = find.widgetWithText(InkWell, 'Banana Bread');
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(find.text('Butiran Resipi'), findsOneWidget);
      expect(find.text('Banana Bread'), findsOneWidget);
      final cook = find.text('Masak Sekarang');
      await tester.scrollUntilVisible(
        cook,
        150,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      await tester.tap(cook);
      await tester.pumpAndSettle();
      expect(find.text('Banana Bread'), findsWidgets);
      final sheetTitle = find.text('Banana Bread').hitTestable();
      expect(sheetTitle, findsOneWidget);
      expect(transport.requests, hasLength(requests + 2));
    },
  );

  testWidgets('Staff can unsave from Discover and shared Recipe Details', (
    tester,
  ) async {
    final workspace = WorkspaceSession.fromVerified(
      const CafeWorkspace(
        cafeId: 'cafe',
        uid: 'staff',
        ownerUid: 'owner',
        role: CafeRole.staff,
        membershipGeneration: 7,
      ),
    );
    final library = _SaveRecipe(
      SavedRecipeSession(
        projectId: 'velora-73222',
        uid: workspace.uid,
        revision: 1,
        emailVerified: true,
        workspace: workspace,
      ),
    );
    final archived = ValueNotifier<String?>(null);
    final restored = ValueNotifier<String?>(null);
    addTearDown(archived.dispose);
    addTearDown(restored.dispose);
    final transport = _RecipeTransport();
    final service = SecureAiService(
      pilotPolicy: _normalPolicy,
      currentSession: () => workspace,
      transport: transport,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: SecureAiSuggestions(
              workspaceSession: workspace,
              service: service,
              savedRecipes: library,
              canonical: true,
              archivedRecipe: archived,
              restoredRecipe: restored,
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Generate Recipe'));
    transport.completion.complete(fixtures.result());
    await tester.pumpAndSettle();
    final bookmark = find.byKey(
      const ValueKey('discover-quick-save-Mock dish'),
    );
    await tester.ensureVisible(bookmark);
    await tester.tap(bookmark);
    library.response.complete(
      SavedRecipeAcknowledgement.parse(
        recipe_fixtures.ack(),
        cafeId: 'cafe',
        operation: 'save',
      ),
    );
    await tester.pumpAndSettle();
    final saved = SavedRecipe.parse(
      {...recipe_fixtures.record(), 'projectId': 'velora-73222'},
      projectId: 'velora-73222',
      cafeId: 'cafe',
    );
    String? label() => tester.widget<IconButton>(bookmark).tooltip;
    expect(label(), 'Saved');

    library.successfulLifecycle = true;

    await tester.ensureVisible(bookmark);
    await tester.tap(bookmark);
    await tester.pumpAndSettle();

    expect(library.lifecycleRequests, hasLength(1));
    expect(library.lifecycleRequests.single.request['action'], 'archive');
    expect(library.lifecycleRequests.single.request['expectedCafeId'], 'cafe');
    expect(
      library.lifecycleRequests.single.request['expectedMembershipGeneration'],
      7,
    );
    expect(label(), 'Save Recipe');
    expect(find.text('Mock dish'), findsOneWidget);

    library.activeRecipe = saved;
    restored.value = saved.recipeId;
    await tester.pumpAndSettle();
    expect(label(), 'Saved');

    final recipeRow = find.widgetWithText(InkWell, 'Mock dish');
    await tester.ensureVisible(recipeRow);
    await tester.tap(recipeRow);
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Remove saved recipe'));
    await tester.pumpAndSettle();
    expect(find.text('Remove saved recipe?'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(library.lifecycleRequests, hasLength(1));

    await tester.tap(find.byTooltip('Remove saved recipe'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Remove'));
    await tester.pumpAndSettle();

    expect(library.lifecycleRequests, hasLength(2));
    expect(library.lifecycleRequests.last.request['action'], 'archive');

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(label(), 'Save Recipe');

    expect(transport.requests.map((call) => call['operation']), [
      'issue',
      'generate',
    ]);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Discover follows Unsave and Undo and ignores a stale bookmark lookup',
    (tester) async {
      final workspace = WorkspaceSession.fromVerified(
        const CafeWorkspace(
          cafeId: 'cafe',
          uid: 'owner',
          ownerUid: 'owner',
          role: CafeRole.owner,
          membershipGeneration: 7,
        ),
      );
      final library = _SaveRecipe(
        SavedRecipeSession(
          projectId: 'velora-73222',
          uid: workspace.uid,
          revision: 1,
          emailVerified: true,
          workspace: workspace,
        ),
      );
      final archived = ValueNotifier<String?>(null);
      final restored = ValueNotifier<String?>(null);
      addTearDown(archived.dispose);
      addTearDown(restored.dispose);
      final transport = _RecipeTransport();
      final service = SecureAiService(
        pilotPolicy: _normalPolicy,
        currentSession: () => workspace,
        transport: transport,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: SecureAiSuggestions(
                workspaceSession: workspace,
                service: service,
                savedRecipes: library,
                canonical: true,
                archivedRecipe: archived,
                restoredRecipe: restored,
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Generate Recipe'));
      transport.completion.complete(fixtures.result());
      await tester.pumpAndSettle();
      final bookmark = find.byKey(
        const ValueKey('discover-quick-save-Mock dish'),
      );
      await tester.ensureVisible(bookmark);
      await tester.tap(bookmark);
      library.response.complete(
        SavedRecipeAcknowledgement.parse(
          recipe_fixtures.ack(),
          cafeId: 'cafe',
          operation: 'save',
        ),
      );
      await tester.pumpAndSettle();
      final saved = SavedRecipe.parse(
        {...recipe_fixtures.record(), 'projectId': 'velora-73222'},
        projectId: 'velora-73222',
        cafeId: 'cafe',
      );
      String? label() => tester.widget<IconButton>(bookmark).tooltip;
      expect(label(), 'Saved');
      final recipeRow = find.widgetWithText(InkWell, 'Mock dish');
      await tester.ensureVisible(recipeRow);
      await tester.tap(recipeRow);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Remove saved recipe'));
      await tester.pumpAndSettle();
      expect(find.text('Remove saved recipe?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Remove saved recipe'), findsOneWidget);
      expect(library.lifecycleRequests, isEmpty);
      await tester.tap(find.byTooltip('Remove saved recipe'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Remove'));
      await tester.pumpAndSettle();
      expect(library.lifecycleRequests.single.request['action'], 'archive');
      expect(find.byTooltip('Remove saved recipe'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Recipe could not be removed.'), findsOneWidget);

      // The filled Discover bookmark must invoke the existing archive path.
      expect(tester.widget<IconButton>(bookmark).onPressed, isNotNull);
      await tester.ensureVisible(bookmark);
      await tester.tap(bookmark);
      await tester.pumpAndSettle();
      expect(library.lifecycleRequests, hasLength(2));
      expect(library.lifecycleRequests.last.request['action'], 'archive');
      expect(label(), 'Saved');
      expect(find.text('Mock dish'), findsOneWidget);

      archived.value = saved.recipeId;
      await tester.pump();
      expect(label(), 'Save Recipe');

      final stale = Completer<SavedRecipe?>();
      library.lookup = () => stale.future;
      restored.value = saved.recipeId;
      await tester.pump();
      archived.value = null;
      archived.value = saved.recipeId;
      stale.complete(saved);
      await tester.pumpAndSettle();
      expect(label(), 'Save Recipe');

      library.lookup = null;
      library.activeRecipe = saved;
      restored.value = null;
      restored.value = saved.recipeId;
      await tester.pumpAndSettle();
      expect(label(), 'Saved');
      expect(library.lookups, 2);
      expect(library.requests, hasLength(1));
      expect(transport.requests.map((call) => call['operation']), [
        'issue',
        'generate',
      ]);
    },
  );
  test(
    'recipe preview converts exact amounts and rejects fractional legacy stock',
    () {
      final now = DateTime.utc(2026, 12, 9);
      final requirement = SavedRecipeIngredient.parse({
        'itemId': 'milk',
        'quantity': .25,
        'unit': 'L',
      });
      InventoryItem item(String unit, int quantity, DateTime expiry) =>
          InventoryItem(
            id: 'milk',
            name: 'Milk',
            category: 'Dairy',
            quantity: quantity,
            unit: unit,
            expiryDate: expiry,
            imageUrl: '',
            createdAt: now,
          );
      final future = DateTime.utc(2026, 12, 12);
      final exact = checkRecipeStock(
        requirement,
        {'milk': item('ml', 1000, future)},
        now,
        portions: 2,
      );
      expect(exact.status, RecipeAvailability.available);
      expect(exact.required, '500 ml');
      expect(exact.remaining, '500 ml');
      expect(
        checkRecipeStock(requirement, {
          'milk': item('L', 1, future),
        }, now).status,
        RecipeAvailability.unsupported,
      );
      expect(
        checkRecipeStock(requirement, {
          'milk': item('ml', 150, future),
        }, now).shortage,
        '100 ml',
      );
      expect(
        checkRecipeStock(requirement, {
          'milk': item('ml', 1000, DateTime.utc(2026, 12, 8)),
        }, now).status,
        RecipeAvailability.expired,
      );
      expect(
        checkRecipeStock(requirement, {
          'other-milk': item('ml', 1000, future),
        }, now).status,
        RecipeAvailability.missing,
      );
    },
  );
  testWidgets(
    'Staff save uses generated ingredients and waits for acknowledgement',
    (tester) async {
      final workspace = fixtures.session('cafe', 7);
      final repo = _SaveRecipe(
        SavedRecipeSession(
          projectId: 'velora-73222',
          uid: workspace.uid,
          revision: 1,
          emailVerified: true,
          workspace: workspace,
        ),
      );
      final transport = _RecipeTransport();
      final service = SecureAiService(
        pilotPolicy: _normalPolicy,
        currentSession: () => workspace,
        transport: transport,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListView(
              children: [
                SecureAiSuggestions(
                  workspaceSession: workspace,
                  service: service,
                  savedRecipes: repo,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.tap(find.text('Generate Recipes'));
      transport.completion.complete(fixtures.result());
      await tester.pumpAndSettle();
      final submit = tester
          .widget<OutlinedButton>(
            find.widgetWithText(OutlinedButton, 'Save Recipe'),
          )
          .onPressed!;
      submit();
      submit();
      await tester.pump();
      final request = repo.requests.single.request;
      expect(request['expectedCafeId'], 'cafe');
      expect(request['expectedMembershipGeneration'], 7);
      expect((request['recipe'] as Map)['ingredients'], [
        {'itemId': 'egg', 'quantity': 1, 'unit': 'pcs'},
      ]);
      expect((request['attribution'] as Map)['ticketId'], fixtures.ticket);
      expect(find.text('Saved'), findsNothing);
      repo.response.complete(
        SavedRecipeAcknowledgement.parse(
          recipe_fixtures.ack(),
          cafeId: 'cafe',
          operation: 'save',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Saved to the workspace library.'), findsOneWidget);
      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'Saved'),
            )
            .onPressed,
        isNull,
      );
    },
  );

  testWidgets(
    'Canonical Quick Save accepts missing stock and waits for acknowledgement',
    (tester) async {
      final session = fixtures.session('cafe');
      final repo = _SaveRecipe(
        SavedRecipeSession(
          projectId: 'velora-73222',
          uid: session.uid,
          revision: 1,
          emailVerified: true,
          workspace: session,
        ),
      );

      final transport = _RecipeTransport();
      final service = SecureAiService(
        pilotPolicy: _normalPolicy,
        currentSession: () => session,
        transport: transport,
      );

      final now = InventoryBusinessDate.calendarDate(DateTime.now());

      final egg = InventoryItem(
        id: 'egg',
        name: 'Egg',
        category: 'Other',
        quantity: 2,
        imageUrl: '',
        expiryDate: now.add(const Duration(days: 3)),
        createdAt: now,
      );

      Widget discover(Map<String, InventoryItem> stock) => MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: SecureAiSuggestions(
              canonical: true,
              workspaceSession: session,
              service: service,
              savedRecipes: repo,
              ingredients: stock,
            ),
          ),
        ),
      );

      await tester.pumpWidget(discover({'egg': egg}));
      await tester.tap(find.text('Generate Recipe'));

      final data = fixtures.result();
      final first = (data['recipes'] as List).first as Map;
      final missing = [
        {'name': 'Ginger', 'quantity': 125, 'unit': 'g'},
        {'name': 'Sesame Oil', 'quantity': 0.125, 'unit': 'L'},
      ];

      data.addAll({
        'provider': 'groq',
        'recipes': [
          {...first, 'title': 'Second dish', 'missingIngredients': missing},
        ],
      });

      transport.completion.complete(data);
      await tester.pumpAndSettle();

      expect(transport.requests, hasLength(2));
      expect(find.text('2 missing ingredients'), findsOneWidget);
      expect(find.text('Ginger, Sesame Oil'), findsOneWidget);
      expect(
        find.text('Inventory changed. Ingredient availability updated.'),
        findsNothing,
      );

      // Stock disappears after generation.
      // Saving must not depend on cooking eligibility.
      await tester.pumpWidget(discover({}));
      await tester.pumpAndSettle();

      final quickSave = find.byKey(
        const ValueKey('discover-quick-save-Second dish'),
      );

      expect(quickSave, findsOneWidget);
      await tester.ensureVisible(quickSave);

      final submit = tester.widget<IconButton>(quickSave).onPressed!;

      submit();
      submit();
      await tester.pump();

      expect(repo.requests, hasLength(1));

      expect(tester.widget<IconButton>(quickSave).onPressed, isNull);

      expect(
        find.descendant(
          of: quickSave,
          matching: find.byType(CircularProgressIndicator),
        ),
        findsOneWidget,
      );

      expect(
        find.descendant(
          of: quickSave,
          matching: find.byIcon(Icons.bookmark_rounded),
        ),
        findsNothing,
      );

      final request = repo.requests.single.request;

      expect(request['expectedCafeId'], session.cafeId);

      expect(request['attribution'], {
        'kind': 'claimed-ai',
        'provider': 'groq',
        'ticketId': fixtures.ticket,
      });

      expect((request['recipe'] as Map)['ingredients'], [
        {'itemId': 'egg', 'quantity': 1, 'unit': 'pcs'},
      ]);
      expect((request['recipe'] as Map)['missingIngredients'], missing);

      repo.response.complete(
        SavedRecipeAcknowledgement.parse(
          recipe_fixtures.ack(),
          cafeId: session.cafeId,
          operation: 'save',
        ),
      );

      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: quickSave,
          matching: find.byIcon(Icons.bookmark_rounded),
        ),
        findsOneWidget,
      );

      expect(tester.widget<IconButton>(quickSave).onPressed, isNotNull);

      expect(repo.requests, hasLength(1));
      expect(transport.requests, hasLength(2));

      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(discover({'egg': egg}));
      await tester.pumpAndSettle();
      expect(tester.widget<IconButton>(quickSave).onPressed, isNotNull);
      expect(repo.requests, hasLength(1));
      expect(transport.requests, hasLength(2));
    },
  );

  testWidgets(
    'saving a single result uses its provider from cached Discover details',
    (tester) async {
      final session = fixtures.session('cafe');
      final repo = _SaveRecipe(
        SavedRecipeSession(
          projectId: 'velora-73222',
          uid: session.uid,
          revision: 1,
          emailVerified: true,
          workspace: session,
        ),
      );
      final transport = _RecipeTransport();
      final service = SecureAiService(
        pilotPolicy: _normalPolicy,
        currentSession: () => session,
        transport: transport,
      );
      final now = DateTime.now();
      final egg = InventoryItem(
        id: 'egg',
        name: 'Egg',
        category: 'Other',
        quantity: 2,
        imageUrl: '',
        expiryDate: now.add(const Duration(days: 3)),
        createdAt: now,
      );
      Widget discover() => MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: SecureAiSuggestions(
              canonical: true,
              workspaceSession: session,
              service: service,
              savedRecipes: repo,
              ingredients: {'egg': egg},
            ),
          ),
        ),
      );
      await tester.pumpWidget(discover());
      await tester.tap(find.text('Generate Recipe'));
      final data = fixtures.result();
      final first = (data['recipes'] as List).first as Map;
      data.addAll({
        'provider': 'groq',
        'recipes': [
          {
            ...first,
            'title': 'Second dish',
            'missingIngredients': [
              {'name': 'Salt', 'quantity': 2, 'unit': 'g'},
            ],
            'classification': {
              'version': 1,
              'seasonings': [1],
              'optionalIngredients': [
                {'name': 'Lime', 'quantity': 1, 'unit': 'pcs'},
              ],
            },
          },
        ],
      });
      transport.completion.complete(data);
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(discover());
      await tester.pumpAndSettle();
      expect(find.text('AI Suggestions'), findsOneWidget);
      expect(find.text('2 recipes'), findsNothing);
      await tester.ensureVisible(find.text('Second dish'));
      await tester.tap(find.text('Second dish'));
      await tester.pumpAndSettle();
      expect(find.text('Recipe Details'), findsOneWidget);
      final ingredients = find.byKey(const ValueKey('recipe-ingredients-list'));
      expect(ingredients, findsOneWidget);
      expect(find.text('Main Ingredients'), findsOneWidget);
      expect(find.text('Seasonings & Cooking Essentials'), findsOneWidget);
      expect(find.text('Optional Ingredients'), findsOneWidget);
      expect(find.text('Salt'), findsOneWidget);
      final instructions = find.text('Instructions');
      await tester.ensureVisible(instructions);
      await tester.tap(instructions);
      await tester.pumpAndSettle();
      expect(ingredients, findsNothing);
      await tester.tap(find.text('Ingredients'));
      await tester.pumpAndSettle();
      expect(ingredients, findsOneWidget);
      await tester.tap(find.byTooltip('Save Recipe'));
      await tester.pump();
      expect(repo.requests.single.request['attribution'], {
        'kind': 'claimed-ai',
        'provider': 'groq',
        'ticketId': fixtures.ticket,
      });
      repo.response.complete(
        SavedRecipeAcknowledgement.parse(
          recipe_fixtures.ack(),
          cafeId: session.cafeId,
          operation: 'save',
        ),
      );
      await tester.pumpAndSettle();
      expect(transport.requests, hasLength(2));
    },
  );
  testWidgets(
    'Discover resolves new stock and retains recipes across stream errors',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final session = fixtures.session();
      final transport = _RecipeTransport();
      final changes = StreamController<List<InventoryItem>>();
      addTearDown(changes.close);
      final service = SecureAiService(
        pilotPolicy: _normalPolicy,
        currentSession: () => session,
        transport: transport,
      );
      final expiry = DateTime.utc(2099, 1, 1);
      InventoryItem item(String id, String name, String unit, int quantity) =>
          InventoryItem(
            id: id,
            name: name,
            category: 'Other',
            quantity: quantity,
            unit: unit,
            imageUrl: '',
            expiryDate: expiry,
            createdAt: DateTime.now(),
          );
      final egg = item('egg', 'Egg', 'pcs', 2);
      final ginger = item('ginger', 'Ginger', 'g', 200);
      await tester.pumpWidget(
        MaterialApp(
          home: SuggestionsPage.discover(
            workspaceSession: session,
            repository: _Inventory(session, changes.stream),
            aiService: service,
          ),
        ),
      );
      changes.add([egg]);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Generate Recipe'));
      final data = fixtures.result();
      (data['recipes'] as List).single['missingIngredients'] = [
        {'name': 'Ginger', 'quantity': 0.2, 'unit': 'kg'},
      ];
      transport.completion.complete(data);
      await tester.pumpAndSettle();
      expect(find.text('1 missing ingredient'), findsOneWidget);
      expect(
        find.text('Inventory changed. Ingredient availability updated.'),
        findsNothing,
      );
      changes.add([egg, item('tomato', 'Tomato', 'pcs', 3)]);
      await tester.pumpAndSettle();
      expect(
        find.text('Inventory changed. Ingredient availability updated.'),
        findsNothing,
      );
      changes.add([egg, ginger]);
      await tester.pumpAndSettle();
      expect(find.text('Ready to make'), findsOneWidget);
      expect(
        find.text('Inventory changed. Ingredient availability updated.'),
        findsOneWidget,
      );
      changes.addError(StateError('offline'));
      await tester.pumpAndSettle();
      expect(find.text('Mock dish'), findsOneWidget);
      expect(find.text('Inventory unavailable'), findsOneWidget);
      expect(
        find.text('Inventory changed. Ingredient availability updated.'),
        findsNothing,
      );
      expect(transport.requests, hasLength(2));
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Persistent Discover survives restart, cancellation and invalid generation',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final stockSession = fixtures.session('persistent-cafe', 9);
      _SaveRecipe? library;
      final prefs = await SharedPreferences.getInstance();
      Future<(WorkspaceSession, _RecipeTransport)> reopen({
        bool offline = false,
        bool withBookmark = false,
      }) async {
        await tester.pumpWidget(const SizedBox());
        final session = fixtures.session(
          stockSession.cafeId,
          stockSession.membershipGeneration,
        );
        if (offline) session.suspendAuthority();
        final transport = _RecipeTransport();
        if (withBookmark) {
          library =
              _SaveRecipe(
                  SavedRecipeSession(
                    projectId: 'velora-73222',
                    uid: session.uid,
                    revision: 1,
                    emailVerified: true,
                    workspace: session,
                  ),
                )
                ..activeRecipe = SavedRecipe.parse(
                  {
                    ...recipe_fixtures.record(),
                    'projectId': 'velora-73222',
                    'cafeId': session.cafeId,
                  },
                  projectId: 'velora-73222',
                  cafeId: session.cafeId,
                );
        }
        final service = SecureAiService(
          pilotPolicy: _normalPolicy,
          currentSession: () => session.isActive ? session : null,
          currentCacheSession: () => session,
          transport: transport,
          cacheProjectId: 'velora-73222',
        );
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: SecureAiSuggestions(
                  workspaceSession: session,
                  service: service,
                  canonical: true,
                  savedRecipes: withBookmark ? library : null,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        return (session, transport);
      }

      final (_, offlineEmpty) = await reopen(offline: true);
      expect(find.text('Offline'), findsOneWidget);
      expect(find.text('Offline · cached recipes'), findsNothing);
      expect(offlineEmpty.requests, isEmpty);

      final (_, first) = await reopen();
      await tester.tap(find.text('Generate Recipe'));
      first.completion.complete(fixtures.result());
      await tester.pumpAndSettle();
      expect(find.text('Mock dish'), findsOneWidget);
      expect(find.text('Cached recipes'), findsNothing);
      final key = prefs.getKeys().single;
      final original = prefs.getString(key);
      expect(original, isNotNull);

      final (_, offline) = await reopen(offline: true);
      expect(find.text('Mock dish'), findsOneWidget);
      expect(find.text('Offline · cached recipes'), findsOneWidget);
      expect(find.text('Generate Recipe'), findsOneWidget);
      expect(offline.requests, isEmpty);

      final (_, cancelled) = await reopen();
      expect(cancelled.requests, isEmpty);
      expect(find.text('Cached recipes'), findsOneWidget);
      await tester.tap(find.text('Generate Recipe'));
      await tester.pump();
      await tester.tap(find.text('Cancel'));
      cancelled.completion.complete(fixtures.result());
      await tester.pumpAndSettle();
      expect(prefs.getString(key), original);

      final (_, interrupted) = await reopen();
      await tester.tap(find.text('Generate Recipe'));
      await tester.pumpWidget(const SizedBox());
      interrupted.completion.complete(fixtures.result());
      await tester.pumpAndSettle();
      expect(prefs.getString(key), original);

      final (_, invalid) = await reopen();
      await tester.tap(find.text('Generate Recipe'));
      await tester.pump();
      expect(find.text('Mock dish'), findsOneWidget);
      expect(find.text('Loading suggestions…'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('discover-loading-skeleton')),
        findsNothing,
      );
      invalid.completion.complete({'invalid': true});
      await tester.pumpAndSettle();
      expect(
        find.text(
          'AI returned an invalid response. Previous recipes are still shown.',
        ),
        findsOneWidget,
      );
      expect(find.text('Mock dish'), findsOneWidget);
      expect(find.text('Cached recipes'), findsOneWidget);
      expect(prefs.getString(key), original);
      expect(invalid.requests, hasLength(2));
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(invalid.requests, hasLength(4));
      expect(find.text('Mock dish'), findsOneWidget);
      expect(prefs.getString(key), original);

      final (_, empty) = await reopen();
      await tester.tap(find.text('Generate Recipe'));
      empty.completion.complete({
        ...fixtures.result(),
        'status': 'no_suggestions',
        'recipes': <Object>[],
      });
      await tester.pumpAndSettle();
      expect(find.text('Mock dish'), findsOneWidget);
      expect(
        find.text('No new suggestions. Previous recipes are still available.'),
        findsOneWidget,
      );
      expect(prefs.getString(key), original);

      final (_, replacement) = await reopen();
      await tester.tap(find.text('Generate Recipe'));
      final response = fixtures.result();
      ((response['recipes'] as List).single as Map)['title'] =
          'Replacement dish';
      replacement.completion.complete(response);
      await tester.pumpAndSettle();
      expect(prefs.getString(key), isNot(original));
      final (_, restored) = await reopen(withBookmark: true);
      expect(find.text('Replacement dish'), findsOneWidget);
      expect(find.text('Mock dish'), findsNothing);
      expect(restored.requests, isEmpty);
      expect(library?.lookups, 1);
      expect(library?.requests, isEmpty);
      expect(find.byTooltip('Saved'), findsOneWidget);
    },
  );

  testWidgets(
    'Discover retains unique results across invalid, timeout and rate limit',
    (tester) async {
      final session = fixtures.session();
      var issues = 0;
      var generations = 0;
      final timedOut = Completer<Object?>();
      final service = SecureAiService(
        pilotPolicy: _normalPolicy,
        currentSession: () => session,
        timeout: const Duration(seconds: 2),
        transport: _RecipeTransport((data) async {
          if (data['operation'] == 'issue') {
            return {
              ...fixtures.issued(),
              'ticketId': (++issues).toRadixString(16).padLeft(64, '0'),
            };
          }
          generations++;
          if (generations == 2) return {'invalid': true};
          if (generations == 4) {
            throw SecureAiTransportException(
              'provider-rejected',
              reason: 'provider-rate-limited',
            );
          }
          if (generations == 5) return timedOut.future;
          final result = fixtures.result();
          (result['recipes'] as List).single['title'] =
              generations == 1 || generations == 6
              ? 'First dish'
              : 'Second dish';
          return {...result, 'ticketId': data['ticketId']};
        }),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: SecureAiSuggestions(
                workspaceSession: session,
                service: service,
                canonical: true,
              ),
            ),
          ),
        ),
      );
      Future<void> generate({bool timeout = false}) async {
        final button = find.byKey(const ValueKey('discover-generate-recipes'));
        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pump();
        if (timeout) await tester.pump(const Duration(seconds: 3));
        await tester.pumpAndSettle();
      }

      await generate();
      expect(find.text('First dish'), findsOneWidget);
      await generate();
      expect(
        find.textContaining('AI returned an invalid response'),
        findsOneWidget,
      );
      expect(find.text('First dish'), findsOneWidget);
      await generate();
      expect(find.text('First dish'), findsOneWidget);
      expect(find.text('Second dish'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Second dish')).dy,
        lessThan(tester.getTopLeft(find.text('First dish')).dy),
      );
      await generate();
      expect(find.textContaining('rate limiting'), findsOneWidget);
      await generate(timeout: true);
      expect(find.textContaining('AI response timed out'), findsOneWidget);
      timedOut.complete({'late': true});
      await generate();
      expect(find.text('First dish'), findsOneWidget);
      expect(find.text('Second dish'), findsOneWidget);
      expect(issues, 6);
      expect(generations, 6);
    },
  );

  testWidgets('Discover generation stays 14 dp below the header', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final session = fixtures.session();
    final service = SecureAiService(
      pilotPolicy: _normalPolicy,
      currentSession: () => session,
      transport: _RecipeTransport(),
    );
    final repository = _Inventory(session);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: SuggestionsPage.discover(
          workspaceSession: session,
          repository: repository,
          aiService: service,
        ),
      ),
    );
    for (final viewport in [
      const Size(320, 852),
      const Size(360, 852),
      const Size(393, 852),
      const Size(430, 852),
      const Size(1280, 1000),
    ]) {
      await tester.binding.setSurfaceSize(viewport);
      await tester.pumpAndSettle();
      final headerBottom = tester.getBottomLeft(find.byType(AppBar)).dy;
      final headingTop = tester.getTopLeft(find.text('What can you make?')).dy;
      expect(find.text('Available Ingredients'), findsNothing);
      final restock = find.text('Restock Suggestions');
      final results = find.text('AI Suggestions');
      final saved = find.byKey(const ValueKey('discover-saved-recipes'));
      expect(results, findsOneWidget);
      expect(
        tester.getTopLeft(results).dy,
        greaterThan(tester.getBottomLeft(restock).dy),
      );
      expect(
        tester.getTopLeft(restock).dy,
        greaterThan(tester.getBottomLeft(find.byType(FilledButton).first).dy),
      );
      expect(
        tester.getTopRight(saved).dx,
        closeTo(
          viewport.width -
              (viewport.width > 760 ? (viewport.width - 760) / 2 : 0) -
              16,
          1,
        ),
      );
      expect(tester.getSize(saved).height, greaterThanOrEqualTo(48));
      expect(
        headingTop - headerBottom,
        closeTo(14, 0.01),
        reason: 'Discover header-to-heading spacing at $viewport',
      );
    }
  });

  testWidgets(
    'Discover Saved stays available beside loading, cached and error states',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final workspace = fixtures.session();
      final changes = StreamController<void>.broadcast();
      addTearDown(changes.close);
      final library = _SaveRecipe(
        SavedRecipeSession(
          projectId: 'velora-73222',
          uid: workspace.uid,
          revision: 1,
          emailVerified: true,
          workspace: workspace,
        ),
        changes: changes.stream,
      );
      final egg = InventoryItem(
        id: 'egg',
        name: 'Eggs',
        category: 'Other',
        quantity: 2,
        expiryDate: DateTime.now().add(const Duration(days: 7)),
        imageUrl: '',
        createdAt: DateTime.now(),
      );
      Future<_RecipeTransport> open() async {
        await tester.pumpWidget(const SizedBox());
        final transport = _RecipeTransport();
        await tester.pumpWidget(
          MaterialApp(
            home: SuggestionsPage.discover(
              workspaceSession: workspace,
              repository: _Inventory(workspace, Stream.value([egg])),
              aiService: SecureAiService(
                pilotPolicy: _normalPolicy,
                currentSession: () => workspace,
                currentCacheSession: () => workspace,
                cacheProjectId: 'velora-73222',
                transport: transport,
              ),
              savedRecipesRepository: library,
            ),
          ),
        );
        await tester.pumpAndSettle();
        return transport;
      }

      final shortcut = find.byKey(const ValueKey('discover-saved-recipes'));
      final generate = find.byKey(const ValueKey('discover-generate-recipes'));
      void expectSaved() {
        expect(find.text('AI Suggestions'), findsOneWidget);
        expect(tester.widget<TextButton>(shortcut).onPressed, isNotNull);
        expect(shortcut.hitTestable(), findsOneWidget);
      }

      final first = await open();
      expect(find.text('Mock dish'), findsNothing);
      expectSaved();
      await tester.tap(generate);
      await tester.pump();
      expect(find.text('Cancel'), findsOneWidget);
      expectSaved();
      first.completion.complete(fixtures.result());
      await tester.pumpAndSettle();
      expect(find.text('Mock dish'), findsOneWidget);
      expectSaved();

      final retry = await open();
      expect(find.text('Cached recipes'), findsOneWidget);
      expectSaved();
      await tester.tap(generate);
      await tester.pump();
      retry.completion.completeError(
        const SecureAiException(SecureAiFailure.unavailable),
      );
      await tester.pumpAndSettle();
      expect(find.text('Mock dish'), findsOneWidget);
      expectSaved();
    },
  );

  testWidgets('Discover uses canonical item identity and rechecks its stock', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final session = fixtures.session();
    final transport = _RecipeTransport();
    final changes = StreamController<List<InventoryItem>>();
    addTearDown(changes.close);
    final service = SecureAiService(
      pilotPolicy: _normalPolicy,
      currentSession: () => session,
      transport: transport,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: SuggestionsPage.discover(
          workspaceSession: session,
          repository: _Inventory(session, changes.stream),
          aiService: service,
        ),
      ),
    );
    InventoryItem egg(String id) => InventoryItem(
      id: id,
      name: 'Free-range eggs',
      category: 'Other',
      quantity: 2,
      expiryDate: DateTime.now().add(const Duration(days: 7)),
      imageUrl: '',
      createdAt: DateTime.now(),
    );

    changes.add([egg('egg')]);
    await tester.pumpAndSettle();
    expect(find.text('Inventory Insights'), findsNothing);
    expect(find.text('Use Before Expiry'), findsNothing);
    expect(find.text('Expired Stock'), findsNothing);
    expect(find.text('Restock Suggestions'), findsOneWidget);
    expect(find.text('No recipes yet'), findsOneWidget);
    expect(find.text('Generate a recipe to get started.'), findsOneWidget);
    expect(
      tester.getSize(find.byIcon(Icons.restaurant_menu_outlined)),
      const Size.square(44),
    );
    expect(transport.requests, isEmpty);
    expect(find.text('Number of recipes'), findsNothing);
    for (final count in [1, 2, 3]) {
      expect(
        find.byKey(ValueKey('discover-recipe-count-$count')),
        findsNothing,
      );
    }
    final panel = find.byKey(const ValueKey('discover-generation-panel'));
    final generate = find.byKey(const ValueKey('discover-generate-recipes'));
    expect(
      tester.getSize(generate).width,
      closeTo(tester.getSize(panel).width * 0.9, 1),
    );
    await tester.tap(find.text('Generate Recipe'));
    await tester.pump();
    expect(find.text('No recipes yet'), findsNothing);
    expect(transport.requests.map((data) => data['maxRecipes']), [1, 1]);
    expect(transport.requests.map((data) => data['operation']), [
      'issue',
      'generate',
    ]);
    expect(
      transport.requests.every((data) => !data.containsKey('inventory')),
      isTrue,
    );
    expect(transport.requests.first['expectedCafeId'], session.cafeId);
    transport.completion.complete(fixtures.result());
    await tester.pumpAndSettle();
    expect(find.text('AI Suggestions'), findsOneWidget);
    expect(find.text('1 recipe'), findsNothing);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Text &&
            widget.key == const ValueKey('discover-generated-recipe-preview') &&
            widget.data == 'Free-range eggs',
      ),
      findsOneWidget,
    );
    expect(find.text('Mock dish'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Restock Suggestions')).dy,
      lessThan(tester.getTopLeft(find.text('Mock dish')).dy),
    );

    // Same display name and quantity cannot substitute for the selected item.
    changes.add([egg('different-egg')]);
    await tester.pumpAndSettle();
    expect(find.text('Mock dish'), findsOneWidget);
    expect(
      find.text('Inventory changed. Ingredient availability updated.'),
      findsOneWidget,
    );
    final recipeRow = find.widgetWithText(InkWell, 'Mock dish');
    expect(recipeRow, findsOneWidget);
    await tester.ensureVisible(recipeRow);
    await tester.tap(recipeRow);
    await tester.pumpAndSettle();
    expect(find.text('Recipe Details'), findsOneWidget);
    expect(find.text('Unavailable'), findsWidgets);
    if (find.text('Cook Now').evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        find.text('Cook Now'),
        180,
        scrollable: find.byType(Scrollable).last,
        maxScrolls: 30,
      );
    }
    await tester.ensureVisible(find.text('Cook Now'));
    await tester.tap(find.text('Cook Now'));
    await tester.pumpAndSettle();
    final sheet = find.byType(BottomSheet);
    final increase = find.descendant(
      of: sheet,
      matching: find.byTooltip('Increase portions'),
    );
    final decrease = find.descendant(
      of: sheet,
      matching: find.byTooltip('Decrease portions'),
    );
    expect(tester.getSize(increase), const Size(48, 48));
    await tester.tap(increase);
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: sheet, matching: find.text('2×')),
      findsOneWidget,
    );
    await tester.tap(decrease);
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: sheet, matching: find.text('1×')),
      findsOneWidget,
    );
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Confirm & Cook'),
          )
          .onPressed,
      isNull,
    );
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(sheet, findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'Discover cancellation suppresses the result and keeps one request in flight',
    (tester) async {
      final session = fixtures.session();
      final transport = _RecipeTransport();
      final service = SecureAiService(
        pilotPolicy: _normalPolicy,
        currentSession: () => session,
        transport: transport,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: SecureAiSuggestions(
                workspaceSession: session,
                service: service,
                canonical: true,
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Generate Recipe'));
      await tester.pump();
      await tester.tap(find.text('Cancel'));
      await tester.pump();
      expect(
        find.byKey(const ValueKey('discover-loading-skeleton')),
        findsNothing,
      );
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Generate Recipe'),
            )
            .onPressed,
        isNull,
      );
      expect(transport.requests.map((request) => request['operation']), [
        'issue',
        'generate',
      ]);
      transport.completion.complete(fixtures.result());
      await tester.pumpAndSettle();
      expect(find.text('Mock dish'), findsNothing);
      expect(find.text('Generate Recipe'), findsOneWidget);
    },
  );

  for (final invalid in [false, true]) {
    testWidgets(
      'AI widget invalid=$invalid does not consult session or unrestricted transport',
      (tester) async {
        var providers = 0, calls = 0;
        final current = fixtures.session();
        final service = SecureAiService(
          pilotPolicy: _pilotPolicy(invalid),
          currentSession: () {
            providers++;
            return current;
          },
          transport: MockSecureAiTransport((_) async {
            calls++;
            return fixtures.issued();
          }),
        );
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SecureAiSuggestions(
                workspaceSession: current,
                service: service,
              ),
            ),
          ),
        );
        await tester.pump();
        expect(
          tester
              .widget<FilledButton>(
                find.widgetWithText(FilledButton, 'Generate Recipes'),
              )
              .onPressed,
          isNull,
        );
        expect(providers, 0);
        expect(calls, 0);
        expect(find.text('Mock dish'), findsNothing);
        await tester.pumpWidget(const SizedBox());
      },
    );
    testWidgets(
      'captured AI callback cannot bypass a replacement invalid=$invalid service',
      (tester) async {
        var calls = 0, providers = 0;
        final current = fixtures.session();
        final transport = MockSecureAiTransport((_) async {
          calls++;
          return fixtures.issued();
        });
        var service = SecureAiService(
          pilotPolicy: _normalPolicy,
          currentSession: () => current,
          transport: transport,
        );
        late StateSetter update;
        await tester.pumpWidget(
          StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return MaterialApp(
                home: Scaffold(
                  body: SecureAiSuggestions(
                    workspaceSession: current,
                    service: service,
                  ),
                ),
              );
            },
          ),
        );
        final captured = tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Generate Recipes'),
            )
            .onPressed!;
        update(
          () => service = SecureAiService(
            pilotPolicy: _pilotPolicy(invalid),
            currentSession: () {
              providers++;
              return current;
            },
            transport: transport,
          ),
        );
        await tester.pump();
        captured();
        captured();
        await tester.pump();
        expect(providers, 0);
        expect(calls, 0);
        expect(find.text('Mock dish'), findsNothing);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  for (final entry in {
    'sign-in-required': 'Sign in again to use AI suggestions.',
    'email-unverified': 'Verify your email before requesting AI suggestions.',
    'account-disabled': 'AI access is unavailable for this account.',
    'ticket-expired':
        'This AI ticket expired. No automatic replacement was issued.',
    'ticket-replayed': 'Unable to retrieve recipes. Please try again later.',
    'workspace-busy':
        'Workspace AI is busy or paused. Inventory remains available.',
    'outcome-unknown':
        'AI request outcome is unknown. No automatic retry was made.',
  }.entries) {
    testWidgets('reviewed reason ${entry.key} has accurate safe copy', (
      tester,
    ) async {
      final session = fixtures.session();
      final service = SecureAiService(
        pilotPolicy: _normalPolicy,
        currentSession: () => session,
        transport: MockSecureAiTransport(
          (_) async => throw SecureAiTransportException(
            'unavailable',
            reason: entry.key,
          ),
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SecureAiSuggestions(
              workspaceSession: session,
              service: service,
            ),
          ),
        ),
      );
      await tester.tap(find.text('Generate Recipes'));
      await tester.pumpAndSettle();
      expect(find.text(entry.value), findsOneWidget);
      expect(find.text('Mock dish'), findsNothing);
    });
  }
  testWidgets(
    'SuggestionsPage injects secure mock while keeping inventory insights',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final session = fixtures.session();
      final service = SecureAiService(
        pilotPolicy: _normalPolicy,
        currentSession: () => session,
        transport: MockSecureAiTransport(
          (data) async => data['operation'] == 'issue'
              ? fixtures.issued()
              : fixtures.result(),
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: SuggestionsPage(
            workspaceSession: session,
            repository: _Inventory(session),
            aiService: service,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SecureAiSuggestions), findsOneWidget);
      expect(find.text('Inventory Insights'), findsOneWidget);
      await tester.ensureVisible(find.text('Generate Recipes'));
      await tester.tap(find.text('Generate Recipes'));
      await tester.pumpAndSettle();
      expect(find.text('Mock dish'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );
  for (final (width, scale, reducedMotion, mode, locale) in [
    for (final width in [320.0, 393.0, 768.0])
      for (final scale in [1.0, 2.0])
        for (final mode in [ThemeMode.light, ThemeMode.dark])
          (
            width,
            scale,
            scale == 2,
            mode,
            Locale(mode == ThemeMode.dark ? 'ms' : 'en'),
          ),
  ]) {
    testWidgets(
      'Discover loading and results fit $width at ${scale}x in ${mode.name} mode',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 900);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final session = fixtures.session();
        final transport = _RecipeTransport();
        final service = SecureAiService(
          pilotPolicy: _normalPolicy,
          currentSession: () => session,
          transport: transport,
        );
        await tester.pumpWidget(
          MaterialApp(
            locale: locale,
            supportedLocales: const [Locale('en'), Locale('ms')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: mode,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(scale),
                disableAnimations: reducedMotion,
              ),
              child: child!,
            ),
            home: Scaffold(
              body: SingleChildScrollView(
                child: SecureAiSuggestions(
                  workspaceSession: session,
                  service: service,
                  canonical: true,
                ),
              ),
            ),
          ),
        );
        final ms = locale.languageCode == 'ms';
        final generate = find.byKey(
          const ValueKey('discover-generate-recipes'),
        );
        final initialRect = tester.getRect(generate);
        await tester.tap(find.text(ms ? 'Jana Resipi' : 'Generate Recipe'));
        await tester.pump();
        final skeleton = find.byKey(
          const ValueKey('discover-loading-skeleton'),
        );
        expect(skeleton, findsOneWidget);
        expect(
          find.text(ms ? 'Cadangan sedang dimuatkan…' : 'Loading suggestions…'),
          findsOneWidget,
        );
        final fade = find.ancestor(
          of: skeleton,
          matching: find.byWidgetPredicate(
            (widget) => widget is TweenAnimationBuilder<double>,
          ),
        );
        expect(fade, reducedMotion ? findsNothing : findsOneWidget);
        expect(tester.getRect(generate), initialRect);
        expect(tester.widget<FilledButton>(generate).onPressed, isNull);
        final data = fixtures.result();
        final recipe = (data['recipes'] as List).single as Map;
        recipe['title'] = 'A longer recipe title for a narrow phone';
        recipe['missingIngredients'] = [
          {'name': 'Ginger', 'quantity': 25, 'unit': 'g'},
        ];
        transport.completion.complete(data);
        await tester.pumpAndSettle();
        expect(
          find.text(ms ? 'Cadangan AI' : 'AI Suggestions'),
          findsOneWidget,
        );
        expect(
          tester.getSize(find.byType(DiscoverRecipeThumbnail)),
          Size.square(width < 360 ? 56 : 72),
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('Malay Discover shows localized quota feedback', (tester) async {
    final session = fixtures.session();
    final transport = _RecipeTransport();
    final service = SecureAiService(
      pilotPolicy: _normalPolicy,
      currentSession: () => session,
      transport: transport,
    );
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ms'),
        supportedLocales: const [Locale('en'), Locale('ms')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Scaffold(
          body: SingleChildScrollView(
            child: SecureAiSuggestions(
              workspaceSession: session,
              service: service,
              canonical: true,
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Jana Resipi'));
    transport.completion.completeError(
      const SecureAiTransportException('resource-exhausted'),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Had permintaan AI dicapai. Inventori masih tersedia.'),
      findsOneWidget,
    );
  });

  for (final width in [320.0, 393.0, 768.0, 1280.0]) {
    testWidgets('secure mock panel fits $width at doubled text', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 900);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final session = fixtures.session();
      final service = SecureAiService(
        pilotPolicy: _normalPolicy,
        currentSession: () => session,
        transport: MockSecureAiTransport(
          (data) async => data['operation'] == 'issue'
              ? fixtures.issued()
              : fixtures.result(),
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: Size(width, 900),
              textScaler: const TextScaler.linear(2),
            ),
            child: Scaffold(
              body: SingleChildScrollView(
                child: SecureAiSuggestions(
                  workspaceSession: session,
                  service: service,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Generate Recipes'));
      await tester.pumpAndSettle();
      expect(find.text('Mock dish'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('mock loading, duplicate protection and explicit demo success', (
    tester,
  ) async {
    final session = fixtures.session();
    final pending = Completer<Object?>();
    var calls = 0;
    final service = SecureAiService(
      pilotPolicy: _normalPolicy,
      currentSession: () => session,
      transport: MockSecureAiTransport((data) async {
        calls++;
        if (data['operation'] == 'issue') return fixtures.issued();
        return await pending.future;
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SecureAiSuggestions(
            workspaceSession: session,
            service: service,
          ),
        ),
      ),
    );
    await tester.tap(find.text('Generate Recipes'));
    await tester.tap(find.text('Generate Recipes'));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(calls, 2);
    pending.complete(fixtures.result());
    await tester.pumpAndSettle();
    expect(find.text('Mock dish'), findsOneWidget);
    expect(find.text('Demo suggestions — sample data'), findsOneWidget);
    expect(
      find.text('Mock demo only. No AI provider is called.'),
      findsOneWidget,
    );
  });
  for (final entry in {
    'resource-exhausted':
        'AI request limit reached. Inventory remains available.',
    'unavailable':
        'AI suggestions are unavailable. Inventory remains available.',
    'deadline-exceeded': 'AI response timed out. No automatic retry was made.',
  }.entries) {
    testWidgets('${entry.key} safe UI', (tester) async {
      final session = fixtures.session();
      final service = SecureAiService(
        pilotPolicy: _normalPolicy,
        currentSession: () => session,
        transport: MockSecureAiTransport(
          (_) async => throw SecureAiTransportException(entry.key),
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SecureAiSuggestions(
              workspaceSession: session,
              service: service,
            ),
          ),
        ),
      );
      await tester.tap(find.text('Generate Recipes'));
      await tester.pumpAndSettle();
      expect(find.text(entry.value), findsOneWidget);
      expect(find.text('Mock dish'), findsNothing);
    });
  }
  testWidgets('default unavailable is disabled without workspace/network', (
    tester,
  ) async {
    final service = SecureAiService(
      pilotPolicy: _normalPolicy,
      currentSession: () => null,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SecureAiSuggestions(workspaceSession: null, service: service),
        ),
      ),
    );
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    expect(
      find.textContaining('unavailable until secure service'),
      findsOneWidget,
    );
  });
  testWidgets('workspace replacement drops late result', (tester) async {
    var session = fixtures.session();
    final pending = Completer<Object?>();
    final service = SecureAiService(
      pilotPolicy: _normalPolicy,
      currentSession: () => session,
      transport: MockSecureAiTransport(
        (data) async =>
            data['operation'] == 'issue' ? fixtures.issued() : pending.future,
      ),
    );
    Widget page() => MaterialApp(
      home: Scaffold(
        body: SecureAiSuggestions(workspaceSession: session, service: service),
      ),
    );
    await tester.pumpWidget(page());
    await tester.tap(find.text('Generate Recipes'));
    await tester.pump();
    session = fixtures.session('b');
    await tester.pumpWidget(page());
    pending.complete(fixtures.result());
    await tester.pumpAndSettle();
    expect(find.text('Mock dish'), findsNothing);
    expect(find.text('View recipe'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'secure recipe details preserve fields and return without another request',
    (tester) async {
      final session = fixtures.session();
      final transport = _DetailTransport();
      final service = SecureAiService(
        pilotPolicy: _normalPolicy,
        currentSession: () => session,
        transport: transport,
      );
      await tester.pumpWidget(_detailApp(session, service));
      await _generateAndOpen(tester);
      final details = tester.widget<RecipePresentationDetails>(
        find.byType(RecipePresentationDetails),
      );
      expect(details.recipe.title, 'Mock dish');
      expect(details.recipe.ingredients.single.name, 'Ingredient ID: milk-id');
      expect(details.recipe.ingredients.single.quantity, '0.125');
      expect(details.recipe.ingredients.single.unit, 'L');
      expect(details.recipe.instructions, ['Stir for 4 minutes.']);
      expect(details.recipe.description, 'Uses eligible stock.');
      expect(details.recipe.preparation, isEmpty);
      expect(
        find.text('Injected mock recipe - no AI provider was called.'),
        findsOneWidget,
      );
      expect(find.textContaining('Sample recipe'), findsNothing);
      expect(find.text('Cook Now'), findsNothing);
      expect(transport.calls.length, 2);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Mock dish'), findsOneWidget);
      expect(transport.calls.length, 2);
    },
  );

  for (final replacement in [
    'identity',
    'account',
    'cafe',
    'generation',
    'service',
    'dispose',
    'invalidate',
  ]) {
    testWidgets('open details fail closed on $replacement and cannot revive', (
      tester,
    ) async {
      var session = fixtures.session();
      var service = SecureAiService(
        pilotPolicy: _normalPolicy,
        currentSession: () => session,
        transport: _DetailTransport(),
      );
      final home = ValueNotifier<Widget>(_detailPanel(session, service));
      await tester.pumpWidget(
        MaterialApp(
          home: ValueListenableBuilder<Widget>(
            valueListenable: home,
            builder: (_, child, _) => child,
          ),
        ),
      );
      await _generateAndOpen(tester);
      if (replacement == 'dispose') {
        home.value = const Scaffold(body: Text('Source removed'));
      } else {
        if (replacement == 'invalidate') {
          session.invalidate();
        } else if (replacement == 'service') {
          service = SecureAiService(
            pilotPolicy: _normalPolicy,
            currentSession: () => session,
            transport: _DetailTransport(),
          );
        } else {
          session = WorkspaceSession.fromVerified(
            CafeWorkspace(
              cafeId: replacement == 'cafe' ? 'b' : 'a',
              uid: replacement == 'account' ? 'other-user' : 'staff',
              ownerUid: 'owner',
              role: CafeRole.staff,
              membershipGeneration: replacement == 'generation' ? 1 : 0,
            ),
          );
        }
        home.value = _detailPanel(session, service);
      }
      await tester.pumpAndSettle();
      expect(find.text('Mock dish'), findsNothing);
      expect(
        find.text(
          'This recipe is no longer available because workspace access changed.',
        ),
        findsOneWidget,
      );
      home.value = _detailPanel(session, service);
      await tester.pumpAndSettle();
      expect(find.text('Mock dish'), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      home.dispose();
    });
  }

  testWidgets('captured detail action rejects a replaced service session', (
    tester,
  ) async {
    var session = fixtures.session();
    final service = SecureAiService(
      pilotPolicy: _normalPolicy,
      currentSession: () => session,
      transport: _DetailTransport(),
    );
    await tester.pumpWidget(_detailApp(session, service));
    await tester.tap(find.text('Generate Recipes'));
    await tester.pumpAndSettle();
    final action = tester
        .widget<TextButton>(find.widgetWithText(TextButton, 'View recipe'))
        .onPressed!;
    session = fixtures.session('b');
    action();
    await tester.pumpAndSettle();
    expect(find.byType(RecipePresentationDetails), findsNothing);
  });

  for (final event in ['logout', 'revocation']) {
    testWidgets('workspace boundary removes secure details on $event', (
      tester,
    ) async {
      final ids = StreamController<String?>.broadcast();
      final authority = StreamController<bool>.broadcast();
      final session = fixtures.session();
      final service = SecureAiService(
        pilotPolicy: _normalPolicy,
        currentSession: () => session,
        transport: _DetailTransport(),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: WorkspaceSessionBoundary(
            session: session,
            identities: ids.stream,
            authority: authority.stream,
            resolve: () async => CafeWorkspace(
              cafeId: session.cafeId,
              uid: session.uid,
              ownerUid: session.ownerUid,
              role: session.role,
              membershipGeneration: session.membershipGeneration,
            ),
            child: _detailPanel(session, service),
          ),
        ),
      );
      authority.add(true);
      await tester.pumpAndSettle();
      await _generateAndOpen(tester);
      if (event == 'logout') {
        ids.add(null);
      } else {
        authority.add(false);
      }
      await tester.pumpAndSettle();
      expect(find.byType(RecipePresentationDetails), findsNothing);
      expect(find.text('Mock dish'), findsNothing);
      expect(session.isActive, false);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      unawaited(ids.close());
      unawaited(authority.close());
    });
  }

  for (final mode in ['loading', 'empty', 'invalid']) {
    testWidgets('$mode results expose no detail action', (tester) async {
      final pending = Completer<Object?>();
      final session = fixtures.session();
      final service = SecureAiService(
        pilotPolicy: _normalPolicy,
        currentSession: () => session,
        transport: MockSecureAiTransport((data) async {
          if (data['operation'] == 'issue') return fixtures.issued();
          if (mode == 'loading') return pending.future;
          if (mode == 'invalid') return {'invalid': true};
          return {
            ...fixtures.result(),
            'status': 'no_suggestions',
            'recipes': [],
          };
        }),
      );
      await tester.pumpWidget(_detailApp(session, service));
      expect(find.text('View recipe'), findsNothing);
      await tester.tap(find.text('Generate Recipes'));
      if (mode == 'loading') {
        await tester.pump();
      } else {
        await tester.pumpAndSettle();
      }
      expect(find.text('View recipe'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      if (mode == 'loading') {
        pending.complete(fixtures.result());
        await tester.pump();
      }
    });
  }
}

Widget _detailPanel(WorkspaceSession session, SecureAiService service) =>
    Scaffold(
      body: SingleChildScrollView(
        child: SecureAiSuggestions(workspaceSession: session, service: service),
      ),
    );
Widget _detailApp(WorkspaceSession session, SecureAiService service) =>
    MaterialApp(home: _detailPanel(session, service));
Future<void> _generateAndOpen(WidgetTester tester) async {
  await tester.tap(find.text('Generate Recipes'));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text('View recipe'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('View recipe'));
  await tester.pumpAndSettle();
  expect(find.byType(RecipePresentationDetails), findsOneWidget);
}

class _DetailTransport implements SecureAiTransport {
  final calls = <Map<String, Object>>[];
  @override
  bool get available => true;
  @override
  bool get isDemo => true;
  @override
  Future<Object?> call(Map<String, Object> data) async {
    calls.add(data);
    if (data['operation'] == 'issue') return fixtures.issued();
    return {
      ...fixtures.result(),
      'recipes': [
        {
          'title': 'Mock dish',
          'ingredients': [
            {'itemId': 'milk-id', 'quantity': 0.125, 'unit': 'L'},
          ],
          'steps': ['Stir for 4 minutes.'],
          'whyRecommended': 'Uses eligible stock.',
        },
      ],
    };
  }
}
