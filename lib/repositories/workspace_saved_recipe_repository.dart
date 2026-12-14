import 'dart:async';
import 'dart:convert';
import 'dart:math';

import '../models/recipe_history.dart';
import '../models/saved_recipe.dart';
import '../services/android_pilot_policy.dart';
import '../services/platform_journal_store.dart';
import '../services/workspace_session.dart';

enum SavedRecipeFailure {
  session,
  permission,
  stale,
  conflict,
  invalid,
  invalidData,
  notFound,
  unavailable,
}

class SavedRecipeException implements Exception {
  final SavedRecipeFailure failure;
  final bool outcomeUnknown;
  const SavedRecipeException(this.failure, {this.outcomeUnknown = false});
  @override
  String toString() => 'Saved recipes unavailable: ${failure.name}';
}

/// Trusted routing context, never server authority or a token verifier.
class SavedRecipeSession {
  final String projectId, uid;
  final int revision;
  final bool emailVerified;
  final WorkspaceSession workspace;
  const SavedRecipeSession({
    required this.projectId,
    required this.uid,
    required this.revision,
    required this.emailVerified,
    required this.workspace,
  });
  bool matches(SavedRecipeSession? other) =>
      other != null &&
      projectId == other.projectId &&
      uid == other.uid &&
      revision == other.revision &&
      emailVerified == other.emailVerified &&
      identical(workspace, other.workspace);
  bool get valid => workspace.isActive && validForCachedRead;
  bool get validForCachedRead =>
      (projectId == 'velora-spark-test' || projectId == 'velora-73222') &&
      (emailVerified || (projectId == 'velora-73222' && workspace.isOwner)) &&
      SavedRecipeValidation.integer(revision) &&
      workspace.canReadCached &&
      SavedRecipeValidation.id(uid) &&
      uid == workspace.uid &&
      SavedRecipeValidation.id(workspace.cafeId) &&
      SavedRecipeValidation.id(workspace.ownerUid) &&
      SavedRecipeValidation.integer(workspace.membershipGeneration) &&
      workspace.isOwner == (uid == workspace.ownerUid);
}

/// Later transport owns fresh token acquisition, endpoint binding, redirect and
/// wire-byte limits. This port has no mutation operation and no SDK defaults.
abstract interface class SavedRecipeReadPort {
  Future<Object?> read(
    SavedRecipeSession session,
    String operation,
    Map<String, Object?> request,
  );
}

abstract interface class SavedRecipeObservationPort {
  Future<Object?> reconcile(
    SavedRecipeSession session,
    Map<String, Object?> request,
  );
}

abstract interface class SavedRecipeMutationPort {
  Future<Object?> mutate(SavedRecipeSession session, SavedRecipeIntent intent);
}

String newSavedRecipeKey() {
  final random = Random.secure();
  return base64Url.encode(List.generate(24, (_) => random.nextInt(256)));
}

class SessionSavedRecipeCursor {
  final SavedRecipeCursor wire;
  final SavedRecipeSession _session;
  SessionSavedRecipeCursor._(this.wire, this._session);
}

class SavedRecipesPage {
  final List<SavedRecipeSummary> items;
  final SessionSavedRecipeCursor? nextCursor;
  SavedRecipesPage._(this.items, this.nextCursor);
}

/// Workspace-scoped reads and optional journal-backed mutations for one session.
class WorkspaceSavedRecipeRepository {
  final AndroidPilotPolicy pilotPolicy;
  final SavedRecipeReadPort readPort;
  final SavedRecipeObservationPort observationPort;
  final SavedRecipeMutationPort? mutationPort;
  final PlatformJournalStore? journal;
  bool get canMutate =>
      !_invalid &&
      _session.workspace.isActive &&
      mutationPort != null &&
      journal != null &&
      pilotPolicy.state == AndroidPilotState.normal;
  final SavedRecipeSession? Function() currentSession;
  final Duration timeout;
  late final SavedRecipeSession _session;
  StreamSubscription<SavedRecipeSession?>? _subscription;
  final _changes = StreamController<void>.broadcast(sync: true);
  bool _invalid = false;
  Stream<void> get sessionChanges => _changes.stream;
  WorkspaceSavedRecipeRepository({
    required this.pilotPolicy,
    required this.readPort,
    required this.observationPort,
    this.mutationPort,
    this.journal,
    required this.currentSession,
    required Stream<SavedRecipeSession?> sessionChanges,
    this.timeout = const Duration(seconds: 30),
  }) {
    if (pilotPolicy.state != AndroidPilotState.normal &&
        !pilotPolicy.permits(AndroidPilotCapability.savedRecipesReads)) {
      _invalid = true;
      return;
    }
    SavedRecipeSession? s;
    try {
      s = currentSession();
    } catch (_) {
      throw const SavedRecipeException(SavedRecipeFailure.session);
    }
    if (s == null ||
        !s.valid ||
        timeout <= Duration.zero ||
        timeout > const Duration(seconds: 30)) {
      throw const SavedRecipeException(SavedRecipeFailure.session);
    }
    _session = s;
    _subscription = sessionChanges.listen(
      (value) {
        if (!_session.matches(value) || value?.valid != true) _invalidate();
      },
      onError: (Object _) => _invalidate(),
      onDone: _invalidate,
    );
  }
  void _invalidate() {
    if (_invalid) return;
    _invalid = true;
    if (!_changes.isClosed) _changes.add(null);
  }

