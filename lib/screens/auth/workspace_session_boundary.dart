import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../services/android_pilot_policy.dart';
import '../../services/auth_service.dart';
import '../../services/workspace_resolver.dart';
import '../../services/offline_verified_workspace_inventory.dart';
import '../../services/workspace_session.dart';
import '../../services/workspace_session_monitor.dart';
import '../../models/cafe_workspace.dart';
import 'workspace_gate.dart';
import 'login_page.dart';

/// Remains mounted under pushed routes, and removes the whole old route stack
/// on revocation. Workspace content waits for server-backed authority snapshots.
class WorkspaceSessionBoundary extends StatefulWidget {
  final AndroidPilotAuthDependencies? pilot;
  final AuthService? authService;
  final WorkspaceSession session;
  final Widget child;
  final Stream<String?>? identities;
  final Stream<bool>? authority;

  /// Optional subscription source; aggregation and metadata checks stay here.
  final Stream<DocumentSnapshot<Map<String, dynamic>>> Function(String path)?
  authoritySnapshots;
  final Future<CafeWorkspace> Function()? resolve;
  final OfflineVerifiedWorkspaceInventory? offlineInventory;
  final int? offlineInventoryRevision;
  const WorkspaceSessionBoundary({
    super.key,
    this.pilot,
    this.authService,
    required this.session,
    required this.child,
    this.identities,
    this.authority,
    this.authoritySnapshots,
    this.resolve,
    this.offlineInventory,
    this.offlineInventoryRevision,
  });
  @override
  State<WorkspaceSessionBoundary> createState() => _BoundaryState();
}

