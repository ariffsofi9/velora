import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'package:velora/models/cafe_workspace.dart';
import 'package:velora/services/android_pilot_policy.dart';
import 'package:velora/services/android_sqlite_journal_engine.dart';
import 'package:velora/services/mutation_recovery_service.dart';
import 'package:velora/services/offline_verified_workspace_inventory.dart';
import 'package:velora/services/workspace_inventory_https_transport.dart';
import 'package:velora/services/workspace_inventory_stock_service.dart';
import 'package:velora/services/workspace_session.dart';

const _project = AndroidSqliteJournalEngine.projectId;
const _uid = 'synthetic-journal-owner';
const _cafe = 'synthetic-journal-cafe';
const _operation = 'adjust-stock';
const _key = 'synthetic-stock-restart-0001';

/// The UI exposes only these fixed codes and sequence numbers.
enum DiagnosticStage {
  directory('DIRECTORY'),
  attempt('ATTEMPT'),
  sqliteSnapshot('SQLITE_SNAPSHOT'),
  nativeSnapshot('NATIVE_SNAPSHOT'),
  freshState('FRESH_STATE'),
  sessionBind('SESSION_BIND'),
  mutation('MUTATION'),
  journalPrepare('JOURNAL_PREPARE'),
  dispatchMarker('DISPATCH_MARKER'),
  handlerEntry('HANDLER_ENTRY'),
  receiptCreate('RECEIPT_CREATE'),
  receiptFlush('RECEIPT_FLUSH'),
  journalFinish('JOURNAL_FINISH'),
  finalVerify('FINAL_VERIFY'),
  close('CLOSE');

  final String code;
  const DiagnosticStage(this.code);
}

enum DiagnosticFailure {
  unavailable('UNAVAILABLE'),
  rejected('REJECTED'),
  timeout('TIMEOUT'),
  outcomeUncertain('OUTCOME_UNCERTAIN');

  final String code;
  const DiagnosticFailure(this.code);
}

final class DiagnosticTrace extends ChangeNotifier {
  final _events = <String>[];
  bool _closed = false;
  bool _failed = false;
  bool get failed => _failed;
  List<String> get events => List.unmodifiable(_events);

  void _record(DiagnosticStage stage, String outcome) {
    _events.add('${_events.length + 1} ${stage.code} $outcome');
    if (!_closed) notifyListeners();
  }

  Future<T> stage<T>(
    DiagnosticStage stage,
    Future<T> Function() action, {
    DiagnosticFailure failure = DiagnosticFailure.unavailable,
  }) async {
    _record(stage, 'ENTER');
    try {
      final result = await action();
      _record(stage, 'OK');
      return result;
    } catch (error) {
      _failed = true;
      final category = switch (error) {
        TimeoutException() => DiagnosticFailure.timeout,
        _Rejected() => DiagnosticFailure.rejected,
        InventoryHttpsStockException(outcomeUnknown: true) =>
          DiagnosticFailure.outcomeUncertain,
        _ => failure,
      };
      _record(stage, 'FAIL ${category.code}');
      rethrow;
    }
  }

  @override
  void dispose() {
    _closed = true;
    super.dispose();
  }
}

final class _Rejected implements Exception {
  const _Rejected();
}

final class _TracedPersistence implements MutationJournalPersistence {
  final MutationJournalPersistence delegate;
  final DiagnosticTrace trace;
  _TracedPersistence(this.delegate, this.trace);

  @override
  Future<Object?> read(String key) => delegate.read(key);

  @override
  Future<bool> compareAndSet(
    String key,
    int? revision,
    Map<String, Object> value,
  ) => trace.stage(
    switch (value['state']) {
      'prepared' => DiagnosticStage.journalPrepare,
      'dispatched' => DiagnosticStage.dispatchMarker,
      _ => DiagnosticStage.journalFinish,
    },
    () async {
      if (!await delegate.compareAndSet(key, revision, value)) {
        throw const _Rejected();
      }
      return true;
    },
    failure: DiagnosticFailure.outcomeUncertain,
  );
}

/// Runs Prepare once. The marker is claimed before even opening the database.
final class JournalDiagnostic {
  final DiagnosticTrace trace;
  final Future<Directory> Function() directory;
  final MutationJournalPersistence Function(WorkspaceSession) persistence;
  final FirebaseAuth auth;
  bool _attempted = false;

  JournalDiagnostic({
    required this.trace,
    required this.directory,
    required this.persistence,
    required this.auth,
  });

  bool get attempted => _attempted;

  File _marker(Directory root) => File('${root.path}/prepare-attempt-v1');

  Future<Directory> _directory() => trace.stage(
    DiagnosticStage.directory,
    () => directory().timeout(const Duration(seconds: 3)),
  );