  void _checkDenial(SavedRecipeException error) {
    if (error.failure == SavedRecipeFailure.permission ||
        error.failure == SavedRecipeFailure.session) {
      _invalidate();
    }
  }

  void _requirePolicy(
    AndroidPilotCapability capability, {
    bool observation = false,
  }) {
    if (pilotPolicy.state != AndroidPilotState.normal &&
        !pilotPolicy.permits(capability)) {
      throw SavedRecipePilotPolicyException(outcomeUnknown: observation);
    }
  }

  void _check() {
    if (_readingCache) {
      throw const SavedRecipeException(SavedRecipeFailure.unavailable);
    }
    _requirePolicy(AndroidPilotCapability.savedRecipesReads);
    bool valid;
    try {
      valid = !_invalid && _session.valid && _session.matches(currentSession());
    } catch (_) {
      valid = false;
    }
    if (!valid) {
      _invalidate();
      throw const SavedRecipeException(SavedRecipeFailure.session);
    }
  }

  Map<String, Object?> get _expectations => Map.unmodifiable({
    'expectedCafeId': _session.workspace.cafeId,
    'expectedMembershipGeneration': _session.workspace.membershipGeneration,
  });

  Future<T> _perform<T>(
    Future<Object?> Function() dispatch,
    T Function(Object?) parse, {
    bool observation = false,
    int responseLimit = 65536,
  }) async {
    try {
      _check();
      final raw = await Future<Object?>.sync(() {
        _check();
        return dispatch();
      }).timeout(timeout);
      _check();
      SavedRecipeValidation.bound(raw, responseLimit);
      final result = parse(raw);
      _check();
      return result;
    } on SavedRecipeException catch (error) {
      _checkDenial(error);
      throw SavedRecipeException(
        error.failure,
        outcomeUnknown: observation || error.outcomeUnknown,
      );
    } on FormatException {
      throw SavedRecipeException(
        SavedRecipeFailure.invalidData,
        outcomeUnknown: observation,
      );
    } catch (_) {
      throw SavedRecipeException(
        SavedRecipeFailure.unavailable,
        outcomeUnknown: observation,
      );
    }
  }

  void _cursor(SavedRecipeCursor c, String mode, int limit) {
    final expected = {
      'projectId': _session.projectId,
      'cafeId': _session.workspace.cafeId,
      'uid': _session.uid,
      'membershipGeneration': _session.workspace.membershipGeneration,
      'mode': mode,
      'limit': limit,
    };
    if (expected.entries.any((e) => c.data[e.key] != e.value)) {
      SavedRecipeValidation.invalid();
    }
  }

  bool get _readingCache =>
      !_invalid &&
      _session.validForCachedRead &&
      _session.workspace.limitedOffline &&
      _session.matches(currentSession());

  /// Reads shared workspace history without generating or saving recipes.
  Future<RecipeHistory> history() async {
    _check();

    return _perform(
      () => readPort.read(_session, 'history', _expectations),
      (raw) =>
          RecipeHistory.parse(raw, expectedCafeId: _session.workspace.cafeId),
      responseLimit: 1048576,
    );
  }

