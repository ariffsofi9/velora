import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:velora/services/android_pilot_policy.dart';
import 'package:velora/services/saved_recipe_https.dart';
import 'package:velora/repositories/workspace_saved_recipe_repository.dart';
import 'package:velora/screens/suggestions/saved_recipes_page.dart';

import 'platform_journal_store_test.dart' as journal_fixture;
import 'workspace_saved_recipe_repository_test.dart' as fixture;

const expectations = <String, Object?>{
  'expectedCafeId': 'cafe',
  'expectedMembershipGeneration': 7,
};

http.Response jsonResponse(Object value) => http.Response(
  jsonEncode(value),
  200,
  headers: {'content-type': 'application/json'},
);

Map<String, Object?> historyResponse() {
  final generated = DateTime.now()
      .subtract(const Duration(minutes: 2))
      .millisecondsSinceEpoch;

  return {
    'schemaVersion': 1,
    'cafeId': 'cafe',
    'entries': [
      {
        'id': 'a' * 64,
        'generatedAt': generated,
        'provider': 'groq',
        'recipe': fixture.content(),
        'availability': {
          'canPrepare': true,
          'missingIngredients': [],
          'checkedAt': generated + 1000,
        },
      },
    ],
  };
}

void main() {
  group('History HTTP transport', () {
    test('history sends one authenticated POST to correct route', () async {
      final session = fixture.session(project: 'velora-73222');
      var calls = 0;

      final client = MockClient((request) async {
        calls++;
        expect(request.method, 'POST');
        expect(request.url.scheme, 'https');
        expect(request.url.host, 'rest-api.velora-smart-inventory.workers.dev');
        expect(request.url.path, '/recipes/history');
        expect(request.headers['authorization'], 'Bearer synthetic-token');
        expect(jsonDecode(request.body), expectations);
        return jsonResponse(historyResponse());
      });

      addTearDown(client.close);

      final port = SavedRecipeHttps(
        client,
        () => session,
        () async => 'synthetic-token',
      );

      expect(await port.read(session, 'history', expectations), isA<Map>());
      expect(calls, 1);
    });

    test('history accepts response above old 64 KiB limit', () async {
      final session = fixture.session(project: 'velora-73222');
      final payload = {'padding': 'x' * 100000};
      final client = MockClient((_) async => jsonResponse(payload));

      addTearDown(client.close);

      final port = SavedRecipeHttps(
        client,
        () => session,
        () async => 'synthetic-token',
      );

      expect(await port.read(session, 'history', expectations), payload);
    });

    test('history rejects response above 1 MiB', () async {
      final session = fixture.session(project: 'velora-73222');
      var calls = 0;

      final client = MockClient((_) async {
        calls++;
        return jsonResponse({'padding': 'x' * 1048576});
      });

      addTearDown(client.close);

      final port = SavedRecipeHttps(
        client,
        () => session,
        () async => 'synthetic-token',
      );

      await expectLater(
        port.read(session, 'history', expectations),
        throwsA(fixture.failure(SavedRecipeFailure.unavailable)),
      );

      expect(calls, 1);
    });

    test('ordinary recipe reads retain 64 KiB limit', () async {
      final session = fixture.session(project: 'velora-73222');

      final client = MockClient(
        (_) async => jsonResponse({'padding': 'x' * 100000}),
      );

      addTearDown(client.close);

      final port = SavedRecipeHttps(
        client,
        () => session,
        () async => 'synthetic-token',
      );

      await expectLater(
        port.read(session, 'list', expectations),
        throwsA(fixture.failure(SavedRecipeFailure.unavailable)),
      );
    });

    test('failed history request is never automatically replayed', () async {
      final session = fixture.session(project: 'velora-73222');
      var calls = 0;

      final client = MockClient((_) async {
        calls++;
        throw StateError('Synthetic network failure');
      });

      addTearDown(client.close);

      final port = SavedRecipeHttps(
        client,
        () => session,
        () async => 'synthetic-token',
      );

      await expectLater(
        port.read(session, 'history', expectations),
        throwsA(fixture.failure(SavedRecipeFailure.unavailable)),
      );

      expect(calls, 1);
    });
  });

  for (final loseResponse in [false, true]) {
    testWidgets('Save from History outcomeUnknown=$loseResponse', (
      tester,
    ) async {
      final session = fixture.session(project: 'velora-73222');

      final store = journal_fixture.store(
        journal_fixture.FakeTransactionalJournalEngine(),
      );

      final changes = StreamController<SavedRecipeSession?>.broadcast();

      final calls = <String>[];

      final client = MockClient((request) async {
        calls.add(request.url.path);

        if (request.url.path == '/recipes/history') {
          return jsonResponse(historyResponse());
        }

        expect(request.url.path, '/recipes/save');

        final body = jsonDecode(request.body) as Map;

        expect(body['expectedCafeId'], 'cafe');
        expect(body['expectedMembershipGeneration'], 7);
        expect(body['recipe'], fixture.content());

        if (loseResponse) {
          throw StateError('Synthetic lost response');
        }

        final contentHash = await store.sha256(
          jsonEncode([
            'velora.saved-recipe.content.v1',
            fixture.content()['title'],
            [
              ['item', 0.125, 'kg'],
            ],
            fixture.content()['steps'],
            fixture.content()['whyRecommended'],
          ]),
        );

        final recipeId = await store.sha256(
          jsonEncode([
            'velora.saved-recipe.id.v1',
            session.projectId,
            'cafe',
            contentHash,
          ]),
        );

        final requestHash = await store.sha256(
          jsonEncode([
            'velora.saved-recipe.request.v1',
            session.projectId,
            session.uid,
            'cafe',
            body['idempotencyKey'],
          ]),
        );

        final payloadHash = await store.sha256(
          jsonEncode([
            'velora.saved-recipe.payload.v1',
            ['save', 'cafe', 7, contentHash, 'claimed-ai', 'groq', null],
          ]),
        );

        return jsonResponse({
          ...fixture.ack(replayed: false),
          'contentDigest': contentHash,
          'recipeId': 'recipe_$recipeId',
          'requestHash': requestHash,
          'payloadHash': payloadHash,
        });
      });

      final port = SavedRecipeHttps(
        client,
        () => session,
        () async => 'synthetic-token',
      );

      final repository = WorkspaceSavedRecipeRepository(
        pilotPolicy: AndroidPilotPolicy.parse(
          const {},
          isWeb: false,
          platform: TargetPlatform.android,
        ),
        readPort: port,
        observationPort: port,
        mutationPort: port,
        journal: store,
        currentSession: () => session,
        sessionChanges: changes.stream,
      );

      addTearDown(() async {
        await repository.dispose();
        await changes.close();
        client.close();
      });

      await tester.pumpWidget(
        MaterialApp(home: RecipeHistoryPage(repository: repository)),
      );

      await tester.pumpAndSettle();

      expect(find.text('Rice 🍚'), findsOneWidget);

      await tester.tap(find.text('Rice 🍚'));
      await tester.pumpAndSettle();

      final save = find.byKey(const ValueKey('history-save-recipe'));

      expect(save, findsOneWidget);
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();

      if (loseResponse) {
        expect(
          find.text('Save confirmation pending. Open Saved Recipes to check.'),
          findsOneWidget,
        );
      } else {
        expect(find.text('Saved'), findsOneWidget);
        expect(
          find.text('Recipe saved to Shared Saved Recipes.'),
          findsOneWidget,
        );
      }

      final button = tester.widget<FilledButton>(save);
      expect(button.onPressed, isNull);

      await tester.pump(const Duration(seconds: 1));

      expect(calls, ['/recipes/history', '/recipes/save']);

      expect(tester.takeException(), isNull);
    });
  }
}