class _BoundaryState extends State<WorkspaceSessionBoundary>
    with WidgetsBindingObserver {
  late WorkspaceSessionMonitor _monitor;
  bool _ready = false;
  Timer? _verificationTimeout;
  int _offlineRetries = 0;

  String? _identity;
  WorkspaceFailure _failure = WorkspaceFailure.sessionChanged;
  bool _staffAuthorityDenied = false;
  late final AndroidPilotAuthDependencies? _pilot;
  late final WorkspaceSession _boundSession;
  FirebaseAuth get _auth =>
      _pilot?.auth ?? widget.authService?.firebaseAuth ?? FirebaseAuth.instance;
  @override
  void initState() {
    super.initState();
    _pilot = widget.pilot ?? AndroidPilotAuthScope.read(context);
    _boundSession = widget.session;
    _identity = widget.session.uid;
    _boundSession.addListener(_onAvailability);
    WidgetsBinding.instance.addObserver(this);
    _monitor = WorkspaceSessionMonitor(
      session: widget.session,
      resolve: () async {
        if (_boundSession.limitedOffline) {
          final auth = _auth;
          final user = auth.currentUser;
          if (user == null || user.uid != _boundSession.uid) {
            throw const WorkspaceResolutionException(
              WorkspaceFailure.unauthenticated,
            );
          }
          if (!user.emailVerified ||
              (await user.getIdTokenResult().timeout(
                    const Duration(seconds: 12),
                  )).claims?['email_verified'] !=
                  true ||
              auth.currentUser?.uid != _boundSession.uid) {
            throw const WorkspaceResolutionException(
              WorkspaceFailure.unauthenticated,
            );
          }
        }
        final resolved =
            await (_pilot == null
                    ? (widget.resolve ??
                          WorkspaceResolver(auth: _auth).resolve)()
                    : _pilot.resolveEligibleWorkspace(resolve: widget.resolve))
                .timeout(const Duration(seconds: 15));
        if (_staffAuthorityDenied) {
          throw const WorkspaceResolutionException(
            WorkspaceFailure.inconsistentMembership,
          );
        }
        return resolved;
      },
      retryVerification: (error) {
        final category = error is WorkspaceResolutionException
            ? error.failure.name
            : error is TimeoutException
            ? 'timeout'
            : error is FirebaseException
            ? 'firebase'
            : 'unexpected';

        debugPrint('{"stage":"workspace-authority","failure":"$category"}');
        if (error is WorkspaceResolutionException) {
          _failure = error.failure;
        } else if (error is FirebaseException &&
            error.code == 'resource-exhausted') {
          _failure = WorkspaceFailure.quotaUnavailable;
        } else if (error is FirebaseException &&
            error.code == 'permission-denied') {
          _failure = WorkspaceFailure.inconsistentMembership;
        } else if (error is TimeoutException) {
          _failure = WorkspaceFailure.unavailable;
        }
        final networkFailure =
            error is WorkspaceNetworkUnavailable ||
            error is TimeoutException ||
            error is FirebaseException &&
                [
                  'unavailable',
                  'network-request-failed',
                  'deadline-exceeded',
                ].contains(error.code);
        if (!_ready || !networkFailure) return false;
        if (_boundSession.isActive &&
            _boundSession.matchingCacheVerification != null) {
          _awaitServerAuthority(
            AuthoritySuspensionOrigin.cachedAuthoritySnapshot,
          );
        }
        if (!_boundSession.limitedOffline) return false;
        if (_boundSession.isVerifyingAuthority) {
          _boundSession.markAuthorityUnavailable();
        } else {
          _scheduleOfflineVerification();
        }
        return true;
      },
      onState: (ready) {
        if (!mounted) return;
        final inventory = widget.offlineInventory;
        final revision = widget.offlineInventoryRevision;
        if (ready &&
            !_ready &&
            inventory != null &&
            (revision == null ||
                !inventory.bindVerifiedWorkspace(
                  _boundSession,
                  expectedRevision: revision,
                ))) {
          _monitor.invalidate();
          return;
        }
        _verificationTimeout?.cancel();
        _offlineRetries = 0;
        debugPrint('{"stage":"workspace-authority","ready":$ready}');
        setState(() => _ready = ready);
        if (!ready) {
          inventory?.releaseVerifiedWorkspace(_boundSession);
          WidgetsBinding.instance.addPostFrameCallback((_) async {
            if (!mounted) return;
            final accessRemoved =
                _failure == WorkspaceFailure.accessRemoved && inventory == null;
            if (accessRemoved && _auth.currentUser?.uid == _boundSession.uid) {
              try {
                await _auth.signOut().timeout(const Duration(seconds: 5));
              } catch (_) {
                // The invalidated session and old navigation stack are fenced.
              }
              if (!mounted) return;
            }
            final authService = widget.authService;
            final failure = _failure;
            Widget fallback(BuildContext context) => inventory != null
                ? const PilotAccessBlockedPage()
                : _identity == null || accessRemoved
                ? LoginPage(
                    pilot: _pilot,
                    authService: authService,
                    message: accessRemoved
                        ? workspaceAccessRemovedMessage
                        : null,
                  )
                : WorkspaceGate(
                    pilot: _pilot,
                    authService: authService,
                    initiallyBlocked: true,
                    initialFailure: failure,
                  );
            Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
              _pilot?.policy.isRestricted == true
                  ? PageRouteBuilder<void>(
                      transitionDuration: Duration.zero,
                      reverseTransitionDuration: Duration.zero,
                      pageBuilder: (context, animation, secondaryAnimation) =>
                          fallback(context),
                    )
                  : MaterialPageRoute<void>(builder: fallback),
              (_) => false,
            );
          });
        }
      },
    );
    _verificationTimeout = Timer(const Duration(seconds: 15), () {
      debugPrint('{"stage":"workspace-authority","state":"initial-timeout"}');
      _failure = WorkspaceFailure.unavailable;
      _monitor.invalidate();
    });
    var sawIdentity = false;
    _monitor.start(
      (widget.identities ??
              _auth.authStateChanges().map(
                (user) => user?.emailVerified == true ? user?.uid : null,
              ))
          .map((uid) {
            _identity = uid;
            // Preserve the restricted profile's one-shot episode behavior.
            if (sawIdentity &&
                (widget.offlineInventory != null ||
                    _pilot?.policy.isRestricted == true)) {
              _monitor.invalidate();
            }
            sawIdentity = true;
            return uid;
          }),
      widget.authority ?? _authority(),
    );
  }

  void _awaitServerAuthority(
    AuthoritySuspensionOrigin origin, {
    bool verifying = false,
  }) {
    debugPrint('{"stage":"workspace-authority","state":"awaiting-server"}');
    _monitor.suspendAuthority(origin: origin, verifying: verifying);
  }

  void _onAvailability() {
    if (_boundSession.limitedOffline && !_boundSession.isVerifyingAuthority) {
      _offlineRetries = 0;
      _scheduleOfflineVerification();
    }
    if (mounted && _ready) {
      setState(() {});
    }
  }

  Widget _buildOfflineBanner() {
    final stamp = _boundSession.lastDataSync
        ?.toLocal()
        .toString()
        .split('.')
        .first;
    final synced = stamp == null
        ? 'No data synced this session'
        : 'Last data sync $stamp';

    return Material(
      color: const Color(0xffffefc9),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Text(
          'Offline | Cached view | $synced',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12, color: Color(0xff483900)),
        ),
      ),
    );
  }

  void _scheduleOfflineVerification() {
    if (!_ready ||
        _offlineRetries >= 3 ||
        _verificationTimeout?.isActive == true) {
      return;
    }
    _verificationTimeout?.cancel();
    final delay = Duration(seconds: 5 << _offlineRetries++);
    _verificationTimeout = Timer(delay, () {
      if (mounted && _boundSession.limitedOffline) unawaited(_monitor.verify());
    });
  }

  Stream<bool> _authority() {
    final session = widget.session;
    final paths = {
      'user_cafe_memberships/${session.uid}',
      'cafes/${session.cafeId}/members/${session.uid}',
      'cafes/${session.cafeId}',
      'user_cafe_memberships/${session.ownerUid}',
      'cafes/${session.cafeId}/members/${session.ownerUid}',
    };
    final values = <String, String>{};
    final subscriptions = <StreamSubscription<dynamic>>[];
    final awaitingServer = <String>{};
    final recoverServerAuthority =
        (kIsWeb || defaultTargetPlatform == TargetPlatform.android) &&
        _pilot?.policy.isRestricted != true &&
        widget.offlineInventory == null &&
        widget.authoritySnapshots == null &&
        _auth.app.options.projectId == AndroidPilotPolicy.approvedProject;
    var started = false, rechecking = false;
    late StreamController<bool> controller;
    controller = StreamController<bool>(
      onListen: () {
        for (final path in paths) {
          subscriptions.add(
            (widget.authoritySnapshots?.call(path) ??
                    (_pilot?.firestore ?? FirebaseFirestore.instance)
                        .doc(path)
                        .snapshots(includeMetadataChanges: true))
                .listen(
                  (snapshot) {
                    if (controller.isClosed || !mounted) return;
                    if (snapshot.metadata.hasPendingWrites) {
                      if (started) controller.add(false);
                      return;
                    }
                    if (snapshot.metadata.isFromCache && !started) return;
                    final data = snapshot.data();
                    final signature = jsonEncode([
                      data?['uid'],
                      data?['cafeId'],
                      data?['ownerUid'],
                      data?['role'],
                      data?['status'],
                      data?['schemaVersion'],
                      data?.containsKey('membershipGeneration'),
                      data?['membershipGeneration'],
                    ]);
                    if (snapshot.metadata.isFromCache) {
                      if (recoverServerAuthority) {
                        awaitingServer.add(path);
                        if (_boundSession.isActive &&
                            data != null &&
                            values[path] == signature) {
                          rechecking = true;
                          _boundSession.matchingCacheVerification ??= _monitor
                              .verify(afterCurrent: true)
                              .whenComplete(() {
                                _boundSession.matchingCacheVerification = null;
                              });
                          return;
                        }
                        if (!rechecking || !_boundSession.limitedOffline) {
                          rechecking = true;
                          _awaitServerAuthority(
                            AuthoritySuspensionOrigin.cachedAuthoritySnapshot,
                            verifying: true,
                          );
                          unawaited(_monitor.verify());
                        }
                      } else {
                        controller.add(false);
                      }
                      return;
                    }
                    if (path == 'user_cafe_memberships/${session.uid}' &&
                        session.role == CafeRole.staff &&
                        data != null &&
                        WorkspaceResolver.isRemovalTombstone(
                          data,
                          session.uid,
                          session.cafeId,
                        )) {
                      _failure = WorkspaceFailure.accessRemoved;
                      controller.add(false);
                      return;
                    }
                    if (started && values[path] != signature) {
                      controller.add(false);
                      return;
                    }
                    values[path] = signature;
                    awaitingServer.remove(path);
                    if (rechecking && awaitingServer.isEmpty) {
                      rechecking = false;
                      controller.add(true);
                    }
                    if (!started && values.length == paths.length) {
                      started = true;
                      controller.add(true);
                    }
                  },
                  onError: (Object error) {
                    if (controller.isClosed) return;
                    if (recoverServerAuthority &&
                        session.role == CafeRole.staff &&
                        error is FirebaseException &&
                        error.code == 'permission-denied') {
                      // Protected listeners may lose permission before the
                      // self-mapping listener reports its server tombstone.
                      if (!_staffAuthorityDenied) {
                        _staffAuthorityDenied = true;
                        _awaitServerAuthority(
                          AuthoritySuspensionOrigin
                              .staffAuthorityPermissionDenied,
                        );
                        unawaited(_monitor.verify());
                      }
                      return;
                    }
                    if (started &&
                        recoverServerAuthority &&
                        error is FirebaseException &&
                        [
                          'unavailable',
                          'deadline-exceeded',
                          'network-request-failed',
                        ].contains(error.code)) {
                      // A terminal listener error cannot produce another
                      // server snapshot on this subscription.
                      _failure = WorkspaceFailure.unavailable;
                    }
                    if (error is FirebaseException) {
                      if (error.code == 'resource-exhausted') {
                        _failure = WorkspaceFailure.quotaUnavailable;
                      } else if (error.code == 'permission-denied') {
                        _failure = WorkspaceFailure.inconsistentMembership;
                      }
                    }
                    controller.add(false);
                  },
                ),
          );
        }
      },
      onCancel: () async {
        for (final subscription in subscriptions) {
          await subscription.cancel();
        }
      },
    );
    return controller.stream;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.detached ||
        (state == AppLifecycleState.paused &&
            (_pilot?.policy.isRestricted == true ||
                widget.offlineInventory != null))) {
      _monitor.invalidate();
    } else if (state == AppLifecycleState.resumed &&
        _boundSession.limitedOffline) {
      _offlineRetries = 0;
      _verificationTimeout?.cancel();
      unawaited(_monitor.verify());
    }
  }

  @override
  void didUpdateWidget(covariant WorkspaceSessionBoundary oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.session, widget.session) ||
        !identical(oldWidget.offlineInventory, widget.offlineInventory) ||
        oldWidget.offlineInventoryRevision != widget.offlineInventoryRevision ||
        !identical(oldWidget.pilot, widget.pilot)) {
      oldWidget.offlineInventory?.releaseVerifiedWorkspace(_boundSession);
      _monitor.invalidate();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _verificationTimeout?.cancel();
    _boundSession.removeListener(_onAvailability);
    _boundSession.invalidate();
    widget.offlineInventory?.releaseVerifiedWorkspace(_boundSession);
    _monitor.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final offline = _boundSession.limitedOffline &&
        !_boundSession.isVerifyingAuthority;

    return SafeArea(
      top: offline,
      bottom: false,
      left: false,
      right: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (offline) _buildOfflineBanner() else const SizedBox.shrink(),
          Expanded(child: widget.child),
        ],
      ),
    );
  }
}
