import 'android_pilot_policy.dart';
import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../logic/inventory_quantity_codec.dart';
import 'secure_ai_service.dart';
import 'workspace_session.dart';
import 'workspace_inventory_https_transport.dart' show HttpsWorkspaceInventory;

/// Trusted composition context, never server authority. Revision advances on
/// every identity/workspace transition, including sign-out/back to the same UID.
class SecureAiHttpsSession {
  final String uid, projectId;
  final int revision;
  final bool emailVerified;
  final WorkspaceSession workspace;
  const SecureAiHttpsSession({
    required this.uid,
    required this.projectId,
    required this.revision,
    required this.emailVerified,
    required this.workspace,
  });
  bool matches(SecureAiHttpsSession? other) =>
      other != null &&
      uid == other.uid &&
      projectId == other.projectId &&
      revision == other.revision &&
      emailVerified == other.emailVerified &&
      identical(workspace, other.workspace);
}

/// Existing service consumes code/reason; the explicit uncertainty flag remains
/// available to later qualified recovery wiring without exposing raw responses.
class SecureAiHttpsException extends SecureAiTransportException {
  final bool outcomeUnknown;
  const SecureAiHttpsException(
    super.code, {
    super.reason,
    required this.outcomeUnknown,
  });
  @override
  String toString() => 'Secure AI HTTPS unavailable: $code';
}

SecureAiHttpsException _error(
  String code, {
  bool unknown = false,
  String? reason,
}) => SecureAiHttpsException(
  code,
  outcomeUnknown: unknown,
  reason: unknown && code != 'provider-timeout' ? 'outcome-unknown' : reason,
);
bool _integer(Object? n) => n is int && n >= 0 && n <= 9007199254740991;
bool _id(Object? s) =>
    s is String &&
    s.isNotEmpty &&
    s.length <= 128 &&
    s.trim() == s &&
    !['.', '..'].contains(s) &&
    !RegExp(r'[/\\\x00-\x1f\x7f-\x9f]').hasMatch(s);
bool _nonce(Object? s) => s is String && RegExp(r'^[a-f0-9]{64}$').hasMatch(s);

class _Ticket {
  final SecureAiHttpsSession session;
  final int expiresAt, maxRecipes, authorityRevision;
  bool dispatched = false;
  final String? locale;
  _Ticket(this.session, this.expiresAt, this.maxRecipes, this.locale)
    : authorityRevision = session.workspace.authorityRevision;
}

class _Scope {
  final tickets = <String, _Ticket>{};
  bool busy = false, uncertain = false;
  final recoveryClock = Stopwatch();
  String? uncertainTicket;
  ({
    String id,
    String name,
    String? locale,
    SecureAiHttpsSession session,
    bool statusOnly,
  })?
  pendingMenu;
}

final _scopes = Expando<_Scope>('secure AI transport evidence');

