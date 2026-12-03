import 'package:flutter/foundation.dart';
import 'package:velora/services/android_pilot_policy.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:velora/services/firebase_secure_ai_transport.dart';
import 'package:velora/services/secure_ai_service.dart';
import 'secure_ai_service_test.dart' as support;

class _Invoker {
  final Map<String, dynamic> fixture;
  int invocations = 0;
  _Invoker(this.fixture);

  Future<Object?> call(String name, Map<String, Object> data) async {
    invocations++;
    final operation = data['operation'];
    expect(name, fixture['names'][operation]);
    return fixture['${operation}Response'];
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
  final fixture =
      jsonDecode(
            File(
              'test/fixtures/secure_ai_callable_contract.json',
            ).readAsStringSync(),
          )
          as Map<String, dynamic>;
  Map<String, Object> request(String operation) =>
      Map<String, Object>.from(fixture['${operation}Request'] as Map);
  for (final invalid in [false, true]) {
    for (final enabled in [false, true]) {
      for (final operation in ['issue', 'generate']) {
        test(
          'Firebase AI invalid=$invalid enabled=$enabled $operation rejects before callable lookup',
          () async {
            final functions = _Invoker(fixture), policy = _pilotPolicy(invalid);
            final transport = FirebaseSecureAiTransport(
              invoke: functions.call,
              isDemo: false,
              pilotPolicy: policy,
              enabled: enabled,
            );
            expect(transport.pilotPolicy, same(policy));
            expect(transport.available, false);
            final captured = transport.call;
            await expectLater(
              captured(request(operation)),
              throwsA(isA<SecureAiPilotPolicyException>()),
            );
            await expectLater(
              captured(request(operation)),
              throwsA(isA<SecureAiPilotPolicyException>()),
            );
            // The injected invoker is public too; it must not expose an
            // unrestricted dispatch alias when call() is policy-blocked.
            final invoker = transport.invoke;
            await expectLater(
              invoker(issueWorkspaceAiTicket, request(operation)),
              throwsA(isA<SecureAiPilotPolicyException>()),
            );
            expect(functions.invocations, 0);
          },
        );
      }
    }
    test(
      'Firebase AI invalid=$invalid denies explicitly injected unrestricted invoker',
      () async {
        var calls = 0;
        final transport = FirebaseSecureAiTransport(
          pilotPolicy: _pilotPolicy(invalid),
          enabled: true,
          invoke: (name, data) async {
            calls++;
            throw StateError('Unexpected callable dispatch');
          },
        );
        await expectLater(
          transport.call(request('issue')),
          throwsA(isA<SecureAiPilotPolicyException>()),
        );
        expect(calls, 0);
      },
    );
  }
  test('shared names and response-data limit match backend', () {
    expect(issueWorkspaceAiTicket, fixture['names']['issue']);
    expect(generateWorkspaceAiRecipes, fixture['names']['generate']);
    expect(secureAiMaxResponseBytes, fixture['maxResponseBytes']);
  });
  test('injected invoker is called once for each operation', () async {
    final calls = <String>[];
    final transport = FirebaseSecureAiTransport(
      pilotPolicy: _normalPolicy,
      enabled: true,
      invoke: (name, data) async {
        calls.add(name);
        return fixture['${data['operation']}Response'];
      },
    );
    expect(await transport.call(request('issue')), fixture['issueResponse']);
    expect(
      await transport.call(request('generate')),
      fixture['generateResponse'],
    );
    expect(calls, [issueWorkspaceAiTicket, generateWorkspaceAiRecipes]);
  });
  test('explicit invoker works only when enabled', () async {
    final functions = _Invoker(fixture);
    final disabled = FirebaseSecureAiTransport(
      invoke: functions.call,
      isDemo: false,
      pilotPolicy: _normalPolicy,
    );
    expect(disabled.available, false);
    await expectLater(
      disabled.call(request('issue')),
      throwsA(isA<SecureAiException>()),
    );
    expect(functions.invocations, 0);
    final transport = FirebaseSecureAiTransport(
      invoke: functions.call,
      isDemo: false,
      pilotPolicy: _normalPolicy,
      enabled: true,
    );
    final current = support.session();
    final service = SecureAiService(
      pilotPolicy: _normalPolicy,
      currentSession: () => current,
      transport: transport,
    );
    final result = await service.generate();
    expect(result.recipes.single.title, 'Sample dish');
    expect(result.isDemo, false);
    expect(functions.invocations, 2);
  });
  test(
    'default injected adapter is disabled as well as default service transport',
    () async {
      var calls = 0;
      final transport = FirebaseSecureAiTransport(
        pilotPolicy: _normalPolicy,
        invoke: (_, _) async {
          calls++;
          return null;
        },
      );
      await expectLater(
        transport.call(request('issue')),
        throwsA(isA<SecureAiException>()),
      );
      expect(calls, 0);
      expect(
        SecureAiService(
          pilotPolicy: _normalPolicy,
          currentSession: () => null,
        ).available,
        false,
      );
    },
  );
  for (final raw in [
    null,
    [],
    'invalid',
    123,
    {'data': fixture['issueResponse']},
  ]) {
    test('invalid or missing invocation data fails closed $raw', () async {
      final transport = FirebaseSecureAiTransport(
        pilotPolicy: _normalPolicy,
        enabled: true,
        invoke: (_, _) async => raw,
      );
      final current = support.session();
      final service = SecureAiService(
        pilotPolicy: _normalPolicy,
        currentSession: () => current,
        transport: transport,
      );
      await expectLater(
        service.generate(),
        throwsA(support.failure(SecureAiFailure.invalidResponse)),
      );
    });
  }
  for (final entry in fixture['errors'] as List) {
    test(
      'shared invocation error ${entry['code']}/${entry['reason']} maps without secret text',
      () async {
        var calls = 0;
        final current = support.session();
        final transport = FirebaseSecureAiTransport(
          pilotPolicy: _normalPolicy,
          enabled: true,
          invoke: (_, _) async {
            calls++;
            throw SecureAiInvocationFailure(entry['code'] as String, {
              'reason': entry['reason'],
            });
          },
        );
        final service = SecureAiService(
          pilotPolicy: _normalPolicy,
          currentSession: () => current,
          transport: transport,
        );
        await expectLater(
          service.generate(),
          throwsA(
            predicate(
              (error) =>
                  error is SecureAiException &&
                  error.failure.name == entry['failure'] &&
                  !error.toString().contains('private'),
            ),
          ),
        );
        expect(calls, 1);
      },
    );
  }
  test(
    'unreviewed details cannot override invocation code or expose provider text',
    () async {
      final transport = FirebaseSecureAiTransport(
        pilotPolicy: _normalPolicy,
        enabled: true,
        invoke: (_, _) async => throw SecureAiInvocationFailure('unavailable', {
          'reason': 'account-disabled',
          'secret': 'private',
        }),
      );
      await expectLater(
        transport.call(request('issue')),
        throwsA(
          predicate(
            (error) =>
                error is SecureAiTransportException &&
                error.code == 'unavailable' &&
                error.reason == null,
          ),
        ),
      );
    },
  );
  test('unknown invocation code is sanitized', () async {
    final transport = FirebaseSecureAiTransport(
      pilotPolicy: _normalPolicy,
      enabled: true,
      invoke: (_, _) async =>
          throw SecureAiInvocationFailure('private-code', 'private'),
    );
    await expectLater(
      transport.call(request('issue')),
      throwsA(
        predicate(
          (error) =>
              error is SecureAiTransportException &&
              error.code == 'unavailable' &&
              error.reason == null,
        ),
      ),
    );
  });
  test(
    'unsupported request fields and JSON types never invoke transport',
    () async {
      var calls = 0;
      final transport = FirebaseSecureAiTransport(
        pilotPolicy: _normalPolicy,
        enabled: true,
        invoke: (_, _) async {
          calls++;
          return null;
        },
      );
      for (final data in [
        {...request('issue'), 'payloadDigest': 'forged'},
        {...request('issue'), 'maxRecipes': '1'},
        {...request('issue'), 'operation': 'other'},
        {...request('generate'), 'ticketId': 'bad'},
      ]) {
        await expectLater(
          transport.call(data),
          throwsA(isA<SecureAiTransportException>()),
        );
      }
      expect(calls, 0);
    },
  );
  test(
    'UTF-8 exact response-data boundary and one byte over match backend',
    () {
      final overhead = utf8.encode(jsonEncode({'padding': ''})).length;
      final exact = {
        'padding': 'é' * ((secureAiMaxResponseBytes - overhead) ~/ 2),
      };
      expect(secureAiJsonBytes(exact), secureAiMaxResponseBytes);
      expect(() => validateSecureAiResponseBytes(exact), returnsNormally);
      expect(
        () =>
            validateSecureAiResponseBytes({'padding': '${exact['padding']}a'}),
        throwsA(isA<SecureAiException>()),
      );
      expect(
        () => validateSecureAiResponseBytes({'value': '🥐 café'}),
        returnsNormally,
      );
      for (final raw in [
        double.nan,
        {'value': double.infinity},
        {'value': String.fromCharCode(0xd800)},
      ]) {
        expect(
          () => validateSecureAiResponseBytes(raw),
          throwsA(isA<SecureAiException>()),
        );
      }
      expect(
        secureAiJsonBytes({'value': 1.0}),
        secureAiJsonBytes({'value': 1}),
      );
    },
  );
  test(
    'invocation timeout or lost response never reissues or redispatches',
    () async {
      var calls = 0;
      final current = support.session();
      final pending = Completer<Object?>();
      final transport = FirebaseSecureAiTransport(
        pilotPolicy: _normalPolicy,
        enabled: true,
        invoke: (_, data) async {
          calls++;
          if (data['operation'] == 'issue') {
            return fixture['issueResponse'];
          }
          return await pending.future;
        },
      );
      final service = SecureAiService(
        pilotPolicy: _normalPolicy,
        currentSession: () => current,
        transport: transport,
        timeout: const Duration(milliseconds: 5),
      );
      await expectLater(
        service.generate(),
        throwsA(support.failure(SecureAiFailure.timeout)),
      );
      pending.complete(fixture['generateResponse']);
      await Future<void>.delayed(Duration.zero);
      expect(calls, 2);
    },
  );
  test('invoker TimeoutException is typed without retry', () async {
    var calls = 0;
    final transport = FirebaseSecureAiTransport(
      pilotPolicy: _normalPolicy,
      enabled: true,
      invoke: (_, _) async {
        calls++;
        throw TimeoutException('private transport details');
      },
    );
    await expectLater(
      transport.call(request('issue')),
      throwsA(
        predicate(
          (error) =>
              error is SecureAiTransportException &&
              error.code == 'deadline-exceeded',
        ),
      ),
    );
    expect(calls, 1);
  });
}
