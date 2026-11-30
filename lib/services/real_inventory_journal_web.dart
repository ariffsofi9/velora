// ignore_for_file: depend_on_referenced_packages

import 'dart:convert';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import '../journal_qualification/indexed_db_journal_engine.dart';
import 'platform_journal_store.dart';
import 'real_workspace_origin.dart';
import 'workspace_session.dart';

TransactionalJournalEngine? workspaceCreationJournalEngine(
  String projectId,
  String uid,
  void Function() requireCurrent,
) =>
    web.window.isSecureContext &&
        isApprovedWorkspaceFrontendOrigin(web.window.location.origin)
    ? const _RealJournalEngine(IndexedDbJournalEngine.workspaceCreationDatabase)
    : null;

PlatformJournalStore? realInventoryJournal(
  WorkspaceSession workspace, {
  bool directFirestore = false,
}) {
  // A blocked browser preflight looks like an unknown POST outcome to Dart.
  // Keep it from creating a journal hold on an unsupported frontend origin.
  if (!web.window.isSecureContext ||
      (!directFirestore &&
          !isApprovedWorkspaceBrowserOrigin(web.window.location.origin))) {
    return null;
  }
  return PlatformJournalStore(
    engine: const _RealJournalEngine(IndexedDbJournalEngine.inventoryDatabase),
    sha256: (input) async {
      final digest = await web.window.crypto.subtle
          .digest('SHA-256'.toJS, utf8.encode(input).toJS)
          .toDart;
      return (digest as JSArrayBuffer).toDart
          .asUint8List()
          .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
          .join();
    },
  );
}

final class _RealJournalEngine implements TransactionalJournalEngine {
  const _RealJournalEngine(this.database);

  final String database;

  @override
  Future<T> transaction<T>(
    Future<T> Function(JournalStorageTransaction tx) action,
  ) async {
    final engine = await IndexedDbJournalEngine.open(name: database);
    try {
      return await engine.transaction(action);
    } finally {
      engine.close();
    }
  }
}
