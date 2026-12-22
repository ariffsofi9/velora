import 'package:velora/services/android_pilot_policy.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:velora/core/localization/app_language.dart';
import 'package:velora/screens/suggestions/widgets_suggestions/discover_recipe_thumbnail.dart';
import 'package:velora/core/theme/app_theme.dart';
import 'package:velora/core/theme/app_tokens.dart';
import 'package:velora/models/cafe_workspace.dart';
import 'package:velora/models/saved_recipe.dart';
import 'package:velora/repositories/workspace_saved_recipe_repository.dart'
    hide SavedRecipesPage;
import 'package:velora/screens/suggestions/saved_recipes_page.dart';
import 'package:velora/services/workspace_session.dart';
import 'platform_journal_store_test.dart' as journal_fixture;

String id(int i) => 'recipe_${i.toRadixString(16).padLeft(64, '0')}';
const instant = '2026-11-12T00:00:00.000Z';
Map<String, Object?> attribution(String kind) => {
  'kind': kind,
  'provider': kind == 'claimed-ai' ? 'groq' : null,
  'ticketId': null,
};
Map<String, Object?> summary(
  int i, {
  bool archived = false,
  String kind = 'claimed-ai',
}) => {
  'recipeId': id(i),
  'title': 'Recipe $i',
  'source': 'workspace-submitted',
  'provenanceEvidence': 'unverified-attribution',
  'submittedAttribution': attribution(kind),
  'version': archived ? 2 : 1,
  'isArchived': archived,
  'createdAt': instant,
  'updatedAt': instant,
};
Map<String, Object?> record(
  int i, {
  bool archived = false,
  String kind = 'claimed-ai',
  String cafe = 'cafe',
}) => {
  'schemaVersion': 1,
  'projectId': 'velora-spark-test',
  'cafeId': cafe,
  'recipeId': id(i),
  'contentDigest': 'a' * 64,
  'recipe': {
    'title': 'Full recipe $i',
    'ingredients': [
      {'itemId': 'ingredient-id', 'quantity': 0.125, 'unit': 'L'},
    ],
    'steps': ['First canonical step.', 'Second canonical step.'],
    'whyRecommended': 'Canonical recommendation.',
  },
  'source': 'workspace-submitted',
  'provenanceEvidence': 'unverified-attribution',
  'submittedAttribution': attribution(kind),
  'createdBy': 'owner',
  'updatedBy': 'owner',
  'createdAt': instant,
  'updatedAt': instant,
  'version': archived ? 2 : 1,
  'isArchived': archived,
  'archivedBy': archived ? 'owner' : null,
  'archivedAt': archived ? instant : null,
};
SavedRecipeSession session({
  String cafe = 'cafe',
  int generation = 7,
  String uid = 'owner',
  int revision = 0,
}) => SavedRecipeSession(
  projectId: 'velora-spark-test',
  uid: uid,
  revision: revision,
  emailVerified: true,
  workspace: WorkspaceSession.fromVerified(
    CafeWorkspace(
      cafeId: cafe,
      uid: uid,
      ownerUid: 'owner',
      role: uid == 'owner' ? CafeRole.owner : CafeRole.staff,
      membershipGeneration: generation,
    ),
  ),
);

class Ports implements SavedRecipeReadPort, SavedRecipeObservationPort {
  final calls = <Map<String, Object?>>[];
  int observations = 0;
  Future<Object?> Function(String, Map<String, Object?>)? hook;
  @override
  Future<Object?> read(
    SavedRecipeSession session,
    String operation,
    Map<String, Object?> request,
  ) async {
    calls.add({'operation': operation, 'request': request});
    if (hook != null) {
      return await hook!(operation, request);
    }
    if (operation == 'get') {
      return {'schemaVersion': 1, 'cafeId': 'cafe', 'item': record(1)};
    }
    return page([summary(1, archived: request['mode'] == 'archived')]);
  }

  @override
  Future<Object?> reconcile(
    SavedRecipeSession session,
    Map<String, Object?> request,
  ) async {
    observations++;
    throw StateError('UI must not observe receipts');
  }
}

Map<String, Object?> page(
  List<Map<String, Object?>> items, {
  Map<String, Object?>? cursor,
}) => {
  'schemaVersion': 1,
  'cafeId': 'cafe',
  'items': items,
  'nextCursor': cursor,
};
Map<String, Object?> cursor() => {
  'schemaVersion': 1,
  'projectId': 'velora-spark-test',
  'cafeId': 'cafe',
  'uid': 'owner',
  'membershipGeneration': 7,
  'mode': 'active',
  'limit': 20,
  'afterId': id(20),
};

class LifecyclePort implements SavedRecipeMutationPort {
  final journal = journal_fixture.store(
    journal_fixture.FakeTransactionalJournalEngine(),
  );
  final requests = <Map<String, Object?>>[];
  Completer<void>? hold;
  bool archived = false;
  bool stale = false;
  bool fail = false;
  int version = 1;

  @override
  Future<Object?> mutate(
    SavedRecipeSession session,
    SavedRecipeIntent intent,
  ) async {
    final request = intent.request;
    requests.add(request);
    await hold?.future;
    final archive = request['action'] == 'archive';
    if (fail) {
      throw const SavedRecipeException(SavedRecipeFailure.conflict);
    }
    final cafe = session.workspace.cafeId;
    final oldVersion = version;
    if (!stale) {
      archived = archive;
      version++;
    }
    return {
      'schemaVersion': 1,
      'cafeId': cafe,
      'recipeId': id(1),
      'contentDigest': 'a' * 64,
      'version': stale ? oldVersion : version,
      'isArchived': archive,
      'outcome': archive ? 'archived' : 'restored',
      'changed': true,
      'replayed': false,
      'requestHash': await journal.sha256(
        jsonEncode([
          'velora.saved-recipe.request.v1',
          session.projectId,
          session.uid,
          cafe,
          request['idempotencyKey'],
        ]),
      ),
      'payloadHash': await journal.sha256(
        jsonEncode([
          'velora.saved-recipe.payload.v1',
          [
            'lifecycle',
            cafe,
            request['expectedMembershipGeneration'],
            id(1),
            oldVersion,
            request['action'],
          ],
        ]),
      ),
    };
  }
}

