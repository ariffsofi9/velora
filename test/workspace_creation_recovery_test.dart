import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:velora/services/workspace_creation_recovery.dart';
import 'package:velora/services/workspace_https_provisioner.dart';
import 'package:velora/services/workspace_provisioning_service.dart';

import 'platform_journal_store_test.dart' show FakeTransactionalJournalEngine;

void main() {
  late FakeTransactionalJournalEngine engine;
  setUp(() => engine = FakeTransactionalJournalEngine());

  WorkspaceCreationRecovery open({
    String project = 'velora-73222',
    String uid = 'owner-a',
    void Function()? requireCurrent,
  }) => WorkspaceCreationRecovery(
    engine: engine,
    projectId: project,
    uid: uid,
    requireCurrent: requireCurrent ?? () {},
  );

  test(
    'durable reservation serializes callers and isolates project and UID',
    () async {
      final response = Completer<WorkspaceCreationResult>();
      final entered = Completer<void>();
      final first = open().create(() {
        entered.complete();
        return response.future;
      });
      await entered.future;
      final id = await open().pending();
      expect(id, isNotNull);
      expect(engine.values.values.map(jsonDecode), everyElement(isA<Map>()));
      expect(await open(uid: 'owner-b').pending(), isNull);
      expect(await open(project: 'velora-spark-test').pending(), isNull);
      await expectLater(
        open().create(() async => throw StateError('Duplicate dispatch')),
        throwsA(isA<WorkspaceCreationPending>()),
      );
      response.complete(const WorkspaceCreationResult(created: true));
      await first;
      expect(await open().pending(), id);
    },
  );

  test('a definite first 429 resolves only its own reservation', () async {
    const rejected = WorkspaceHttpsProvisioningException(
      WorkspaceProvisioningFailure.unavailable,
      'resource-exhausted',
      outcomeUncertain: false,
    );
    await expectLater(
      open().create(() async => throw rejected),
      throwsA(same(rejected)),
    );
    expect(await open().pending(), isNull);
    expect(engine.values.values, contains(jsonEncode({'state': 'rejected'})));
    await open().create(
      () async => const WorkspaceCreationResult(created: true),
    );
    expect(await open().pending(), isNotNull);
  });

  for (final losesAcknowledgement in [false, true]) {
    test(
      'failed storage acknowledgement blocks dispatch ($losesAcknowledgement)',
      () async {
        engine.failCommit = !losesAcknowledgement;
        engine.lostAck = losesAcknowledgement;
        var dispatches = 0;
        await expectLater(
          open().create(() async {
            dispatches++;
            return const WorkspaceCreationResult(created: true);
          }),
          throwsStateError,
        );
        expect(dispatches, 0);
        expect(await open().pending() != null, losesAcknowledgement);
      },
    );
  }
}
