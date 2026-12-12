import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:velora/models/cafe_workspace.dart';
import 'package:velora/models/saved_recipe.dart';
import 'package:velora/repositories/workspace_saved_recipe_repository.dart';
import 'package:velora/services/android_pilot_policy.dart';
import 'package:velora/services/platform_journal_store.dart';
import 'package:velora/services/saved_recipe_https.dart';

import 'discover_missing_ingredients_test.dart' as fixture;
import 'platform_journal_store_test.dart' as journal;
import 'workspace_saved_recipe_repository_test.dart' as saved;

String runNode(String script, Object? value) {
  final process = Process.runSync('node', [
    '-e',
    script,
    base64Encode(utf8.encode(jsonEncode(value))),
  ]);
  expect(process.exitCode, 0, reason: process.stderr.toString());
  return (process.stdout as String).trim();
}

const _input = "JSON.parse(Buffer.from(process.argv[1], 'base64').toString())";
const _model = "require('./functions/src/saved-recipe-model')";

void main() {
  final base = fixture.recipe();
  final examples = <String, Map<String, Object?>>{
    'legacy absent': base,
    'legacy explicit empty': {...base, 'missingIngredients': []},
    'one whole Dart double': {
      ...base,
      'missingIngredients': [fixture.missing('Ginger', 50.0, 'g')],
    },
    'two missing with fractional volume': {
      ...base,
      'missingIngredients': [
        fixture.missing('Ginger', 50.0, 'g'),
        fixture.missing('Sesame Oil', 0.125, 'L'),
      ],
    },
    for (final name in [
      'Cafe\u0301 Spice',
      'Caf\u00e9 Spice',
      '\u59dc',
      '\uff27inger',
    ])
      name: {
        ...base,
        'missingIngredients': [fixture.missing(name, 1.0, 'g')],
      },
  };

  for (final entry in examples.entries) {
    test(
      'Dart repository accepts Node identity and acknowledgement for ${entry.key}',
      () async {
        final employee = entry.key.startsWith('two');
        final session = saved.session(
          project: 'velora-73222',
          uid: employee ? 'employee' : 'owner',
          role: employee ? CafeRole.staff : CafeRole.owner,
        );
        final intent = SavedRecipeSaveIntent(
          expectedCafeId: 'cafe',
          expectedMembershipGeneration: 7,
          idempotencyKey: 'saved-recipe-request-0001',
          recipe: SavedRecipeContent.parse(entry.value),
          attribution: SavedRecipeAttribution.parse(saved.attribution()),
        );
        var calls = 0;
        final client = MockClient((request) async {
          calls++;
          expect(request.url.path, '/recipes/save');
          final wire = jsonDecode(request.body);
          expect(wire, intent.request);
          final response = runNode(
            '''
          const {parseRequest, requestBinding} = $_model;
          const {wire, uid} = $_input;
          const parsed = parseRequest('save', wire);
          const binding = requestBinding('velora-73222', uid, 'cafe', 'save', parsed);
          process.stdout.write(JSON.stringify({
            schemaVersion: 1, cafeId: 'cafe', recipeId: binding.recipeId,
            contentDigest: binding.content.contentDigest, version: 1,
            isArchived: false, outcome: 'created', changed: true, replayed: false,
            requestHash: binding.requestHash, payloadHash: binding.payloadHash,
          }));
        ''',
            {'wire': wire, 'uid': session.uid},
          );
          return http.Response(
            response,
            200,
            headers: {'content-type': 'application/json'},
          );
        });
        final events = StreamController<SavedRecipeSession?>.broadcast();
        final port = SavedRecipeHttps(
          client,
          () => session,
          () async => 'offline',
        );
        final repository = WorkspaceSavedRecipeRepository(
          pilotPolicy: AndroidPilotPolicy.parse(
            const {},
            isWeb: false,
            platform: TargetPlatform.android,
          ),
          readPort: port,
          mutationPort: port,
          observationPort: port,
          currentSession: () => session,
          sessionChanges: events.stream,
          journal: PlatformJournalStore(
            engine: journal.FakeTransactionalJournalEngine(),
            sha256: (value) => runNode('''
            const {createHash} = require('node:crypto');
            process.stdout.write(createHash('sha256').update($_input, 'utf8').digest('hex'));
          ''', value),
          ),
        );
        addTearDown(events.close);
        addTearDown(repository.dispose);
        final ack = await repository.save(intent);
        expect(ack.data['outcome'], 'created');
        expect(calls, 1);
        expect(await repository.recoverPending(), isFalse);
      },
    );
  }

  test(
    'Backend keeps legacy identity and preserves raw Unicode distinctions',
    () {
      final digests =
          jsonDecode(
                runNode('''
      const {identity} = $_model;
      const inputs = $_input;
      process.stdout.write(JSON.stringify(inputs.map(
        recipe => identity('velora-73222', 'cafe', recipe).contentDigest,
      )));
    ''', examples.values.toList()),
              )
              as List;
      expect(digests[0], digests[1]);
      expect(digests[4], isNot(digests[5]));
    },
  );

  test('Backend and Dart agree on duplicate names and name validation', () {
    final pairs = [
      ['Caf\u00e9', 'Cafe\u0301'],
      ['\uff27inger', 'ginger'],
      ['Sesame\u00a0\u2003Oil', 'sesame oil'],
      ['\u1e0b\u0323', 'd\u0323\u0307'],
      ['\uac01', '\u1100\u1161\u11a8'],
      ['\u0130', 'i\u0307'],
      ['\u039f\u03a3', '\u03bf\u03c2'],
      ['Ginger', 'Ground ginger'],
      ['\u0085Ginger', 'Salt'],
      ['\u3000Ginger', 'Salt'],
      ['\u00a0Ginger', 'Salt'],
      ['\u0080Ginger', 'Salt'],
    ];
    final recipes = [
      for (final [first, second] in pairs)
        {
          ...base,
          'missingIngredients': [
            fixture.missing(first, 1, 'g'),
            fixture.missing(second, 1, 'g'),
          ],
        },
    ];
    final accepted =
        jsonDecode(
              runNode('''
      const {parseRecipe} = $_model;
      const recipes = $_input;
      process.stdout.write(JSON.stringify(recipes.map(recipe => {
        try { parseRecipe(recipe); return true; } catch (_) { return false; }
      })));
    ''', recipes),
            )
            as List;
    expect(accepted, [
      false,
      false,
      false,
      false,
      false,
      false,
      false,
      true,
      false,
      false,
      false,
      false,
    ]);
    for (final (index, recipe) in recipes.indexed) {
      if (accepted[index] == true) {
        expect(SavedRecipeContent.parse(recipe).toJson(), recipe);
      } else {
        expect(
          () => SavedRecipeContent.parse(recipe),
          throwsFormatException,
          reason: 'Pair ${pairs[index]}',
        );
      }
    }
  });
}