class Fixture {
  final ports = Ports();
  final changes = StreamController<SavedRecipeSession?>.broadcast(sync: true);
  SavedRecipeSession? current = session();
  late final WorkspaceSavedRecipeRepository repository;
  Fixture({String uid = 'owner', LifecyclePort? lifecycle}) {
    current = session(uid: uid);
    repository = WorkspaceSavedRecipeRepository(
      pilotPolicy: _normalPolicy,
      readPort: ports,
      observationPort: ports,
      mutationPort: lifecycle,
      journal: lifecycle?.journal,
      currentSession: () => current,
      sessionChanges: changes.stream,
    );
    addTearDown(() async {
      expect(ports.observations, 0);
      expect(
        ports.calls.every(
          (c) => ['list', 'get', 'history'].contains(c['operation']),
        ),
        true,
      );
      await repository.dispose();
      await changes.close();
    });
  }
}

Widget app(Fixture f, {double scale = 1}) => MaterialApp(
  theme: AppTheme.light,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
    child: child!,
  ),
  home: SavedRecipesPage(repository: f.repository),
);
Future<void> visible(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(finder, 600, maxScrolls: 100);
  await tester.pump();
}

Future<void> open(WidgetTester tester) async {
  final button = find.text('View recipe: Recipe 1');
  await tester.ensureVisible(button);
  await tester.pump();
  await tester.tap(button);
  await tester.pumpAndSettle();
}

final _normalPolicy = AndroidPilotPolicy.parse(
  const {},
  isWeb: false,
  platform: TargetPlatform.android,
);