  Future<SavedRecipesPage> list({
    required String mode,
    required int limit,
    SessionSavedRecipeCursor? cursor,
  }) async {
    if (!_readingCache) _check();
    if (!['active', 'archived', 'all'].contains(mode) ||
        limit < 1 ||
        limit > 20 ||
        (cursor != null && !_session.matches(cursor._session))) {
      throw const SavedRecipeException(SavedRecipeFailure.invalid);
    }
    if (cursor != null) {
      try {
        _cursor(cursor.wire, mode, limit);
      } on FormatException {
        throw const SavedRecipeException(SavedRecipeFailure.invalid);
      }
    }
    final request = Map<String, Object?>.unmodifiable({
      ..._expectations,
      'mode': mode,
      'limit': limit,
      'cursor': cursor?.wire.data,
    });
    final key = ('saved-list', mode, limit, cursor?.wire.afterId);
    if (_readingCache) {
      return _session.workspace.cached<SavedRecipesPage>(key) ??
          (throw const SavedRecipeException(SavedRecipeFailure.unavailable));
    }
    final page = await _perform(
      () => readPort.read(_session, 'list', request),
      (raw) {
        final d = SavedRecipeValidation.fields(raw, [
          'schemaVersion',
          'cafeId',
          'items',
          'nextCursor',
        ]);
        if (d['schemaVersion'] != 1 ||
            d['cafeId'] != _session.workspace.cafeId ||
            d['items'] is! List ||
            (d['items'] as List).length > limit) {
          SavedRecipeValidation.invalid();
        }
        final items = (d['items'] as List)
            .map(SavedRecipeSummary.parse)
            .toList();
        var previous = cursor?.wire.afterId ?? '';
        for (final item in items) {
          if (item.recipeId.compareTo(previous) <= 0 ||
              (mode != 'all' && item.isArchived != (mode == 'archived'))) {
            SavedRecipeValidation.invalid();
          }
          previous = item.recipeId;
        }
        final next = d['nextCursor'] == null
            ? null
            : SavedRecipeCursor.parse(d['nextCursor']);
        if (next != null) {
          _cursor(next, mode, limit);
          if (items.length != limit || next.afterId != previous) {
            SavedRecipeValidation.invalid();
          }
        }
        return SavedRecipesPage._(
          List.unmodifiable(items),
          next == null ? null : SessionSavedRecipeCursor._(next, _session),
        );
      },
    );
    return _session.workspace.remember(key, page);
  }

  Future<SavedRecipe?> findActiveContent(SavedRecipeContent recipe) async {
    _check();
    if (journal == null) return null;
    final (id, digest) = await _contentIdentity(recipe);
    _check();
    try {
      final saved = await get('recipe_$id');
      return saved.isArchived || saved.data['contentDigest'] != digest
          ? null
          : saved;
    } on SavedRecipeException catch (error) {
      if (error.failure == SavedRecipeFailure.notFound) return null;
      rethrow;
    }
  }

  Future<(String, String)> _contentIdentity(SavedRecipeContent recipe) async {
    // Canonical content uses JSON numbers. Normalize integral Dart doubles
    // before encoding so whole quantities match JSON.stringify.
    final digest = await journal!.sha256(
      jsonEncode([
        'velora.saved-recipe.content.v1',
        recipe.title,
        [
          for (final i in recipe.ingredients)
            [
              i.itemId,
              i.quantity == i.quantity.toInt()
                  ? i.quantity.toInt()
                  : i.quantity,
              i.unit,
            ],
        ],
        recipe.steps,
        recipe.whyRecommended,
        if (recipe.missingIngredients.isNotEmpty)
          [
            for (final i in recipe.missingIngredients)
              [
                i.name,
                i.quantity == i.quantity.toInt()
                    ? i.quantity.toInt()
                    : i.quantity,
                i.unit,
              ],
          ],
      ]),
    );
    final id = await journal!.sha256(
      jsonEncode([
        'velora.saved-recipe.id.v1',
        _session.projectId,
        _session.workspace.cafeId,
        digest,
      ]),
    );
    return (id, digest);
  }

  Future<SavedRecipe> get(String recipeId) async {
    final key = ('saved-recipe', recipeId);
    if (_readingCache) {
      return _session.workspace.cached<SavedRecipe>(key) ??
          (throw const SavedRecipeException(SavedRecipeFailure.unavailable));
    }
    _check();
    if (!SavedRecipeValidation.recipeId(recipeId)) {
      throw const SavedRecipeException(SavedRecipeFailure.invalid);
    }
    final request = Map<String, Object?>.unmodifiable({
      ..._expectations,
      'recipeId': recipeId,
    });
    final detail = await _perform(
      () => readPort.read(_session, 'get', request),
      (raw) {
        final d = SavedRecipeValidation.fields(raw, [
          'schemaVersion',
          'cafeId',
          'item',
        ]);
        if (d['schemaVersion'] != 1 ||
            d['cafeId'] != _session.workspace.cafeId) {
          SavedRecipeValidation.invalid();
        }
        final item = SavedRecipe.parse(
          d['item'],
          projectId: _session.projectId,
          cafeId: _session.workspace.cafeId,
        );
        if (item.recipeId != recipeId) SavedRecipeValidation.invalid();
        return item;
      },
    );
    return _session.workspace.remember(key, detail);
  }

