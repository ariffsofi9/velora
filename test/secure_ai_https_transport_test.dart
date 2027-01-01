import 'dart:collection';
import 'package:flutter/foundation.dart';
import 'package:velora/services/android_pilot_policy.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:velora/models/cafe_workspace.dart';
import 'package:velora/services/secure_ai_https_transport.dart';
import 'package:velora/services/secure_ai_service.dart';
import 'package:velora/services/workspace_session.dart';
import 'workspace_inventory_https_transport_test.dart' show CancelStream;

const ticketId =
    'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
final contract =
    jsonDecode(
          File(
            'test/fixtures/secure_ai_callable_contract.json',
          ).readAsStringSync(),
        )
        as Map;
Map<String, dynamic> generation() => Map<String, dynamic>.from(
  jsonDecode(jsonEncode(contract['generateResponse'])) as Map,
);
WorkspaceSession workspace({
  CafeRole role = CafeRole.owner,
  String cafe = 'cafe',
  int generation = 7,
}) => WorkspaceSession.fromVerified(
  CafeWorkspace(
    cafeId: cafe,
    uid: role == CafeRole.owner ? 'owner' : 'staff',
    ownerUid: 'owner',
    role: role,
    membershipGeneration: generation,
  ),
);
SecureAiHttpsSession session(
  WorkspaceSession w, {
  String project = 'velora-spark-test',
  int revision = 0,
  bool verified = true,
  String? uid,
}) => SecureAiHttpsSession(
  uid: uid ?? w.uid,
  projectId: project,
  revision: revision,
  emailVerified: verified,
  workspace: w,
);
http.StreamedResponse response(
  Object? value, {
  int status = 200,
  String? raw,
  String type = 'application/json',
  Map<String, String> headers = const {},
}) => http.StreamedResponse(
  Stream.value(utf8.encode(raw ?? jsonEncode(value))),
  status,
  headers: {'content-type': type, ...headers},
);

class _Client extends http.BaseClient {
  final calls = <http.BaseRequest>[];
  bool closed = false;
  late Future<http.StreamedResponse> Function(http.BaseRequest) handle;
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    calls.add(request);
    return handle(request);
  }

  @override
  void close() => closed = true;
}

class _Fixture {
  final bool real, classifiedRecipes;
  final client = _Client();
  final changes = StreamController<SecureAiHttpsSession?>.broadcast(sync: true);
  final Object scope = Object();
  final WorkspaceSession w;
  int time = 1000000;
  int sessionReads = 0, clockReads = 0;
  late SecureAiHttpsSession? current;
  late final SecureAiHttpsTransport transport;
  Future<String?> Function(SecureAiHttpsSession) token = (_) async =>
      'synthetic.token.value';
  _Fixture({
    this.real = false,
    this.classifiedRecipes = false,
    CafeRole role = CafeRole.owner,
    Duration timeout = const Duration(seconds: 1),
  }) : w = workspace(role: role) {
    current = session(w, project: real ? 'velora-73222' : 'velora-spark-test');
    client.handle = (r) async =>
        response(r.url.path == '/ai/issue' ? issued() : generation());
    transport = build(timeout: timeout);
    addTearDown(changes.close);
  }
  Map<String, Object> issued() => {
    'schemaVersion': 2,
    'ticketId': ticketId,
    'expiresAt': time + 300000,
  };
  Map<String, Object> data(String op, {int max = 1}) => {
    'operation': op,
    'expectedCafeId': w.cafeId,
    'expectedMembershipGeneration': w.membershipGeneration,
    'maxRecipes': max,
    if (op == 'generate') 'ticketId': ticketId,
  };
  SecureAiHttpsTransport build({
    AndroidPilotPolicy? policy,
    bool enabled = true,
    Duration timeout = const Duration(seconds: 1),
    Stream<SecureAiHttpsSession?>? stream,
  }) => SecureAiHttpsTransport(
    pilotPolicy: policy ?? _normalPolicy,
    endpoint: Uri.https(
      real ? 'rest-api.velora-smart-inventory.workers.dev' : 'backend.invalid',
    ),
    projectId: current!.projectId,
    endpointProjectId: current!.projectId,
    client: client,
    currentSession: () {
      sessionReads++;
      return current;
    },
    sessionChanges: stream ?? changes.stream,
    idToken: (s) => token(s),
    sessionScope: scope,
    now: () {
      clockReads++;
      return time;
    },
    enabled: enabled,
    classifiedRecipes: classifiedRecipes,
    timeout: timeout,
    cleanupTimeout: const Duration(milliseconds: 10),
  );
  Future<Object?> issue({int max = 1}) =>
      transport.call(data('issue', max: max));
  Future<Object?> generate({int max = 1}) =>
      transport.call(data('generate', max: max));
}

Matcher failure({bool unknown = false, String? code, String? reason}) =>
    isA<SecureAiHttpsException>()
        .having((e) => e.outcomeUnknown, 'uncertainty', unknown)
        .having((e) => code == null || e.code == code, 'code', true)
        .having((e) => reason == null || e.reason == reason, 'reason', true)
        .having((e) => e.toString().contains('PRIVATE'), 'safe failure', false);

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

class _InputProbe extends MapBase<String, Object> {
  final Map<String, Object> value;
  int reads = 0;
  _InputProbe(this.value);
  @override
  Iterable<String> get keys {
    reads++;
    return value.keys;
  }

  @override
  Object? operator [](Object? key) {
    reads++;
    return value[key];
  }

  @override
  void operator []=(String key, Object entry) =>
      throw StateError('Unexpected mutation');
  @override
  void clear() => throw StateError('Unexpected mutation');
  @override
  Object? remove(Object? key) => throw StateError('Unexpected mutation');
}