void main() {
  testWidgets(
    'Saved Recipes searches displayed titles and requests the original recipe ID',
    (tester) async {
      final f = Fixture();
      final saved = record(1);
      (saved['recipe'] as Map)['title'] = 'Banana Bread';
      f.ports.hook = (operation, _) async => operation == 'get'
          ? {'schemaVersion': 1, 'cafeId': 'cafe', 'item': saved}
          : page([
              {...summary(1), 'title': 'Banana Bread'},
              summary(2),
            ]);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ms'),
          supportedLocales: AppLanguage.supportedLocales,
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: SavedRecipesPage(repository: f.repository, compact: true),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Banana Bread'), findsOneWidget);
      expect(find.text('Recipe 2'), findsOneWidget);
      final row = find.byKey(ValueKey('saved-row-${id(1)}'));
      expect(
        tester
            .widget<DiscoverRecipeThumbnail>(
              find.descendant(
                of: row,
                matching: find.byType(DiscoverRecipeThumbnail),
              ),
            )
            .title,
        'Banana Bread',
      );
      await tester.enterText(
        find.byKey(const ValueKey('saved-recipe-search')),
        'banana bread',
      );
      await tester.pumpAndSettle();
      expect(row, findsOneWidget);
      expect(find.text('Recipe 2'), findsNothing);
      await tester.tap(find.text('Banana Bread'));
      await tester.pumpAndSettle();
      expect(find.text('Butiran Resipi'), findsOneWidget);
      expect(find.text('Banana Bread'), findsOneWidget);
      expect(f.ports.calls.last['request'], containsPair('recipeId', id(1)));
      expect((saved['recipe'] as Map)['title'], 'Banana Bread');
    },
  );

  group('Final Option F compact acceptance', () {
    Widget compactApp(Fixture f, {bool dark = false, double scale = 1}) =>
        MaterialApp(
          theme: dark ? AppTheme.dark : AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: SavedRecipesPage(repository: f.repository, compact: true),
        );

    Finder row(int i) => find.byKey(ValueKey('saved-row-${id(i)}'));

    final search = find.byKey(const ValueKey('saved-recipe-search'));

    for (final archived in [false, true]) {
      testWidgets('Recipe detail confirmation for archived=$archived', (
        tester,
      ) async {
        final writer = LifecyclePort()
          ..archived = archived
          ..version = archived ? 2 : 1;
        final f = Fixture(lifecycle: writer);
        final saved = record(1, archived: archived);
        if (!archived) {
          (saved['recipe'] as Map)['ingredients'] = [
            {'itemId': 'oyster-sauce', 'quantity': 0.1, 'unit': 'ml'},
          ];
        }
        f.ports.hook = (operation, _) async => operation == 'get'
            ? {'schemaVersion': 1, 'cafeId': 'cafe', 'item': saved}
            : page([summary(1)]);
        await tester.pumpWidget(compactApp(f, dark: archived, scale: 2));
        await tester.pumpAndSettle();
        await tester.tap(row(1));
        await tester.pumpAndSettle();
        expect(find.text('Full recipe 1'), findsOneWidget);
        final action = find.byTooltip(
          archived ? 'Restore recipe' : 'Remove saved recipe',
        );
        final heading = find.text(
          archived ? 'Restore recipe?' : 'Remove saved recipe?',
        );
        await tester.tap(action);
        await tester.pumpAndSettle();
        expect(heading, findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(writer.requests, isEmpty);
        await tester.tap(action);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Confirm'));
        await tester.pumpAndSettle();
        expect(heading, findsNothing);
        expect(
          writer.requests.single['action'],
          archived ? 'restore' : 'archive',
        );
      });
    }

    for (final (noodle, expected) in [
      ('Fresh flat rice noodles', 'Char Kuey Teow'),
      ('Yellow noodles', ''),
    ]) {
      testWidgets('Saved Char Kuey Teow thumbnail verifies $noodle', (
        tester,
      ) async {
        final f = Fixture();
        f.ports.hook = (operation, _) async {
          if (operation != 'get') {
            return page([
              {...summary(1), 'title': 'Char Kuey Teow'},
            ]);
          }
          final item = record(1);
          return {
            'schemaVersion': 1,
            'cafeId': 'cafe',
            'item': {
              ...item,
              'recipe': {
                ...(item['recipe'] as Map<String, Object?>),
                'title': 'Char Kuey Teow',
                'missingIngredients': [
                  {'name': noodle, 'quantity': 100, 'unit': 'g'},
                ],
              },
            },
          };
        };
        await tester.pumpWidget(compactApp(f));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<DiscoverRecipeThumbnail>(
                find.byType(DiscoverRecipeThumbnail),
              )
              .title,
          expected,
        );
        expect(
          f.ports.calls.where((call) => call['operation'] == 'get'),
          hasLength(1),
        );
      });
    }

    testWidgets('compact thumbnail retains actual 64dp size', (tester) async {
      final f = Fixture();
      await tester.pumpWidget(compactApp(f));
      await tester.pumpAndSettle();

      final thumbnail = find.byKey(ValueKey('saved-thumbnail-${id(1)}'));

      expect(thumbnail, findsOneWidget);
      expect(tester.getSize(thumbnail), const Size(64, 64));
      expect(tester.takeException(), isNull);
    });

    testWidgets('removal snackbar dismisses automatically', (tester) async {
      final writer = LifecyclePort();
      final f = Fixture(lifecycle: writer);

      f.ports.hook = (_, _) async => page([
        if (!writer.archived) {...summary(1), 'version': writer.version},
      ]);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(accessibleNavigation: false),
            child: child!,
          ),
          home: SavedRecipesPage(repository: f.repository, compact: true),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(ValueKey('saved-bookmark-${id(1)}')));
      await tester.pumpAndSettle();

      expect(find.text('Undo'), findsOneWidget);

      final snackbar = tester.widget<SnackBar>(find.byType(SnackBar));

      expect(snackbar.behavior, SnackBarBehavior.floating);
      expect(snackbar.duration, const Duration(seconds: 4));

      expect(
        MediaQuery.of(
          tester.element(find.byType(SnackBar)),
        ).accessibleNavigation,
        isFalse,
      );

      await tester.pump(const Duration(milliseconds: 300));

      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 500));
      }

      await tester.pumpAndSettle();

      expect(find.text('Undo'), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
      expect(row(1), findsNothing);
      expect(writer.requests, hasLength(1));
      expect(tester.takeException(), isNull);
    });

    for (final mode in [
      'archive',
      'undo',
      'stale',
      'failed',
      'workspace switch',
    ]) {
      testWidgets('Writable lifecycle acceptance: $mode', (tester) async {
        final writer = LifecyclePort();
        final f = Fixture(lifecycle: writer);
        f.ports.hook = (_, _) async => page([
          if (!writer.archived) {...summary(1), 'version': writer.version},
        ]);
        await tester.pumpWidget(compactApp(f));
        await tester.pumpAndSettle();
        final bookmark = find.byKey(ValueKey('saved-bookmark-${id(1)}'));
        final archive = tester.widget<IconButton>(bookmark).onPressed!;
        writer.hold = Completer<void>();
        archive();
        archive();
        await tester.pump();
        expect(writer.requests, hasLength(1));
        expect(writer.requests.single, containsPair('expectedCafeId', 'cafe'));
        expect(
          writer.requests.single,
          containsPair('expectedMembershipGeneration', 7),
        );
        expect(writer.requests.single, containsPair('expectedVersion', 1));
        expect(writer.requests.single, containsPair('recipeId', id(1)));
        expect(writer.requests.single, containsPair('action', 'archive'));
        expect(row(1), findsOneWidget);
        expect(
          find.widgetWithText(OutlinedButton, 'Check confirmation'),
          findsNothing,
        );
        if (mode == 'workspace switch') {
          f.current = session(cafe: 'other');
          f.changes.add(f.current);
          writer.hold!.complete();
          await tester.pumpAndSettle();
          expect(row(1), findsNothing);
          expect(find.text('Undo'), findsNothing);
          return;
        }
        writer.hold!.complete();
        await tester.pumpAndSettle();
        expect(writer.archived, isTrue);
        expect(row(1), findsNothing);
        expect(find.text('0 recipes'), findsOneWidget);
        if (mode != 'archive') {
          writer.stale = mode == 'stale';
          writer.fail = mode == 'failed';
          writer.hold = Completer<void>();
          final undo = tester
              .widget<SnackBarAction>(find.byType(SnackBarAction))
              .onPressed;
          undo();
          undo();
          await tester.pump();
          expect(writer.requests, hasLength(2));
          expect(writer.requests.last['expectedVersion'], 2);
          expect(writer.requests.last['action'], 'restore');
          expect(
            find.widgetWithText(OutlinedButton, 'Check confirmation'),
            findsNothing,
          );
          writer.hold!.complete();
          await tester.pumpAndSettle();
          if (writer.stale || writer.fail) {
            expect(
              find.text(
                writer.stale
                    ? 'Restore confirmation pending.'
                    : 'Recipe could not be restored.',
              ),
              findsOneWidget,
            );
            expect(find.text('Recipe restored.'), findsNothing);
            expect(row(1), findsNothing);
            return;
          }
          expect(writer.archived, isFalse);
          expect(find.text('1 recipes'), findsOneWidget);
        }
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(compactApp(f));
        await tester.pumpAndSettle();
        expect(row(1), writer.archived ? findsNothing : findsOneWidget);
        expect(
          find.text(writer.archived ? '0 recipes' : '1 recipes'),
          findsOneWidget,
        );
      });
    }

    for (final mode in [
      'archive',
      'undo',
      'stale',
      'failed',
      'workspace switch',
    ]) {
      testWidgets('Staff lifecycle acceptance: $mode', (tester) async {
        final writer = LifecyclePort();
        final f = Fixture(uid: 'staff', lifecycle: writer);
        f.ports.hook = (_, _) async => page([
          if (!writer.archived) {...summary(1), 'version': writer.version},
        ]);
        await tester.pumpWidget(compactApp(f));
        await tester.pumpAndSettle();
        final bookmark = find.byKey(ValueKey('saved-bookmark-${id(1)}'));
        final archive = tester.widget<IconButton>(bookmark).onPressed!;
        writer.hold = Completer<void>();
        archive();
        archive();
        await tester.pump();
        expect(writer.requests, hasLength(1));
        expect(writer.requests.single, containsPair('expectedCafeId', 'cafe'));
        expect(
          writer.requests.single,
          containsPair('expectedMembershipGeneration', 7),
        );
        expect(writer.requests.single, containsPair('expectedVersion', 1));
        expect(writer.requests.single, containsPair('recipeId', id(1)));
        expect(writer.requests.single, containsPair('action', 'archive'));
        expect(row(1), findsOneWidget);
        expect(
          find.widgetWithText(OutlinedButton, 'Check confirmation'),
          findsNothing,
        );
        if (mode == 'workspace switch') {
          f.current = session(cafe: 'other');
          f.changes.add(f.current);
          writer.hold!.complete();
          await tester.pumpAndSettle();
          expect(row(1), findsNothing);
          expect(find.text('Undo'), findsNothing);
          return;
        }
        writer.hold!.complete();
        await tester.pumpAndSettle();
        expect(writer.archived, isTrue);
        expect(row(1), findsNothing);
        expect(find.text('0 recipes'), findsOneWidget);
        if (mode != 'archive') {
          writer.stale = mode == 'stale';
          writer.fail = mode == 'failed';
          writer.hold = Completer<void>();
          final undo = tester
              .widget<SnackBarAction>(find.byType(SnackBarAction))
              .onPressed;
          undo();
          undo();
          await tester.pump();
          expect(writer.requests, hasLength(2));
          expect(writer.requests.last['expectedVersion'], 2);
          expect(writer.requests.last['action'], 'restore');
          expect(
            find.widgetWithText(OutlinedButton, 'Check confirmation'),
            findsNothing,
          );
          writer.hold!.complete();
          await tester.pumpAndSettle();
          if (writer.stale || writer.fail) {
            expect(
              find.text(
                writer.stale
                    ? 'Restore confirmation pending.'
                    : 'Recipe could not be restored.',
              ),
              findsOneWidget,
            );
            expect(find.text('Recipe restored.'), findsNothing);
            expect(row(1), findsNothing);
            return;
          }
          expect(writer.archived, isFalse);
          expect(find.text('1 recipes'), findsOneWidget);
        }
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(compactApp(f));
        await tester.pumpAndSettle();
        expect(row(1), writer.archived ? findsNothing : findsOneWidget);
        expect(
          find.text(writer.archived ? '0 recipes' : '1 recipes'),
          findsOneWidget,
        );
      });
    }

    testWidgets('Writable Staff can access Unsave', (tester) async {
      final writer = LifecyclePort();
      final f = Fixture(uid: 'staff', lifecycle: writer);
      await tester.pumpWidget(compactApp(f));
      await tester.pumpAndSettle();
      final bookmark = find.byKey(ValueKey('saved-bookmark-${id(1)}'));
      expect(tester.widget<IconButton>(bookmark).onPressed, isNotNull);
      expect(row(1), findsOneWidget);
      expect(writer.requests, isEmpty);
    });

    testWidgets('compact list renders actual recipe rows', (tester) async {
      final f = Fixture();
      f.ports.hook = (_, _) async => page([summary(1), summary(2)]);

      await tester.pumpWidget(compactApp(f));
      await tester.pumpAndSettle();

      expect(search, findsOneWidget);
      expect(
        tester.widget<TextField>(search).decoration?.fillColor,
        const Color(0xFFEBEBED),
      );
      expect(row(1), findsOneWidget);
      expect(row(2), findsOneWidget);
      expect(find.text('2 recipes'), findsOneWidget);

      expect(find.byIcon(Icons.bookmark_rounded), findsNWidgets(2));
      expect(
        tester
            .widgetList<Icon>(find.byIcon(Icons.bookmark_rounded))
            .map((icon) => icon.color),
        everyElement(AppColors.primary),
      );

      expect(find.byType(PopupMenuButton), findsNothing);

      expect(find.text('Shared workspace library'), findsNothing);
      expect(find.text('Servings'), findsNothing);
      expect(find.text('Cooking time'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('compact rows show the created date and calendar icon', (
      tester,
    ) async {
      final f = Fixture();
      const updatedAt = '2026-12-10T12:00:00.000Z';
      f.ports.hook = (_, _) async => page([
        {...summary(1), 'version': 3, 'updatedAt': updatedAt},
      ]);
      await tester.pumpWidget(compactApp(f));
      await tester.pumpAndSettle();

      final recipe = row(1);
      final locale = MaterialLocalizations.of(tester.element(recipe));
      final savedDate = locale.formatMediumDate(
        DateTime.parse(instant).toLocal(),
      );
      final updatedDate = locale.formatMediumDate(
        DateTime.parse(updatedAt).toLocal(),
      );
      expect(
        find.descendant(of: recipe, matching: find.text('Saved on $savedDate')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: recipe,
          matching: find.byIcon(Icons.calendar_today_outlined),
        ),
        findsOneWidget,
      );
      expect(find.textContaining(updatedDate), findsNothing);
      expect(find.text('Time unavailable'), findsNothing);
    });

    testWidgets('search updates matching rows and count locally', (
      tester,
    ) async {
      final f = Fixture();
      f.ports.hook = (_, _) async => page([summary(1), summary(2)]);

      await tester.pumpWidget(compactApp(f));
      await tester.pumpAndSettle();

      final reads = f.ports.calls.length;

      await tester.enterText(search, '  RECIPE 2  ');
      await tester.pumpAndSettle();

      expect(row(1), findsNothing);
      expect(row(2), findsOneWidget);
      expect(find.text('1 matching recipes'), findsOneWidget);

      await tester.enterText(search, 'nonexistent');
      await tester.pumpAndSettle();

      expect(row(1), findsNothing);
      expect(row(2), findsNothing);
      expect(find.text('0 matching recipes'), findsOneWidget);

      await tester.enterText(search, '');
      await tester.pumpAndSettle();

      expect(row(1), findsOneWidget);
      expect(row(2), findsOneWidget);
      expect(find.text('2 recipes'), findsOneWidget);
      expect(f.ports.calls.length, reads);
      expect(tester.takeException(), isNull);
    });

    for (final uid in ['owner', 'staff']) {
      testWidgets('$uid cannot mutate through read-only repository', (
        tester,
      ) async {
        final f = Fixture(uid: uid);

        await tester.pumpWidget(compactApp(f));
        await tester.pumpAndSettle();

        final bookmark = find.ancestor(
          of: find.byIcon(Icons.bookmark_rounded),
          matching: find.byType(IconButton),
        );

        expect(bookmark, findsOneWidget);
        expect(tester.widget<IconButton>(bookmark).onPressed, isNull);
      });
    }

    for (final dark in [false, true]) {
      for (final width in [320.0, 393.0, 768.0]) {
        for (final scale in [1.0, 2.0]) {
          testWidgets('compact layout fits $width scale=$scale dark=$dark', (
            tester,
          ) async {
            await tester.binding.setSurfaceSize(Size(width, 800));

            addTearDown(() async {
              await tester.binding.setSurfaceSize(null);
            });

            final f = Fixture();

            await tester.pumpWidget(compactApp(f, dark: dark, scale: scale));

            await tester.pumpAndSettle();

            expect(search, findsOneWidget);
            expect(row(1), findsOneWidget);
            expect(tester.takeException(), isNull);
          });
        }
      }
    }
  });

  group('Dedicated History widget verification', () {
    Widget historyApp(Fixture f) => MaterialApp(
      theme: AppTheme.light,
      home: RecipeHistoryPage(repository: f.repository),
    );

    Map<String, Object?> historyPage({
      bool empty = false,
      bool available = true,
    }) {
      final generated = DateTime.now()
          .subtract(const Duration(minutes: 2))
          .millisecondsSinceEpoch;

      return {
        'schemaVersion': 1,
        'cafeId': 'cafe',
        'entries': [
          if (!empty)
            {
              'id': 'a' * 64,
              'generatedAt': generated,
              'provider': 'gemini',
              'recipe': record(1)['recipe'],
              'availability': {
                'canPrepare': available,
                'missingIngredients': [if (!available) 'ingredient-id'],
                'checkedAt': generated + 1000,
              },
            },
        ],
      };
    }

    for (final uid in ['owner', 'staff']) {
      testWidgets('$uid reads and reuses History without another request', (
        tester,
      ) async {
        final f = Fixture(uid: uid);
        f.ports.hook = (_, _) async => historyPage();

        await tester.pumpWidget(historyApp(f));
        await tester.pumpAndSettle();

        expect(find.text('Recipe History'), findsOneWidget);
        expect(find.text('Full recipe 1'), findsOneWidget);
        expect(f.ports.calls.length, 1);
        expect(f.ports.calls.single['operation'], 'history');

        await tester.tap(find.text('Full recipe 1'));
        await tester.pumpAndSettle();

        expect(find.text('Recipe Details'), findsOneWidget);
        expect(find.text('Canonical recommendation.'), findsOneWidget);
        expect(
          find.text('Ingredients available at last check'),
          findsOneWidget,
        );
        expect(f.ports.calls.length, 1);
        expect(find.text('Cook Now'), findsNothing);

        await tester.tap(find.text('Back to History'));
        await tester.pumpAndSettle();

        expect(find.text('Recipe History'), findsOneWidget);
        expect(f.ports.calls.length, 1);
      });
    }

    testWidgets('empty History is displayed without automatic retry', (
      tester,
    ) async {
      final f = Fixture();
      f.ports.hook = (_, _) async => historyPage(empty: true);

      await tester.pumpWidget(historyApp(f));
      await tester.pumpAndSettle();

      expect(
        find.text('No recipe history yet. Generate a recipe to get started.'),
        findsOneWidget,
      );
      expect(f.ports.calls.length, 1);
    });

    testWidgets('History error is sanitized and retry is explicit', (
      tester,
    ) async {
      final f = Fixture();
      f.ports.hook = (_, _) async => throw StateError('PRIVATE_TOKEN');

      await tester.pumpWidget(historyApp(f));
      await tester.pumpAndSettle();

      expect(find.textContaining('PRIVATE_TOKEN'), findsNothing);
      expect(f.ports.calls.length, 1);

      f.ports.hook = (_, _) async => historyPage();

      await tester.tap(find.byKey(const ValueKey('history-retry')));
      await tester.pumpAndSettle();

      expect(find.text('Full recipe 1'), findsOneWidget);
      expect(f.ports.calls.length, 2);
    });

    testWidgets('History displays missing ingredients', (tester) async {
      final f = Fixture();
      f.ports.hook = (_, _) async => historyPage(available: false);

      await tester.pumpWidget(historyApp(f));
      await tester.pumpAndSettle();

      expect(find.textContaining('Missing ingredients'), findsOneWidget);

      await tester.tap(find.text('Full recipe 1'));
      await tester.pumpAndSettle();

      expect(find.text('Some ingredients are unavailable'), findsOneWidget);
      expect(f.ports.calls.length, 1);
    });

    testWidgets('History refresh performs one explicit read', (tester) async {
      final f = Fixture();
      f.ports.hook = (_, _) async => historyPage();

      await tester.pumpWidget(historyApp(f));
      await tester.pumpAndSettle();

      f.ports.hook = (_, _) async => historyPage(empty: true);

      await tester.tap(find.byKey(const ValueKey('history-refresh')));
      await tester.pumpAndSettle();

      expect(find.text('Full recipe 1'), findsNothing);
      expect(f.ports.calls.length, 2);
    });

    testWidgets('workspace change clears History details', (tester) async {
      final f = Fixture();
      f.ports.hook = (_, _) async => historyPage();

      await tester.pumpWidget(historyApp(f));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Full recipe 1'));
      await tester.pumpAndSettle();

      f.current = session(cafe: 'other');
      f.changes.add(f.current);

      await tester.pumpAndSettle();

      expect(find.text('Full recipe 1'), findsNothing);
      expect(find.text('Canonical recommendation.'), findsNothing);
      expect(
        find.text('Workspace access changed. Reopen Recipe History.'),
        findsOneWidget,
      );
      expect(f.ports.calls.length, 1);
    });

    testWidgets('read-only History does not expose Save mutation', (
      tester,
    ) async {
      final f = Fixture();
      f.ports.hook = (_, _) async => historyPage();

      await tester.pumpWidget(historyApp(f));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Full recipe 1'));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('history-save-recipe')), findsNothing);
      expect(f.ports.calls.length, 1);
    });
  });

  testWidgets(
    'replacement under an open detail route clears its rendered data',
    (tester) async {
      final a = Fixture(), b = Fixture();
      final selected = ValueNotifier(a.repository);
      addTearDown(selected.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: ValueListenableBuilder<WorkspaceSavedRecipeRepository>(
            valueListenable: selected,
            builder: (_, repository, _) =>
                SavedRecipesPage(repository: repository),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await open(tester);
      expect(find.text('Full recipe 1'), findsOneWidget);
      selected.value = b.repository;
      await tester.pumpAndSettle();
      expect(find.text('Full recipe 1'), findsNothing);
      expect(
        find.text('Workspace access changed. Reopen Saved Recipes.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'closing pending detail suppresses late results and leaves repository usable',
    (tester) async {
      final f = Fixture(), pending = Completer<Object?>();
      await tester.pumpWidget(app(f));
      await tester.pumpAndSettle();
      f.ports.hook = (_, _) => pending.future;
      await tester.tap(find.text('View recipe: Recipe 1'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pageBack();
      await tester.pumpAndSettle();
      pending.complete({
        'schemaVersion': 1,
        'cafeId': 'cafe',
        'item': record(1),
      });
      await tester.pumpAndSettle();
      expect(find.text('Full recipe 1'), findsNothing);
      expect(find.text('Recipe 1'), findsOneWidget);
      expect(tester.takeException(), isNull);
      f.ports.hook = null;
      expect((await f.repository.get(id(1))).recipeId, id(1));
    },
  );
  testWidgets('context change without a frame cannot authorize a detail tap', (
    tester,
  ) async {
    final f = Fixture();
    await tester.pumpWidget(app(f));
    await tester.pumpAndSettle();
    f.current = session();
    await tester.tap(find.text('View recipe: Recipe 1'));
    await tester.pumpAndSettle();
    expect(f.ports.calls.length, 1);
    expect(find.text('Recipe 1'), findsNothing);
    expect(
      find.text('Workspace access changed. Reopen Saved Recipes.'),
      findsOneWidget,
    );
  });
  testWidgets(
    'foreign detail response is rejected without rendering its content',
    (tester) async {
      final f = Fixture();
      await tester.pumpWidget(app(f));
      await tester.pumpAndSettle();
      f.ports.hook = (_, _) async => {
        'schemaVersion': 1,
        'cafeId': 'cafe',
        'item': record(1, cafe: 'foreign'),
      };
      await open(tester);
      expect(find.text('Full recipe 1'), findsNothing);
      expect(
        find.text('Recipe details could not be loaded. Please try again.'),
        findsOneWidget,
      );
    },
  );
  testWidgets('initial loading is bounded to one explicit Active list read', (
    tester,
  ) async {
    final f = Fixture(), pending = Completer<Object?>();
    f.ports.hook = (_, _) => pending.future;
    await tester.pumpWidget(app(f));
    await tester.pump();
    expect(find.byKey(const ValueKey('saved-recipes-loading')), findsOneWidget);
    expect(f.ports.calls.length, 1);
    expect(f.ports.calls.single['request'], {
      'expectedCafeId': 'cafe',
      'expectedMembershipGeneration': 7,
      'mode': 'active',
      'limit': 20,
      'cursor': null,
    });
    pending.complete(page([summary(1)]));
    await tester.pumpAndSettle();
    expect(find.text('Recipe 1'), findsOneWidget);
  });
  for (final uid in ['owner', 'staff']) {
    testWidgets(
      '$uid can browse Active, Archived and All with mode-specific empty states',
      (tester) async {
        final f = Fixture(uid: uid);
        f.ports.hook = (_, _) async => page([]);
        await tester.pumpWidget(app(f));
        await tester.pumpAndSettle();
        expect(find.text('No active saved recipes.'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('saved-filter-archived')));
        await tester.pumpAndSettle();
        expect(find.text('No archived saved recipes.'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('saved-filter-all')));
        await tester.pumpAndSettle();
        expect(find.text('No saved recipes yet.'), findsOneWidget);
        expect(f.ports.calls.map((c) => (c['request'] as Map)['mode']), [
          'active',
          'archived',
          'all',
        ]);
      },
    );
  }
  testWidgets(
    'initial read error is sanitized and retries only on explicit action',
    (tester) async {
      final f = Fixture();
      f.ports.hook = (_, _) async => throw StateError('SECRET_RAW_TOKEN');
      await tester.pumpWidget(app(f));
      await tester.pumpAndSettle();
      expect(find.textContaining('SECRET_RAW_TOKEN'), findsNothing);
      expect(f.ports.calls.length, 1);
      f.ports.hook = null;
      await tester.tap(find.byKey(const ValueKey('saved-read-retry')));
      await tester.pumpAndSettle();
      expect(find.text('Recipe 1'), findsOneWidget);
      expect(f.ports.calls.length, 2);
    },
  );
  testWidgets(
    'pagination is explicit; failure preserves rows and retry uses unchanged cursor',
    (tester) async {
      final f = Fixture(), pending = Completer<Object?>();
      f.ports.hook = (_, request) async => request['cursor'] == null
          ? page(List.generate(20, (i) => summary(i + 1)), cursor: cursor())
          : pending.future;
      await tester.pumpWidget(app(f));
      await tester.pumpAndSettle();
      expect(f.ports.calls.length, 1);
      await visible(tester, find.byKey(const ValueKey('saved-load-more')));
      await tester.tap(find.byKey(const ValueKey('saved-load-more')));
      await tester.pump();
      expect(f.ports.calls.last['operation'], 'list');
      expect(f.ports.calls.length, 2);
      await visible(tester, find.text('Loading more recipes…'));
      expect(find.text('Loading more recipes…'), findsOneWidget);
      pending.completeError(StateError('private'));
      await tester.pumpAndSettle();
      expect(find.text('Recipe 20'), findsOneWidget);
      final retry = find.byKey(const ValueKey('saved-read-retry'));
      await visible(tester, retry);
      f.ports.hook = (_, _) async => page([summary(21)]);
      await tester.tap(retry);
      await tester.pumpAndSettle();
      expect((f.ports.calls[1]['request'] as Map)['cursor'], cursor());
      expect(f.ports.calls[2]['request'], f.ports.calls[1]['request']);
      await visible(tester, find.text('Recipe 21'));
      expect(find.text('Recipe 21'), findsOneWidget);
      expect(f.ports.calls.length, 3);
      expect(find.byKey(const ValueKey('saved-load-more')), findsNothing);
    },
  );
  testWidgets(
    'details perform get, show canonical content and omit invented fields',
    (tester) async {
      final f = Fixture();
      await tester.pumpWidget(app(f));
      await tester.pumpAndSettle();
      await open(tester);
      expect(f.ports.calls.last['operation'], 'get');
      expect((f.ports.calls.last['request'] as Map)['recipeId'], id(1));
      expect(find.text('Full recipe 1'), findsOneWidget);
      expect(find.text('Saved workspace recipe'), findsOneWidget);
      expect(find.text('Canonical recommendation.'), findsOneWidget);
      await visible(tester, find.textContaining('Ingredient unavailable'));
      expect(find.textContaining('0.125 L'), findsOneWidget);
      await visible(tester, find.text('2. Second canonical step.'));
      expect(find.text('1. First canonical step.'), findsOneWidget);
      await visible(tester, find.textContaining('Updated:'));
      expect(find.textContaining('Updated:'), findsOneWidget);
      for (final forbidden in [
        'Cook Now',
        'Save',
        'Restore',
        'Delete',
        'Servings',
        'Cooking time',
        'Validated AI recipe',
      ]) {
        expect(find.text(forbidden), findsNothing);
      }
    },
  );
  for (final kind in ['sample', 'mock']) {
    testWidgets(
      '$kind attribution survives list and detail without AI promotion',
      (tester) async {
        final f = Fixture();
        f.ports.hook = (op, _) async => op == 'list'
            ? page([summary(1, kind: kind)])
            : {
                'schemaVersion': 1,
                'cafeId': 'cafe',
                'item': record(1, kind: kind),
              };
        await tester.pumpWidget(app(f));
        await tester.pumpAndSettle();
        expect(
          find.text(kind == 'sample' ? 'Sample recipe' : 'Mock recipe'),
          findsOneWidget,
        );
        await open(tester);
        expect(
          find.text(kind == 'sample' ? 'Sample recipe' : 'Mock recipe'),
          findsOneWidget,
        );
        expect(find.textContaining('Submitted attribution:'), findsNothing);
        expect(find.textContaining('Claimed ticket:'), findsNothing);
        expect(find.text('Validated AI recipe'), findsNothing);
      },
    );
  }
  testWidgets('archived detail retains status and local archive time', (
    tester,
  ) async {
    final f = Fixture();
    f.ports.hook = (op, _) async => op == 'list'
        ? page([summary(1, archived: true)])
        : {
            'schemaVersion': 1,
            'cafeId': 'cafe',
            'item': record(1, archived: true),
          };
    f.ports.hook = (_, _) async => page([]);
    await tester.pumpWidget(app(f));
    await tester.pumpAndSettle();
    f.ports.hook = (op, _) async => op == 'list'
        ? page([summary(1, archived: true)])
        : {
            'schemaVersion': 1,
            'cafeId': 'cafe',
            'item': record(1, archived: true),
          };
    await tester.tap(find.byKey(const ValueKey('saved-filter-archived')));
    await tester.pumpAndSettle();
    await open(tester);
    expect(find.text('Archived'), findsOneWidget);
    await visible(tester, find.textContaining('Archived:'));
    expect(find.textContaining('Archived:'), findsOneWidget);
    expect(find.textContaining('Archived by:'), findsNothing);
    expect(find.textContaining('Claimed ticket:'), findsNothing);
  });
  testWidgets('detail loading, read error and explicit detail retry', (
    tester,
  ) async {
    final f = Fixture(), pending = Completer<Object?>();
    await tester.pumpWidget(app(f));
    await tester.pumpAndSettle();
    f.ports.hook = (_, _) => pending.future;
    await tester.tap(find.text('View recipe: Recipe 1'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Loading recipe details…'), findsOneWidget);
    final spinner = find.byType(CircularProgressIndicator);
    expect(tester.getSize(spinner), const Size.square(28));
    expect(
      tester.getCenter(spinner).dx,
      tester.getCenter(find.byType(Scaffold).last).dx,
    );
    pending.completeError(
      const SavedRecipeException(SavedRecipeFailure.notFound),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('This saved recipe is no longer available.'),
      findsOneWidget,
    );
    f.ports.hook = null;
    await tester.tap(find.byKey(const ValueKey('saved-detail-retry')));
    await tester.pumpAndSettle();
    expect(find.text('Full recipe 1'), findsOneWidget);
  });
  for (final mode in [
    'replacement',
    'cafe',
    'generation',
    'logout',
    'error',
    'done',
  ]) {
    testWidgets('$mode clears rendered library and blocks later actions', (
      tester,
    ) async {
      final f = Fixture();
      await tester.pumpWidget(app(f));
      await tester.pumpAndSettle();
      switch (mode) {
        case 'replacement':
          f.current = session();
          f.changes.add(f.current);
        case 'cafe':
          f.current = session(cafe: 'other');
          f.changes.add(f.current);
        case 'generation':
          f.current = session(generation: 8);
          f.changes.add(f.current);
        case 'logout':
          f.current = null;
          f.changes.add(null);
        case 'error':
          f.changes.addError(StateError('private'));
        case 'done':
          await tester.runAsync(() => f.changes.close());
      }
      await tester.pumpAndSettle();
      expect(find.text('Recipe 1'), findsNothing);
      expect(
        find.text('Workspace access changed. Reopen Saved Recipes.'),
        findsOneWidget,
      );
      expect(f.ports.calls.length, 1);
    });
  }
  for (final pendingDetail in [false, true]) {
    testWidgets(
      'invalidation hides open details pending=$pendingDetail and rejects late completion',
      (tester) async {
        final f = Fixture(), pending = Completer<Object?>();
        await tester.pumpWidget(app(f));
        await tester.pumpAndSettle();
        if (pendingDetail) f.ports.hook = (_, _) => pending.future;
        await tester.tap(find.text('View recipe: Recipe 1'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        f.current = session(cafe: 'other');
        f.changes.add(f.current);
        await tester.pumpAndSettle();
        if (pendingDetail) {
          pending.complete({
            'schemaVersion': 1,
            'cafeId': 'cafe',
            'item': record(1),
          });
          await tester.pumpAndSettle();
        }
        expect(find.text('Full recipe 1'), findsNothing);
        expect(find.textContaining('ingredient-id'), findsNothing);
        expect(
          find.text('Workspace access changed. Reopen Saved Recipes.'),
          findsOneWidget,
        );
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.text('Recipe 1'), findsNothing);
      },
    );
  }
  testWidgets('late old-filter response cannot replace current mode', (
    tester,
  ) async {
    final f = Fixture(), pending = Completer<Object?>();
    f.ports.hook = (_, request) async => request['mode'] == 'active'
        ? pending.future
        : page([summary(2, archived: true)]);
    await tester.pumpWidget(app(f));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('saved-filter-archived')));
    await tester.pumpAndSettle();
    pending.complete(page([summary(1)]));
    await tester.pumpAndSettle();
    expect(find.text('Recipe 2'), findsOneWidget);
    expect(find.text('Recipe 1'), findsNothing);
    expect((f.ports.calls.last['request'] as Map)['cursor'], null);
  });
  testWidgets(
    'repository replacement rejects old pending result and keeps caller ownership',
    (tester) async {
      final a = Fixture(), b = Fixture(), pending = Completer<Object?>();
      a.ports.hook = (_, _) => pending.future;
      b.ports.hook = (_, _) async => page([summary(2)]);
      await tester.pumpWidget(app(a));
      await tester.pump();
      await tester.pumpWidget(app(b));
      await tester.pumpAndSettle();
      pending.complete(page([summary(1)]));
      await tester.pumpAndSettle();
      expect(find.text('Recipe 2'), findsOneWidget);
      expect(find.text('Recipe 1'), findsNothing);
      a.ports.hook = null;
      expect((await a.repository.get(id(1))).recipeId, id(1));
    },
  );
  testWidgets(
    'disposal during a read ignores completion without disposing caller repository',
    (tester) async {
      final f = Fixture(), pending = Completer<Object?>();
      f.ports.hook = (_, _) => pending.future;
      await tester.pumpWidget(app(f));
      await tester.pump();
      await tester.pumpWidget(const SizedBox());
      pending.complete(page([summary(1)]));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      f.ports.hook = null;
      expect((await f.repository.get(id(1))).recipeId, id(1));
    },
  );
  for (final width in [320.0, 393.0, 768.0]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets(
        'list and scrollable detail fit ${width}px at ${scale}x text',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = Size(width, 900);
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final f = Fixture();
          await tester.pumpWidget(app(f, scale: scale));
          await tester.pumpAndSettle();
          await open(tester);
          await visible(tester, find.textContaining('Updated:'));
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
