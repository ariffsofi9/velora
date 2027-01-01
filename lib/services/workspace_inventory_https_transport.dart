import 'dart:developer' as velora_cook_now_diagnostic;
import 'android_pilot_policy.dart';
import '../repositories/firestore_inventory_mutations.dart';
import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'workspace_inventory_create_service.dart';
import 'workspace_inventory_update_service.dart';
import 'workspace_inventory_stock_service.dart';
import 'workspace_inventory_lifecycle_service.dart';
import 'workspace_session.dart';
import 'mutation_recovery_service.dart';
import 'platform_journal_store.dart';
import 'real_workspace_origin.dart';

/// Trusted composition snapshot, never a source of server authorization.
/// revision must advance on EVERY identity/workspace transition, including
/// sign-out/back to the same UID. workspace must be the stable verified episode.
class InventoryHttpsSession {
  final String uid, projectId;
  final int revision;
  final bool emailVerified;
  final WorkspaceSession workspace;
  const InventoryHttpsSession({
    required this.uid,
    required this.projectId,
    required this.revision,
    required this.emailVerified,
    required this.workspace,
  });
  bool matches(InventoryHttpsSession? other) =>
      other != null &&
      uid == other.uid &&
      projectId == other.projectId &&
      revision == other.revision &&
      emailVerified == other.emailVerified &&
      identical(workspace, other.workspace);
}

/// Safe public metadata. Raw dependency exceptions and response bodies are never
/// retained. Unknown means a mutation may have committed: do not auto-replay.
const bool veloraCookNowInAppDiagnostics = bool.fromEnvironment(
  'VELORA_COOK_NOW_IN_APP_DIAGNOSTICS',
);

final Expando<String> _veloraCookNowFailureDiagnostics = Expando<String>(
  'VELORA Cook Now diagnostics',
);

String? veloraCookNowFailureDiagnostic(InventoryHttpsFailure failure) {
  if (!veloraCookNowInAppDiagnostics) return null;
  return _veloraCookNowFailureDiagnostics[failure];
}

class InventoryHttpsFailure implements Exception {
  final String code;
  final bool outcomeUnknown;
  final String? reason;
  const InventoryHttpsFailure(
    this.code, {
    required this.outcomeUnknown,
    this.reason,
  });
  @override
  String toString() => 'Inventory HTTPS failure: $code';
}

class InventoryHttpsCreateException extends WorkspaceInventoryCreateException {
  final InventoryHttpsFailure transport;
  InventoryHttpsCreateException(super.failure, this.transport);
  bool get outcomeUnknown => transport.outcomeUnknown;
}

class InventoryHttpsUpdateException extends WorkspaceInventoryUpdateException {
  final InventoryHttpsFailure transport;
  InventoryHttpsUpdateException(super.failure, this.transport);
  bool get outcomeUnknown => transport.outcomeUnknown;
}

class InventoryHttpsStockException extends WorkspaceInventoryStockException {
  final InventoryHttpsFailure transport;
  InventoryHttpsStockException(super.failure, this.transport);
  bool get outcomeUnknown => transport.outcomeUnknown;
}

class InventoryHttpsLifecycleException
    extends WorkspaceInventoryLifecycleException {
  final InventoryHttpsFailure transport;
  InventoryHttpsLifecycleException(super.failure, this.transport);
  bool get outcomeUnknown => transport.outcomeUnknown;
}

final _httpsEpisodes = Expando<InventoryHttpsSession>(
  'inventory HTTPS episode',
);
const _maxSafeInteger = 9007199254740991;
bool _integer(Object? value, {int min = 0}) =>
    value is int && value >= min && value <= _maxSafeInteger;
bool _identifier(Object? value) =>
    value is String &&
    value.isNotEmpty &&
    value.length <= 128 &&
    !value.contains('/') &&
    !RegExp(r'[\x00-\x1f\x7f]').hasMatch(value);
Never _invalidResponse() =>
    throw const InventoryHttpsFailure('invalid-response', outcomeUnknown: true);

/// Compatibility name for the shared inventory transport. The default
/// constructor uses caller-owned HTTP with redirects and automatic retries
/// disabled. The firestore constructor uses an injected SDK repository.
/// Both paths share session checks, durable journals and explicit recovery.
enum CookNowQualification {
  deduct,
  observe,
  production,
  productionObserve;

  bool get syntheticOnly => this == deduct || this == observe;
  bool get canDeduct => this == deduct || this == production;
}

CookNowQualification? cookNowModeForClient({
  required String mode,
  required WorkspaceSession workspace,
  required bool android,
  required bool debug,
  required String browserOrigin,
}) => switch (mode) {
  'production' when android || browserOrigin == realWorkspaceOrigin =>
    CookNowQualification.production,
  'production-observe' when android || browserOrigin == realWorkspaceOrigin =>
    CookNowQualification.productionObserve,
  'deduct' || 'observe'
      when debug &&
          (android || browserOrigin == realWorkspaceLocalOrigin) &&
          isCookNowQualificationWorkspace(workspace) =>
    mode == 'deduct'
        ? CookNowQualification.deduct
        : CookNowQualification.observe,
  _ => null,
};

bool isCookNowQualificationWorkspace(WorkspaceSession workspace) {
  return workspace.cafeId == 'cook-now-20j-a' &&
      workspace.membershipGeneration == 1 &&
      (workspace.uid == 'cook-now-20j-owner-a' ||
          workspace.uid == 'cook-now-20j-staff-a');
}

