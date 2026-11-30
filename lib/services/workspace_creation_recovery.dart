import 'dart:convert';
import 'dart:math';

import 'platform_journal_store.dart';
import 'workspace_provisioning_service.dart';

final class WorkspaceCreationPending implements Exception {
  const WorkspaceCreationPending();
}

/// One unresolved creation per project and UID. The operation ID is local:
/// the existing server contract deduplicates by canonical Owner membership.
final class WorkspaceCreationRecovery {
  final TransactionalJournalEngine engine;
  final String projectId, uid;
  final void Function() requireCurrent;

  WorkspaceCreationRecovery({
    required this.engine,
    required this.projectId,
    required this.uid,
    required this.requireCurrent,
  }) {
    if ([projectId, uid].any((value) => value.isEmpty || value.length > 128)) {
      throw const PlatformJournalFailure();
    }
  }

  static String _segment(String value) =>
      base64Url.encode(utf8.encode(value)).replaceAll('=', '');
  static final _id = RegExp(r'^[0-9a-f]{32}$');
  String get _head =>
      'journal/1/${_segment(projectId)}/${_segment(uid)}/workspace-creation';

  Future<T> _transaction<T>(
    Future<T> Function(JournalStorageTransaction) action,
  ) async {
    requireCurrent();
    final result = await engine
        .transaction(action)
        .timeout(const Duration(seconds: 5));
    requireCurrent();
    return result;
  }

  Future<String?> _pending(JournalStorageTransaction tx) async {
    final head = await tx.read(_head);
    if (head == null) return null;
    final id = _readField(head, 'id');
    if (!_id.hasMatch(id)) {
      throw const PlatformJournalFailure();
    }
    return switch (_readField(await tx.read('$_head/$id'), 'state')) {
      'unresolved' => id,
      'rejected' || 'owner-observed' => null,
      _ => throw const PlatformJournalFailure(),
    };
  }

  String _readField(Object? raw, String key) {
    if (raw is String) {
      final decoded = jsonDecode(raw);
      if (decoded is Map && decoded.length == 1 && decoded[key] is String) {
        return decoded[key] as String;
      }
    }
    throw const PlatformJournalFailure();
  }

  Future<String?> pending() => _transaction(_pending);

  Future<void> _finish(String id, String state) => _transaction((tx) async {
    if (await _pending(tx) == id) {
      await tx.put('$_head/$id', jsonEncode({'state': state}));
    }
  });

  Future<void> confirmOwnerAccess(String operationId) =>
      _finish(operationId, 'owner-observed');

  Future<WorkspaceCreationResult> create(
    Future<WorkspaceCreationResult> Function() dispatch,
  ) async {
    final random = Random.secure();
    final id = List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    final acquired = await _transaction((tx) async {
      if (await _pending(tx) != null) return false;
      if (await tx.read('$_head/$id') != null) {
        throw const PlatformJournalFailure();
      }
      await tx.put('$_head/$id', jsonEncode({'state': 'unresolved'}));
      await tx.put(_head, jsonEncode({'id': id}));
      return true;
    });
    if (!acquired) throw const WorkspaceCreationPending();
    try {
      return await dispatch();
    } on WorkspaceProvisioningException catch (error) {
      if (!error.outcomeUncertain) await _finish(id, 'rejected');
      rethrow;
    }
  }
}