  Future<bool> canPrepare() async {
    if (_attempted) return false;
    try {
      final root = await _directory();
      return !_attempted &&
          await FileSystemEntity.type(_marker(root).path, followLinks: false) ==
              FileSystemEntityType.notFound;
    } catch (_) {
      return false;
    }
  }

  Future<bool> prepare() async {
    if (_attempted) return false;
    _attempted = true;
    try {
      await _prepare();
      return !trace.failed;
    } catch (_) {
      return false;
    }
  }

  Future<void> _prepare() async {
    final root = await _directory();
    final marker = _marker(root);
    await trace.stage(DiagnosticStage.attempt, () async {
      if (await marker.exists()) throw const _Rejected();
      await marker.create(exclusive: true);
      await marker.writeAsString('claimed-v1', flush: true);
    });

    final receipt = File('${root.path}/synthetic-stock-receipt.json');
    final workspace = WorkspaceSession.fromVerified(
      const CafeWorkspace(
        cafeId: _cafe,
        uid: _uid,
        ownerUid: _uid,
        role: CafeRole.owner,
      ),
    );
    final journal = MutationRecoveryJournal(
      _TracedPersistence(persistence(workspace), trace),
      sha256: _syntheticDigest,
    );
    final pending = await trace.stage(
      DiagnosticStage.sqliteSnapshot,
      () => journal.load(_project, _uid, _operation, _key),
    );
    await trace.stage(DiagnosticStage.freshState, () async {
      if (pending != null || await receipt.exists()) throw const _Rejected();
    });

    final request = WorkspaceInventoryStockRequest(
      idempotencyKey: _key,
      itemId: 'synthetic-item',
      direction: StockDirection.stockOut,
      quantity: 2,
      expectedVersion: 1,
    );
    final expected = {...request.toCallableData(), ...workspace.mutationData};
    final savedReceipt = jsonEncode({
      'pid': pid,
      'dispatches': 1,
      'request': expected,
    });
    var dispatches = 0;
    var receiptFlushed = false;
    OfflineVerifiedWorkspaceInventory? inventory;
    try {
      final transport = await trace.stage(
        DiagnosticStage.sessionBind,
        () async {
          final bound = inventory = OfflineVerifiedWorkspaceInventory(
            auth: auth,
            projectId: _project,
            policy: AndroidPilotPolicy.parse(
              const {},
              isWeb: false,
              platform: TargetPlatform.android,
            ),
            journal: journal,
            respond: (request) async {
              await trace.stage(DiagnosticStage.handlerEntry, () async {
                dispatches++;
                final body = jsonDecode(request.body);
                if (request.url.path != '/inventory/adjust-stock' ||
                    dispatches != 1 ||
                    body is! Map<String, dynamic> ||
                    !mapEquals(body, expected)) {
                  throw const _Rejected();
                }
              });
              await trace.stage(
                DiagnosticStage.receiptCreate,
                () => receipt.create(exclusive: true),
                failure: DiagnosticFailure.outcomeUncertain,
              );
              await trace.stage(
                DiagnosticStage.receiptFlush,
                () => receipt.writeAsString(savedReceipt, flush: true),
                failure: DiagnosticFailure.outcomeUncertain,
              );
              receiptFlushed = true;
              throw http.ClientException('Synthetic acknowledgement lost.');
            },
          );
          await Future<void>.delayed(Duration.zero);
          if (!bound.bindVerifiedWorkspace(
            workspace,
            expectedRevision: bound.revision,
          )) {
            throw const _Rejected();
          }
          return bound.transportForWorkspace(workspace);
        },
      );

      await trace.stage(DiagnosticStage.mutation, () async {
        try {
          await transport.adjustStock(request);
        } on InventoryHttpsStockException catch (error) {
          if (error.outcomeUnknown && dispatches == 1 && receiptFlushed) return;
          rethrow;
        }
        throw const _Rejected();
      });

      await trace.stage(DiagnosticStage.finalVerify, () async {
        final saved = await journal.load(_project, _uid, _operation, _key);
        if (saved == null ||
            saved.state != 'unknown' ||
            !saved.everUncertain ||
            saved.stableKey != _key ||
            !mapEquals(saved.request, expected) ||
            await receipt.readAsString() != savedReceipt) {
          throw const _Rejected();
        }
      }, failure: DiagnosticFailure.outcomeUncertain);
    } finally {
      workspace.invalidate();
      final bound = inventory;
      if (bound != null) {
        await trace.stage(DiagnosticStage.close, bound.close);
      }
    }
  }
}

// Deterministic fixture digest for this isolated APK. Production hashing and
// collision resistance are outside this qualification.
String _syntheticDigest(String value) {
  var hash = 2166136261;
  for (final byte in utf8.encode(value)) {
    hash = ((hash ^ byte) * 16777619) & 0xffffffff;
  }
  return List.filled(8, hash.toRadixString(16).padLeft(8, '0')).join();
}