typedef HttpsWorkspaceInventory = WorkspaceInventoryTransport;

class WorkspaceInventoryTransport
    implements
        WorkspaceInventoryCreator,
        WorkspaceInventoryUpdater,
        WorkspaceInventoryStockAdjuster,
        WorkspaceInventoryLifecycleManager {
  static const realProject = 'velora-73222';
  static const realHost = realWorkspaceHost;

  final AndroidPilotPolicy pilotPolicy;
  final Uri? endpoint;
  final FirestoreInventoryMutations? _firestore;
  final String projectId;
  final http.Client? client;
  final InventoryHttpsSession? Function() currentSession;
  final Stream<InventoryHttpsSession?> sessionChanges;
  final Future<String?> Function(InventoryHttpsSession)? idToken;
  final Duration timeout, cleanupTimeout;
  final int maxResponseBytes;
  final MutationRecoveryJournal? journal;
  final PlatformJournalStore? _guardedStore;
  final bool _enableIsolatedRecipeStockOut;
  final CookNowQualification? _recipeQualification;
  final Future<void> Function(WorkspaceSession)? _recipePreflight;
  bool get supportsRecipeStockOut =>
      _enableIsolatedRecipeStockOut || _recipeQualification?.canDeduct == true;
  bool get canPrepareAndSell =>
      _recipeQualification == CookNowQualification.production &&
      canAccessRecipeStockOut;

  bool get canAccessRecipeStockOut {
    final session = currentSession();
    return session != null &&
        session.emailVerified &&
        session.workspace.isActive &&
        (_recipeQualification?.syntheticOnly != true ||
            isCookNowQualificationWorkspace(session.workspace));
  }

  final _observing = <String, Future<Map<String, Object>?>>{};
  bool _recovering = false;
  bool get automaticallyConfirms => _firestore?.readOnly != null;
  bool get isGuarded => _guardedStore != null;
  Duration get completionBudget =>
      timeout +
      cleanupTimeout +
      (journal == null ? Duration.zero : journal!.timeout * 4 + cleanupTimeout);

  WorkspaceInventoryTransport({
    required this.pilotPolicy,
    required Uri this.endpoint,
    required this.projectId,
    required String endpointProjectId,
    required http.Client this.client,
    required this.currentSession,
    required this.sessionChanges,
    required Future<String?> Function(InventoryHttpsSession) this.idToken,
    this.timeout = const Duration(seconds: 15),
    this.cleanupTimeout = const Duration(milliseconds: 100),
    this.maxResponseBytes = 65536,
    MutationRecoveryJournal? journal,
    PlatformJournalStore? guardedStore,
    bool enableIsolatedRecipeStockOut = false,
    CookNowQualification? recipeQualification,
    Future<void> Function(WorkspaceSession)? recipePreflight,
  }) : _firestore = null,
       _enableIsolatedRecipeStockOut = enableIsolatedRecipeStockOut,
       _recipeQualification = recipeQualification,
       _recipePreflight = recipePreflight,
       _guardedStore = guardedStore,
       journal = guardedStore == null
           ? journal
           : MutationRecoveryJournal(
               guardedStore.guardedMutations,
               sha256: guardedStore.sha256,
               timeout: guardedStore.timeout,
             ) {
    final destination = endpoint!;
    if ((recipeQualification == CookNowQualification.production &&
            recipePreflight == null) ||
        (recipeQualification != null &&
            (projectId != realProject ||
                guardedStore == null ||
                destination.host != realHost)) ||
        (enableIsolatedRecipeStockOut &&
            (projectId != 'velora-spark-test' ||
                guardedStore == null ||
                destination.host == realHost)) ||
        (guardedStore != null &&
            (journal != null ||
                (projectId == realProject && destination.host != realHost))) ||
        !['velora-spark-test', 'velora-73222'].contains(projectId) ||
        endpointProjectId != projectId ||
        destination.scheme != 'https' ||
        destination.host.length > 253 ||
        !RegExp(
          r'^(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z](?:[a-z0-9-]{0,61}[a-z0-9])?$',
        ).hasMatch(destination.host) ||
        destination.authority.contains('@') ||
        destination.userInfo.isNotEmpty ||
        destination.hasQuery ||
        destination.hasFragment ||
        (destination.path != '' && destination.path != '/') ||
        destination.port != 443 ||
        destination.host.endsWith('.localhost') ||
        timeout <= Duration.zero ||
        timeout > const Duration(seconds: 30) ||
        cleanupTimeout <= Duration.zero ||
        cleanupTimeout > const Duration(seconds: 5) ||
        maxResponseBytes < 1 ||
        maxResponseBytes > 65536) {
      throw const InventoryHttpsFailure(
        'invalid-configuration',
        outcomeUnknown: false,
      );
    }
  }

  WorkspaceInventoryTransport.firestore({
    required this.pilotPolicy,
    required this.currentSession,
    required this.sessionChanges,
    required FirestoreInventoryMutations repository,
    required PlatformJournalStore guardedStore,
  }) : _firestore = repository,
       _enableIsolatedRecipeStockOut = false,
       _recipeQualification = null,
       _recipePreflight = null,
       _guardedStore = guardedStore,
       journal = MutationRecoveryJournal(
         guardedStore.guardedMutations,
         sha256: guardedStore.sha256,
         timeout: guardedStore.timeout,
       ),
       projectId = realProject,
       client = null,
       endpoint = null,
       idToken = null,
       timeout = const Duration(seconds: 30),
       cleanupTimeout = const Duration(milliseconds: 100),
       maxResponseBytes = 65536;

  void _requirePolicy({bool outcomeUnknown = false}) {
    if (pilotPolicy.state != AndroidPilotState.normal &&
        !pilotPolicy.permits(AndroidPilotCapability.inventoryMutations)) {
      throw InventoryHttpsFailure(
        'pilot-policy-denied',
        outcomeUnknown: outcomeUnknown,
      );
    }
  }

  /// Local discovery only. A displayed record still requires explicit
  /// reconciliation and fresh credentials before it can be observed.
  Future<List<PendingMutationOperation>> pendingInventory() async {
    _requirePolicy(outcomeUnknown: true);
    final store = _guardedStore;
    if (store == null) {
      throw const InventoryHttpsFailure(
        'recovery-unavailable',
        outcomeUnknown: true,
      );
    }
    StreamSubscription<InventoryHttpsSession?>? monitor;
    var changed = false;
    try {
      final session = currentSession();
      if (session == null ||
          session.projectId != projectId ||
          session.uid != session.workspace.uid ||
          !_identifier(session.uid) ||
          !_identifier(session.workspace.cafeId) ||
          !session.emailVerified ||
          session.revision < 0 ||
          !_integer(session.workspace.membershipGeneration) ||
          !session.workspace.isActive) {
        throw const InventoryHttpsFailure(
          'session-changed',
          outcomeUnknown: true,
        );
      }
      monitor = sessionChanges.listen(
        (value) {
          if (!session.matches(value)) changed = true;
        },
        onError: (Object _) => changed = true,
        onDone: () => changed = true,
      );
      final records = await store.pendingInventory(
        projectId,
        session.uid,
        cafeId: session.workspace.cafeId,
        membershipGeneration: session.workspace.membershipGeneration,
      );
      await monitor.cancel().timeout(cleanupTimeout);
      monitor = null;
      if (changed ||
          !session.matches(currentSession()) ||
          !session.workspace.isActive) {
        throw const InventoryHttpsFailure(
          'session-changed',
          outcomeUnknown: true,
        );
      }
      return records;
    } on InventoryHttpsFailure {
      rethrow;
    } catch (_) {
      throw const InventoryHttpsFailure(
        'recovery-unavailable',
        outcomeUnknown: true,
      );
    } finally {
      if (monitor != null) {
        try {
          await monitor.cancel().timeout(cleanupTimeout);
        } catch (_) {
          /* Bounded cleanup on failure. */
        }
      }
    }
  }

  Future<T> _call<T>(
    Object operation,
    String path,
    Map<String, Object> data,
    T Function(Map<String, dynamic>) parse, {
    bool Function()? observedSessionChanged,
  }) async {
    final observation = path == '/inventory/reconcile';
    if (_recipeQualification != null &&
        !(observation
            ? data['operation'] == 'recipe-stock-out'
            : path == '/inventory/recipe-stock-out' &&
                  supportsRecipeStockOut)) {
      throw InventoryHttpsFailure(
        'recovery-unavailable',
        outcomeUnknown: observation,
      );
    }
    var cookNowStage = 'session-validation';
    MutationDispatchPermit? permit;
    var journalFinalized = false;
    var dispatched = false, changed = false, active = true;
    StreamSubscription<InventoryHttpsSession?>? subscription;
    StreamSubscription<List<int>>? reader;
    InventoryHttpsSession? session;
    int? authorityRevision;
    T? result;
    InventoryHttpsFailure? failure;
    final diagnoseSession =
        veloraCookNowInAppDiagnostics && path == '/inventory/recipe-stock-out';
    final streamReasons = diagnoseSession ? <String>{} : null;

    List<String> mismatchReasons(
      InventoryHttpsSession captured,
      InventoryHttpsSession current,
    ) => [
      if (captured.revision != current.revision) 'session-revision-mismatch',
      if (!identical(captured.workspace, current.workspace))
        'workspace-identity-mismatch',
      if (captured.uid != current.uid) 'authentication-identity-mismatch',
      if (captured.projectId != current.projectId)
        'authentication-project-mismatch',
      if (captured.emailVerified != current.emailVerified)
        'verification-state-mismatch',
    ];

    void recordDiagnostic(
      InventoryHttpsFailure error,
      String safeCode, [
      Set<String> reasons = const {},
    ]) {
      if (!diagnoseSession) return;
      _veloraCookNowFailureDiagnostics[error] ??=
          'Stage: $cookNowStage\n'
          'Code: $safeCode\n'
          'Dispatched: $dispatched\n'
          'Outcome unknown: ${error.outcomeUnknown}'
          '${reasons.isEmpty ? '' : '\nSession reasons: ${reasons.join(', ')}'}';
    }

    void check() {
      final captured = session;
      final streamInvalidated = changed;
      var lookupFailed = false;
      InventoryHttpsSession? current;
      try {
        current = currentSession();
      } catch (_) {
        lookupFailed = true;
        changed = true;
      }
      if (!active ||
          changed ||
          observedSessionChanged?.call() == true ||
          captured == null ||
          captured.workspace.authorityRevision != authorityRevision ||
          !captured.matches(current) ||
          !captured.workspace.isActive) {
        final error = InventoryHttpsFailure(
          'session-changed',
          outcomeUnknown: dispatched,
        );
        if (diagnoseSession) {
          recordDiagnostic(error, 'session-changed', {
            if (!active) 'operation-inactive',
            if (streamInvalidated) 'session-stream-invalidated',
            ...?streamReasons,
            if (lookupFailed) 'current-session-lookup-failed',
            if (current == null) 'current-session-unavailable',
            if (captured == null) 'captured-session-unavailable',
            if (captured != null) ...[
              if (captured.workspace.authorityRevision !=
                  authorityRevision) ...[
                'authority-revision-changed',
                if (captured.workspace.lastAuthoritySuspensionOrigin
                    case final origin?)
                  'suspension-origin=${origin.name}',
              ],
              if (!captured.workspace.isActive)
                captured.workspace.limitedOffline
                    ? 'workspace-authority-suspended'
                    : 'workspace-inactive',
              if (current != null) ...mismatchReasons(captured, current),
            ],
          });
        }
        throw error;
      }
    }

    Future<void> awaitServerAuthority() async {
      while (true) {
        final pending = session!.workspace.matchingCacheVerification;
        if (pending == null) return;
        await pending;
        check();
      }
    }

    Future<T> perform() async {
      final current = currentSession();
      if (current == null ||
          (_recipeQualification?.syntheticOnly == true &&
              !isCookNowQualificationWorkspace(current.workspace)) ||
          current.uid.isEmpty ||
          current.uid != current.workspace.uid ||
          current.projectId != projectId ||
          !current.emailVerified ||
          current.revision < 0 ||
          (isGuarded &&
              (!_identifier(current.uid) ||
                  !_identifier(current.workspace.cafeId) ||
                  !_integer(current.workspace.membershipGeneration)))) {
        throw const InventoryHttpsFailure(
          'unauthenticated',
          outcomeUnknown: false,
        );
      }
      try {
        captureMutationSession(operation, current.workspace);
      } catch (_) {
        throw const InventoryHttpsFailure(
          'session-changed',
          outcomeUnknown: false,
        );
      }
      authorityRevision = current.workspace.authorityRevision;
      session = _httpsEpisodes[operation] ?? current;
      if (!session!.matches(current)) {
        throw const InventoryHttpsFailure(
          'session-changed',
          outcomeUnknown: false,
        );
      }
      _httpsEpisodes[operation] = session;
      if (observedSessionChanged == null) {
        subscription = sessionChanges.listen(
          (value) {
            final captured = session!;
            if (!captured.matches(value)) {
              changed = true;
              if (streamReasons != null && value != null) {
                streamReasons.addAll(mismatchReasons(captured, value));
              }
            }
          },
          onError: (Object _) {
            changed = true;
          },
          onDone: () {
            changed = true;
          },
        );
      }
      check();
      cookNowStage = 'payload-validation';
      final payload = observation
          ? data
          : {...data, ...session!.workspace.mutationData};
      final body = jsonEncode(payload);
      if (utf8.encode(body).length > (observation ? 4160 : 4096)) {
        throw const InventoryHttpsFailure(
          'invalid-argument',
          outcomeUnknown: false,
        );
      }
      final sdk = _firestore;
      if (sdk == null &&
          !_enableIsolatedRecipeStockOut &&
          _recipeQualification == null &&
          observation &&
          data['operation'] == 'recipe-stock-out') {
        throw const InventoryHttpsFailure(
          'recovery-unavailable',
          outcomeUnknown: true,
        );
      }
      http.Request? request;
      final preflight =
          sdk?.checkServer ??
          (path == '/inventory/recipe-stock-out' ? _recipePreflight : null);
      cookNowStage = 'server-preflight';
      if (preflight != null) {
        try {
          await preflight(session!.workspace);
        } on DirectInventoryFailure catch (error) {
          throw InventoryHttpsFailure(
            error.code,
            outcomeUnknown: false,
            reason: error.reason,
          );
        }
        check();
      }
      if (sdk == null) {
        cookNowStage = 'authentication';
        final token = await idToken!(session!);
        check();
        if (token == null ||
            !RegExp(r'^[A-Za-z0-9_.-]{1,8192}$').hasMatch(token)) {
          throw const InventoryHttpsFailure(
            'unauthenticated',
            outcomeUnknown: false,
          );
        }
        request = http.Request('POST', endpoint!.resolve(path))
          ..followRedirects = false
          ..maxRedirects = 0
          ..headers.addAll({
            'authorization': 'Bearer $token',
            'content-type': 'application/json',
          })
          ..body = body;
        check();
      }
      if (!observation && journal != null) {
        cookNowStage = 'journal-prepare';
        permit = await journal!.prepare(
          projectId: projectId,
          uid: session!.uid,
          operation: path.substring('/inventory/'.length),
          request: payload,
        );
        check();
        if (session!.workspace.matchingCacheVerification != null) {
          await awaitServerAuthority();
          check();
        }
        cookNowStage = 'journal-dispatch-marker';
        await journal!.markDispatched(permit!);
        check();
      }
      if (!observation &&
          session!.workspace.matchingCacheVerification != null) {
        await awaitServerAuthority();
        check();
      }
      cookNowStage = 'dispatch';
      dispatched = true;
      Map<String, dynamic> decoded;
      if (sdk != null) {
        try {
          decoded = await sdk.execute(
            observation
                ? data['operation'] as String
                : path.substring('/inventory/'.length),
            observation
                ? Map<String, Object>.from(data['request'] as Map)
                : payload,
            session!.workspace,
            check,
            observe: observation,
          );
          check();
        } on DirectInventoryFailure catch (failure) {
          throw InventoryHttpsFailure(
            failure.code,
            outcomeUnknown: failure.uncertain,
            reason: failure.reason,
          );
        }
      } else {
        final response = await client!.send(request!);
        cookNowStage = 'response-validation';
        if (!active) {
          // An arbitrary injected client may finish after timeout. Consume no late
          // result; attempt bounded cancellation without closing the shared client.
          await Future<void>.sync(
            () => response.stream.listen(null, onError: (Object _) {}).cancel(),
          ).timeout(cleanupTimeout);
          check();
        }
        final bytes = <int>[];
        final done = Completer<void>();
        unawaited(done.future.then<void>((_) {}, onError: (Object _) {}));
        reader = response.stream.listen(
          (chunk) {
            if (done.isCompleted) return;
            try {
              check();
              if (bytes.length + chunk.length > maxResponseBytes) {
                _invalidResponse();
              }
              bytes.addAll(chunk);
            } catch (error, stack) {
              done.completeError(error, stack);
            }
          },
          onError: (Object error, StackTrace stack) {
            if (!done.isCompleted) done.completeError(error, stack);
          },
          onDone: () {
            if (!done.isCompleted) done.complete();
          },
        );
        check();
        if (response.statusCode >= 300 && response.statusCode < 400) {
          throw const InventoryHttpsFailure(
            'redirect-rejected',
            outcomeUnknown: true,
          );
        }
        if ((response.contentLength ?? 0) > maxResponseBytes ||
            !RegExp(
              r'^application/json(?:\s*;\s*charset=utf-8)?$',
              caseSensitive: false,
            ).hasMatch(response.headers['content-type'] ?? '')) {
          _invalidResponse();
        }
        await done.future;
        check();
        try {
          final value = jsonDecode(utf8.decode(bytes));
          if (value is! Map<String, dynamic>) _invalidResponse();
          decoded = value;
        } catch (_) {
          _invalidResponse();
        }
        if (response.statusCode != 200) {
          const statuses = {
            'unauthenticated': 401,
            'permission-denied': 403,
            'invalid-argument': 400,
            'already-exists': 409,
            'aborted': 409,
            'failed-precondition': 409,
            'out-of-range': 409,
            'resource-exhausted': 429,
            'not-found': 404,
            'deadline-exceeded': 408,
            'too-large': 413,
            'method-not-allowed': 405,
          };
          final code = decoded['error'];
          final reason = decoded['reason'];
          final stockReason =
              (path == '/inventory/adjust-stock' ||
                  path == '/inventory/recipe-stock-out') &&
              code == 'failed-precondition' &&
              reason == 'insufficient-stock';
          if (code is String &&
              statuses[code] == response.statusCode &&
              decoded.keys.every(
                (key) => key == 'error' || (key == 'reason' && stockReason),
              )) {
            throw InventoryHttpsFailure(
              code,
              outcomeUnknown: false,
              reason: stockReason ? 'insufficient-stock' : null,
            );
          }
          throw const InventoryHttpsFailure(
            'unavailable',
            outcomeUnknown: true,
          );
        }
      }
      if ((!observation && decoded['cafeId'] != session!.workspace.cafeId) ||
          decoded.containsKey('error') ||
          decoded.containsKey('outcomeUnknown')) {
        _invalidResponse();
      }
      cookNowStage = 'acknowledgement-validation';
      final parsed = parse(decoded);
      if (!observation && permit != null) {
        final acknowledgement = validateMutationAcknowledgement(
          path.substring('/inventory/'.length),
          payload,
          decoded,
        );
        journalFinalized = true;
        cookNowStage = 'journal-finalization';
        await journal!.finish(permit!, result: acknowledgement);
        check();
      }
      return parsed;
    }

    try {
      result = await perform().timeout(timeout);
    } on InventoryOperationPending {
      failure = const InventoryHttpsFailure(
        'inventory-operation-pending',
        outcomeUnknown: false,
      );
    } catch (error) {
      failure = error is InventoryHttpsFailure
          ? error
          : InventoryHttpsFailure(
              error is TimeoutException ? 'deadline-exceeded' : 'unavailable',
              outcomeUnknown:
                  dispatched ||
                  (error is MutationRecoveryFailure && error.outcomeUnknown),
            );
    }
    active = false;
    Future<bool> cancel(FutureOr<void> Function() action) => Future<void>.sync(
      action,
    ).then((_) => true, onError: (Object _) => false);
    // Start independently: a throwing/stalled cancellation cannot hide the other.
    final cleanup = [
      cancel(() => reader?.cancel()),
      cancel(() => subscription?.cancel()),
    ];
    var cleaned = false;
    try {
      cleaned = (await Future.wait(
        cleanup,
      ).timeout(cleanupTimeout)).every((ok) => ok);
    } catch (_) {
      /* every individual future already has an error observer */
    }
    if (failure != null) {
      if (path == '/inventory/recipe-stock-out') {
        final code = failure.code;
        final safeCode =
            const {
              'invalid-argument',
              'unauthenticated',
              'permission-denied',
              'failed-precondition',
              'session-changed',
              'inventory-operation-pending',
              'deadline-exceeded',
              'unavailable',
              'journal-unavailable',
              'recovery-unavailable',
              'pilot-policy-denied',
              'invalid-response',
              'already-exists',
              'aborted',
              'not-found',
              'out-of-range',
              'too-large',
              'cleanup-failed',
            }.contains(code)
            ? code
            : 'other';
        recordDiagnostic(failure, safeCode);

        velora_cook_now_diagnostic.log(
          'stage=$cookNowStage '
          'code=$safeCode '
          'dispatched=$dispatched '
          'outcomeUnknown=${failure.outcomeUnknown}',
          name: 'VELORA.CookNow',
        );
      }
      if (permit != null && !journalFinalized) {
        try {
          await journal!.finish(permit!, uncertain: failure.outcomeUnknown);
        } catch (_) {
          throw const InventoryHttpsFailure(
            'journal-unavailable',
            outcomeUnknown: true,
          );
        }
      }
      final captured = session;
      final guardedSaveConfirmation =
          isGuarded &&
          journal != null &&
          (path == '/inventory/create' || path == '/inventory/update');
      if (!observation &&
          permit != null &&
          failure.outcomeUnknown &&
          cleaned &&
          (automaticallyConfirms || guardedSaveConfirmation) &&
          captured != null &&
          captured.matches(currentSession())) {
        final recovered = await confirmOperation(
          path.substring('/inventory/'.length),
          data['idempotencyKey'] as String,
          allowGuardedObservation: guardedSaveConfirmation,
        );
        if (recovered != null &&
            captured.matches(currentSession()) &&
            captured.workspace.authorityRevision == authorityRevision) {
          return parse(Map<String, dynamic>.from(recovered));
        }
      }
      throw failure;
    }
    if (!cleaned) {
      throw InventoryHttpsFailure('cleanup-failed', outcomeUnknown: dispatched);
    }
    // Cleanup can itself cause an identity/workspace transition. Recheck only
    // after both subscriptions have completed cancellation, before publishing.
    active = true;
    try {
      check();
    } finally {
      active = false;
    }
    return result as T;
  }

  /// Bounded, server-only observation. Only a durable acknowledgement can
  /// resolve a previously dispatched mutation.
  Future<Map<String, Object>?> confirmOperation(
    String operation,
    String key, {
    bool allowGuardedObservation = false,
  }) async {
    final captured = currentSession();
    if ((!automaticallyConfirms &&
            !(allowGuardedObservation && isGuarded && journal != null)) ||
        captured == null ||
        !captured.workspace.isActive) {
      return null;
    }
    final authority = captured.workspace.authorityRevision;
    bool current() =>
        captured.matches(currentSession()) &&
        captured.workspace.isActive &&
        captured.workspace.authorityRevision == authority;
    final address = '$operation/$key';
    final task = _observing.putIfAbsent(address, () async {
      try {
        final pending = await journal!.load(
          projectId,
          captured.uid,
          operation,
          key,
        );
        if (!current() ||
            pending == null ||
            pending.request['expectedCafeId'] != captured.workspace.cafeId ||
            pending.request['expectedMembershipGeneration'] !=
                captured.workspace.membershipGeneration) {
          return null;
        }
        if (!pending.unresolved) return pending.result;
        if (pending.state == 'prepared') return null;
        return (await reconcile(pending)).result;
      } catch (_) {
        return null;
      }
    });
    final result = await task;
    if (identical(_observing[address], task)) _observing.remove(address);
    return current() ? result : null;
  }

  Future<void> recoverPending({bool skipRecipeStockOut = false}) async {
    if (_recovering ||
        (!automaticallyConfirms && !(isGuarded && journal != null))) {
      return;
    }
    _recovering = true;
    try {
      final records = await pendingInventory();
      final candidates = records.where((pending) {
        final recipe = pending.operation == 'recipe-stock-out';
        if (_recipeQualification != null) return recipe;
        return !recipe || !skipRecipeStockOut;
      });
      for (final pending in candidates.take(4)) {
        await confirmOperation(
          pending.operation,
          pending.stableKey,
          allowGuardedObservation: true,
        );
      }
    } catch (_) {
      // Keep the durable hold for the next verified session.
    } finally {
      _recovering = false;
    }
  }

  /// Explicit observation only. Reconstructed records never acquire a dispatch
  /// permit. A fresh verified session may observe its original cafe/generation;
  /// server authority is rechecked independently. No automatic mutation replay.
  Future<MutationReceiptObservation> reconcile(
    PendingMutationOperation pending,
  ) async {
    _requirePolicy(outcomeUnknown: pending.unresolved);
    StreamSubscription<InventoryHttpsSession?>? monitor;
    var changed = false;
    try {
      if (journal == null || pending.projectId != projectId) {
        throw const InventoryHttpsFailure(
          'recovery-unavailable',
          outcomeUnknown: true,
        );
      }
      final current = currentSession();
      if (current == null ||
          current.uid != pending.uid ||
          current.uid != current.workspace.uid ||
          current.projectId != projectId ||
          !current.emailVerified ||
          current.revision < 0 ||
          !current.workspace.isActive ||
          current.workspace.cafeId != pending.request['expectedCafeId'] ||
          current.workspace.membershipGeneration !=
              pending.request['expectedMembershipGeneration']) {
        throw const InventoryHttpsFailure(
          'session-changed',
          outcomeUnknown: true,
        );
      }
      void checkObservation() {
        if (changed ||
            !current.matches(currentSession()) ||
            !current.workspace.isActive) {
          throw const InventoryHttpsFailure(
            'session-changed',
            outcomeUnknown: true,
          );
        }
      }

      monitor = sessionChanges.listen(
        (value) {
          if (!current.matches(value)) changed = true;
        },
        onError: (Object _) {
          changed = true;
        },
        onDone: () {
          changed = true;
        },
      );
      final latest = await journal!.load(
        projectId,
        pending.uid,
        pending.operation,
        pending.stableKey,
      );
      checkObservation();
      if (latest == null ||
          latest.revision != pending.revision ||
          latest.payloadDigest != pending.payloadDigest ||
          mutationJournalCanonicalJson(latest.operation, latest.request) !=
              mutationJournalCanonicalJson(
                pending.operation,
                pending.request,
              )) {
        throw const InventoryHttpsFailure(
          'recovery-unavailable',
          outcomeUnknown: true,
        );
      }
      final observation = await _call(
        pending,
        '/inventory/reconcile',
        latest.observationEnvelope,
        (data) => MutationReceiptObservation.parse(latest, data),
        observedSessionChanged: () => changed,
      );
      // _call has completed bounded listener cleanup/session checks. Persist an
      // observation only after that; an unknown response never changes state.
      final captured = _httpsEpisodes[pending];
      if (captured == null ||
          !captured.matches(currentSession()) ||
          !captured.workspace.isActive) {
        throw const InventoryHttpsFailure(
          'session-changed',
          outcomeUnknown: true,
        );
      }
      await journal!.recordObservation(pending, observation);
      checkObservation();
      if (!captured.matches(currentSession()) || !captured.workspace.isActive) {
        throw const InventoryHttpsFailure(
          'session-changed',
          outcomeUnknown: true,
        );
      }
      await monitor.cancel().timeout(cleanupTimeout);
      monitor = null;
      checkObservation();
      return observation;
    } catch (error) {
      if (error is InventoryHttpsFailure) {
        throw InventoryHttpsFailure(
          error.code,
          outcomeUnknown: pending.unresolved || error.outcomeUnknown,
          reason: error.reason,
        );
      }
      throw const InventoryHttpsFailure(
        'recovery-unavailable',
        outcomeUnknown: true,
      );
    } finally {
      if (monitor != null) {
        try {
          await monitor.cancel().timeout(cleanupTimeout);
        } catch (_) {
          /* bounded cleanup */
        }
      }
    }
  }

  @override
  Future<WorkspaceInventoryCreateResult> createItem(
    WorkspaceInventoryCreateRequest request,
  ) async {
    try {
      _requirePolicy();
      return await _call(
        request,
        '/inventory/create',
        request.toCallableData(),
        (data) {
          final itemId = data['itemId'];
          if (itemId is! String ||
              !RegExp(r'^item_[0-9a-f]{64}$').hasMatch(itemId) ||
              data['created'] is! bool) {
            _invalidResponse();
          }
          return WorkspaceInventoryCreateResult(
            itemId: data['itemId'] as String,
            created: data['created'] as bool,
          );
        },
      );
    } on InventoryHttpsFailure catch (e) {
      throw InventoryHttpsCreateException(switch (e.code) {
        'unauthenticated' => WorkspaceInventoryCreateFailure.unauthenticated,
        'invalid-argument' ||
        'too-large' => WorkspaceInventoryCreateFailure.invalidInput,
        'pilot-policy-denied' || 'permission-denied' || 'failed-precondition' =>
          WorkspaceInventoryCreateFailure.permissionDenied,
        'already-exists' ||
        'aborted' => WorkspaceInventoryCreateFailure.conflict,
        _ => WorkspaceInventoryCreateFailure.unavailable,
      }, e);
    }
  }

  @override
  Future<WorkspaceInventoryUpdateResult> updateItem(
    WorkspaceInventoryUpdateRequest request,
  ) async {
    try {
      _requirePolicy();
      return await _call(
        request,
        '/inventory/update',
        request.toCallableData(),
        (data) {
          if (data['itemId'] != request.itemId ||
              !_identifier(data['itemId']) ||
              data['updated'] is! bool ||
              !_integer(data['version'], min: 1) ||
              data['version'] !=
                  request.expectedVersion + (data['updated'] == true ? 1 : 0)) {
            _invalidResponse();
          }
          return WorkspaceInventoryUpdateResult(
            itemId: data['itemId'] as String,
            updated: data['updated'] as bool,
            version: data['version'] as int,
          );
        },
      );
    } on InventoryHttpsFailure catch (e) {
      throw InventoryHttpsUpdateException(switch (e.code) {
        'unauthenticated' => WorkspaceInventoryUpdateFailure.unauthenticated,
        'invalid-argument' ||
        'too-large' => WorkspaceInventoryUpdateFailure.invalidInput,
        'pilot-policy-denied' || 'permission-denied' || 'failed-precondition' =>
          WorkspaceInventoryUpdateFailure.permissionDenied,
        'not-found' => WorkspaceInventoryUpdateFailure.notFound,
        'already-exists' => WorkspaceInventoryUpdateFailure.conflict,
        'aborted' => WorkspaceInventoryUpdateFailure.stale,
        _ => WorkspaceInventoryUpdateFailure.unavailable,
      }, e);
    }
  }

  @override
  Future<WorkspaceInventoryStockResult> adjustStock(
    WorkspaceInventoryStockRequest request,
  ) async {
    try {
      _requirePolicy();
      return await _call(
        request,
        '/inventory/adjust-stock',
        request.toCallableData(),
        (data) {
          if (data['itemId'] != request.itemId ||
              !_identifier(data['itemId']) ||
              data['direction'] != request.directionValue ||
              !_integer(data['quantity'], min: 1) ||
              data['quantity'] != request.quantity ||
              !_integer(data['resultingQuantity']) ||
              // Replays return the original movement result, which obeys the
              // same lower bound regardless of the item's current quantity.
              (request.direction == StockDirection.stockIn &&
                  (data['resultingQuantity'] as int) < request.quantity) ||
              !_integer(data['version'], min: 1) ||
              data['version'] != request.expectedVersion + 1 ||
              data['adjusted'] is! bool) {
            _invalidResponse();
          }
          return WorkspaceInventoryStockResult(
            itemId: request.itemId,
            direction: request.direction,
            quantity: data['quantity'] as int,
            resultingQuantity: data['resultingQuantity'] as int,
            version: data['version'] as int,
            adjusted: data['adjusted'] as bool,
          );
        },
      );
    } on InventoryHttpsFailure catch (e) {
      throw InventoryHttpsStockException(switch (e.code) {
        'unauthenticated' => WorkspaceInventoryStockFailure.unauthenticated,
        'invalid-argument' ||
        'too-large' => WorkspaceInventoryStockFailure.invalidInput,
        'pilot-policy-denied' ||
        'permission-denied' => WorkspaceInventoryStockFailure.permissionDenied,
        'not-found' => WorkspaceInventoryStockFailure.notFound,
        'already-exists' => WorkspaceInventoryStockFailure.conflict,
        'aborted' => WorkspaceInventoryStockFailure.stale,
        'out-of-range' => WorkspaceInventoryStockFailure.outOfRange,
        'failed-precondition' when e.reason == 'insufficient-stock' =>
          WorkspaceInventoryStockFailure.insufficientStock,
        _ => WorkspaceInventoryStockFailure.unavailable,
      }, e);
    }
  }

  /// Journaled recipe deduction. HTTPS dispatch requires an explicit opt-in.
  Future<Map<String, Object>> deductRecipe({
    required String operationId,
    required List<Map<String, Object>> ingredients,
    int? portions,
    List<Map<String, String>>? requirements,
    String? menuId,
    int? expectedMenuVersion,
    bool subset = false,
  }) async {
    _requirePolicy();
    if ((!supportsRecipeStockOut &&
            _firestore?.recipeStockOutEnabled != true) ||
        !isGuarded ||
        journal == null) {
      throw const InventoryHttpsFailure('unavailable', outcomeUnknown: false);
    }
    final String encoded;
    try {
      if (!RegExp(r'^[A-Za-z0-9_-]{16,128}$').hasMatch(operationId)) {
        throw const FormatException('Invalid recipe operation ID.');
      }
      encoded = encodeRecipeStockItems(ingredients);
    } on Exception {
      throw const InventoryHttpsFailure(
        'invalid-argument',
        outcomeUnknown: false,
      );
    }
    final menuBased = menuId != null || expectedMenuVersion != null;
    final request = <String, Object>{
      'idempotencyKey': operationId,
      'ingredients': encoded,
      'menuId': ?menuId,
      'expectedMenuVersion': ?expectedMenuVersion,
      if (subset) 'subset': true,
      'portions': ?portions,
      if (requirements != null) 'requirements': jsonEncode(requirements),
    };
    if ((subset &&
            (!menuBased || currentSession()?.workspace.isOwner != true)) ||
        (menuBased &&
            (!supportsRecipeStockOut ||
                _firestore != null ||
                menuId == null ||
                expectedMenuVersion == null ||
                portions == null ||
                requirements != null)) ||
        (!menuBased &&
            supportsRecipeStockOut &&
            (portions == null || requirements == null))) {
      throw const InventoryHttpsFailure(
        'invalid-argument',
        outcomeUnknown: false,
      );
    }
    return _call(
      request,
      '/inventory/recipe-stock-out',
      request,
      (data) => validateMutationAcknowledgement('recipe-stock-out', {
        ...request,
        'expectedCafeId': data['cafeId'] as String,
      }, data),
    );
  }

  @override
  Future<WorkspaceInventoryLifecycleResult> setLifecycle(
    WorkspaceInventoryLifecycleRequest request,
  ) async {
    try {
      _requirePolicy();
      return await _call(
        request,
        '/inventory/lifecycle',
        request.toCallableData(),
        (data) {
          final state = request.action == InventoryLifecycleAction.archive
              ? 'archived'
              : 'active';
          if (data['itemId'] != request.itemId ||
              !_identifier(data['itemId']) ||
              data['lifecycleState'] != state ||
              !_integer(data['version'], min: 1) ||
              data['version'] != request.expectedVersion + 1 ||
              data['changed'] is! bool) {
            _invalidResponse();
          }
          return WorkspaceInventoryLifecycleResult(
            itemId: request.itemId,
            lifecycleState: state,
            version: data['version'] as int,
            changed: data['changed'] as bool,
          );
        },
      );
    } on InventoryHttpsFailure catch (e) {
      throw InventoryHttpsLifecycleException(switch (e.code) {
        'unauthenticated' => WorkspaceInventoryLifecycleFailure.unauthenticated,
        'invalid-argument' ||
        'too-large' => WorkspaceInventoryLifecycleFailure.invalidInput,
        'pilot-policy-denied' || 'permission-denied' || 'failed-precondition' =>
          WorkspaceInventoryLifecycleFailure.permissionDenied,
        'not-found' => WorkspaceInventoryLifecycleFailure.notFound,
        'already-exists' => WorkspaceInventoryLifecycleFailure.conflict,
        'aborted' => WorkspaceInventoryLifecycleFailure.stale,
        _ => WorkspaceInventoryLifecycleFailure.unavailable,
      }, e);
    }
  }
}