  Future<SavedRecipeAcknowledgement> save(SavedRecipeSaveIntent intent) async {
    return _mutate(intent);
  }

  Future<SavedRecipeAcknowledgement> lifecycle(
    SavedRecipeLifecycleIntent intent,
  ) async {
    return _mutate(intent);
  }

  String get _slot {
    String segment(String value) =>
        base64Url.encode(utf8.encode(value)).replaceAll('=', '');
    return 'journal/1/${segment(_session.projectId)}/${segment(_session.uid)}/recipes/'
        '${segment(_session.workspace.cafeId)}/${_session.workspace.membershipGeneration}';
  }

  // One outstanding write per actor/workspace episode. The only dispatch grant
  // is the successful originating transaction. Restart may only observe.
  static const _cleared = '{"cleared":true}';
  static const _chunkSize = 12000;
  ({String hash, int parts}) _head(Object? raw) {
    final head = SavedRecipeValidation.fields(jsonDecode(raw as String), [
      'hash',
      'parts',
    ]);
    final parts = head['parts'];
    if (!SavedRecipeValidation.digest(head['hash']) ||
        parts is! int ||
        parts < 1 ||
        parts > 4) {
      throw const FormatException();
    }
    return (hash: head['hash'] as String, parts: parts);
  }

  Future<SavedRecipeAcknowledgement> _mutate(SavedRecipeIntent intent) async {
    if (!canMutate) {
      throw const SavedRecipeException(SavedRecipeFailure.unavailable);
    }
    _check();
    if (intent.request['expectedCafeId'] != _session.workspace.cafeId ||
        intent.request['expectedMembershipGeneration'] !=
            _session.workspace.membershipGeneration ||
        (intent.operation == 'lifecycle' && !_session.workspace.isOwner)) {
      throw const SavedRecipeException(SavedRecipeFailure.permission);
    }
    final payload = jsonEncode({
      'operation': intent.operation,
      'request': intent.request,
    });
    final encoded = base64Url.encode(utf8.encode(payload));
    final hash = await journal!.sha256(payload);
    _check();
    final claimed = await journal!.engine.transaction((tx) async {
      final previous = await tx.read(_slot);
      if (previous != null && previous != _cleared) return false;
      // The engines bound each value to 16 KiB. Publish all pieces atomically.
      for (var start = 0; start < encoded.length; start += _chunkSize) {
        await tx.put(
          '$_slot/${start ~/ _chunkSize}',
          jsonEncode({
            'data': encoded.substring(
              start,
              min(start + _chunkSize, encoded.length),
            ),
          }),
        );
      }
      await tx.put(
        _slot,
        jsonEncode({
          'hash': hash,
          'parts': (encoded.length + _chunkSize - 1) ~/ _chunkSize,
        }),
      );
      return true;
    });
    if (!claimed) {
      throw const SavedRecipeException(
        SavedRecipeFailure.conflict,
        outcomeUnknown: true,
      );
    }
    try {
      _check();
      final raw = await mutationPort!.mutate(_session, intent);
      if (!_session.valid || !_session.matches(currentSession()) || _invalid) {
        throw const SavedRecipeException(
          SavedRecipeFailure.session,
          outcomeUnknown: true,
        );
      }
      final ack = await _ack(intent, raw);
      await _clear(hash);
      _check();
      return ack;
    } on SavedRecipeException catch (e) {
      _checkDenial(e);
      if (!e.outcomeUnknown) await _clear(hash);
      rethrow;
    } catch (_) {
      throw const SavedRecipeException(
        SavedRecipeFailure.unavailable,
        outcomeUnknown: true,
      );
    }
  }

