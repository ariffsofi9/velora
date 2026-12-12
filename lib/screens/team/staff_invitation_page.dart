import 'package:flutter/foundation.dart';
import 'dart:async';
import 'dart:math';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';
import 'team_management_widgets.dart';
import 'package:flutter/services.dart';

import '../../services/staff_invitation_service.dart';
import '../../services/staff_https_service.dart';
import '../../services/staff_invitation_https_transport.dart';
import '../../services/owner_email_verification.dart';
import '../../services/workspace_session.dart';
import '../../services/real_workspace_origin.dart';
import '../../services/staff_invitation_journal_stub.dart'
    if (dart.library.js_interop) '../../services/staff_invitation_journal_web.dart';
import '../auth/workspace_gate.dart';
import '../../models/cafe_workspace.dart';
import '../../services/android_pilot_policy.dart';
import '../../services/auth_service.dart';

class StaffInvitationPage extends StatefulWidget {
  final AndroidPilotAuthDependencies? pilot;
  final bool ownerMode;
  final StaffInvitations? invitations;
  final FirebaseAuth? auth;
  final VoidCallback? onJoined;
  final String? initialInvitationCode;
  final CafeWorkspace? workspace;
  final WorkspaceSession? workspaceSession;
  const StaffInvitationPage({
    super.key,
    this.pilot,
    this.ownerMode = false,
    this.invitations,
    this.auth,
    this.onJoined,
    this.initialInvitationCode,
    this.workspace,
    this.workspaceSession,
  });
  @override
  State<StaffInvitationPage> createState() => _StaffInvitationPageState();
}

class _InvitationOperation {
  final int revision;
  final FirebaseAuth auth;
  final String uid;
  final StaffInvitations service;
  final CafeWorkspace? workspace;
  final bool ownerMode;
  final StaffInvitationCreation? guard;
  _InvitationOperation(
    this.revision,
    this.auth,
    this.uid,
    this.service,
    this.workspace,
    this.ownerMode,
    this.guard,
  );
}

class _StaffInvitationPageState extends State<StaffInvitationPage> {
  bool get _ownerMalay =>
      widget.ownerMode && Localizations.localeOf(context).languageCode == 'ms';

  late final _buildPolicy = AndroidPilotPolicy.fromBuildConfiguration(
    isWeb: kIsWeb,
    platform: defaultTargetPlatform,
    androidFlavor: appFlavor,
  );
  AndroidPilotPolicy get _policy {
    final inherited = AndroidPilotAuthScope.read(context)?.policy;
    if (inherited != null && inherited.state != AndroidPilotState.normal) {
      return inherited;
    }
    return widget.pilot?.policy ?? inherited ?? _buildPolicy;
  }

  AndroidPilotAuthDependencies? get _pilot =>
      widget.pilot ?? AndroidPilotAuthScope.read(context);
  bool get _allowed =>
      _policy.state == AndroidPilotState.normal ||
      _policy.permits(AndroidPilotCapability.teamCallables);
  bool _bound = false;
  AndroidPilotAuthDependencies? _boundPilot;
  final _entry = TextEditingController();
  final _manualCodes = <String, StaffInvitation>{};
  bool _busy = false;
  String? _message;
  late FirebaseAuth _auth;
  late StaffInvitations _service;
  String? _uid;
  int _revision = 0;
  bool _identityTrusted = false;
  StreamSubscription<User?>? _authChanges;
  StaffInvitationCreation? _creationGuard;
  _InvitationOperation? _operation;
  http.Client? _client;
  StaffInvitationPageResult? _statuses;
  bool _statusError = false;

  bool get _cannotCreate =>
      !_allowed ||
      !_bound ||
      (_creationGuard?.blocked ?? false) ||
      (_service is HttpsStaffInvitations &&
          ((_service as HttpsStaffInvitations).journal == null ||
              (_service as HttpsStaffInvitations).creationBlocked));

  static bool _sameWorkspace(CafeWorkspace? a, CafeWorkspace? b) =>
      a?.cafeId == b?.cafeId &&
      a?.uid == b?.uid &&
      a?.ownerUid == b?.ownerUid &&
      a?.role == b?.role &&
      a?.membershipGeneration == b?.membershipGeneration;

  static bool _validId(String? value) =>
      value != null &&
      value.isNotEmpty &&
      value.length <= 128 &&
      value.trim() == value &&
      value != '.' &&
      value != '..' &&
      !RegExp(r'[/\\\x00-\x1f]').hasMatch(value);

