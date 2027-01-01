import 'package:velora/core/layout/app_responsive.dart';
import 'package:flutter/foundation.dart';
import 'dart:async';
import 'dart:math';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';
import '../../core/localization/app_language.dart';
import 'team_management_widgets.dart';
import 'package:flutter/services.dart';

import '../../services/staff_invitation_service.dart';
import 'staff_invitation_sharing.dart'
    if (dart.library.js_interop) 'staff_invitation_sharing_web.dart';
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
  final String? automaticInvitationEmail;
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
    this.automaticInvitationEmail,
    this.workspace,
    this.workspaceSession,
  });
  @override
  State<StaffInvitationPage> createState() => _StaffInvitationPageState();
}

class _InvitationOperation {
  final int revision;
  final int? authorityRevision;
  final FirebaseAuth auth;
  final String uid;
  final StaffInvitations service;
  final CafeWorkspace? workspace;
  final bool ownerMode;
  final StaffInvitationCreation? guard;
  _InvitationOperation(
    this.revision,
    this.authorityRevision,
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
  bool _joining = false;
  bool _joined = false;
  bool get _verifiedInvitee {
    final email = widget.automaticInvitationEmail?.trim().toLowerCase();
    final user = _auth.currentUser;
    return email != null &&
        email.isNotEmpty &&
        user?.emailVerified == true &&
        user?.email?.trim().toLowerCase() == email;
  }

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
  Object? _statusRequest;
  bool _statusError = false;
  bool _retainedInvitation = false;

  bool get _cannotCreate => _service is HttpsStaffInvitations
      ? (_service as HttpsStaffInvitations).creationBlocked
      : _creationGuard?.blocked ?? false;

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
    widget.workspaceSession?.addListener(_onAuthorityChanged);
    _bindContext();
    if (!widget.ownerMode && _validContext) {
      final code = normalizeStaffInvitationInput(
        widget.initialInvitationCode ?? '',
      );
      if (_verifiedInvitee &&
          RegExp(r'^(?:[0-9]{6}|[a-f0-9]{32}\.[a-f0-9]{64})$').hasMatch(code)) {
        _joining = true;
        final revision = _revision;
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          if (!mounted) return;
          if (revision == _revision &&
              _verifiedInvitee &&
              ModalRoute.of(context)?.isCurrent != false) {
            await _run((operation) => _redeem(operation, retainedCode: code));
          }
          if (mounted && !_joined) setState(() => _joining = false);
        });
      } else if (widget.automaticInvitationEmail == null) {
        _entry.text = widget.initialInvitationCode ?? '';
      }
    }
  }

  void _clearContext() {
    _bound = false;
    _revision++;
    _operation = null;
    _busy = false;
    _manualCodes.clear();
    _statuses = null;
    _statusRequest = null;
    _statusError = false;
    _retainedInvitation = false;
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
      final ownerAccess =
          widget.ownerMode &&
          widget.workspaceSession?.isOwner == true &&
          !_policy.isRestricted;
      InvitationHttpsSession? current() {
        final user = auth.currentUser;
        if (!_validContext ||
            !identical(_client, client) ||
            revision != _revision ||
            user == null ||
            (!user.emailVerified && !ownerAccess)) {
          return null;
        }
        return InvitationHttpsSession(
          uid: user.uid,
          projectId: StaffHttpsService.realProject,
          revision: revision,
          authorityRevision: widget.workspaceSession?.authorityRevision ?? 0,
          emailVerified: user.emailVerified,
          ownerAccess: ownerAccess,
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
          final token = await user.getIdTokenResult(!ownerAccess);
          return captured.matches(current()) &&
                  (token.claims?['email_verified'] == true || ownerAccess)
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
    _creationGuard = _uid == null || _service is HttpsStaffInvitations
        ? null
        : StaffInvitationCreation.forSession(_auth, _uid!);
    _identityTrusted = true;
    _bound = true;
    final revision = _revision;
    if (widget.ownerMode && _service is HttpsStaffInvitations) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || revision != _revision) return;
        unawaited(_loadStatuses());
        if (kIsWeb && injected == null) {
          unawaited(_showRetainedInvitation(revision));
        }
      });
    }
    _authChanges = _auth.authStateChanges().listen(
      (user) {
        if (!mounted || revision != _revision) return;
        if (user?.uid != _uid || _auth.currentUser?.uid != _uid) {
          setState(_bindContext);
        }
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

  Future<void> _showRetainedInvitation(int revision) async {
    final uid = _uid;
    final recovery = (_service as HttpsStaffInvitations).journal;
    if (uid == null || recovery == null) return;
    final pending = await recovery
        .load(StaffHttpsService.realProject, uid)
        .onError((_, _) => null);
    if (mounted && _revision == revision && pending?.state == 'pending') {
      setState(() => _retainedInvitation = true);
    }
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
    if (!identical(oldWidget.workspaceSession, widget.workspaceSession)) {
      oldWidget.workspaceSession?.removeListener(_onAuthorityChanged);
      widget.workspaceSession?.addListener(_onAuthorityChanged);
    }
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

  void _onAuthorityChanged() {
    if (!mounted) return;
    setState(() {
      if (!_validContext) _statusRequest = null;
    });
    if (_validContext &&
        _statuses == null &&
        widget.ownerMode &&
        _service is HttpsStaffInvitations) {
      unawaited(_loadStatuses());
    }
  }

  bool _current(_InvitationOperation operation) =>
      mounted &&
      identical(_operation, operation) &&
      operation.revision == _revision &&
      operation.authorityRevision ==
          widget.workspaceSession?.authorityRevision &&
      identical(operation.auth, _auth) &&
      operation.uid == _uid &&
      identical(operation.service, _service) &&
      operation.ownerMode == widget.ownerMode &&
      _sameWorkspace(operation.workspace, widget.workspace) &&
      _validContext;

  @override
  void dispose() {
    widget.workspaceSession?.removeListener(_onAuthorityChanged);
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
    final refreshStatuses = _statusRequest != null;
    final operation = _InvitationOperation(
      _revision,
      widget.workspaceSession?.authorityRevision,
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
      _statusRequest = null;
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
            StaffInvitationFailure(code: 'self-invitation') =>
              _ownerMalay
                  ? 'Anda tidak boleh menjemput akaun sendiri.'
                  : 'You cannot invite your own account.',
            StaffInvitationFailure(code: 'invitation-storage-unavailable') =>
              _ownerMalay
                  ? 'Storan jemputan tidak tersedia. Cuba lagi.'
                  : 'Invitation storage is unavailable. Try again.',
            StaffInvitationFailure(code: 'previous-invitation-unconfirmed') =>
              _ownerMalay
                  ? 'Semak status jemputan terakhir sebelum menghantar lagi.'
                  : 'Check the last invitation status before sending again.',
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
            StaffInvitationTransportException(code: 'unauthenticated') =>
              widget.ownerMode
                  ? 'Sign in again before retrying.'
                  : 'Verify your email and sign in again before retrying.',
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
        if (refreshStatuses && _validContext) unawaited(_loadStatuses());
      }
    }
  }

  bool get _available => _validContext;

  String? get _staffEmailError {
    final email = _entry.text.trim();
    if (email.length > 254 ||
        !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      return _ownerMalay
          ? 'Masukkan alamat e-mel kakitangan yang sah.'
          : 'Enter a valid Staff email address.';
    }
    if (email.toLowerCase() == _auth.currentUser?.email?.trim().toLowerCase()) {
      return _ownerMalay
          ? 'Anda tidak boleh menjemput akaun sendiri.'
          : 'You cannot invite your own account.';
    }
    return null;
  }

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
    final error = _staffEmailError;
    if (error != null) {
      setState(() => _message = error);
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
      _retainedInvitation = false;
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
      _manualCodes[invitation.id] = invitation;
      _message = switch (invitation.delivery) {
        StaffInvitationDelivery.accepted =>
          _ownerMalay
              ? 'Jemputan dibuat. Brevo menerima permintaan e-mel.'
              : 'Invitation created. Brevo accepted the email request.',
        StaffInvitationDelivery.rejected =>
          _ownerMalay
              ? 'Jemputan dibuat. Penghantaran e-mel gagal. Kongsi secara peribadi.'
              : 'Invitation created. Email delivery failed. Share it privately.',
        StaffInvitationDelivery.unknown =>
          _ownerMalay
              ? 'Jemputan dibuat. Status e-mel belum disahkan.'
              : 'Invitation created. Email delivery status is unconfirmed.',
        _ =>
          _ownerMalay
              ? 'Jemputan dibuat. Kongsi secara peribadi di bawah.'
              : 'Invitation created. Share it privately below.',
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

  Future<void> _shareInvitation(
    StaffInvitationStatus row,
    StaffInvitation invitation,
    String action,
  ) async {
    bool available() =>
        mounted &&
        _validContext &&
        identical(_manualCodes[row.id], invitation) &&
        row.expiresAt.isAfter(DateTime.now());
    if (!available()) return;
    final ms = _ownerMalay;
    final subject = ms ? 'Jemputan VELORA' : 'VELORA staff invitation';
    final body = ms
        ? 'Kod jemputan VELORA anda: ${invitation.code}\n\nDaftar atau log masuk dengan e-mel jemputan. Sahkan e-mel anda dan tebus kod dalam VELORA.'
        : 'Your VELORA invitation code: ${invitation.code}\n\nRegister or sign in with the invited email. Verify your email and redeem the code in VELORA.';
    final message = invitation.link == null
        ? body
        : '$body\n\n${invitation.link}';
    String? feedback;
    try {
      switch (action) {
        case 'email':
          final address = Uri(
            scheme: 'mailto',
            path: row.email,
            query:
                'subject=${Uri.encodeComponent(subject)}&body=${Uri.encodeComponent(message)}',
          );
          feedback = await openInvitationEmail(address)
              ? (ms
                    ? 'Permintaan membuka aplikasi e-mel dibuat.'
                    : 'Email composer requested.')
              : (ms
                    ? 'Aplikasi e-mel tidak tersedia.'
                    : 'Email composer unavailable.');
        case 'share':
          final shared = await shareInvitationText(subject, message);
          feedback = shared
              ? (ms
                    ? 'Jemputan diserahkan untuk perkongsian.'
                    : 'Invitation handed to your device for sharing.')
              : (ms
                    ? 'Perkongsian tidak tersedia. Salin kod.'
                    : 'Sharing unavailable. Copy the code.');
        case 'code':
          await Clipboard.setData(ClipboardData(text: invitation.code));
          feedback = ms ? 'Kod disalin.' : 'Invitation code copied.';
        case 'link':
          final link = invitation.link;
          if (link == null) return;
          await Clipboard.setData(ClipboardData(text: link));
          feedback = ms ? 'Pautan disalin.' : 'Invitation link copied.';
      }
    } catch (_) {
      feedback = ms
          ? 'Tindakan tidak dapat diselesaikan.'
          : 'The action could not be completed.';
    }
    if (mounted && available() && feedback != null) {
      setState(() => _message = feedback);
    }
  }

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
            onPressed: _busy || _statusRequest != null
                ? null
                : () => _loadStatuses(),
            child: Text(
              _ownerMalay
                  ? 'Jemputan gagal dimuatkan. Cuba lagi'
                  : 'Could not load invitations. Retry',
            ),
          )
        else if (_statusRequest != null)
          const LinearProgressIndicator()
        else if (_statuses != null &&
            pending.isEmpty &&
            !_busy &&
            _statuses?.nextCursor == null)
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
                Wrap(
                  children: [
                    for (final (action, en, ms) in [
                      ('email', 'Send via email', 'Hantar melalui e-mel'),
                      ('share', 'Share invitation', 'Kongsi jemputan'),
                      ('code', 'Copy one-time code', 'Salin kod sekali guna'),
                      if (fallback.link != null)
                        (
                          'link',
                          'Copy invitation link',
                          'Salin pautan jemputan',
                        ),
                    ])
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () => _shareInvitation(
                                invitation,
                                fallback,
                                action,
                              ),
                        child: Text(_ownerMalay ? ms : en),
                      ),
                  ],
                ),
              ],
            ),
          const Divider(height: 1),
        ],
        if (_statuses?.nextCursor case final cursor?)
          TextButton(
            onPressed: _busy || _statusRequest != null
                ? null
                : () => _loadStatuses(cursor),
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

  Widget _statusFeedback() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (_message != null) Semantics(liveRegion: true, child: Text(_message!)),
      if (_busy)
        const Padding(
          padding: EdgeInsets.all(12),
          child: Center(
            child: CircularProgressIndicator(
              semanticsLabel: 'Loading invitations',
            ),
          ),
        ),
      if (!_validContext)
        Text(
          widget.workspaceSession?.limitedOffline == true
              ? (_ownerMalay
                    ? 'Menunggu sambungan ruang kerja.'
                    : 'Waiting for workspace access to reconnect.')
              : (_ownerMalay
                    ? 'Akses jemputan tidak dapat disahkan.'
                    : 'Invitation context could not be verified.'),
        ),
    ],
  );

  Widget _ownerSheet(BuildContext context) {
    final recovery = _bound && _service is HttpsStaffInvitations
        ? _service as HttpsStaffInvitations
        : null;
    final theme = Theme.of(context);
    final supportingStyle = theme.textTheme.bodySmall?.copyWith(fontSize: 12);
    final colors = theme.colorScheme;
    final labelStyle = theme.textTheme.bodyMedium?.copyWith(
      color: colors.onSurfaceVariant,
      fontSize: 13,
      fontWeight: FontWeight.w500,
    );
    final businessName =
        widget.workspaceSession?.businessName ?? widget.workspace?.businessName;
    return Material(
      type: MaterialType.transparency,
      child: AnimatedPadding(
        duration: const Duration(milliseconds: 160),
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SafeArea(
          top: false,
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _ownerMalay ? 'Jemput Kakitangan' : 'Invite Staff',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: MaterialLocalizations.of(
                            context,
                          ).closeButtonTooltip,
                          constraints: const BoxConstraints.tightFor(
                            width: 48,
                            height: 48,
                          ),
                          onPressed: _busy
                              ? null
                              : () => Navigator.maybePop(context),
                          icon: const Icon(Icons.close, size: 20),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (_validContext && businessName != null)
                      Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: colors.primaryContainer,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(
                              Icons.storefront_outlined,
                              size: 20,
                              color: colors.primary,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _ownerMalay ? 'Perniagaan' : 'Business',
                                  style: labelStyle,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  businessName,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    const SizedBox(height: 8),
                    const Divider(height: 1),
                    const SizedBox(height: 8),
                    if (_available)
                      TextField(
                        controller: _entry,
                        onChanged: (_) => setState(() {}),
                        enabled: !_busy,
                        autocorrect: false,
                        enableSuggestions: false,
                        keyboardType: TextInputType.emailAddress,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontSize: 13,
                        ),
                        decoration: InputDecoration(
                          isDense: true,
                          constraints: const BoxConstraints(minHeight: 48),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 10,
                          ),
                          prefixIcon: const Icon(Icons.mail_outline, size: 18),
                          hintText: _ownerMalay
                              ? 'nama@contoh.com'
                              : 'name@example.com',
                          hintStyle: supportingStyle,
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(
                              color: theme.colorScheme.outlineVariant,
                            ),
                          ),
                          labelStyle: supportingStyle,
                          labelText: _ownerMalay
                              ? 'E-mel kakitangan'
                              : 'Staff email',
                          errorText: _entry.text.trim().isEmpty
                              ? null
                              : _staffEmailError,
                        ),
                      ),
                    if (_available) ...[
                      const SizedBox(height: 8),
                      Text(
                        _ownerMalay
                            ? 'Kakitangan mesti menggunakan e-mel ini untuk menerima jemputan.'
                            : 'Staff must use this email to accept the invitation.',
                        style: supportingStyle,
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              _ownerMalay ? 'Peranan akaun' : 'Account role',
                              style: labelStyle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _ownerMalay ? 'Kakitangan' : 'Staff',
                              textAlign: TextAlign.end,
                              style: labelStyle?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 8),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        tapTargetSize: MaterialTapTargetSize.padded,
                        visualDensity: VisualDensity.standard,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        backgroundColor: AppBrandColors.cinnamon,
                        foregroundColor: Colors.white,
                      ),
                      onPressed:
                          _busy ||
                              !_available ||
                              _cannotCreate ||
                              _staffEmailError != null
                          ? null
                          : () => _run(_send),
                      child: Text(
                        _ownerMalay ? 'Hantar Jemputan' : 'Send Invitation',
                      ),
                    ),
                    _statusFeedback(),
                    if (recovery?.journal != null &&
                        (_cannotCreate || _retainedInvitation))
                      TextButton(
                        onPressed: _busy || !_available
                            ? null
                            : () => _run((operation) async {
                                final status = await recovery!.reconcile();
                                if (!_current(operation)) return;
                                setState(() {
                                  _retainedInvitation =
                                      status.state != 'committed';
                                  _message = status.invitationState == null
                                      ? 'The server has not confirmed the last invitation.'
                                      : 'Last invitation status: ${status.invitationState}.';
                                });
                              }),
                        child: Text(
                          _ownerMalay
                              ? 'Semak status jemputan terakhir'
                              : 'Check last invitation status',
                        ),
                      ),
                    if (_available) ...[
                      const SizedBox(height: 12),
                      _pendingInvitations(),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _redeem(
    _InvitationOperation operation, {
    String? retainedCode,
  }) async {
    if (retainedCode == null &&
        widget.invitations == null &&
        !await FirebaseOwnerEmailVerification(
          auth: operation.auth,
        ).refreshVerified()) {
      if (_current(operation)) {
        setState(
          () => _message = 'Verify your invited email before redeeming.',
        );
      }
      return;
    }
    if (!mounted ||
        !_current(operation) ||
        (retainedCode != null &&
            (!_verifiedInvitee ||
                ModalRoute.of(context)?.isCurrent == false))) {
      return;
    }
    await operation.service.redeem(
      retainedCode ?? normalizeStaffInvitationInput(_entry.text),
    );
    if (!mounted ||
        !_current(operation) ||
        (retainedCode != null &&
            (!_verifiedInvitee ||
                ModalRoute.of(context)?.isCurrent == false))) {
      return;
    }
    _joined = true;
    _entry.clear();
    final onJoined = widget.onJoined;
    if (onJoined != null) {
      onJoined();
      return;
    }
    final pilot = _pilot;
    final authService = AuthService(auth: operation.auth);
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

  @override
  Widget build(BuildContext context) {
    if (!_allowed) return const PilotAccessBlockedPage();
    if (widget.ownerMode) return _ownerSheet(context);
    if (_joining) {
      final label = AppLanguage.label(
        context,
        'Joining your workspace...',
        'Menyertai ruang kerja anda...',
      );
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 16),
              Text(label),
            ],
          ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Join a business')),
      body: Center(
        child: AdaptivePageWidth(
          portraitMaxWidth: 680,
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.all(20),
            children: [
              const Text(
                'Verify your invited email, then enter your 6-digit code or paste your invitation link.',
              ),
              const SizedBox(height: 20),
              if (_available)
                TextField(
                  controller: _entry,
                  enabled: !_busy,
                  obscureText: true,
                  autocorrect: false,
                  enableSuggestions: false,
                  keyboardType: TextInputType.visiblePassword,
                  decoration: const InputDecoration(
                    labelText: 'Invitation code',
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
                onPressed: _busy || !_available ? null : () => _run(_redeem),
                child: const Text('Redeem invitation'),
              ),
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
                        if (user == null) throw StateError('Sign in required.');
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
              _statusFeedback(),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _loadStatuses([String? cursor]) async {
    if (!mounted ||
        !_validContext ||
        _busy ||
        _statusRequest != null ||
        _service is! HttpsStaffInvitations ||
        widget.workspace == null) {
      return;
    }
    final request = Object();
    final revision = _revision;
    final authorityRevision = widget.workspaceSession?.authorityRevision;
    bool current() =>
        mounted &&
        identical(_statusRequest, request) &&
        revision == _revision &&
        authorityRevision == widget.workspaceSession?.authorityRevision &&
        _validContext;
    setState(() => _statusRequest = request);
    try {
      final page = await (_service as HttpsStaffInvitations).listInvitations(
        widget.workspace!,
        cursor: cursor,
      );
      if (!current()) return;
      setState(() {
        final rows = {
          if (cursor != null)
            for (final row
                in _statuses?.invitations ?? <StaffInvitationStatus>[])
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
      if (current()) setState(() => _statusError = true);
    } finally {
      if (mounted && identical(_statusRequest, request)) {
        setState(() => _statusRequest = null);
      }
    }
  }
}