  Future<SavedRecipeAcknowledgement> _ack(
    SavedRecipeIntent intent,
    Object? raw,
  ) async {
    final cafe = _session.workspace.cafeId;
    final ack = SavedRecipeAcknowledgement.parse(
      raw,
      cafeId: cafe,
      operation: intent.operation,
    );
    final requestHash = await journal!.sha256(
      jsonEncode([
        'velora.saved-recipe.request.v1',
        _session.projectId,
        _session.uid,
        cafe,
        intent.request['idempotencyKey'],
      ]),
    );
    final r = intent.request;
    final payload = <Object?>[
      intent.operation,
      cafe,
      r['expectedMembershipGeneration'],
    ];
    if (intent is SavedRecipeSaveIntent) {
      final recipe = SavedRecipeContent.parse(r['recipe']);
      final (id, digest) = await _contentIdentity(recipe);
      if (ack.data['recipeId'] != 'recipe_$id' ||
          ack.data['contentDigest'] != digest) {
        throw const FormatException();
      }
      final attribution = SavedRecipeAttribution.parse(r['attribution']);
      payload.addAll([
        digest,
        attribution.kind,
        attribution.provider,
        attribution.ticketId,
      ]);
    } else {
      payload.addAll([r['recipeId'], r['expectedVersion'], r['action']]);
    }
    final payloadHash = await journal!.sha256(
      jsonEncode(['velora.saved-recipe.payload.v1', payload]),
    );
    if (ack.data['requestHash'] != requestHash ||
        ack.data['payloadHash'] != payloadHash ||
        (intent.operation == 'lifecycle' &&
            (ack.data['recipeId'] != intent.request['recipeId'] ||
                ack.version != (intent.request['expectedVersion'] as int) + 1 ||
                ack.data['isArchived'] !=
                    (intent.request['action'] == 'archive')))) {
      throw const FormatException();
    }
    return ack;
  }

  Future<void> _clear(String hash) => journal!.engine.transaction((tx) async {
    final head = await tx.read(_slot);
    if (head == null || head == _cleared) return;
    final meta = _head(head);
    if (meta.hash == hash) {
      for (var i = 0; i < meta.parts; i++) {
        await tx.put('$_slot/$i', _cleared);
      }
      await tx.put(_slot, _cleared);
    }
  });

  /// Returns true while an original request still lacks a committed receipt.
  Future<bool> recoverPending() async {
    if (!canMutate) return false;
    _check();
    final pending = await journal!.engine.transaction((tx) async {
      final head = await tx.read(_slot);
      if (head == null || head == _cleared) return null;
      final meta = _head(head);
      final pieces = StringBuffer();
      for (var i = 0; i < meta.parts; i++) {
        final raw = await tx.read('$_slot/$i') as String;
        final chunk = SavedRecipeValidation.fields(jsonDecode(raw), ['data']);
        pieces.write(chunk['data'] as String);
      }
      return (meta.hash, utf8.decode(base64Url.decode(pieces.toString())));
    });
    _check();
    if (pending == null) return false;
    if (await journal!.sha256(pending.$2) != pending.$1) {
      throw const FormatException();
    }
    final data = jsonDecode(pending.$2);
    final intent = SavedRecipeIntent.fromEnvelope(data);
    final observed = await reconcile(intent);
    if (!observed.committed) return true;
    await _ack(intent, observed.result!.data);
    _check();
    await _clear(pending.$1);
    _check();
    return false;
  }

  Future<SavedRecipeReconciliation> reconcile(
    SavedRecipeIntent originalIntent,
  ) async {
    _requirePolicy(AndroidPilotCapability.reconciliation, observation: true);
    try {
      _check();
    } on SavedRecipeException {
      throw const SavedRecipeException(
        SavedRecipeFailure.session,
        outcomeUnknown: true,
      );
    }
    if (originalIntent.request['expectedCafeId'] != _session.workspace.cafeId ||
        originalIntent.request['expectedMembershipGeneration'] !=
            _session.workspace.membershipGeneration) {
      throw const SavedRecipeException(
        SavedRecipeFailure.stale,
        outcomeUnknown: true,
      );
    }
    final request = Map<String, Object?>.unmodifiable({
      'operation': originalIntent.operation,
      'request': originalIntent.request,
    });
    return _perform(
      () => observationPort.reconcile(_session, request),
      (raw) => SavedRecipeReconciliation.parse(raw, originalIntent),
      observation: true,
    );
  }

  Future<void> dispose() async {
    _invalidate();
    try {
      await _subscription?.cancel().timeout(timeout);
    } finally {
      unawaited(_changes.close());
    }
  }
}

class SavedRecipePilotPolicyException extends SavedRecipeException {
  const SavedRecipePilotPolicyException({bool outcomeUnknown = false})
    : super(SavedRecipeFailure.permission, outcomeUnknown: outcomeUnknown);
}