  bool get _validContext {
    if (!_allowed || !_bound) return false;
    if (!_identityTrusted ||
        !_validId(_uid) ||
        _auth.currentUser?.uid != _uid) {
      return false;
    }
    if (!widget.ownerMode) return true;
    final session = widget.workspaceSession;
    final scope = widget.workspace;
    if (session == null && widget.invitations == null) return false;
    if (session != null &&
        (!session.isActive ||
            !session.isOwner ||
            session.cafeId != scope?.cafeId ||
            session.uid != scope?.uid ||
            session.ownerUid != scope?.ownerUid ||
            session.membershipGeneration != scope?.membershipGeneration)) {
      return false;
    }
    return scope != null &&
        _validId(scope.cafeId) &&
        scope.uid == _uid &&
        scope.ownerUid == _uid &&
        scope.role == CafeRole.owner &&
        scope.membershipGeneration >= 0 &&
        scope.membershipGeneration <= 9007199254740991;
  }

  @override
  void initState() {
    super.initState();
    _bindContext();
    if (!widget.ownerMode && _validContext) {
      _entry.text = widget.initialInvitationCode ?? '';
    }
  }

  void _clearContext() {
    _bound = false;
    _revision++;
    _operation = null;
    _busy = false;
    _manualCodes.clear();
    _statuses = null;
    _statusError = false;
    _entry.clear();
    _message = null;
    _identityTrusted = false;
    _authChanges?.cancel();
    _authChanges = null;
    _client?.close();
    _client = null;
  }