void main() {
  group('Smart Menu', () {
    Map<String, Object> envelope(String status, {Object? result}) => {
      'schemaVersion': 1,
      'cafeId': 'cafe',
      'menuName': 'Omelette',
      'status': status,
      if (status == 'issued') 'ticketId': ticketId,
      'result': ?result,
    };
    Map<String, Object> result({num quantity = 0.125, String cafe = 'cafe'}) =>
        {
          'schemaVersion': 1,
          'cafeId': cafe,
          'menuName': 'Omelette',
          'provider': 'groq',
          'ingredients': [
            {'itemId': 'milk', 'quantity': quantity, 'unit': 'L'},
          ],
          'missingIngredients': [
            {'name': 'Egg', 'quantity': 2, 'unit': 'pcs'},
            {'name': 'Oil', 'quantity': 5, 'unit': 'ml'},
            {'name': 'Salt', 'quantity': 1, 'unit': 'g'},
          ],
        };
    Map<String, dynamic> payload(http.BaseRequest request) {
      expect(request.url.path, '/ai/smart-menu');
      expect(request.headers['authorization'], 'Bearer synthetic.token.value');
      return jsonDecode((request as http.Request).body) as Map<String, dynamic>;
    }

    test(
      'returns the original committed result after interrupted delivery',
      () async {
        final f = _Fixture(real: true);
        final actions = <String>[];
        f.client.handle = (request) async {
          final body = payload(request);
          final action = body['action'] as String;
          actions.add(action);
          if (action == 'issue') return response(envelope('issued'));
          expect(body['ticketId'], ticketId);
          if (action == 'generate') throw http.ClientException('response lost');
          expect(body.containsKey('resumeIssued'), isFalse);
          return response(envelope('completed', result: result()));
        };

        final match = await f.transport.matchMenu(f.w, 'Omelette');
        expect(match.ingredients.single.itemId, 'milk');
        expect(match.ingredients.single.quantityLabel, '0.125');
        expect(match.missingIngredients, hasLength(3));
        expect(actions, ['issue', 'generate', 'status']);
        expect(f.transport.pendingMenuName(f.w), isNull);
      },
    );

    test('binds issue, one generate and receipt-only recovery', () async {
      final f = _Fixture(real: true);
      final actions = <String>[];
      final dispatch = Completer<http.StreamedResponse>();
      final started = Completer<void>();
      var observedStatus = 0;
      f.client.handle = (request) async {
        final body = payload(request);
        final action = body['action'] as String;
        actions.add(action);
        expect(body, {
          'action': action,
          'expectedCafeId': 'cafe',
          'expectedMembershipGeneration': 7,
          'menuName': 'Omelette',
          if (action != 'issue') 'ticketId': ticketId,
          if (action == 'status' && observedStatus > 0) 'resumeIssued': true,
        });
        if (action == 'generate') {
          started.complete();
          return dispatch.future;
        }
        if (action == 'status' && observedStatus++ == 0) {
          return response(envelope('pending'));
        }
        return response(
          action == 'issue'
              ? envelope('issued')
              : envelope('completed', result: result()),
        );
      };

      final first = f.transport.matchMenu(f.w, 'Omelette');
      final unknown = expectLater(first, throwsA(failure(unknown: true)));
      await started.future;
      await expectLater(
        f.transport.matchMenu(f.w, 'Omelette'),
        throwsA(failure(code: 'resource-exhausted')),
      );
      dispatch.completeError(StateError('response lost'));
      await unknown;
      f.w.suspendAuthority();
      await expectLater(
        f.transport.matchMenu(f.w, 'Omelette'),
        throwsA(failure(code: 'unauthenticated')),
      );
      f.w.resumeAuthority();
      final recreated = f.build();
      expect(recreated.pendingMenuName(f.w), 'Omelette');
      final recovered = await recreated.matchMenu(f.w, 'Omelette');
      expect(actions, ['issue', 'generate', 'status', 'status']);
      expect(recovered.ingredients.single.quantityLabel, '0.125');
      expect(recovered.ingredients.single.itemId, 'milk');
      expect(recovered.missingIngredients.map((row) => row.name), [
        'Egg',
        'Oil',
        'Salt',
      ]);
      expect(recreated.pendingMenuName(f.w), isNull);
    });

    test(
      'Smart Menu post-dispatch 401 retains the original ticket for status only',
      () async {
        final f = _Fixture(real: true);
        final actions = <String>[];
        var authorized = false;
        f.client.handle = (request) async {
          final body = payload(request);
          final action = body['action'] as String;
          actions.add(action);
          if (action == 'issue') return response(envelope('issued'));
          expect(body['ticketId'], ticketId);
          if (action == 'generate') {
            return response({'error': 'unauthenticated'}, status: 401);
          }
          expect(action, 'status');
          expect(body.containsKey('resumeIssued'), isFalse);
          if (!authorized) {
            return response({'error': 'unauthenticated'}, status: 401);
          }
          return response(envelope('completed', result: result()));
        };
        for (var i = 0; i < 2; i++) {
          await expectLater(
            f.transport.matchMenu(f.w, 'Omelette'),
            throwsA(failure(code: 'unauthenticated', unknown: true)),
          );
          expect(f.transport.pendingMenuName(f.w), 'Omelette');
        }
        authorized = true;
        final recovered = await f.transport.matchMenu(f.w, 'Omelette');
        expect(recovered.ingredients.single.itemId, 'milk');
        expect(f.transport.pendingMenuName(f.w), isNull);
        expect(actions, ['issue', 'generate', 'status', 'status', 'status']);
      },
    );

    test(
      'applies a committed receipt on the same tap after HTTP 401',
      () async {
        final f = _Fixture(real: true);
        final actions = <String>[];
        f.client.handle = (request) async {
          final body = payload(request);
          final action = body['action'] as String;
          actions.add(action);
          if (action == 'issue') return response(envelope('issued'));
          expect(body['ticketId'], ticketId);
          if (action == 'generate') {
            return response({'error': 'unauthenticated'}, status: 401);
          }
          expect(action, 'status');
          expect(body.containsKey('resumeIssued'), isFalse);
          return response(envelope('completed', result: result()));
        };

        final matched = await f.transport.matchMenu(f.w, 'Omelette');
        expect(matched.ingredients.single.itemId, 'milk');
        expect(f.transport.pendingMenuName(f.w), isNull);
        expect(actions, ['issue', 'generate', 'status']);
      },
    );

    test(
      'resumes only the same ticket after authenticated issued status',
      () async {
        final f = _Fixture(real: true);
        final actions = <String>[];
        f.client.handle = (request) async {
          final body = payload(request);
          final action = body['action'] as String;
          actions.add(action);
          if (action == 'issue') return response(envelope('issued'));
          expect(body['ticketId'], ticketId);
          if (action == 'status') {
            if (actions.length == 3) {
              expect(body.containsKey('resumeIssued'), isFalse);
              return response(envelope('pending'));
            }
            expect(body['resumeIssued'], true);
            return response({...envelope('issued')}..remove('ticketId'));
          }
          if (actions.length == 2) {
            throw http.ClientException('connection lost');
          }
          return response(envelope('completed', result: result()));
        };

        await expectLater(
          f.transport.matchMenu(f.w, 'Omelette'),
          throwsA(failure(unknown: true)),
        );
        expect(f.transport.pendingMenuName(f.w), 'Omelette');
        final recovered = await f.transport.matchMenu(f.w, 'Omelette');
        expect(recovered.ingredients, hasLength(1));
        expect(f.transport.pendingMenuName(f.w), isNull);
        expect(actions, ['issue', 'generate', 'status', 'status', 'generate']);
      },
    );

    test(
      'fresh terminal unavailable clears pending without redispatch',
      () async {
        final f = _Fixture(real: true);
        final actions = <String>[];

        f.client.handle = (request) async {
          final action = payload(request)['action'] as String;
          actions.add(action);

          return response(
            action == 'issue' ? envelope('issued') : envelope('unavailable'),
          );
        };

        await expectLater(
          f.transport.matchMenu(f.w, 'Omelette'),
          throwsA(failure(code: 'failed-precondition', unknown: false)),
        );

        expect(f.transport.pendingMenuName(f.w), isNull);
        expect(actions, ['issue', 'generate']);
      },
    );

    test(
      'pending generation automatically applies an all-missing receipt',
      () async {
        final f = _Fixture(real: true);
        final actions = <String>[];

        f.client.handle = (request) async {
          final action = payload(request)['action'] as String;
          actions.add(action);

          if (action == 'issue') {
            return response(envelope('issued'));
          }

          if (action == 'generate') {
            return response(envelope('pending'));
          }

          expect(action, 'status');
          expect(payload(request)['ticketId'], ticketId);
          expect(payload(request).containsKey('resumeIssued'), isFalse);
          return response(
            envelope('completed', result: {...result(), 'ingredients': []}),
          );
        };

        final recovered = await f.transport.matchMenu(f.w, 'Omelette');

        expect(recovered.ingredients, isEmpty);
        expect(recovered.missingIngredients, hasLength(3));
        expect(f.transport.pendingMenuName(f.w), isNull);
        expect(actions, ['issue', 'generate', 'status']);
      },
    );

    test(
      'terminal status unavailable clears an existing pending ticket',
      () async {
        final f = _Fixture(real: true);
        final actions = <String>[];

        f.client.handle = (request) async {
          final action = payload(request)['action'] as String;
          actions.add(action);

          return response(
            action == 'issue'
                ? envelope('issued')
                : action == 'generate'
                ? envelope('pending')
                : actions.length == 3
                ? envelope('pending')
                : envelope('unavailable'),
          );
        };

        await expectLater(
          f.transport.matchMenu(f.w, 'Omelette'),
          throwsA(failure(code: 'unavailable', unknown: true)),
        );

        expect(f.transport.pendingMenuName(f.w), 'Omelette');

        await expectLater(
          f.transport.matchMenu(f.w, 'Omelette'),
          throwsA(failure(code: 'failed-precondition', unknown: false)),
        );

        expect(f.transport.pendingMenuName(f.w), isNull);
        expect(actions, ['issue', 'generate', 'status', 'status']);
      },
    );

    test(
      'recovers an issued ticket when token acquisition blocks dispatch',
      () async {
        final f = _Fixture(real: true);
        final actions = <String>[];
        var tokenReads = 0;
        f.token = (_) async =>
            ++tokenReads == 2 ? null : 'synthetic.token.value';
        f.client.handle = (request) async {
          final body = payload(request);
          final action = body['action'] as String;
          actions.add(action);
          if (action == 'issue') return response(envelope('issued'));
          expect(body['ticketId'], ticketId);
          if (action == 'status') {
            return response(envelope('issued')..remove('ticketId'));
          }
          return response(envelope('completed', result: result()));
        };

        await expectLater(
          f.transport.matchMenu(f.w, 'Omelette'),
          throwsA(failure(code: 'unauthenticated', unknown: true)),
        );
        expect(actions, ['issue']);
        expect(f.transport.pendingMenuName(f.w), 'Omelette');

        await f.transport.matchMenu(f.w, 'Omelette');
        expect(actions, ['issue', 'status', 'generate']);
        expect(f.transport.pendingMenuName(f.w), isNull);
      },
    );

    test('accepts an entirely missing ingredient configuration', () async {
      final f = _Fixture(real: true);
      final actions = <String>[];
      f.client.handle = (request) async {
        final action = payload(request)['action'] as String;
        actions.add(action);
        return response(
          action == 'issue'
              ? envelope('issued')
              : envelope('completed', result: {...result(), 'ingredients': []}),
        );
      };

      final matched = await f.transport.matchMenu(f.w, 'Omelette');
      expect(matched.ingredients, isEmpty);
      expect(matched.missingIngredients, hasLength(3));
      expect(f.transport.pendingMenuName(f.w), isNull);
      expect(actions, ['issue', 'generate']);
    });

    test('rejects an entirely empty ingredient configuration', () async {
      final f = _Fixture(real: true);
      f.client.handle = (request) async => response(
        payload(request)['action'] == 'issue'
            ? envelope('issued')
            : envelope(
                'completed',
                result: {
                  ...result(),
                  'ingredients': [],
                  'missingIngredients': [],
                },
              ),
      );

      await expectLater(
        f.transport.matchMenu(f.w, 'Omelette'),
        throwsA(failure(code: 'data-loss', unknown: true)),
      );
    });

    test(
      'allows active Staff Smart Menu and rejects a different workspace before HTTP',
      () async {
        final staff = _Fixture(real: true, role: CafeRole.staff);
        final actions = <String>[];

        staff.client.handle = (request) async {
          final action = payload(request)['action'] as String;
          actions.add(action);
          return response(
            action == 'issue'
                ? envelope('issued')
                : envelope('completed', result: result()),
          );
        };

        await staff.transport.matchMenu(staff.w, 'Omelette');
        expect(actions, ['issue', 'generate']);
        expect(staff.transport.pendingMenuName(staff.w), isNull);

        final owner = _Fixture(real: true);

        await expectLater(
          owner.transport.matchMenu(workspace(cafe: 'other'), 'Omelette'),
          throwsA(failure(code: 'aborted')),
        );

        expect(owner.client.calls, isEmpty);
      },
    );

    for (final invalid in [result(quantity: 0.0001), result(cafe: 'other')]) {
      test('rejects invalid Smart Menu result $invalid', () async {
        final f = _Fixture(real: true);
        f.client.handle = (request) async => response(
          payload(request)['action'] == 'issue'
              ? envelope('issued')
              : envelope('completed', result: invalid),
        );
        await expectLater(
          f.transport.matchMenu(f.w, 'Omelette'),
          throwsA(failure(code: 'data-loss', unknown: true)),
        );
        expect(f.client.calls, hasLength(2));
      });
    }

    test('session replacement drops late match', () async {
      final f = _Fixture(real: true);
      f.client.handle = (request) async {
        if (payload(request)['action'] == 'issue') {
          return response(envelope('issued'));
        }
        final replacement = session(
          workspace(cafe: 'other'),
          project: 'velora-73222',
        );
        f.current = replacement;
        f.changes.add(replacement);
        return response(envelope('completed', result: result()));
      };
      await expectLater(
        f.transport.matchMenu(f.w, 'Omelette'),
        throwsA(failure(code: 'aborted', unknown: true)),
      );
    });
  });

  test(
    'locale is forwarded and mismatch cannot dispatch an issued ticket',
    () async {
      final f = _Fixture(real: true);
      await expectLater(
        f.transport.call({...f.data('issue'), 'locale': 'fr'}),
        throwsA(failure(code: 'invalid-argument')),
      );
      await f.transport.call({...f.data('issue'), 'locale': 'ms'});
      await expectLater(
        f.transport.call({...f.data('generate'), 'locale': 'en'}),
        throwsA(failure(code: 'failed-precondition')),
      );
      expect(f.client.calls, hasLength(1));
      await f.transport.call({...f.data('generate'), 'locale': 'ms'});
      expect(
        f.client.calls.map(
          (request) => jsonDecode((request as http.Request).body)['locale'],
        ),
        ['ms', 'ms'],
      );
    },
  );

  test(
    'classified transport opts in without changing the legacy request body',
    () async {
      final f = _Fixture(real: true, classifiedRecipes: true);
      await f.issue();
      await f.generate();
      expect(f.client.calls.first.headers['accept'], isNull);
      final request = f.client.calls.last as http.Request;
      expect(
        request.headers['accept'],
        'application/vnd.velora.recipe-v2+json',
      );
      expect(jsonDecode(request.body), {
        'expectedCafeId': f.w.cafeId,
        'expectedMembershipGeneration': f.w.membershipGeneration,
        'maxRecipes': 1,
        'ticketId': ticketId,
      });
    },
  );

  test(
    'manual Generate recovers the original REAL request even when count changes',
    () async {
      final f = _Fixture(real: true);
      final service = SecureAiService(
        pilotPolicy: _normalPolicy,
        currentSession: () => f.w,
        transport: f.transport,
      );
      final dispatch = Completer<void>();
      final pending = Completer<http.StreamedResponse>();
      f.client.handle = (request) async => switch (request.url.path) {
        '/ai/issue' => response(f.issued()),
        '/ai/quota' => response({
          'schemaVersion': 1,
          'dailyLimit': 10,
          'remaining': 0,
          'resetAt': 86400000,
          'issuanceAvailable': false,
          'workspaceBusy': true,
        }),
        '/ai/generate' => (() {
          dispatch.complete();
          return pending.future;
        })(),
        '/ai/status' => response(generation()),
        _ => throw StateError('Unexpected route'),
      };
      final failed = expectLater(
        service.generate(),
        throwsA(
          isA<SecureAiException>().having(
            (error) => error.failure,
            'failure',
            SecureAiFailure.outcomeUnknown,
          ),
        ),
      );
      await dispatch.future;
      expect(await service.readDailyQuota(f.w), (
        dailyLimit: 10,
        remaining: 0,
        resetAt: DateTime.utc(1970, 1, 2),
      ));
      final quotaRequest = f.client.calls.last as http.Request;
      expect(
        quotaRequest.headers['authorization'],
        'Bearer synthetic.token.value',
      );
      expect(jsonDecode(quotaRequest.body), f.w.mutationData);
      pending.completeError(http.ClientException('connection lost'));
      await failed;
      expect(await service.readDailyQuota(f.w), (
        dailyLimit: 10,
        remaining: 0,
        resetAt: DateTime.utc(1970, 1, 2),
      ));
      final recovered = await service.generate(maxRecipes: 3);
      expect(recovered.ticketId, ticketId);
      expect(recovered.requested, 1);
      expect(recovered.recipes, isNotEmpty);
      expect(f.client.calls.map((r) => r.url.path), [
        '/ai/issue',
        '/ai/generate',
        '/ai/quota',
        '/ai/quota',
        '/ai/status',
      ]);
      expect(
        jsonDecode((f.client.calls.last as http.Request).body),
        containsPair('maxRecipes', 1),
      );
    },
  );
  test(
    'REAL manual recovery after cooldown',
    () async {
      final f = _Fixture(real: true);

      await f.issue();
      expect(f.client.calls.length, 1);

      f.client.handle = (_) async => response({});

      await expectLater(f.generate(), throwsA(failure(unknown: true)));

      expect(f.client.calls.length, 2);

      await expectLater(f.issue(), throwsA(failure(unknown: true)));

      expect(f.client.calls.length, 2);

      await Future<void>.delayed(const Duration(seconds: 181));

      // Waiting alone must not dispatch another request.
      expect(f.client.calls.length, 2);

      // An old generation cannot be replayed.
      await expectLater(f.generate(), throwsA(failure(unknown: true)));

      expect(f.client.calls.length, 2);

      final freshTicket = List.filled(64, 'b').join();

      f.client.handle = (_) async =>
          response({...f.issued(), 'ticketId': freshTicket});

      final recovered = await f.issue();

      expect(recovered, isA<Map>());
      expect((recovered as Map)['ticketId'], freshTicket);
      expect(f.client.calls.length, 3);

      await expectLater(
        f.generate(),
        throwsA(failure(code: 'failed-precondition')),
      );

      expect(f.client.calls.length, 3);
    },
    timeout: Timeout(const Duration(minutes: 5)),
  );
  for (final (status, code, reason, uncertain) in [
    (422, 'data-loss', null, false),
    (424, 'provider-rejected', null, false),
    (422, 'data-loss', 'recipe-validation-rejected', false),
    (424, 'provider-rejected', 'provider-rate-limited', false),
    (504, 'provider-timeout', null, true),
  ]) {
    test(
      'REAL generation recognizes provider outcome $status $reason',
      () async {
        final f = _Fixture(real: true);
        await f.issue();
        f.client.handle = (_) async => response(
          {'error': code},
          status: status,
          headers: {'x-velora-ai-failure': ?reason},
        );
        await expectLater(
          f.generate(),
          throwsA(failure(code: code, reason: reason, unknown: uncertain)),
        );
        expect(f.client.calls.length, 2);
        if (uncertain) {
          await expectLater(f.issue(), throwsA(failure(unknown: true)));
          expect(f.client.calls.length, 2);
        }
      },
    );
  }
  test(
    'REAL attempt-limit header preserves legacy 429 and identifies the daily cap',
    () async {
      final f = _Fixture(real: true);
      f.client.handle = (_) async => response(
        {'error': 'resource-exhausted', 'reason': 'workspace-busy'},
        status: 429,
        headers: {'x-velora-ai-failure': 'provider-attempts-exhausted'},
      );
      await expectLater(
        f.issue(),
        throwsA(
          failure(
            code: 'resource-exhausted',
            reason: 'provider-attempts-exhausted',
            unknown: false,
          ),
        ),
      );
      expect(f.client.calls, hasLength(1));
    },
  );
  for (final reason in [
    null,
    'workspace-busy',
    'quota-exhausted',
    'inventory-capacity',
  ]) {
    test('REAL 429 distinguishes admission and quota reason $reason', () async {
      final f = _Fixture(real: true);
      f.client.handle = (_) async => response({
        'error': 'resource-exhausted',
        'reason': ?reason,
      }, status: 429);
      await expectLater(
        f.issue(),
        throwsA(
          failure(
            code: 'resource-exhausted',
            reason: reason ?? 'workspace-busy',
          ),
        ),
      );
      expect(f.client.calls, hasLength(1));
    });
  }
  for (final invalid in [false, true]) {
    for (final enabled in [false, true]) {
      for (final operation in ['issue', 'generate']) {
        test(
          'HTTPS AI invalid=$invalid enabled=$enabled $operation has zero preparation/token/HTTP activity',
          () async {
            final f = _Fixture();
            var tokens = 0;
            f.token = (_) async {
              tokens++;
              return 'synthetic.token';
            };
            final policy = _pilotPolicy(invalid);
            final transport = f.build(policy: policy, enabled: enabled),
                input = _InputProbe(f.data(operation));
            expect(transport.pilotPolicy, same(policy));
            expect(transport.available, false);
            final captured = transport.call;
            await expectLater(
              captured(input),
              throwsA(failure(code: 'pilot-policy-denied')),
            );
            await expectLater(
              captured(input),
              throwsA(failure(code: 'pilot-policy-denied')),
            );
            expect(input.reads, 0);
            expect(f.sessionReads, 0);
            expect(f.clockReads, 0);
            expect(tokens, 0);
            expect(f.client.calls, isEmpty);
          },
        );
      }
    }
    test(
      'HTTPS AI policy invalid=$invalid cannot consume a normal ticket',
      () async {
        final f = _Fixture();
        await f.issue();
        final before = f.client.calls.length;
        final blocked = f.build(policy: _pilotPolicy(invalid));
        await expectLater(
          blocked.call(f.data('generate')),
          throwsA(failure(code: 'pilot-policy-denied')),
        );
        expect(f.client.calls, hasLength(before));
        await f.generate();
        expect(f.client.calls, hasLength(before + 1));
      },
    );
    test(
      'HTTPS AI policy invalid=$invalid cannot clear prior uncertain state',
      () async {
        final f = _Fixture();
        f.client.handle = (_) async =>
            response({'error': 'unavailable'}, status: 500);
        await expectLater(f.issue(), throwsA(failure(unknown: true)));
        final before = f.client.calls.length;
        await expectLater(
          f.build(policy: _pilotPolicy(invalid)).call(f.data('issue')),
          throwsA(failure(code: 'pilot-policy-denied')),
        );
        await expectLater(f.issue(), throwsA(failure(unknown: true)));
        expect(f.client.calls, hasLength(before));
      },
    );
  }

  test(
    'construction is inert, disabled by default, non-demo and TEST-only',
    () async {
      final f = _Fixture();
      final disabled = f.build(enabled: false);
      expect(disabled.available, false);
      expect(disabled.isDemo, false);
      await expectLater(
        disabled.call(f.data('issue')),
        throwsA(isA<SecureAiException>()),
      );
      expect(f.client.calls, isEmpty);
      for (final url in [
        'http://backend.invalid',
        'https://127.0.0.1',
        'https://u:p@backend.invalid',
        'https://backend.invalid/path',
        'https://backend.invalid?x=1',
        'https://backend.invalid#x',
        'https://a.localhost',
      ]) {
        expect(
          () => SecureAiHttpsTransport(
            pilotPolicy: _normalPolicy,
            endpoint: Uri.parse(url),
            projectId: 'velora-spark-test',
            endpointProjectId: 'velora-spark-test',
            client: f.client,
            currentSession: () => f.current,
            sessionChanges: f.changes.stream,
            idToken: f.token,
            sessionScope: f.scope,
            now: () => f.time,
          ),
          throwsA(failure()),
        );
      }
      expect(
        () => SecureAiHttpsTransport(
          pilotPolicy: _normalPolicy,
          endpoint: Uri.parse('https://backend.invalid'),
          projectId: 'velora-73222',
          endpointProjectId: 'velora-73222',
          client: f.client,
          currentSession: () => f.current,
          sessionChanges: f.changes.stream,
          idToken: f.token,
          sessionScope: f.scope,
          now: () => f.time,
        ),
        throwsA(failure()),
      );
    },
  );
  for (final role in CafeRole.values) {
    test(
      '${role.name}: existing SecureAiService composes two exact requests and validates real-shaped output',
      () async {
        final f = _Fixture(role: role, real: true),
            service = SecureAiService(
              pilotPolicy: _normalPolicy,
              currentSession: () => f.w,
              transport: f.transport,
              timeout: const Duration(seconds: 2),
            );
        final result = await service.generate();
        expect(result.ticketId, ticketId);
        expect(result.isDemo, false);
        expect(result.recipes.single.ingredients.single.itemId, 'item-1');
        expect(f.client.calls, hasLength(2));
        for (var i = 0; i < 2; i++) {
          final sent = f.client.calls[i] as http.Request,
              op = i == 0 ? 'issue' : 'generate';
          expect(
            sent.url.toString(),
            'https://rest-api.velora-smart-inventory.workers.dev/ai/$op',
          );
          expect(sent.method, 'POST');
          expect(sent.followRedirects, false);
          expect(sent.maxRedirects, 0);
          expect(sent.headers['authorization'], 'Bearer synthetic.token.value');
          expect(sent.headers['content-type'], startsWith('application/json'));
          final expected = f.data(op)..remove('operation');
          expect(jsonDecode(sent.body), expected);
        }
        expect(f.client.closed, false);
      },
    );
  }
  test(
    'no_suggestions is valid, never substituted with fabricated recipes',
    () async {
      final f = _Fixture();
      await f.issue();
      f.client.handle = (_) async => response({
        ...generation(),
        'status': 'no_suggestions',
        'recipes': [],
        'inventorySelection': {'eligibleCount': 0, 'usedCount': 0},
      });
      final result = await f.generate() as Map;
      expect(result['recipes'], isEmpty);
    },
  );
  for (final kind in [
    'missing',
    'uid',
    'project',
    'unverified',
    'revision',
    'invalidated',
  ]) {
    test('$kind identity rejects before transport', () async {
      final f = _Fixture();
      f.current = switch (kind) {
        'missing' => null,
        'uid' => session(f.w, uid: 'other'),
        'project' => session(f.w, project: 'velora-73222'),
        'unverified' => session(f.w, verified: false),
        'revision' => session(f.w, revision: -1),
        _ => session(f.w),
      };
      if (kind == 'invalidated') f.w.invalidate();
      await expectLater(f.issue(), throwsA(failure()));
      expect(f.client.calls, isEmpty);
    });
  }
  test(
    'provider/model/digest/lease/fence/identity inputs and stale expectations cannot dispatch',
    () async {
      final f = _Fixture();
      for (final patch in [
        {'model': 'other'},
        {'provider': 'groq'},
        {'url': 'https://evil.invalid'},
        {'payloadDigest': ticketId},
        {'lease': 1},
        {'fence': ticketId},
        {'uid': 'other'},
        {'maxRecipes': 0},
        {'maxRecipes': 4},
        {'expectedCafeId': 'other'},
        {'expectedMembershipGeneration': 0},
        {'operation': 'cleanup'},
      ]) {
        await expectLater(
          f.transport.call({...f.data('issue'), ...patch}),
          throwsA(failure()),
        );
      }
      expect(f.client.calls, isEmpty);
    },
  );
  for (final patch in [
    {'schemaVersion': 1},
    {'ticketId': 'bad'},
    {'expiresAt': 0},
    {'expiresAt': 1000000},
    {'expiresAt': 1000000.5},
    {'extra': 'PRIVATE'},
  ]) {
    test('malformed ticket acknowledgement is uncertain: $patch', () async {
      final f = _Fixture();
      f.client.handle = (_) async => response({...f.issued(), ...patch});
      await expectLater(f.issue(), throwsA(failure(unknown: true)));
      await expectLater(
        f.build().call(f.data('issue')),
        throwsA(failure(unknown: true)),
      );
      expect(f.client.calls, hasLength(1));
    });
  }
  test(
    'unknown, expired, changed-payload and changed-episode tickets do not generate',
    () async {
      final f = _Fixture();
      await expectLater(
        f.generate(),
        throwsA(failure(code: 'failed-precondition')),
      );
      await f.issue();
      await expectLater(
        f.generate(max: 2),
        throwsA(failure(code: 'failed-precondition')),
      );
      f.current = session(f.w, revision: 1);
      await expectLater(f.generate(), throwsA(failure(code: 'aborted')));
      f.current = session(f.w);
      f.time += 300000;
      await expectLater(
        f.generate(),
        throwsA(failure(reason: 'ticket-expired')),
      );
      expect(f.client.calls, hasLength(1));
    },
  );
  for (final patch in [
    {'schemaVersion': 1},
    {'provider': 'other'},
    {'ticketId': 'b' * 64},
    {'status': 'pending'},
    {'extra': 'PRIVATE'},
    {'recipes': []},
    {
      'inventorySelection': {'eligibleCount': 0, 'usedCount': 1},
    },
    {
      'recipes': [
        {
          'title': 'X',
          'ingredients': [],
          'steps': ['Cook'],
          'whyRecommended': 'X',
        },
      ],
    },
  ]) {
    test(
      'malformed generation is unknown and cannot be redispatched: $patch',
      () async {
        final f = _Fixture();
        await f.issue();
        f.client.handle = (_) async => response({...generation(), ...patch});
        await expectLater(f.generate(), throwsA(failure(unknown: true)));
        await expectLater(
          f.build().call(f.data('generate')),
          throwsA(failure(unknown: true)),
        );
        expect(f.client.calls, hasLength(2));
      },
    );
  }
  for (final operation in ['issue', 'generate']) {
    for (final entry in {
      'unauthenticated': 401,
      'permission-denied': 403,
      'aborted': 409,
      'already-exists': 409,
      'failed-precondition': 409,
      'invalid-argument': 400,
      'resource-exhausted': 429,
    }.entries) {
      test(
        '$operation canonical ${entry.key} remains definite without invented granular reason',
        () async {
          final f = _Fixture();
          if (operation == 'generate') await f.issue();
          f.client.handle = (_) async =>
              response({'error': entry.key}, status: entry.value);
          await expectLater(
            f.transport.call(f.data(operation)),
            throwsA(failure(code: entry.key)),
          );
          expect(f.client.calls.length, operation == 'issue' ? 1 : 2);
        },
      );
    }
    for (final kind in [
      'network',
      'json',
      'utf8',
      'size',
      'type',
      'redirect',
      'unknown',
      'forged',
    ]) {
      test(
        '$operation $kind failure preserves unknown evidence and never sends replacement ticket',
        () async {
          final f = _Fixture();
          if (operation == 'generate') await f.issue();
          f.client.handle = (_) async {
            if (kind == 'network') throw StateError('PRIVATE');
            return switch (kind) {
              'json' => response(null, raw: '{PRIVATE'),
              'utf8' => http.StreamedResponse(
                Stream.value([255]),
                200,
                headers: {'content-type': 'application/json'},
              ),
              'size' => response(null, raw: 'x' * 65537),
              'type' => response({}, type: 'text/html'),
              'redirect' => response({}, status: 302),
              'unknown' => response({
                'error': 'unavailable',
                'outcomeUnknown': true,
              }, status: 503),
              _ => response({
                'error': 'failed-precondition',
                'reason': 'ticket-expired',
              }, status: 409),
            };
          };
          await expectLater(
            f.transport.call(f.data(operation)),
            throwsA(failure(unknown: true, reason: 'outcome-unknown')),
          );
          await expectLater(
            f.build().call(f.data('issue')),
            throwsA(failure(unknown: true)),
          );
          expect(f.client.calls.length, operation == 'issue' ? 1 : 2);
        },
      );
    }
    for (final phase in ['token', 'headers', 'body']) {
      test(
        '$operation $phase timeout is bounded and suppresses late work',
        () async {
          final f = _Fixture();
          if (operation == 'generate') await f.issue();
          final adapter = f.build(timeout: const Duration(milliseconds: 15));
          final token = Completer<String?>(),
              headers = Completer<http.StreamedResponse>(),
              body = StreamController<List<int>>();
          if (phase == 'token') f.token = (_) => token.future;
          if (phase == 'headers') f.client.handle = (_) => headers.future;
          if (phase == 'body') {
            f.client.handle = (_) async => http.StreamedResponse(
              body.stream,
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          await expectLater(
            adapter.call(f.data(operation)),
            throwsA(
              failure(unknown: phase != 'token', code: 'deadline-exceeded'),
            ),
          );
          token.complete('synthetic');
          headers.complete(
            response(operation == 'issue' ? f.issued() : generation()),
          );
          await Future<void>.delayed(const Duration(milliseconds: 5));
          expect(
            f.client.calls.length,
            (operation == 'issue' ? 0 : 1) + (phase == 'token' ? 0 : 1),
          );
          if (phase == 'body') {
            await body.close();
          } else {
            unawaited(body.close());
          }
        },
      );
    }
    test(
      '$operation logout/workspace switch suppresses in-flight result',
      () async {
        final f = _Fixture();
        if (operation == 'generate') await f.issue();
        final gate = Completer<http.StreamedResponse>();
        f.client.handle = (_) => gate.future;
        final pending = f.transport.call(f.data(operation));
        await Future<void>.delayed(Duration.zero);
        final checked = expectLater(
          pending,
          throwsA(failure(unknown: true, code: 'aborted')),
        );
        f.changes.add(null);
        f.current = session(workspace(cafe: 'other'), revision: 1);
        gate.complete(
          response(operation == 'issue' ? f.issued() : generation()),
        );
        await checked;
        expect(f.client.calls.length, operation == 'issue' ? 1 : 2);
      },
    );
  }
  test(
    'same scope serializes calls across instances; consumed generation ticket cannot dispatch twice',
    () async {
      final f = _Fixture();
      await f.issue();
      final gate = Completer<http.StreamedResponse>();
      f.client.handle = (_) => gate.future;
      final first = f.generate();
      await Future<void>.delayed(Duration.zero);
      await expectLater(
        f.build().call(f.data('generate')),
        throwsA(failure(reason: 'workspace-busy')),
      );
      gate.complete(response(generation()));
      await first;
      await expectLater(
        f.generate(),
        throwsA(failure(code: 'already-exists', reason: 'ticket-replayed')),
      );
      expect(f.client.calls, hasLength(2));
    },
  );
  test(
    'token failure is definite and cannot consume a dispatch capability',
    () async {
      final f = _Fixture();
      await f.issue();
      f.token = (_) async => throw StateError('PRIVATE');
      await expectLater(f.generate(), throwsA(failure()));
      expect(f.client.calls, hasLength(1));
      f.token = (_) async => 'synthetic';
      expect(await f.generate(), generation());
      expect(f.client.calls, hasLength(2));
    },
  );
  test(
    'mutation of caller map during send cannot replace ticket binding',
    () async {
      final f = _Fixture();
      await f.issue();
      final gate = Completer<String?>();
      f.token = (_) => gate.future;
      final input = f.data('generate');
      final pending = f.transport.call(input);
      input['ticketId'] = 'b' * 64;
      gate.complete('synthetic');
      await pending;
      expect(
        jsonDecode((f.client.calls.last as http.Request).body)['ticketId'],
        ticketId,
      );
    },
  );
  test(
    'existing SecureAiService displays unknown outcome rather than retrying provider',
    () async {
      final f = _Fixture();
      f.client.handle = (r) async => r.url.path == '/ai/issue'
          ? response(f.issued())
          : response({
              'error': 'unavailable',
              'outcomeUnknown': true,
            }, status: 503);
      final service = SecureAiService(
        pilotPolicy: _normalPolicy,
        currentSession: () => f.w,
        transport: f.transport,
      );
      await expectLater(
        service.generate(),
        throwsA(
          isA<SecureAiException>().having(
            (e) => e.failure,
            'failure',
            SecureAiFailure.outcomeUnknown,
          ),
        ),
      );
      await expectLater(
        service.generate(),
        throwsA(
          isA<SecureAiException>().having(
            (e) => e.failure,
            'failure',
            SecureAiFailure.outcomeUnknown,
          ),
        ),
      );
      expect(f.client.calls, hasLength(2));
    },
  );
  test(
    'generic quota/fencing rejection is not relabeled as expiry or unknown',
    () async {
      final f = _Fixture();
      await f.issue();
      f.client.handle = (_) async =>
          response({'error': 'failed-precondition'}, status: 409);
      try {
        await f.generate();
        fail('Expected rejection');
      } on SecureAiHttpsException catch (e) {
        expect(e.reason, isNull);
        expect(e.outcomeUnknown, false);
        expect(e.code, 'failed-precondition');
      }
    },
  );
  test(
    'cleanup cancellation stalls or session changes cannot publish success',
    () async {
      for (final stall in [false, true]) {
        final f = _Fixture();
        final transport = f.build(
          stream: CancelStream(f.changes.stream, () async {
            if (stall) return Completer<void>().future;
            f.current = session(f.w, revision: 1);
          }),
        );
        await expectLater(
          transport.call(f.data('issue')),
          throwsA(failure(unknown: true)),
        );
        expect(f.client.closed, false);
      }
    },
  );
}