/// Disabled-by-default transport. No Firebase SDK/default client,
/// provider URL/model selection, secrets, writes, quota maintenance or retries.
/// Caller owns a non-retrying client honoring followRedirects=false and retains
/// sessionScope across reconstruction. In-memory ticket bindings/unknown holds
/// are not durable recovery. Do not replace this scope to escape uncertainty.
/// Configure the containing service's timeout above completionBudget so this
/// adapter can classify uncertainty and finish bounded cleanup first.
class SecureAiHttpsTransport
    implements
        SecureAiTransport,
        SecureAiResultRecovery,
        SecureAiQuotaReader,
        SmartMenuTransport {
  final AndroidPilotPolicy pilotPolicy;
  bool get _policyAllowed =>
      pilotPolicy.state == AndroidPilotState.normal ||
      pilotPolicy.permits(AndroidPilotCapability.liveAi);
  final Uri endpoint;
  final String projectId;
  final http.Client client;
  final SecureAiHttpsSession? Function() currentSession;
  final Stream<SecureAiHttpsSession?> sessionChanges;
  final Future<String?> Function(SecureAiHttpsSession) idToken;
  final Object sessionScope;
  final int Function() now;
  final bool enabled, classifiedRecipes;
  final Duration timeout, cleanupTimeout;
  Duration get completionBudget => timeout + cleanupTimeout;
  @override
  bool get available => _policyAllowed && enabled;
  @override
  bool get isDemo => false;
  SecureAiHttpsTransport({
    required this.pilotPolicy,
    required this.endpoint,
    required this.projectId,
    required String endpointProjectId,
    required this.client,
    required this.currentSession,
    required this.sessionChanges,
    required this.idToken,
    required this.sessionScope,
    required this.now,
    this.enabled = false,
    this.classifiedRecipes = false,
    this.timeout = const Duration(seconds: 25),
    this.cleanupTimeout = const Duration(milliseconds: 100),
  }) {
    final real = projectId == HttpsWorkspaceInventory.realProject;
    if ((real
            ? endpoint.host != HttpsWorkspaceInventory.realHost
            : projectId != 'velora-spark-test' ||
                  endpoint.host == HttpsWorkspaceInventory.realHost) ||
        endpointProjectId != projectId ||
        endpoint.scheme != 'https' ||
        endpoint.port != 443 ||
        endpoint.userInfo.isNotEmpty ||
        endpoint.authority.contains('@') ||
        endpoint.hasQuery ||
        endpoint.hasFragment ||
        !['', '/'].contains(endpoint.path) ||
        endpoint.host.length > 253 ||
        !RegExp(
          r'^(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z](?:[a-z0-9-]{0,61}[a-z0-9])?$',
        ).hasMatch(endpoint.host) ||
        endpoint.host.endsWith('.localhost') ||
        timeout <= Duration.zero ||
        timeout > Duration(seconds: real ? 45 : 30) ||
        cleanupTimeout <= Duration.zero ||
        cleanupTimeout > const Duration(seconds: 5)) {
      throw _error('invalid-configuration');
    }
  }
  int _clock() {
    final time = now();
    if (!_integer(time)) throw _error('invalid-configuration');
    return time;
  }

  SecureAiHttpsSession _capture() {
    final s = currentSession();
    if (s == null ||
        s.projectId != projectId ||
        !_id(s.uid) ||
        !_integer(s.revision) ||
        s.uid != s.workspace.uid ||
        !s.workspace.isActive ||
        !_id(s.workspace.cafeId) ||
        !_id(s.workspace.ownerUid) ||
        !_integer(s.workspace.membershipGeneration) ||
        s.workspace.isOwner != (s.uid == s.workspace.ownerUid)) {
      throw _error('unauthenticated');
    }
    if (!s.emailVerified) {
      throw _error('unauthenticated', reason: 'email-unverified');
    }
    return s;
  }

  void _check(SecureAiHttpsSession s, bool unknown) {
    if (!s.workspace.isActive || !s.matches(currentSession())) {
      throw _error('aborted', unknown: unknown);
    }
  }

  @override
  bool get supportsSmartMenu =>
      available && projectId == HttpsWorkspaceInventory.realProject;

  @override
  String? pendingMenuName(WorkspaceSession workspace) {
    final pending = _scopes[sessionScope]?.pendingMenu;
    if (pending == null ||
        !identical(pending.session.workspace, workspace) ||
        !pending.session.matches(currentSession())) {
      return null;
    }
    return pending.name;
  }

  @override
  Future<SmartMenuSuggestion> matchMenu(
    WorkspaceSession workspace,
    String name, {
    String? locale,
  }) async {
    if (!supportsSmartMenu) throw _error('unavailable');
    final session = _capture();
    final revision = workspace.authorityRevision;
    if (!identical(session.workspace, workspace)) throw _error('aborted');
    if (name.isEmpty || name != name.trim() || name.length > 120) {
      throw _error('invalid-argument');
    }
    final state = _scopes[sessionScope] ??= _Scope();
    if (state.busy) {
      throw _error('resource-exhausted', reason: 'workspace-busy');
    }
    final pending = state.pendingMenu;
    final ticketLocale = pending == null ? locale : pending.locale;
    if (pending != null && !pending.session.matches(session)) {
      throw _error('aborted');
    }
    if (pending != null && pending.name != name) {
      throw _error('failed-precondition', unknown: true);
    }
    state.busy = true;
    var generationDispatched = false;
    Future<Map<String, dynamic>> request(
      String action, {
      String? id,
      bool allowIssued = false,
    }) async {
      if (workspace.authorityRevision != revision) throw _error('aborted');
      final raw = await _call(
        '/ai/smart-menu',
        {
          ...workspace.mutationData,
          'action': action,
          'menuName': name,
          'locale': ?ticketLocale,
          'ticketId': ?id,
          if (action == 'status' && allowIssued) 'resumeIssued': true,
        },
        session,
        onDispatch: () {
          if (action == 'generate') generationDispatched = true;
        },
      );
      if (workspace.authorityRevision != revision) throw _error('aborted');
      if (raw['schemaVersion'] != 1 ||
          raw['cafeId'] != workspace.cafeId ||
          raw['menuName'] != name) {
        throw const FormatException();
      }
      return raw;
    }

    Future<Map<String, dynamic>?> observeCompleted(String id) async {
      try {
        final observed = await request('status', id: id);
        return observed['status'] == 'completed' ? observed : null;
      } on SecureAiHttpsException {
        return null;
      } on FormatException {
        return null;
      }
    }

    Future<Map<String, dynamic>> generate(String id) async {
      try {
        final response = await request('generate', id: id);
        if (response.length == 4 && response['status'] == 'pending') {
          return await observeCompleted(id) ?? response;
        }
        return response;
      } on SecureAiHttpsException catch (failure) {
        if (!generationDispatched) rethrow;
        if (failure.code == 'unauthenticated') {
          state.pendingMenu = (
            id: id,
            name: name,
            locale: ticketLocale,
            session: session,
            statusOnly: true,
          );
          final recovered = await observeCompleted(id);
          if (recovered != null) return recovered;
          throw _error(failure.code, unknown: true);
        }
        if (failure.outcomeUnknown &&
            const {
              'unavailable',
              'deadline-exceeded',
              'data-loss',
              'provider-timeout',
            }.contains(failure.code)) {
          final recovered = await observeCompleted(id);
          if (recovered != null) return recovered;
        }
        rethrow;
      }
    }

    try {
      Map<String, dynamic> raw;
      if (pending == null) {
        final issued = await request('issue');
        if (issued.length == 4 && issued['status'] == 'insufficient-data') {
          throw _error('failed-precondition', reason: 'insufficient-data');
        }
        final id = issued['ticketId'];
        if (issued.length != 5 || issued['status'] != 'issued' || !_nonce(id)) {
          throw const FormatException();
        }
        state.pendingMenu = (
          id: id as String,
          name: name,
          locale: ticketLocale,
          session: session,
          statusOnly: false,
        );
        raw = await generate(id);
      } else {
        // A fresh, authenticated status read can follow a temporary authority
        // suspension in the same session. The in-flight response stays fenced.
        raw = await request(
          'status',
          id: pending.id,
          allowIssued: !pending.statusOnly,
        );
        if (!pending.statusOnly &&
            raw.length == 4 &&
            raw['status'] == 'issued') {
          // Admission atomically grants dispatch to at most one caller.
          raw = await generate(pending.id);
        }
      }
      if (raw.length == 4 && raw['status'] == 'pending') {
        throw _error('unavailable', unknown: true);
      }
      if (raw.length == 4 &&
          (raw['status'] == 'unavailable' ||
              pending == null && raw['status'] == 'insufficient-data')) {
        state.pendingMenu = null;
        throw _error('failed-precondition', reason: raw['status'] as String);
      }
      final result = raw['result'];
      if (raw.length != 5 ||
          raw['status'] != 'completed' ||
          result is! Map<String, dynamic> ||
          result.length != 6 ||
          result['schemaVersion'] != 1 ||
          result['provider'] != 'groq' ||
          result['cafeId'] != workspace.cafeId ||
          result['menuName'] != name) {
        throw const FormatException();
      }
      final ingredients = result['ingredients'];
      final missingRows = result['missingIngredients'];
      if (ingredients is! List ||
          missingRows is! List ||
          ingredients.length + missingRows.length < 1 ||
          ingredients.length + missingRows.length > 10) {
        throw const FormatException();
      }
      final ids = <String>{};
      final matched = <SecureAiIngredient>[];
      for (final row in ingredients) {
        if (row is! Map<String, dynamic> ||
            row.length != 3 ||
            !_id(row['itemId']) ||
            !ids.add(row['itemId'] as String) ||
            row['quantity'] is! num ||
            row['unit'] is! String) {
          throw const FormatException();
        }
        final quantity = (row['quantity'] as num).toDouble();
        final ingredient = SecureAiIngredient(
          row['itemId'] as String,
          quantity,
          row['unit'] as String,
        );
        InventoryQuantityCodec.recipeRequirementBase(
          ingredient.quantityLabel,
          ingredient.unit,
          20,
        );
        matched.add(ingredient);
      }
      final names = <String>{};
      final missing = <({String name, num quantity, String unit})>[];
      for (final row in missingRows) {
        if (row is! Map<String, dynamic> ||
            row.length != 3 ||
            row['name'] is! String ||
            row['quantity'] is! num ||
            row['unit'] is! String) {
          throw const FormatException();
        }
        final name = row['name'] as String;
        final quantity = row['quantity'] as num;
        final unit = row['unit'] as String;
        if (name.isEmpty ||
            name != name.trim() ||
            name.length > 120 ||
            !names.add(name.toLowerCase().replaceAll(RegExp(r'\s+'), ' '))) {
          throw const FormatException();
        }
        InventoryQuantityCodec.recipeRequirementBase(
          quantity is double && quantity == quantity.truncateToDouble()
              ? quantity.toInt().toString()
              : quantity.toString(),
          unit,
          20,
        );
        missing.add((name: name, quantity: quantity, unit: unit));
      }
      state.pendingMenu = null;
      return (
        ingredients: List<SecureAiIngredient>.unmodifiable(matched),
        missingIngredients:
            List<({String name, num quantity, String unit})>.unmodifiable(
              missing,
            ),
      );
    } on SecureAiHttpsException catch (error) {
      if (generationDispatched &&
          !error.outcomeUnknown &&
          error.code != 'already-exists' &&
          error.code != 'aborted' &&
          error.code != 'workspace-busy' &&
          error.reason != 'workspace-busy') {
        state.pendingMenu = null;
      }
      if (state.pendingMenu != null && !error.outcomeUnknown) {
        throw _error(error.code, unknown: true);
      }
      rethrow;
    } on FormatException {
      throw _error('data-loss', unknown: state.pendingMenu != null);
    } finally {
      state.busy = false;
    }
  }

  @override
  Future<SecureAiDailyQuota?> readDailyQuota(WorkspaceSession session) async {
    if (!available || projectId != HttpsWorkspaceInventory.realProject) {
      return null;
    }
    final captured = _capture();
    if (!identical(captured.workspace, session)) throw _error('aborted');
    final raw = await _call(
      '/ai/quota',
      session.mutationData,
      captured,
      onDispatch: () {},
    );
    final limit = raw['dailyLimit'];
    final remaining = raw['remaining'];
    final resetAt = raw['resetAt'];
    if (raw['schemaVersion'] != 1 ||
        limit is! int ||
        limit <= 0 ||
        remaining is! int ||
        remaining < 0 ||
        remaining > limit ||
        (resetAt != null &&
            (resetAt is! int || resetAt < 0 || resetAt > 8640000000000000))) {
      throw _error('data-loss');
    }
    return (
      dailyLimit: limit,
      remaining: remaining,
      resetAt: resetAt is int
          ? DateTime.fromMillisecondsSinceEpoch(resetAt, isUtc: true)
          : null,
    );
  }

  @override
  Future<SecureAiResult?> recoverPending(
    WorkspaceSession session,
    int maxRecipes, {
    String? locale,
  }) async {
    if (!available || projectId != HttpsWorkspaceInventory.realProject) {
      return null;
    }
    final state = _scopes[sessionScope];
    final id = state?.uncertainTicket;
    if (state == null || id == null || !state.uncertain) return null;
    if (state.busy) {
      throw _error('resource-exhausted', reason: 'workspace-busy');
    }
    // The server owns receipt expiry. A status lookup never resends generation.
    final s = _capture(), ticket = state.tickets[id];
    if (!identical(s.workspace, session) ||
        ticket == null ||
        !ticket.session.matches(s) ||
        ticket.authorityRevision != session.authorityRevision) {
      throw _error('aborted');
    }
    if (ticket.locale != locale) {
      throw _error('failed-precondition', reason: 'outcome-unknown');
    }
    state.busy = true;
    try {
      final raw = await _call(
        '/ai/status',
        {
          'ticketId': id,
          'expectedCafeId': session.cafeId,
          'expectedMembershipGeneration': session.membershipGeneration,
          'maxRecipes': ticket.maxRecipes,
          if (ticket.locale != null) 'locale': ticket.locale!,
        },
        s,
        onDispatch: () {},
      );
      _check(s, false);
      SecureAiResult? result;
      if (raw.length != 1 || raw['status'] != 'unavailable') {
        if (raw.length == 1 && raw['status'] == 'pending') {
          throw _error('unavailable', unknown: true);
        }
        validateSecureAiResponseBytes(raw);
        result = SecureAiResult.parse(
          raw,
          id,
          ticket.maxRecipes,
          isDemo: false,
        );
      }
      state.uncertain = false;
      state.uncertainTicket = null;
      state.tickets.remove(id);
      state.recoveryClock
        ..stop()
        ..reset();
      if (result == null) throw _error('unavailable');
      return result;
    } on SecureAiHttpsException catch (e) {
      if (!state.uncertain ||
          [
            'aborted',
            'unauthenticated',
            'permission-denied',
          ].contains(e.code)) {
        rethrow;
      }
      throw _error('unavailable', unknown: true);
    } catch (_) {
      throw _error('unavailable', unknown: true);
    } finally {
      state.busy = false;
    }
  }

  @override
  Future<Object?> call(Map<String, Object> input) async {
    if (!_policyAllowed) throw _error('pilot-policy-denied');
    if (!enabled) throw const SecureAiException(SecureAiFailure.unavailable);
    final state = _scopes[sessionScope] ??= _Scope();
    var owned = false, dispatched = false, validating = false;
    try {
      if (state.uncertain) {
        final canRecover =
            projectId == HttpsWorkspaceInventory.realProject &&
            input['operation'] == 'issue' &&
            !state.busy &&
            state.recoveryClock.elapsed >= const Duration(seconds: 180);

        if (!canRecover) {
          throw _error('unavailable', unknown: true);
        }

        // A fresh manual issue only. Never replay an old generation.
        state.tickets.clear();
        state.uncertainTicket = null;
        state.uncertain = false;
        state.recoveryClock.stop();
        state.recoveryClock.reset();
      }
      if (state.busy) {
        throw _error('resource-exhausted', reason: 'workspace-busy');
      }
      final s = _capture(), operation = input['operation'];
      if (!['issue', 'generate'].contains(operation)) {
        throw _error('invalid-argument');
      }
      final allowed = [
        'operation',
        'expectedCafeId',
        'expectedMembershipGeneration',
        'maxRecipes',
        'locale',
        if (operation == 'generate') 'ticketId',
      ];
      final locale = input['locale'];
      if (!input.keys.every(allowed.contains) ||
          (locale != null && locale != 'en' && locale != 'ms') ||
          !_id(input['expectedCafeId']) ||
          !_integer(input['expectedMembershipGeneration']) ||
          (input.containsKey('maxRecipes') &&
              (input['maxRecipes'] is! int ||
                  (input['maxRecipes'] as int) < 1 ||
                  (input['maxRecipes'] as int) > 3)) ||
          (operation == 'generate' && !_nonce(input['ticketId']))) {
        throw _error('invalid-argument');
      }
      if (input['expectedCafeId'] != s.workspace.cafeId ||
          input['expectedMembershipGeneration'] !=
              s.workspace.membershipGeneration) {
        throw _error('aborted');
      }
      final maxRecipes = input['maxRecipes'] as int? ?? 1;
      // Digest is canonical server-owned data. Bind the exact public parameters;
      // never send a client digest, fence, lease, provider or inventory snapshot.
      final body = <String, Object>{
        for (final entry in input.entries)
          if (entry.key != 'operation') entry.key: entry.value,
      };
      if (secureAiJsonBytes(body) > 2048) throw _error('invalid-argument');
      _Ticket? ticket;
      if (operation == 'generate') {
        ticket = state.tickets[body['ticketId']];
        if (ticket == null) throw _error('failed-precondition');
        if (!ticket.session.matches(s) ||
            ticket.authorityRevision != s.workspace.authorityRevision) {
          throw _error('aborted');
        }
        if (ticket.maxRecipes != maxRecipes || ticket.locale != locale) {
          throw _error('failed-precondition');
        }
        if (_clock() >= ticket.expiresAt) {
          throw _error('failed-precondition', reason: 'ticket-expired');
        }
        if (ticket.dispatched) {
          throw _error('already-exists', reason: 'ticket-replayed');
        }
      } else {
        final now = _clock();
        state.tickets.removeWhere((_, ticket) => now >= ticket.expiresAt);
        if (state.tickets.length >= 1024) throw _error('resource-exhausted');
      }
      state.busy = true;
      owned = true;
      final result = await _call(
        '/ai/$operation',
        body,
        s,
        onDispatch: () {
          dispatched = true;
          // A generation ticket is a one-shot dispatch capability. No client
          // resend is authorized by timeout, malformed output or a later error.
          ticket?.dispatched = true;
        },
      );
      validating = true;
      validateSecureAiResponseBytes(result);
      if (operation == 'issue') {
        if (result.length != 3 ||
            result['schemaVersion'] != 2 ||
            !_nonce(result['ticketId']) ||
            !_integer(result['expiresAt']) ||
            (result['expiresAt'] as int) <= _clock() ||
            state.tickets.containsKey(result['ticketId'])) {
          throw const FormatException();
        }
        _check(s, true);
        state.tickets[result['ticketId'] as String] = _Ticket(
          s,
          result['expiresAt'] as int,
          maxRecipes,
          locale as String?,
        );
      } else {
        SecureAiResult.parse(
          result,
          body['ticketId'] as String,
          maxRecipes,
          isDemo: false,
        );
        _check(s, true);
      }
      return result;
    } catch (e) {
      final unknown =
          state.uncertain ||
          validating ||
          (e is SecureAiHttpsException ? e.outcomeUnknown : dispatched);
      final replayRecovery =
          projectId == HttpsWorkspaceInventory.realProject &&
          owned &&
          dispatched &&
          input['operation'] == 'generate' &&
          e is SecureAiHttpsException &&
          e.code == 'already-exists';
      if (owned && (unknown || replayRecovery)) {
        state.uncertain = true;
        if (input['operation'] == 'generate' && dispatched) {
          state.uncertainTicket = input['ticketId'] as String;
        }
        state.recoveryClock
          ..reset()
          ..start();
      }
      if (e is SecureAiHttpsException) {
        throw _error(e.code, unknown: unknown, reason: e.reason);
      }
      throw _error(
        e is FormatException || e is SecureAiException
            ? 'data-loss'
            : 'unavailable',
        unknown: unknown,
        reason: !unknown && (e is FormatException || e is SecureAiException)
            ? 'invalid-response'
            : null,
      );
    } finally {
      if (owned) state.busy = false;
    }
  }

  Future<Map<String, dynamic>> _call(
    String path,
    Map<String, Object> data,
    SecureAiHttpsSession s, {
    required void Function() onDispatch,
  }) async {
    final authorityRevision = s.workspace.authorityRevision;
    var active = true, changed = false, sent = false;
    StreamSubscription<SecureAiHttpsSession?>? identities;
    StreamSubscription<List<int>>? reader;
    SecureAiHttpsException? failure;
    Map<String, dynamic>? result;
    void check() {
      if (!active ||
          changed ||
          s.workspace.authorityRevision != authorityRevision) {
        throw _error('aborted', unknown: sent);
      }
      _check(s, sent);
    }

    Future<Map<String, dynamic>> perform() async {
      identities = sessionChanges.listen(
        (value) {
          if (!s.matches(value)) changed = true;
        },
        onError: (Object _) {
          changed = true;
        },
        onDone: () {
          changed = true;
        },
      );
      check();
      final token = await idToken(s);
      check();
      if (token == null ||
          !RegExp(r'^[A-Za-z0-9_.-]{1,8192}$').hasMatch(token)) {
        throw _error('unauthenticated');
      }
      final request = http.Request('POST', endpoint.resolve(path))
        ..followRedirects = false
        ..maxRedirects = 0
        ..headers.addAll({
          'authorization': 'Bearer $token',
          'content-type': 'application/json',
          if (classifiedRecipes &&
              data['maxRecipes'] == 1 &&
              (path == '/ai/generate' || path == '/ai/status'))
            'accept': 'application/vnd.velora.recipe-v2+json',
        })
        ..body = jsonEncode(data);
      check();
      sent = true;
      onDispatch();
      final response = await client.send(request);
      if (!active) {
        await Future<void>.sync(
          () => response.stream.listen(null, onError: (Object _) {}).cancel(),
        ).timeout(cleanupTimeout);
        check();
      }
      final bytes = <int>[], done = Completer<void>();
      unawaited(done.future.then<void>((_) {}, onError: (Object _) {}));
      reader = response.stream.listen(
        (chunk) {
          if (done.isCompleted) return;
          try {
            check();
            if (bytes.length + chunk.length > secureAiMaxResponseBytes) {
              throw const FormatException();
            }
            bytes.addAll(chunk);
          } catch (e, stack) {
            done.completeError(e, stack);
          }
        },
        onError: (Object e, StackTrace stack) {
          if (!done.isCompleted) done.completeError(e, stack);
        },
        onDone: () {
          if (!done.isCompleted) done.complete();
        },
      );
      if (response.statusCode >= 300 && response.statusCode < 400) {
        throw _error('unavailable', unknown: true);
      }
      if ((response.contentLength ?? 0) > secureAiMaxResponseBytes ||
          !RegExp(
            r'^application/json(?:\s*;\s*charset=utf-8)?$',
            caseSensitive: false,
          ).hasMatch(response.headers['content-type'] ?? '')) {
        throw const FormatException();
      }
      await done.future;
      check();
      final decoded = jsonDecode(utf8.decode(bytes));
      if (decoded is! Map<String, dynamic>) throw const FormatException();
      if (response.statusCode != 200) {
        const statuses = {
          'unauthenticated': 401,
          'permission-denied': 403,
          'invalid-argument': 400,
          'already-exists': 409,
          'failed-precondition': 409,
          'aborted': 409,
          'resource-exhausted': 429,
          'deadline-exceeded': 408,
          'too-large': 413,
        };
        final code = decoded['error'];
        if (projectId == HttpsWorkspaceInventory.realProject &&
            (path == '/ai/generate' ||
                path == '/ai/smart-menu' && data['action'] == 'generate') &&
            decoded.length == 1) {
          final reason = response.headers['x-velora-ai-failure'];
          if (response.statusCode == 422 && code == 'data-loss') {
            throw _error(
              'data-loss',
              reason: reason == 'recipe-validation-rejected'
                  ? reason
                  : 'invalid-response',
            );
          }
          if (response.statusCode == 424 && code == 'provider-rejected') {
            throw _error(
              'provider-rejected',
              reason: reason == 'provider-rate-limited' ? reason : null,
            );
          }
          if (response.statusCode == 504 && code == 'provider-timeout') {
            throw _error('provider-timeout', unknown: true);
          }
        }
        if (projectId == HttpsWorkspaceInventory.realProject &&
            response.statusCode == 429 &&
            code == 'resource-exhausted') {
          if (decoded.length == 1) throw _error(code, reason: 'workspace-busy');
          final reason = decoded['reason'];
          final aiReason = response.headers['x-velora-ai-failure'];
          if (decoded.length == 2 &&
              reason == 'workspace-busy' &&
              (path == '/ai/issue' || path == '/ai/generate') &&
              const {
                'provider-attempts-exhausted',
                'quota-transition',
              }.contains(aiReason)) {
            throw _error(code, reason: aiReason);
          }
          if (decoded.length == 2 &&
              reason is String &&
              const {
                'workspace-busy',
                'quota-exhausted',
                'inventory-capacity',
              }.contains(reason)) {
            throw _error(code, reason: reason);
          }
        }
        if (code is String &&
            statuses[code] == response.statusCode &&
            decoded.length == 1) {
          throw _error(
            code,
            reason: switch (code) {
              'already-exists' => 'ticket-replayed',
              'invalid-argument' || 'too-large' => 'invalid-request',
              'data-loss' => 'invalid-response',
              _ => null,
            },
          );
        }
        // HTTP supplies no granular quota/expiry/fencing reasons. Never infer
        // them from generic codes, raw text or arbitrary response properties.
        throw _error('unavailable', unknown: true);
      }
      return decoded;
    }

    try {
      result = await perform().timeout(timeout);
    } catch (e) {
      failure = e is SecureAiHttpsException
          ? e
          : _error(
              e is TimeoutException
                  ? 'deadline-exceeded'
                  : e is FormatException
                  ? 'data-loss'
                  : 'unavailable',
              unknown: sent,
            );
    }
    active = false;
    Future<bool> cancel(FutureOr<void> Function() action) => Future<void>.sync(
      action,
    ).then((_) => true, onError: (Object _) => false);
    var cleaned = false;
    try {
      cleaned = (await Future.wait([
        cancel(() => reader?.cancel()),
        cancel(() => identities?.cancel()),
      ]).timeout(cleanupTimeout)).every((ok) => ok);
    } catch (_) {
      /* bounded, sanitized cleanup */
    }
    if (failure == null) {
      if (!cleaned) {
        failure = _error('unavailable', unknown: sent);
      } else {
        active = true;
        try {
          check();
        } catch (_) {
          failure = _error('aborted', unknown: sent);
        }
        active = false;
      }
    }
    if (failure != null) throw failure;
    return result!;
  }
}