  void _bindContext() {
    _clearContext();
    _boundPilot = _pilot;
    if (!_allowed) return;
    _auth = widget.auth ?? _pilot?.auth ?? FirebaseAuth.instance;
    _uid = _auth.currentUser?.uid;
    final injected = widget.invitations;
    if (injected != null) {
      _service = injected;
    } else {
      if (_auth.app.options.projectId != StaffHttpsService.realProject ||
          (kIsWeb && !isApprovedWorkspaceFrontendOrigin(Uri.base.origin))) {
        return;
      }
      final auth = _auth;
      final revision = _revision;
      final client = _client = http.Client();
      InvitationHttpsSession? current() {
        final user = auth.currentUser;
        if (!_validContext ||
            !identical(_client, client) ||
            revision != _revision ||
            user == null ||
            !user.emailVerified) {
          return null;
        }
        return InvitationHttpsSession(
          uid: user.uid,
          projectId: StaffHttpsService.realProject,
          revision: revision,
          emailVerified: true,
        );
      }

      _service = HttpsStaffInvitations(
        pilotPolicy: _policy,
        endpoint: Uri.parse(StaffHttpsService.canonicalOrigin),
        projectId: StaffHttpsService.realProject,
        endpointProjectId: StaffHttpsService.realProject,
        client: client,
        currentSession: current,
        sessionChanges: () => auth.authStateChanges().map((_) => current()),
        idToken: (captured) async {
          final user = auth.currentUser;
          if (user == null || !captured.matches(current())) return null;
          final token = await user.getIdTokenResult(true);
          return captured.matches(current()) &&
                  token.claims?['email_verified'] == true
              ? token.token
              : null;
        },
        sessionScope: auth,
        requestId: () {
          final random = Random.secure();
          return List.generate(
            32,
            (_) => random.nextInt(16).toRadixString(16),
          ).join();
        },
        clock: DateTime.now,
        journal: widget.ownerMode
            ? openStaffInvitationJournal(widget.workspaceSession)
            : null,
        timeout: const Duration(seconds: 30),
      );
    }
    _creationGuard = _uid == null
        ? null
        : StaffInvitationCreation.forSession(_auth, _uid!);
    _identityTrusted = true;
    _bound = true;
    final revision = _revision;
    if (widget.ownerMode && _service is HttpsStaffInvitations) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && revision == _revision) _loadStatuses();
      });
    }
    var sawInitialIdentity = false;
    _authChanges = _auth.authStateChanges().listen(
      (user) {
        if (!mounted || revision != _revision) return;
        if ((sawInitialIdentity && widget.invitations == null) ||
            user?.uid != _uid ||
            _auth.currentUser?.uid != _uid) {
          setState(_bindContext);
        }
        sawInitialIdentity = true;
      },
      onError: (Object _) {
        if (!mounted || revision != _revision) return;
        setState(_clearContext);
      },
      onDone: () {
        if (mounted && revision == _revision) setState(_clearContext);
      },
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    context.dependOnInheritedWidgetOfExactType<AndroidPilotAuthScope>();
    if (!identical(_boundPilot, _pilot)) _bindContext();
  }

  @override
  void didUpdateWidget(covariant StaffInvitationPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_bound ||
        !identical(oldWidget.pilot, widget.pilot) ||
        !identical(oldWidget.auth, widget.auth) ||
        !identical(oldWidget.invitations, widget.invitations) ||
        oldWidget.ownerMode != widget.ownerMode ||
        !identical(oldWidget.workspaceSession, widget.workspaceSession) ||
        !_sameWorkspace(oldWidget.workspace, widget.workspace) ||
        _auth.currentUser?.uid != _uid) {
      _bindContext();
    }
  }

  bool _current(_InvitationOperation operation) =>
      mounted &&
      identical(_operation, operation) &&
      operation.revision == _revision &&
      identical(operation.auth, _auth) &&
      operation.uid == _uid &&
      identical(operation.service, _service) &&
      operation.ownerMode == widget.ownerMode &&
      _sameWorkspace(operation.workspace, widget.workspace) &&
      _validContext;

  @override
  void dispose() {
    _revision++;
    _operation = null;
    _authChanges?.cancel();
    _client?.close();
    _entry.dispose();
    _manualCodes.clear();
    super.dispose();
  }

  Future<void> _run(Future<void> Function(_InvitationOperation) action) async {
    if (!mounted || !_allowed || _busy || !_validContext) return;
    final operation = _InvitationOperation(
      _revision,
      _auth,
      _uid!,
      _service,
      widget.workspace,
      widget.ownerMode,
      _creationGuard,
    );
    _operation = operation;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await action(operation);
    } catch (error) {
      if (_current(operation)) {
        final code = switch (error) {
          StaffInvitationFailure(:final code) => code,
          StaffInvitationTransportException(:final code) => code,
          _ => null,
        };
        setState(() {
          if ([
                'unauthenticated',
                'user-token-expired',
                'invalid-user-token',
              ].contains(code) ||
              (code == 'permission-denied' &&
                  error is StaffInvitationTransportException)) {
            _manualCodes.clear();
            _statuses = null;
            if (!widget.ownerMode) _entry.clear();
          }
          _message = switch (error) {
            StaffInvitationFailure(outcomeUnknown: true) =>
              'Outcome unknown. The invitation action may have completed. Do not submit again blindly. Ask the owner or support to confirm the current state before another attempt.',
            StaffInvitationFailure(code: 'already-exists') =>
              'This invitation request or account already has a membership. Do not retry creation blindly.',
            StaffInvitationFailure(code: 'resource-exhausted') =>
              'The invitation service is busy. Wait a moment, then retry.',
            StaffInvitationFailure(code: 'invitation-pending') =>
              'An invitation is already pending for this email.',
            StaffInvitationFailure(code: 'invalid-argument') =>
              widget.ownerMode
                  ? 'Enter a valid Staff email address.'
                  : 'Enter the invitation code exactly as it was shared.',
            StaffInvitationFailure(code: 'session-changed') =>
              'Your session changed. Reopen invitations from your current workspace.',
            StaffInvitationFailure(code: 'permission-denied') ||
            StaffInvitationTransportException(code: 'permission-denied') =>
              widget.ownerMode
                  ? 'You do not have permission to perform this invitation action.'
                  : 'This invitation is invalid or unavailable for this account. Check the code and the invited email address.',
            StaffInvitationFailure(
              code: 'unauthenticated' ||
                  'user-token-expired' ||
                  'invalid-user-token',
            ) ||
            StaffInvitationTransportException(
              code: 'unauthenticated',
            ) => 'Verify your email and sign in again before retrying.',
            StaffInvitationTransportException(code: 'resource-exhausted') =>
              'The invitation service is busy. Wait a moment, then retry.',
            StaffInvitationFailure(code: 'failed-precondition') =>
              'Verify your email, or ask the owner for a new invitation. This code may be expired, revoked or used.',
            OwnerVerificationException() =>
              'Email verification could not be confirmed. Check your sign-in and verify the invited email.',
            _ =>
              'Unable to complete the invitation action. Check your account, email verification and invitation, then try again.',
          };
        });
      }
    } finally {
      if (mounted &&
          identical(_operation, operation) &&
          operation.revision == _revision) {
        setState(() {
          _busy = false;
          _operation = null;
          if (!_validContext) {
            _manualCodes.clear();
            _statuses = null;
            _entry.clear();
            _message = null;
          }
        });
      }
    }
  }

  bool get _available => _validContext;

  bool get _canUseEmailInvitation =>
      !widget.ownerMode &&
      widget.invitations == null &&
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android &&
      _policy.state == AndroidPilotState.normal &&
      _buildPolicy.state == AndroidPilotState.normal &&
      _validContext &&
      _auth.app.options.projectId == StaffHttpsService.realProject;

  Future<void> _loadEmailInvitation() async {
    if (!_canUseEmailInvitation || _busy) return;
    final revision = _revision;
    final originalEntry = _entry.text;
    final code = await takePendingStaffInvitation();
    if (!mounted ||
        revision != _revision ||
        !_canUseEmailInvitation ||
        _busy ||
        _entry.text != originalEntry) {
      return;
    }
    setState(() {
      if (code == null) {
        _message =
            'Reopen your invitation email, or paste the invitation code.';
      } else {
        _entry.text = code;
        _message =
            'Invitation loaded. Verify your email and select Redeem invitation.';
      }
    });
  }

  Future<void> _send(_InvitationOperation operation) async {
    final email = _entry.text.trim();
    if (email.length > 254 ||
        !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      setState(() => _message = 'Enter a valid Staff email address.');
      return;
    }
    late final StaffInvitation invitation;
    try {
      invitation = await operation.service.create(
        email,
        workspace: operation.workspace!,
      );
    } on StaffInvitationFailure catch (error) {
      if (error.outcomeUnknown) operation.guard?.requireReconciliation();
      rethrow;
    }
    if (!_current(operation)) {
      operation.guard?.requireReconciliation();
      return;
    }
    setState(() {
      _entry.clear();
      final previous = _statuses;
      _statuses = (
        invitations: [
          (
            id: invitation.id,
            email: email,
            status: 'pending',
            expiresAt: DateTime.parse(invitation.expiresAt),
          ),
          ...?previous?.invitations.where((row) => row.id != invitation.id),
        ],
        nextCursor: previous?.nextCursor,
      );
      if (invitation.delivery != StaffInvitationDelivery.accepted) {
        _manualCodes[invitation.id] = invitation;
      }
      _message = switch (invitation.delivery) {
        StaffInvitationDelivery.accepted =>
          'Invitation created. Brevo accepted the email request.',
        StaffInvitationDelivery.rejected =>
          'Invitation created. Brevo rejected the email request.',
        StaffInvitationDelivery.unknown =>
          'Invitation created. Brevo email status is uncertain.',
        StaffInvitationDelivery.unavailable ||
        StaffInvitationDelivery.notAttempted =>
          'Invitation created. Email sending is unavailable.',
      };
    });
  }

  Future<void> _revokeInvitation(StaffInvitationStatus invitation) => _run((
    operation,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(_ownerMalay ? 'Batalkan jemputan?' : 'Revoke invitation?'),
        content: Text(
          _ownerMalay
              ? '${invitation.email} tidak lagi boleh menggunakan jemputan ini.'
              : '${invitation.email} will no longer be able to use this invitation.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(_ownerMalay ? 'Batal' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            child: Text(_ownerMalay ? 'Batalkan' : 'Revoke'),
          ),
        ],
      ),
    );
    if (confirmed != true ||
        !_current(operation) ||
        !invitation.expiresAt.isAfter(DateTime.now())) {
      return;
    }
    await operation.service.revoke(
      invitation.id,
      workspace: operation.workspace!,
    );
    if (!_current(operation)) return;
    setState(() {
      final page = _statuses!;
      _statuses = (
        invitations: page.invitations
            .where((row) => row.id != invitation.id)
            .toList(),
        nextCursor: page.nextCursor,
      );
      _manualCodes.remove(invitation.id);
      _message = 'Invitation revoked.';
    });
  });

  Widget _pendingInvitations() {
    final pending =
        _statuses?.invitations
            .where(
              (row) =>
                  row.status == 'pending' &&
                  row.expiresAt.isAfter(DateTime.now()),
            )
            .toList() ??
        [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _ownerMalay ? 'Jemputan belum diterima' : 'Pending invitations',
          style: Theme.of(
            context,
          ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
        ),
        if (_statusError)
          TextButton(
            onPressed: _busy ? null : () => _loadStatuses(),
            child: Text(
              _ownerMalay
                  ? 'Jemputan gagal dimuatkan. Cuba lagi'
                  : 'Could not load invitations. Retry',
            ),
          )
        else if (pending.isEmpty && !_busy && _statuses?.nextCursor == null)
          Text(
            _ownerMalay
                ? 'Tiada jemputan belum diterima.'
                : 'No pending invitations.',
          ),
        for (final invitation in pending) ...[
          PendingInvitationRow(
            email: invitation.email,
            expiry: _expiryLabel(invitation.expiresAt),
            action: IconButton(
              tooltip: _ownerMalay ? 'Batalkan jemputan' : 'Revoke',
              onPressed: _busy ? null : () => _revokeInvitation(invitation),
              icon: const Icon(Icons.cancel_outlined, size: 20),
            ),
          ),
          if (_manualCodes[invitation.id] case final fallback?)
            ExpansionTile(
              key: ValueKey(invitation.id),
              tilePadding: EdgeInsets.zero,
              title: Text(
                _ownerMalay
                    ? 'Kongsi kod secara peribadi'
                    : 'Share code privately',
              ),
              children: [
                SelectableText(fallback.code),
                TextButton(
                  onPressed: _busy
                      ? null
                      : () async {
                          if (_validContext &&
                              identical(
                                _manualCodes[invitation.id],
                                fallback,
                              ) &&
                              invitation.expiresAt.isAfter(DateTime.now())) {
                            await Clipboard.setData(
                              ClipboardData(text: fallback.code),
                            );
                          }
                        },
                  child: Text(
                    _ownerMalay
                        ? 'Salin kod sekali guna'
                        : 'Copy one-time code',
                  ),
                ),
              ],
            ),
          const Divider(height: 1),
        ],
        if (_statuses?.nextCursor case final cursor?)
          TextButton(
            onPressed: _busy ? null : () => _loadStatuses(cursor),
            child: Text(
              _ownerMalay ? 'Lihat lagi jemputan' : 'Show more invitations',
            ),
          ),
      ],
    );
  }

  String _expiryLabel(DateTime expiry) {
    final local = expiry.toLocal();
    final material = MaterialLocalizations.of(context);
    final date = material.formatCompactDate(local);
    final time = material.formatTimeOfDay(
      TimeOfDay.fromDateTime(local),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
    return _ownerMalay ? 'Luput $date, $time' : 'Expires $date, $time';
  }

  @override
  Widget build(BuildContext context) => !_allowed
      ? const PilotAccessBlockedPage()
      : Scaffold(
          appBar: AppBar(
            centerTitle: widget.ownerMode ? true : null,
            toolbarHeight: widget.ownerMode
                ? MediaQuery.textScalerOf(context).scale(20) * 2.4 + 8
                : null,
            title: Text(
              widget.ownerMode
                  ? (_ownerMalay ? 'Jemput Kakitangan' : 'Invite Staff')
                  : 'Join a business',
              style: widget.ownerMode
                  ? const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)
                  : null,
            ),
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: ListView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: widget.ownerMode
                    ? EdgeInsets.fromLTRB(
                        16,
                        16,
                        16,
                        16 + MediaQuery.paddingOf(context).bottom,
                      )
                    : const EdgeInsets.all(20),
                children: [
                  if (widget.ownerMode && _available)
                    if (widget.workspaceSession case final session?)
                      WorkspaceSummaryCard(
                        businessName: session.businessName,
                        role: session.role,
                      ),
                  if (!widget.ownerMode)
                    const Text(
                      'Verify your invited email, then enter your 6-digit code or paste your invitation link.',
                    ),
                  SizedBox(height: widget.ownerMode ? 12 : 20),
                  if (_available)
                    TextField(
                      controller: _entry,
                      enabled: !_busy,
                      obscureText: !widget.ownerMode,
                      autocorrect: false,
                      enableSuggestions: false,
                      keyboardType: widget.ownerMode
                          ? TextInputType.emailAddress
                          : TextInputType.visiblePassword,
                      decoration: InputDecoration(
                        labelText: widget.ownerMode
                            ? (_ownerMalay ? 'E-mel kakitangan' : 'Staff email')
                            : 'Invitation code',
                      ),
                    ),
                  if (_canUseEmailInvitation)
                    TextButton.icon(
                      onPressed: _busy ? null : _loadEmailInvitation,
                      icon: const Icon(Icons.mail_outline, size: 20),
                      label: const Text('Use invitation from email'),
                    ),
                  const SizedBox(height: 16),
                  FilledButton(
                    style: widget.ownerMode
                        ? FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(
                              AppSpacing.minTouchTarget,
                            ),
                            backgroundColor: AppBrandColors.cinnamon,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          )
                        : null,
                    onPressed:
                        _busy ||
                            !_available ||
                            (widget.ownerMode && _cannotCreate)
                        ? null
                        : () => _run((operation) async {
                            if (widget.ownerMode) {
                              if (_cannotCreate) return;
                              await _send(operation);
                            } else {
                              final onJoined = widget.onJoined;
                              if (widget.invitations == null &&
                                  !await FirebaseOwnerEmailVerification(
                                    auth: operation.auth,
                                  ).refreshVerified()) {
                                if (_current(operation)) {
                                  setState(
                                    () => _message =
                                        'Verify your invited email before redeeming.',
                                  );
                                }
                                return;
                              }
                              if (!_current(operation)) return;
                              await operation.service.redeem(_entry.text);
                              if (!context.mounted || !_current(operation)) {
                                return;
                              }
                              _entry.clear();
                              if (onJoined != null) {
                                onJoined();
                              } else {
                                final pilot = _pilot;
                                final authService = AuthService(
                                  auth: operation.auth,
                                );
                                Navigator.of(context).pushAndRemoveUntil(
                                  MaterialPageRoute<void>(
                                    builder: (_) => WorkspaceGate(
                                      pilot: pilot,
                                      authService: authService,
                                      allowOwnerSetup: false,
                                    ),
                                  ),
                                  (_) => false,
                                );
                              }
                            }
                          }),
                    child: Text(
                      widget.ownerMode
                          ? (_ownerMalay
                                ? 'Hantar Jemputan'
                                : 'Send Invitation')
                          : 'Redeem invitation',
                    ),
                  ),
                  if (!widget.ownerMode) ...[
                    TextButton(
                      onPressed: _busy || !_available
                          ? null
                          : () => _run((operation) async {
                              if (!(_pilot?.allows(
                                    AndroidPilotCapability.verificationEmail,
                                  ) ??
                                  true)) {
                                return;
                              }
                              final user = operation.auth.currentUser;
                              if (user == null) {
                                throw StateError('Sign in required.');
                              }
                              await user.sendEmailVerification();
                              if (_current(operation)) {
                                setState(
                                  () => _message =
                                      'Verification requested. Open the email verification link, then redeem again.',
                                );
                              }
                            }),
                      child: const Text('Send verification email'),
                    ),
                  ],
                  if (_message != null)
                    Semantics(liveRegion: true, child: Text(_message!)),
                  if (widget.ownerMode) ...[
                    const SizedBox(height: 16),
                    if (_available) _pendingInvitations(),
                    if (_cannotCreate &&
                        _bound &&
                        _service is HttpsStaffInvitations &&
                        (_service as HttpsStaffInvitations).journal != null)
                      OutlinedButton(
                        onPressed: _busy || !_available
                            ? null
                            : () => _run((operation) async {
                                final status =
                                    await (operation.service
                                            as HttpsStaffInvitations)
                                        .reconcile();
                                if (_current(operation)) {
                                  setState(
                                    () => _message =
                                        status.invitationState == null
                                        ? 'The server has not confirmed the last invitation.'
                                        : 'Last invitation status: ${status.invitationState}.',
                                  );
                                }
                              }),
                        child: Text(
                          _ownerMalay
                              ? 'Semak status jemputan terakhir'
                              : 'Check last invitation status',
                        ),
                      ),
                  ],
                  if (_busy)
                    const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(
                        child: CircularProgressIndicator(
                          semanticsLabel: 'Loading invitations',
                        ),
                      ),
                    ),
                  if (!_validContext)
                    const Text(
                      'Invitation context could not be verified. Return and reopen this page from your current workspace.',
                    ),
                  if (widget.ownerMode && _cannotCreate)
                    const Text(
                      'Invitation creation requires recovery storage and a confirmed previous issuance.',
                    ),
                ],
              ),
            ),
          ),
        );

  Future<void> _loadStatuses([String? cursor]) => _run((operation) async {
    try {
      final page = await (operation.service as HttpsStaffInvitations)
          .listInvitations(operation.workspace!, cursor: cursor);
      if (!_current(operation)) return;
      setState(() {
        final rows = {
          for (final row in _statuses?.invitations ?? <StaffInvitationStatus>[])
            row.id: row,
          for (final row in page.invitations) row.id: row,
        };
        _statuses = (
          invitations: rows.values.toList(),
          nextCursor: page.nextCursor,
        );
        _statusError = false;
      });
    } catch (_) {
      if (_current(operation)) setState(() => _statusError = true);
    }
  });
}
