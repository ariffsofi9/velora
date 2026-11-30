@TestOn('browser')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:velora/journal_qualification/indexed_db_journal_engine.dart';
import 'package:velora/services/platform_journal_store.dart';

import 'mutation_recovery_service_test.dart' show syntheticSha256;
import 'workspace_saved_recipe_repository_test.dart' show verifyLostSave;

void main() {
  test('lost save reconciles after reopening the IndexedDB journal', () async {
    final name =
        '${IndexedDbJournalEngine.databaseName}-recipes-${DateTime.now().microsecondsSinceEpoch}';
    var engine = await IndexedDbJournalEngine.open(name: name);
    addTearDown(() => engine.close());
    PlatformJournalStore store() =>
        PlatformJournalStore(engine: engine, sha256: syntheticSha256);
    await verifyLostSave(
      store(),
      reopen: () async {
        engine.close();
        engine = await IndexedDbJournalEngine.open(name: name);
        return store();
      },
    );
  });
}
